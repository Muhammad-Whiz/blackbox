#!/usr/bin/env python3
"""BLACKBOX extension-compatibility probe.

Builds a machine-readable compatibility report for a set of probe extensions
against a running BLACKBOX/CEF build. Phase D automates this end-to-end; the
suite structure, probe set and report schema are final now so the track is
measurable from day one.

What it does today (no browser needed):
  - validates probe manifests (MV3 required; MV2 is dead on Chrome 138+),
  - flags use of extension APIs that CEF documents as unsupported
    (see chrome://extensions-support list, pinned per CEF release),
  - emits JSON report: per-extension verdict SUPPORTED / PARTIAL / UNSUPPORTED
    with reasons.

Usage:
  python scripts/test/extension_compat_probe.py \
      --probes tests/extension-compat/extensions-manifest.json \
      [--cef-docs-support-list path/to/extensions-support.txt] \
      [--out reports/extension-compat.json]
"""

from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

# APIs known (CEF docs / issue tracker) to be missing or limited outside the
# Chrome Web Store context. Kept as data so it can be refreshed per release.
CEF_LIMITED_APIS = {
    "chrome.identity": "requires Google account infrastructure",
    "chrome.webstore": "Chrome Web Store only",
    "chrome.gcm": "Google services dependent",
    "chrome.notifications": "limited without Chrome UI runtime in some CEF builds",
}


def validate_probe(probe: dict, idx: int) -> list[str]:
    problems = []
    for key in ("id", "name", "manifest_version", "path"):
        if key not in probe:
            problems.append(f"probe[{idx}] missing key '{key}'")
    if probe.get("manifest_version") == 2:
        problems.append(
            f"probe[{idx}] '{probe.get('name')}' is MV2 — MV2 does not run on "
            "Chromium >= 138; replace or archive it")
    return problems


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--probes", required=True)
    parser.add_argument("--cef-docs-support-list", default=None,
                        help="text export of chrome://extensions-support for the pinned CEF")
    parser.add_argument("--out", default="reports/extension-compat.json")
    args = parser.parse_args()

    data = json.loads(Path(args.probes).read_text(encoding="utf-8"))
    probes = data.get("probes", [])
    errors = []
    for i, probe in enumerate(probes):
        errors.extend(validate_probe(probe, i))
    if errors:
        for e in errors:
            print(f"[compat] FATAL {e}")
        return 2

    supported: set[str] = set()
    if args.cef_docs_support_list:
        text = Path(args.cef_docs_support_list).read_text(encoding="utf-8", errors="replace")
        supported = {line.strip() for line in text.splitlines() if line.strip().startswith("chrome.")}

    results = []
    for probe in probes:
        apis = probe.get("apis", [])
        unsupported = []
        for api in apis:
            if supported and api not in supported:
                unsupported.append({"api": api, "reason": "not in chrome://extensions-support list"})
            elif not supported and api in CEF_LIMITED_APIS:
                unsupported.append({"api": api, "reason": CEF_LIMITED_APIS[api]})
        verdict = "SUPPORTED" if not unsupported else (
            "PARTIAL" if len(unsupported) < len(apis) else "UNSUPPORTED")
        results.append({
            "id": probe["id"], "name": probe["name"],
            "manifest_version": probe.get("manifest_version"),
            "verdict": verdict,
            "unsupported_apis": unsupported,
            "note": probe.get("note", ""),
        })

    report = {
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "probe_count": len(results),
        "verdicts": {v: sum(1 for r in results if r["verdict"] == v)
                     for v in ("SUPPORTED", "PARTIAL", "UNSUPPORTED")},
        "results": results,
        "basis": "static API analysis" + (" + chrome://extensions-support export" if supported else ""),
    }
    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"[compat] report: {out_path} — {report['verdicts']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
