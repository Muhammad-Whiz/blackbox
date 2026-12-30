#!/usr/bin/env bash
# BLACKBOX build machine setup — Ubuntu 22.04/24.04 and derivatives
# (Linux Lite 6/7 is Ubuntu-LTS-based and supported).
#
# Installs the toolchain required to build the BLACKBOX application against a
# PREBUILT CEF distribution (no Chromium source compile — an 8 GB machine is
# sufficient). Idempotent: re-running is safe. Destructive steps: none.
#
# Usage:
#   bash infrastructure/runners/linux/setup-ubuntu-build.sh --dry-run
#   bash infrastructure/runners/linux/setup-ubuntu-build.sh
set -euo pipefail

DRY_RUN=0
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=1

log() { echo "[setup-ubuntu] $*"; }
plan() { echo "[setup-ubuntu] DRY-RUN would: $*"; }

APT_PKGS=(
  build-essential cmake ninja-build pkg-config python3 python3-pip python3-venv
  git curl wget unzip xz-utils
  libnss3 libatk1.0-0 libatk-bridge2.0-0 libcups2 libdrm2 libxkbcommon0
  libxcomposite1 libxdamage1 libxrandr2 libgbm1 libasound2 libpango-1.0-0
  libcairo2 libgtk-3-0 xvfb
  # Linux Lite / desktop-independent runtime deps for libcef
  libx11-xcb1 libxcb1 libexpat1
)

if ! command -v sudo >/dev/null 2>&1; then
  log "FATAL: run as a sudo-capable user"
  exit 2
fi

log "detecting distribution ..."
if [[ -f /etc/os-release ]]; then
  . /etc/os-release
  log "distro: ${PRETTY_NAME:-unknown}"
  case "${ID:-}${ID_LIKE:-}" in
    *ubuntu*|*debian*) : ;;
    *) log "WARNING: unsupported distro '${ID:-}'; apt-based steps may fail" ;;
  esac
fi

# --- apt packages -----------------------------------------------------------
missing=()
for p in "${APT_PKGS[@]}"; do
  dpkg -s "$p" >/dev/null 2>&1 || missing+=("$p")
done
if [[ ${#missing[@]} -eq 0 ]]; then
  log "all required apt packages present"
else
  log "apt packages to install: ${missing[*]}"
  if [[ $DRY_RUN -eq 1 ]]; then
    plan "sudo apt-get update && sudo apt-get install -y ${missing[*]}"
  else
    sudo apt-get update -y
    sudo apt-get install -y "${missing[@]}"
  fi
fi

# --- tool versions ----------------------------------------------------------
log "toolchain probe:"
for tool in gcc g++ cmake ninja python3 git curl; do
  if command -v "$tool" >/dev/null 2>&1; then
    log "  $tool: $($tool --version 2>/dev/null | head -n1)"
  else
    log "  $tool: MISSING"
  fi
done

# --- Node.js (UI shell dev/test) --------------------------------------------
if command -v node >/dev/null 2>&1; then
  log "node present: $(node --version)"
elif [[ $DRY_RUN -eq 1 ]]; then
  plan "install Node.js 20 LTS via NodeSource setup script"
else
  log "installing Node.js 20 LTS ..."
  curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
  sudo apt-get install -y nodejs
fi

# --- disk layout check ------------------------------------------------------
# A CEF distribution needs ~5 GB extracted; the build tree a few GB more.
free_gb=$(df -BG --output=size "$PWD" | tail -n1 | tr -dc '0-9')
log "free disk on $PWD: ${free_gb}GB (recommend >= 60GB free for dev hosts)"
if (( free_gb < 20 )); then
  log "WARNING: less than 20 GB free — CEF fetch/extract will likely fail"
fi

# --- swap guard for 8 GB machines ------------------------------------------
total_mem_kb=$(grep MemTotal /proc/meminfo | awk '{print $2}')
if (( total_mem_kb < 9000000 )); then
  log "RAM < 9 GB (8 GB fleet profile): parallel build jobs will be capped."
  log "  build_app.py / CI use --parallel \$JOBS; export BLACKBOX_MAX_JOBS=4 on these hosts."
fi

log "done. Next: python3 scripts/cef/fetch_cef.py --platform linux64 --verify && python3 scripts/cef/build_app.py --from-download-record build/cef/cef-download.json"
