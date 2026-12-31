# BLACKBOX CEF Architecture — 5 layers, binding

**Engine:** CEF 158.0.7 (Chromium 158.0.8127.108) — prebuilt stable distribution, pinned in
`engine/cef/cef_manifest.json`. **Platform order:** Windows 11 first; Linux second; macOS when
signing + hardware exist. **Status of this document:** binding for the CEF track; supersedes
fork-track architecture docs where they conflict.

## 1. Layer model

```
L5  Cloud services (optional, Phase F)   sync · AI providers · update feed — app is 100% functional offline
L4  First-party modules (ours)           privacy shield · extensions · workspaces · AI panel · net accelerator
L3  Browser UI (ours)                    TypeScript + React in CEF-rendered UI surface (ui/shell)
L2  Native core (ours)                   C++ on the CEF API (native/browser-core) + Rust services (services/)
L1  Engine                               Chromium Embedded Framework — prebuilt binary distribution
```

Rules (binding):

- **L1 is never modified.** No CEF patches, no Chromium patches. Product behavior changes
  happen in L2–L4. Violating this recreates the fork track we just retired.
- **L2 is the only layer that touches CEF.** One C++ process/handler core; Rust services are
  separate processes (workspace model, download queue — already exist in `services/`).
- **L3 never links CEF headers.** UI ↔ native via one typed IPC bridge (Phase A: message
  router with schema-validated payloads).
- **Offline guarantee:** L1–L4 must ship every user-visible feature with L5 absent.

## 2. Runtime mode decision (Alloy vs Chrome) — binding

CEF ships two runtime styles. Verified facts (CEF docs + issue tracker, 2026-12):

| Mode | Extension support | UI control | Decision |
|---|---|---|---|
| **Alloy** (content layer) | Minimal WebExtension APIs; no `chrome://extensions` UI | Full custom UI control, windowed or OSR | **Default.** All web content + our UI |
| **Chrome** (Chrome UI layer) | Real extension loading incl. `chrome://extensions` | Chrome-style window UI we cannot fully rebrand | **Phase D only**, isolated extension-host browser process |

Consequence: until Phase D, extension compatibility is honestly reported by
`scripts/test/extension_compat_probe.py` (Alloy coverage matrix). We do **not** claim full
Chrome Web Store compatibility before the Phase D host exists and the probe suite passes.

## 3. Process and sandbox model — security posture (binding)

- Chromium **multi-process architecture preserved**: browser process (ours) + GPU + network +
  renderer processes stock CEF. Renderer sandbox **never disabled** — no
  `--no-sandbox`, no `settings.sandbox_disabled`, ever. CI asserts this
  (workflow check greps build flags; PoC gate G3 verifies renderer process isolation on real
  hardware).
- Custom UI runs in a windowed CEF browser owned by L2; content tabs are separate CEF browser
  instances with separate browser-contexts per profile (partition isolation).
- Privilege boundary: web content → IPC router → L2 handler allow-list. No raw
  `ExecuteJavaScript` from content-reachable surfaces. Route handlers are the audit surface.
- Security update SLA (binding): adopt new CEF stable within **72 h** of release check
  (`scripts/cef/check_cef_update.py`, daily); actively-exploited Chromium CVE fixed within
  **7 days** (patch = pin bump to fixed CEF build; fork-style backports are forbidden on this
  track). Escalation path: `SECURITY.md`.

## 4. Language stack (binding, with reasons)

| Layer | Language | Reason |
|---|---|---|
| L2 core | **C++20** | CEF's native API is C++; wrapper layers add risk at the exact boundary we must control |
| L2 services | **Rust** (existing `services/`) | Memory safety for untrusted-input parsing (download queue, workspace state); already unit-tested |
| L3 UI | **TypeScript + React** (Vite) | Existing 9-theme token system ports directly; hiring/UI velocity |
| L4 modules | TS (UI) + Rust (engine-adjacent logic) | Per-module ownership; interface-first |
| Build | CMake (L2) · Vite (L3) · cargo (services) | Industry standard per layer |
| CI/CD | GitHub Actions | Public repo → hosted runners free; fleet runners only for Windows-specific validation |
| Automation | Python 3 (scripts/) | `fetch_cef.py`, `build_app.py`, `check_cef_update.py`, `build_manifest.py` already exist |

cf-rs (Rust CEF bindings) evaluated at Phase A: PoC proceeds on raw C++ regardless (G2 gate
does not depend on it).

## 5. Module map (L4) and interfaces

| Module | Owns | Interface (typed) |
|---|---|---|
| `privacy-shield` | Blocklists, per-site rules, dashboard counters | `ShieldQuery`, `RuleUpdate` |
| `tabs` (in L2 core, surfaced via L3) | Tab lifecycle, groups, sleep/restore | already in `chromium_integration` semantics — port |
| `workspaces` | Workspace model, persistence | existing Rust `blackbox-workspace-core` |
| `downloads` | Queue, Wormhole later | existing Rust `blackbox-download-queue` |
| `extensions` | Phase D host, compat matrix | probe report format |
| `ai` | Provider adapters, local model | L5-optional; zero-token UI states |
| `net-accelerator` | Preconnect + lite-mode profiles | port of sandbox-track logic, honest metrics |

## 6. Cross-platform posture

Windows 11 first (VS2022, CEF windows64). Linux (linux64 dist, AppImage/deb) second — reuse
sandbox-track packaging knowledge. macOS deferred until signing hardware exists. All
platform-specific code lives behind `native/platform/` interfaces; no `#ifdef` scattering.

## 7. Licensing obligations (summary — details in `docs/07-business/licensing.md`)

- Ship CEF `LICENSE.txt` + Chromium third-party license bundle in every installer.
- BSD-3-Clause attribution for CEF in About + repo NOTICE.
- Our product code stays proprietary (`LICENSE.md`); open *interfaces* documented, not sources.
