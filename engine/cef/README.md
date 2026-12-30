# engine/cef — Pinned CEF Distribution Layer

This directory owns **which CEF binary distribution BLACKBOX builds against**.

## What lives here

| File | Purpose |
|---|---|
| `cef_manifest.json` | Single source of truth: CEF version, Chromium version, artifact URLs, SHA-256 pins |

## Workflow

1. `python scripts/cef/fetch_cef.py --platform windows64 --pin` — first fetch on a trusted
   machine records the SHA-256 into `cef_manifest.json` (reviewed commit).
2. CI and developer machines run `python scripts/cef/fetch_cef.py --platform <p> --verify`
   — they download (or restore from cache) and hard-fail on hash mismatch.
3. `scripts/verify/build_manifest.py` records the exact CEF artifact + hash into every
   build manifest, so each binary is traceable to source commit + dependency set.

## Rules

- Only the `stable` channel is used for production.
- `sha256: null` = unpinned: **all production builds fail** until pinned.
- Upgrading CEF = update version + run `--pin` on a trusted machine + reviewed commit +
  full CI run. See `docs/architecture/BLACKBOX_CEF_ARCHITECTURE.md` §4 for the
  security-update SLA.

## Verified baseline (2026-12-30)

- CEF stable: `158.0.7+g8900448+chromium-158.0.8127.108` (released 2026-12-02)
- Chromium: `158.0.8127.108`
- License: BSD-3-Clause (CEF); Chromium components per `chrome://credits` + distro `LICENSE.txt`
- Platforms: Windows x64, Linux x64, Linux ARM64, macOS x64 + ARM64
