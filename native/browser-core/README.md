# native/browser-core — BLACKBOX Native Core (C++)

Layer 2 of the BLACKBOX architecture: browser lifecycle, window/tab management,
browser contexts, profiles, secure IPC boundaries, resource management.

## Build (application build — never compiles Chromium)

```bash
python scripts/cef/fetch_cef.py --platform windows64 --verify
python scripts/cef/build_app.py --from-download-record build/cef/cef-download.json --config Release
```

Requires: CMake >= 3.21, Visual Studio 2022 (Windows) or GCC/Clang (Linux),
Python 3.10+ (for the drivers). A normal app build on an 8 GB / 4-core machine
takes ~5-15 minutes. No Chromium or CEF source compilation happens here.

## Status

- **PoC skeleton** (`src/app_main.cpp`): one CEF browser in a native window,
  sandbox enabled. Validated by `docs/implementation/POC_AND_ROADMAP.md` gates
  (build, launch, load page, sandbox process check, artifact traceability).
- Phase A adds: window manager, tab lifecycle controller, browser contexts,
  profile manager, IPC bridge to the UI shell.

## Rules

1. The Chromium sandbox is never disabled (`no_sandbox` stays false).
2. No command-line flag may weaken process isolation (see BlackboxApp::OnBeforeCommandLineProcessing).
3. Anything privileged reachable from web content goes through an explicit,
   reviewed handler — never `ExecuteJavaScript` with untrusted input.
