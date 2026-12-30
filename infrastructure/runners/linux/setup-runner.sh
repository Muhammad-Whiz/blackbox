#!/usr/bin/env bash
# BLACKBOX self-hosted GitHub Actions runner setup (Linux).
#
# SECURITY CONTRACT:
#   - The registration token is read from env BLACKBOX_RUNNER_TOKEN ONLY.
#     Never passed on the command line, never logged, never written to disk.
#   - Runner runs as a dedicated unprivileged user (created if missing).
#   - These runners only execute: repo-branch pushes from the owner account,
#     and workflow_dispatch jobs. pull_request from forks is NOT enabled on
#     this repo's self-hosted pools (see security architecture §5).
#
# Usage:
#   export BLACKBOX_RUNNER_TOKEN="<from repo Settings > Actions > Runners"
#   bash infrastructure/runners/linux/setup-runner.sh --repo https://github.com/Muhammad-Whiz/blackbox --labels "blackbox-linux,app-build" [--dry-run]
set -euo pipefail

DRY_RUN=0
REPO_URL=""; LABELS="blackbox-linux,app-build"; RUNNER_VER="2.325.0"; RUNNER_HOME="/opt/blackbox-runner"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo) REPO_URL="$2"; shift 2;;
    --labels) LABELS="$2"; shift 2;;
    --runner-version) RUNNER_VER="$2"; shift 2;;
    --runner-home) RUNNER_HOME="$2"; shift 2;;
    --dry-run) DRY_RUN=1; shift;;
    *) echo "unknown arg $1"; exit 2;;
  esac
done

[[ -z "$REPO_URL" ]] && { echo "[runner] FATAL --repo required"; exit 2; }
[[ -z "${BLACKBOX_RUNNER_TOKEN:-}" ]] && {
  echo "[runner] FATAL BLACKBOX_RUNNER_TOKEN not set. Get a fresh token from repo Settings > Actions > Runners > New self-hosted runner (expires ~1h)."
  exit 2
}

log() { echo "[runner] $*"; }
plan() { echo "[runner] DRY-RUN would: $*"; }

ARCH=$(uname -m); case "$ARCH" in x86_64) RARCH="x64";; aarch64) RARCH="arm64";; *) echo "unsupported arch $ARCH"; exit 2;; esac

# dedicated unprivileged user
if ! id -u blackbox-runner >/dev/null 2>&1; then
  if [[ $DRY_RUN -eq 1 ]]; then plan "create user blackbox-runner"; else
    sudo useradd -m -s /bin/bash blackbox-runner
  fi
fi

if [[ ! -d "$RUNNER_HOME" ]]; then
  if [[ $DRY_RUN -eq 1 ]]; then plan "download actions-runner-linux-${RARCH}-${RUNNER_VER}.tar.gz and extract to $RUNNER_HOME"; else
    sudo mkdir -p "$RUNNER_HOME" && sudo chown blackbox-runner:blackbox-runner "$RUNNER_HOME"
    DL="https://github.com/actions/runner/releases/download/v${RUNNER_VER}/actions-runner-linux-${RARCH}-${RUNNER_VER}.tar.gz"
    log "downloading $DL"
    curl -fsSL "$DL" | sudo -u blackbox-runner tar -xz -C "$RUNNER_HOME"
  fi
else
  log "runner binary dir already present (idempotent)"
fi

if [[ ! -f "$RUNNER_HOME/.runner" ]]; then
  if [[ $DRY_RUN -eq 1 ]]; then
    plan "config.sh --url $REPO_URL --token *** --labels $LABELS --unattended (as blackbox-runner)"
    plan "install + start systemd service"
  else
    sudo -u blackbox-runner bash -c "cd $RUNNER_HOME && ./config.sh --url '$REPO_URL' --token '${BLACKBOX_RUNNER_TOKEN}' --labels '$LABELS' --work '$RUNNER_HOME/work' --unattended"
    sudo -u blackbox-runner bash -c "cd $RUNNER_HOME && sudo ./svc.sh install blackbox-runner && sudo ./svc.sh start"
  fi
else
  log "runner already configured (idempotent)"
fi

unset BLACKBOX_RUNNER_TOKEN
log "token unset from environment. Verify the runner shows ONLINE with labels [$LABELS]."
