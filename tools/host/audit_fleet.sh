#!/usr/bin/env bash
# Blackbox — fleet hardware audit (Linux: Ubuntu / Linux Lite / inside WSL2).
#
# Safe to run as a normal user: no root required, changes nothing, installs
# nothing. Collects CPU, RAM, swap, disk type + free space, OS (incl. the
# Ubuntu base of Linux Lite), virtualization (WSL detection), and network
# status into one report, printed to stdout and saved to a file.
#
# Usage:
#   bash audit_fleet.sh            # light report (latency probe only)
#   bash audit_fleet.sh --net      # + 25 MB download throughput probe
#
# Send back the saved file: ~/fleet-audit-<hostname>-<date>.txt
set -uo pipefail

NET_PROBE=0
[[ "${1:-}" == "--net" ]] && NET_PROBE=1

HOSTN="$(hostname 2>/dev/null || echo unknown)"
OUT="$HOME/fleet-audit-${HOSTN}-$(date +%Y%m%d-%H%M%S).txt"

log() { printf '%s\n' "$*" | tee -a "$OUT"; }
run() { # run <label> <cmd...>  — prints label + output, tolerates absence
  local label="$1"; shift
  log "[$label]"
  if command -v "$1" >/dev/null 2>&1 || [[ -e "${1:-}" ]]; then
    "$@" 2>/dev/null | tee -a "$OUT" || log "  (failed)"
  else
    log "  (tool not available)"
  fi
}

: > "$OUT"
log "==============================================================="
log "BLACKBOX FLEET AUDIT — LINUX      $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
log "hostname: $HOSTN   user: $(id -un 2>/dev/null || echo '?')"
log "==============================================================="

# ---- OS + distro base -------------------------------------------------------
log "[OS]"
if [[ -r /etc/os-release ]]; then
  . /etc/os-release
  log "  pretty name : ${PRETTY_NAME:-unknown}"
  log "  id/version  : ${ID:-?} ${VERSION_ID:-?}  (codename: ${VERSION_CODENAME:-none})"
  if grep -qi "linux lite" <<<"${PRETTY_NAME:-}"; then
    log "  >> Linux Lite detected — Ubuntu base codename: ${VERSION_CODENAME:-unknown}"
    case "${VERSION_CODENAME:-}" in
      focal)  log "  >> base maps to Ubuntu 20.04 (older toolchain; fine for workers, not preferred for main host)" ;;
      jammy)  log "  >> base maps to Ubuntu 22.04 (acceptable)" ;;
      noble)  log "  >> base maps to Ubuntu 24.04 (current LTS — good)" ;;
      *)      log "  >> base codename not in map — report it back as-is" ;;
    esac
  fi
else
  log "  /etc/os-release not readable"
fi
log "  kernel      : $(uname -r)"
if grep -qi microsoft /proc/version 2>/dev/null; then
  log "  virtualized : WSL2/WSL detected (/proc/version mentions Microsoft)"
  log "  >> WSL builds must live in the Linux filesystem, NOT /mnt/c"
else
  # systemd-detect-virt may be absent on Lite; guard it
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    log "  virtualized : $(systemd-detect-virt 2>/dev/null || echo none)"
  else
    log "  virtualized : unknown (systemd-detect-virt absent)"
  fi
fi

# ---- CPU --------------------------------------------------------------------
log "[CPU]"
run "model"  bash -c "lscpu 2>/dev/null | grep -E 'Model name|Architecture|CPU\\(s\\)|Core|Thread|MHz|Cache' | head -12"
command -v lscpu >/dev/null 2>&1 || log "  lscpu missing — CPU unknown; paste output of 'cat /proc/cpuinfo | head -30' manually"

# ---- RAM + swap -------------------------------------------------------------
log "[RAM / SWAP]"
run "free"  free -h
run "zram/swap devices" bash -c "swapon --show 2>/dev/null || echo '  none active'"

# ---- Disks ------------------------------------------------------------------
log "[DISKS]"
# ROTA=1 spinning disk, ROTA=0 SSD/NVMe
run "block devices" bash -c "lsblk -d -o NAME,ROTA,SIZE,MODEL,TYPE 2>/dev/null || lsblk 2>/dev/null"
run "filesystems + free space" bash -c "df -h -x tmpfs -x devtmpfs -x squashfs 2>/dev/null"
FREE_GB=$(df -BG --output=avail "$HOME" 2>/dev/null | tail -1 | tr -dc '0-9' || echo 0)
ROOT_SSD="$(lsblk -d -o NAME,ROTA 2>/dev/null | awk '$1 ~ /^(nvme|sd)/ {print $1":"$2; exit}')"
log "  summary: free on \$HOME filesystem = ${FREE_GB:-0} GB ; root disk (name:rota) = ${ROOT_SSD:-unknown} (rota 0 = SSD, 1 = HDD)"

# ---- GPU --------------------------------------------------------------------
log "[GPU]"
run "vga" bash -c "lspci 2>/dev/null | grep -iE 'vga|3d|display' || echo '  lspci unavailable'"

# ---- Network ----------------------------------------------------------------
log "[NETWORK]"
run "interfaces" bash -c "ip -brief addr show 2>/dev/null || hostname -I"
if command -v ping >/dev/null 2>&1; then
  log "  latency to 1.1.1.1:"
  ping -c 3 -W 2 1.1.1.1 2>/dev/null | tail -2 | tee -a "$OUT" || log "  (ping blocked/failed)"
fi
if (( NET_PROBE )); then
  log "  throughput probe (25 MB from Cloudflare speed endpoint):"
  if command -v curl >/dev/null 2>&1; then
    curl -o /dev/null -sS -w '  downloaded %{size_download} bytes in %{time_total}s = %{speed_download} bytes/sec\n' \
      --max-time 120 "https://speed.cloudflare.com/__down?bytes=25000000" 2>&1 | tee -a "$OUT"
  else
    log "  curl not available"
  fi
else
  log "  (throughput probe skipped — rerun with --net to measure download speed)"
fi

# ---- Build-readiness verdict ------------------------------------------------
log "[BUILD-READINESS VERDICT]"
RAM_KB=$(awk '/MemTotal/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)
if   (( RAM_KB >= 7000000 )); then log "  RAM: candidate MAIN HOST (needs the 16 GB swapfile — see runbook §3)"
elif (( RAM_KB >= 3000000 )); then log "  RAM: 4 GB class — cannot compile; future TEST DEVICE for the built browser"
else                               log "  RAM: below 3 GB — not usable for the build or tests"
fi
if   (( FREE_GB >= 150 )); then log "  disk: OK for checkout+build (>=150 GB free)"
elif (( FREE_GB >= 110 )); then log "  disk: borderline (~110-150 GB) — usable with care"
else                            log "  disk: insufficient (<110 GB free)"
fi

log "==============================================================="
log "DONE — send this file back: $OUT"
log "==============================================================="
