#!/usr/bin/env python3
"""BLACKBOX build-manifest generator.

Produces build/build-manifest.json — the traceability record required by the
reproducibility policy (docs/architecture/BLACKBOX_CEF_ARCHITECTURE.md section 7):
CEF + Chromium version, artifact hashes, compiler, source commit, timestamp.

Usage:
  python scripts/verify/build_manifest.py --out build/build-manifest.json \
      [--cef-download-record build/cef/cef-download.json] [--extra key=value ...]

Also validates: fails (exit 3) if the CEF record hash differs from the pin in
engine/cef/cef_manifest.json — builds must be traceable to a pinned artifact.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
MANIFEST_PATH = REPO_ROOT / "engine" / "cef" / "cef_manifest.json"


def git_rev() -> str:
    try:
        return subprocess.run(["git", "rev-parse", "HEAD"], cwd=REPO_ROOT,
                              capture_output=True, text=True, check=True).stdout.strip()
    except Exception:
        return "unknown (no git metadata)"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True)
    parser.add_argument("--cef-download-record", default=None)
    parser.add_argument("--extra", nargs="*", default=[], help="key=value extras")
    args = parser.parse_args()

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    out = {
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "source_commit": git_rev(),
        "cef_version": manifest["cef_version"],
        "chromium_version": manifest.get("chromium_version"),
        "cef_channel": manifest.get("channel"),
        "cef_artifacts": {},
        "extras": {},
    }

    if args.cef_download_record:
        rec = json.loads(Path(args.cef_download_record).read_text(encoding="utf-8"))
        pinned = manifest["artifacts"].get(rec["platform"], {}).get("sha256")
        if pinned and rec["sha256"] != pinned:
            print(f"FATAL download record hash {rec['sha256']} != pin {pinned}")
            return 3
        if not pinned:
            print("FATAL refusing to write manifest: CEF artifact is unpinned")
            return 3
        out["cef_artifacts"][rec["platform"]] = {
            "filename": rec["filename"], "url": rec["url"], "sha256": rec["sha256"],
        }

    for item in args.extra:
        if "=" not in item:
            print(f"FATAL --extra expects key=value, got {item!r}")
            return 2
        k, v = item.split("=", 1)
        out["extras"][k] = v

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")
    print(f"[build_manifest] wrote {out_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
