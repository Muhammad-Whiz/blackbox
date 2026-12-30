#!/usr/bin/env python3
"""BLACKBOX application build driver (C++ native core against prebuilt CEF).

Wraps CMake configure + build for the native/browser-core target using a CEF
distribution prepared by scripts/cef/fetch_cef.py. This is the *application*
build: it never compiles Chromium or CEF itself.

Usage:
  python scripts/cef/build_app.py --cef-dir build/cef/cef_binary_..._windows64 [--config Release] [--clean]
  python scripts/cef/build_app.py --from-download-record build/cef/cef-download.json

No credentials are read or embedded. Build outputs go to build/app/<config>.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = REPO_ROOT / "native" / "browser-core"
BUILD_ROOT = REPO_ROOT / "build" / "app"


def log(msg: str) -> None:
    print(f"[build_app] {msg}", flush=True)


def run(cmd: list[str], cwd: Path) -> None:
    log(" ".join(cmd))
    proc = subprocess.run(cmd, cwd=str(cwd))
    if proc.returncode != 0:
        log(f"FATAL command failed with exit code {proc.returncode}")
        raise SystemExit(proc.returncode)


def resolve_cef_dir(arg: str | None, record: str | None) -> Path:
    if record:
        data = json.loads(Path(record).read_text(encoding="utf-8"))
        cef_dir = Path(data["extracted_path"])
    elif arg:
        cef_dir = Path(arg).resolve()
    else:
        log("FATAL provide --cef-dir or --from-download-record")
        raise SystemExit(2)
    if not (cef_dir / "CMakeLists.txt").exists():
        log(f"FATAL '{cef_dir}' does not look like a CEF binary distribution (no CMakeLists.txt)")
        raise SystemExit(2)
    return cef_dir


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cef-dir", help="path to extracted CEF binary distribution")
    parser.add_argument("--from-download-record", help="path to cef-download.json from fetch_cef.py")
    parser.add_argument("--config", default="Release", choices=["Debug", "Release", "RelWithDebInfo"])
    parser.add_argument("--clean", action="store_true", help="wipe the build dir before configuring")
    parser.add_argument("--gen", default=None, help="override CMake generator (default: platform default)")
    args = parser.parse_args()

    cef_dir = resolve_cef_dir(args.cef_dir, args.from_download_record)
    build_dir = BUILD_ROOT / args.config
    if args.clean and build_dir.exists():
        log(f"cleaning {build_dir}")
        shutil.rmtree(build_dir)
    build_dir.mkdir(parents=True, exist_ok=True)

    configure = [
        "cmake", "-S", str(SRC_DIR), "-B", str(build_dir),
        f"-DCEF_ROOT={cef_dir}",
        f"-DCMAKE_BUILD_TYPE={args.config}",
    ]
    if args.gen:
        configure += ["-G", args.gen]
    run(configure, cwd=REPO_ROOT)

    run(["cmake", "--build", str(build_dir), "--config", args.config, "--parallel",
         str(os.cpu_count() or 4)], cwd=REPO_ROOT)

    log(f"build complete: {build_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
