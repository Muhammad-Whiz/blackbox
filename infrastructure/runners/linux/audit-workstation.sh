#!/usr/bin/env bash
# BLACKBOX PC workstation audit (Linux). Read-only hardware/toolchain
# inventory -> JSON, for assigning the 14-PC fleet roles from real data.
# Idempotent, no credentials. Works on Ubuntu and Linux Lite.
#
# Usage: bash infrastructure/runners/linux/audit-workstation.sh [outdir]
set -euo pipefail

OUTDIR="${1:-infrastructure/audits}"
mkdir -p "$OUTDIR"
HOST=$(hostname)
STAMP=$(date +%Y%m%d)
OUT="$OUTDIR/${HOST}-${STAMP}.json"

have() { command -v "$1" >/dev/null 2>&1; }
# Emit a JSON string (escaped) or JSON null for a tool's version.
jver() {
  if have "$1"; then
    v=$("$1" --version 2>/dev/null | head -n1)
    v=${v//\\/\\\\}
    v=${v//\"/\\\"}
    printf '"%s"' "$v"
  else
    printf 'null'
  fi
}

CPU_MODEL=$(awk -F': ' '/model name/{print $2; exit}' /proc/cpuinfo)
CPU_CORES=$(nproc)
RAM_GB=$(free -g | awk '/^Mem:/{print $2}')
OS_PRETTY=$(. /etc/os-release && echo "${PRETTY_NAME:-unknown}")

DISKS_JSON="["
first=1
while read -r name size free; do
  [[ $first -eq 0 ]] && DISKS_JSON+="," 
  DISKS_JSON+="{\"device\":\"$name\",\"size_gb\":$size,\"free_gb\":$free}"
  first=0
done < <(df -BG --output=source,size,avail -x tmpfs -x devtmpfs -x squashfs 2>/dev/null | tail -n +2 | awk '{print $1" "$2" "$3}' | tr -d 'G')

GPU_JSON="["
first=1
if have lspci; then
  while IFS= read -r g; do
    [[ $first -eq 0 ]] && GPU_JSON+="," 
    GPU_JSON+="\"$g\""; first=0
  done < <(lspci | awk -F: '/VGA|3D/{print $NF}' | sed 's/^ *//')
fi

cat > "$OUT" <<EOF
{
  "schema": "blackbox.pc-audit/1",
  "generated_utc": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "hostname": "$HOST",
  "suggested_role": "UNASSIGNED",
  "os": { "pretty_name": "$OS_PRETTY" },
  "cpu": { "model": "$CPU_MODEL", "threads": $CPU_CORES },
  "ram_gb": $RAM_GB,
  "disks": $DISKS_JSON],
  "gpu": $GPU_JSON],
  "toolchain": {
    "gcc": $(jver gcc),
    "cmake": $(jver cmake),
    "ninja": $(jver ninja),
    "python3": $(jver python3),
    "git": $(jver git),
    "node": $(jver node)
  },
  "notes": ""
}
EOF

echo "[audit] wrote $OUT"
echo "[audit] ram_gb=$RAM_GB threads=$CPU_CORES os=$OS_PRETTY"
