#!/usr/bin/env python3
"""BLACKBOX CEF distribution fetcher / verifier.

Downloads the pinned CEF binary distribution for a platform, verifies its
SHA-256 against the pin in engine/cef/cef_manifest.json, and extracts it.

Security rules implemented here:
  - A pinned hash MUST match; mismatch = hard failure (supply-chain guard).
  - A null hash means "unpinned": fetch succeeds only with --pin, and pinning
    is an explicit human-reviewed action committed to Git.
  - No credentials are ever read or embedded. Downloads are public CDN files.

Usage:
  python scripts/cef/fetch_cef.py --platform windows64 --out build/cef --verify
  python scripts/cef/fetch_cef.py --platform linux64    --out build/cef --pin
  python scripts/cef/fetch_cef.py --platform linux64    --check-only   (offline hash check of a prior download)

Exit codes: 0 ok, 2 config error, 3 hash mismatch / unpinned, 4 network error.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import sys
import tarfile
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
MANIFEST_PATH = REPO_ROOT / "engine" / "cef" / "cef_manifest.json"
VALID_PLATFORMS = ("windows64", "linux64", "linuxarm64", "macosx64", "macosarm64")
LOG_PREFIX = "[fetch_cef]"


def log(msg: str) -> None:
    print(f"{LOG_PREFIX} {msg}", flush=True)


def load_manifest() -> dict:
    if not MANIFEST_PATH.exists():
        log(f"FATAL manifest not found: {MANIFEST_PATH}")
        raise SystemExit(2)
    with MANIFEST_PATH.open("r", encoding="utf-8") as fh:
        manifest = json.load(fh)
    for key in ("cef_version", "download_base_url", "artifacts"):
        if key not in manifest:
            log(f"FATAL manifest missing required key: {key}")
            raise SystemExit(2)
    return manifest


def artifact_url(manifest: dict, platform: str) -> tuple[str, str]:
    art = manifest["artifacts"].get(platform)
    if not art:
        log(f"FATAL unknown platform '{platform}'. Valid: {', '.join(VALID_PLATFORMS)}")
        raise SystemExit(2)
    filename = art["filename"]
    # '+' in CEF version strings must be percent-encoded for the CDN URL.
    encoded = urllib.parse.quote(filename, safe="")
    url = f"{manifest['download_base_url']}/{encoded}"
    return filename, url


def sha256_of(path: Path, chunk: int = 1024 * 1024) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        while True:
            block = fh.read(chunk)
            if not block:
                break
            digest.update(block)
    return digest.hexdigest()


def download(url: str, dest: Path) -> None:
    log(f"downloading {url}")
    try:
        with urllib.request.urlopen(url, timeout=60) as resp, dest.open("wb") as out:
            shutil.copyfileobj(resp, out, length=1024 * 1024)
    except urllib.error.URLError as exc:
        log(f"FATAL download failed: {exc}")
        raise SystemExit(4) from exc


def extract(archive: Path, out_dir: Path) -> Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    log(f"extracting {archive.name} -> {out_dir}")
    with tarfile.open(archive, "r:bz2") as tar:
        try:
            tar.extractall(out_dir, filter="data")  # Python 3.12+ safe filter
        except TypeError:
            tar.extractall(out_dir)
    candidates = sorted(out_dir.glob("cef_binary_*"))
    if not candidates:
        log("FATAL extraction produced no cef_binary_* directory")
        raise SystemExit(2)
    return candidates[0]


def write_record(out_dir: Path, manifest: dict, platform: str,
                 filename: str, url: str, sha256: str, extracted: Path) -> None:
    record = {
        "cef_version": manifest["cef_version"],
        "chromium_version": manifest.get("chromium_version"),
        "platform": platform,
        "filename": filename,
        "url": url,
        "sha256": sha256,
        "extracted_path": str(extracted.resolve()),
        "source_manifest": str(MANIFEST_PATH),
    }
    record_path = out_dir / "cef-download.json"
    record_path.write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    log(f"wrote {record_path}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch + verify the pinned CEF distribution")
    parser.add_argument("--platform", required=True, choices=VALID_PLATFORMS)
    parser.add_argument("--out", default=str(REPO_ROOT / "build" / "cef"),
                        help="download/extract root (default build/cef)")
    parser.add_argument("--pin", action="store_true",
                        help="record the downloaded artifact's sha256 into cef_manifest.json (reviewed-commit action)")
    parser.add_argument("--verify", action="store_true",
                        help="verify against pinned sha256; fail if unpinned or mismatched")
    parser.add_argument("--check-only", action="store_true",
                        help="verify an existing downloaded archive without downloading")
    args = parser.parse_args()

    manifest = load_manifest()
    platform = args.platform
    filename, url = artifact_url(manifest, platform)
    pinned_hash = manifest["artifacts"][platform].get("sha256")
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    archive = out_dir / filename

    if args.check_only:
        if not archive.exists():
            log(f"FATAL --check-only: archive missing: {archive}")
            return 2
        actual = sha256_of(archive)
        if pinned_hash and actual == pinned_hash:
            log(f"OK existing archive hash matches pin ({actual[:16]}...)")
            return 0
        log(f"FATAL existing archive hash {actual[:16]}... != pin {str(pinned_hash)[:16]}...")
        return 3

    if not archive.exists():
        download(url, archive)
    else:
        log(f"archive already present: {archive} (will hash-verify)")

    actual = sha256_of(archive)
    log(f"sha256 {actual}")

    if pinned_hash is None:
        if args.verify:
            log("FATAL --verify requested but manifest sha256 is null (unpinned). "
                "Run --pin on a trusted machine first, commit the manifest, then rebuild.")
            return 3
        if args.pin:
            manifest["artifacts"][platform]["sha256"] = actual
            MANIFEST_PATH.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
            log(f"PINNED {platform} sha256 into {MANIFEST_PATH.name} - commit this change after review")
        else:
            log("WARNING artifact is UNPINNED; production builds will refuse it. "
                "Use --pin (once, reviewed) or --verify")
    elif actual != pinned_hash:
        log(f"FATAL HASH MISMATCH: downloaded {actual} != pinned {pinned_hash}. "
            "Refusing to extract. If upstream republished the artifact, re-pin via reviewed commit.")
        archive.unlink(missing_ok=True)
        return 3
    else:
        log("hash verified against pin")

    extracted = extract(archive, out_dir)
    log(f"CEF distribution ready: {extracted}")
    write_record(out_dir, manifest, platform, filename, url, actual, extracted)
    print(str(extracted))  # machine-readable last line: extracted CEF root
    return 0


if __name__ == "__main__":
    sys.exit(main())
