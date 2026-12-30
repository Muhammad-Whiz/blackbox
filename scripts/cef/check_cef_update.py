#!/usr/bin/env python3
"""BLACKBOX CEF security-update check.

Reads the CEF Automated Builds index page, extracts the Current Stable Build,
compares it with the pin in engine/cef/cef_manifest.json and reports the delta.
The workflow (cef-update-check.yml) turns a non-zero delta into an issue.

Exit codes: 0 = up to date (or indistinguishable), 1 = new stable available,
2 = parse error, 3 = network error.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import urllib.request
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
INDEX_URL = "https://cef-builds.spotifycdn.com/index.html"
STABLE_RE = re.compile(
    r"Current Stable Build[^0-9]{0,200}?(\d+\.\d+\.\d+\+g[0-9a-f]+\+chromium-(\d+\.\d+\.\d+\.\d+))",
    re.IGNORECASE,
)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--timeout", type=int, default=30)
    args = parser.parse_args()

    manifest_path = REPO_ROOT / "engine" / "cef" / "cef_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    pinned = manifest["cef_version"]

    try:
        req = urllib.request.Request(INDEX_URL, headers={"User-Agent": "blackbox-cef-guard/1.0"})
        with urllib.request.urlopen(req, timeout=args.timeout) as resp:
            html = resp.read().decode("utf-8", errors="replace")
    except Exception as exc:  # noqa: BLE001
        print(f"[cef-guard] FATAL fetch failed: {exc}")
        return 3

    match = STABLE_RE.search(html)
    if not match:
        print("[cef-guard] FATAL could not parse the stable build from the index page — "
              "inspect https://cef-builds.spotifycdn.com/index.html manually")
        return 2

    stable_full, chromium = match.group(1), match.group(2)
    print(f"[cef-guard] pinned : {pinned}")
    print(f"[cef-guard] stable : {stable_full} (chromium {chromium})")

    if stable_full == pinned:
        print("[cef-guard] up to date")
        return 0

    pinned_chromium = manifest.get("chromium_version", "")
    print("[cef-guard] NEW CEF STABLE AVAILABLE — security SLA: adopt within 72h "
          "(see BLACKBOX_CEF_ARCHITECTURE.md section 4)")
    print(json.dumps({
        "pinned": pinned,
        "pinned_chromium": pinned_chromium,
        "stable": stable_full,
        "stable_chromium": chromium,
        "chromium_delta": chromium != pinned_chromium,
    }))
    return 1


if __name__ == "__main__":
    sys.exit(main())
