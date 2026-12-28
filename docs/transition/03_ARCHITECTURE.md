# 03 — Architecture

Directive item §7.3 (+ structural half of §7.4). This document extends the approved
architecture in [APPROVAL.md](../implementation/APPROVAL.md) and
[system-architecture.md](../02-architecture/system-architecture.md); it does not
replace them. The engine decision record remains binding: **Chromium engine, Blink,
V8, C++ product layer, Rust services — no Electron-for-native substitution at the
native track, no Gecko merge, no engine rewrite.**

## 1. Binding rules (directive Part 1, restated as engineering law)

1. Chromium renders (Blink), executes (V8), networks (Chromium net stack), sandboxes
   (site isolation + renderer sandbox), GPU-composites, and runs extensions.
2. Rust powers BBX-native services; C++ handles Chromium integration. No Rust
   rendering engine, no experimental JS engine.
3. Web content stays in independent, sandboxed renderer processes. Product services
   never run inside the renderer sandbox.
4. The Chromium revision stays pinned ([PINNED_REVISIONS.md](../../PINNED_REVISIONS.md));
   any retarget is a standalone reviewed commit with rationale.
5. Milestone 0/1 code, Phase-1 research and working v1.0.0 code are preserved.

## 2. Current reality: two tracks (ADR-001, still in force)

| Track | What it is | State |
|---|---|---|
| **Track A — engine-runtime product** | Our 100%-owned browser shell running on a real Chromium engine runtime (Blink/V8/net stack). Ships today as AppImage/.deb/zip. | **v1.0.0 complete**: 97.3% of first-launchable scope, Lite Mode −55% measured, 19 unit gates + harness suites |
| **Track B — native Chromium fork** | `chromium_integration/blackbox/` C++ layer synced into the pinned Chromium tree, built with GN/Ninja on real hardware. | **Approved by owner 2026-12-26**, gated on build-host provisioning (fleet plan live); sandbox physically cannot compile it |

Track A is the fast-iteration product line and the semantics-of-record; Track B is
the native destination. Module semantics are ported verbatim between tracks
(shared constants; `tools/verify/check_themes.py` gates the same palettes), so the
tracks cannot silently drift. Convergence is milestone **C1** ([11_ROADMAP.md](11_ROADMAP.md)).

## 3. Target architecture — four tiers

```
┌──────────────────────────────────────────────────────────────────────┐
│ T4  PRODUCT SURFACES (ours)                                          │
│     browser shell · workspaces · privacy command center · AI center  │
│     vault · wormhole · files · studio · intel · launchpad · settings │
├──────────────────────────────────────────────────────────────────────┤
│ T3  BBX SERVICE LAYER (Rust-first, least privilege)                  │
│     bbx-privacy-engine · bbx-search-index · bbx-ai-orchestrator      │
│     bbx-workspace-core · bbx-files · bbx-download-queue              │
│     bbx-sync-store · bbx-net-accel · local DBs (SQLite/Tantivy)      │
├──────────────────────────────────────────────────────────────────────┤
│ T2  CHROMIUM INTEGRATION LAYER (C++, additive-first)                 │
│     chromium_integration/blackbox/ — features, BrowserClient,        │
│     theme engine, omnibox policy, tab lifecycle, net accelerator     │
│     manifest-driven patches only (PATCH_MANIFEST.yaml)               │
├──────────────────────────────────────────────────────────────────────┤
│ T1  CHROMIUM ENGINE (upstream, pinned 162.0.8238.1)                  │
│     Blink · V8 · net stack · sandbox/site isolation · GPU · ext infra│
└──────────────────────────────────────────────────────────────────────┘
```

### Tier rules

* **T1 (engine)**: upstream tree untouched except the reviewed, path-mirrored patch
  series; every deviation tracked in `patches/PATCH_MANIFEST.yaml`.
* **T2 (C++ integration)**: additive-first; the single upstream touchpoint
  (BrowserClient installation) stays a generated, committed, reviewed patch.
* **T3 (Rust services)**: separate processes where isolation buys crash-safety
  (search indexer, AI orchestrator, files watcher); in-library where latency
  matters (privacy filter decision hooks). No service holds broad filesystem or
  network rights beyond its contract.
* **T4 (surfaces)**: Track A = our shell surfaces; Track B = WebUI surfaces under
  Chromium's WebUI security model (CSP-locked, untrusted input never reaches
  privileged bindings).

## 4. Process & IPC model

* **Track A (today)**: engine-runtime IPC (main/renderer/preload split; context
  isolation on; no remote content in privileged contexts). This is the shipped
  v1.0.0 reality.
* **Track B (native)**: Chromium's multi-process model; product services as OS
  processes speaking local IPC (stdio/Unix-domain/named-pipe) or Mojo where a
  Chromium boundary requires it. The agent browser is a separate headless engine
  instance with its own profile and resource limits, never sharing state with the
  user's profile.
* **AI orchestration**: provider adapters are registry-driven, credentials only via
  OS-backed secure storage (Windows DPAPI/Credential Manager, Linux libsecret),
  encrypted persistence for cached artifacts; egress to a provider only on explicit
  user action with visible disclosure.
* **Data layer**: SQLite (structured) + Tantivy-class index (full-text) — both
  local, both inspectable, both deletable ("your data, your control").

## 5. Boundary table (who talks to what)

| Component | May call | Must never |
|---|---|---|
| UI surfaces | T3 services, Chromium UI APIs | Raw network on user's behalf without disclosure |
| Rust services | Their storage, OS keystore, declared net endpoints | Renderer sandbox internals; each other's storage directly |
| C++ integration layer | Chromium browser-thread APIs, T3 via bridge | Ship upstream code copies into product layer |
| Agent browser | Its own isolated profile | The user profile, keychain, or files beyond task scope |
| Onion environment | Tor SOCKS via its own profile | Mix cookies/storage/DNS state with the normal profile |
| External AI providers | — | Receive anything without explicit user action + label |

## 6. What this adds (and does not add) to the approved architecture

Adds: the 17-system map onto tiers (next document), service-process isolation
rules, agent/onion isolation requirements, registry-driven AI layer.
Does not change: engine decision, pin discipline, patch rules, sandbox guarantees,
track structure. Everything in this document is implementable inside the existing
repository layout ([05](05_REPOSITORY_STRUCTURE.md)).
