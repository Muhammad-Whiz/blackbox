# CEF Migration Report — component audit and decision table

**Audit date:** 2026-12-31 · **Audited ref:** `main` @ `181e02db` (319 tracked paths) · **Target branch:** `migration/cef`

## 1. Method

Every tracked path on `main` was inspected via the GitHub API (full tree + key file reads:
`README.md`, `PINNED_REVISIONS.md`, `chromium_integration/README.md`, workflow YAML, manifest).
No code was copied from external repositories; upstream behavior was read from published sources
(CEF automated-builds index, cef README/docs).

## 2. What `main` actually is today

Three layers coexist on `main`:

1. **Chromium fork track (approved 2026-12-25/26, engine-complete, never compiled).**
   `chromium_integration/blackbox/**` (C++ product layer + BUILD.gn targeting the Chromium tree),
   `patches/PATCH_MANIFEST.yaml`, `build/bootstrap.sh` + `build/apply_patches.py`,
   `PINNED_REVISIONS.md` (Chromium 162.0.8238.1 @ SHA `c9d7d871…`). Requires a full Chromium
   compile (≈2 h, ≥64 GB RAM class host, €1.7–2.9 per cold build) — the workload the new
   directive retires from the default path.
2. **Sandbox-track browser shell (v1.0.0, tested).** `browser/**` — JS shell running on real
   Chromium engine services inside the sandbox; 9-theme Graphite Glass engine, omnibox policy,
   tab lifecycle, Net Accelerator, history/bookmarks/downloads, real harness JSON results,
   AppImage/deb/zip packages. Valuable as UX/semantics reference and test baseline.
3. **Engineering infrastructure.** CI (ci-linux/windows/macos + chromium-build), SBOM
   (CycloneDX via `tools/sbom/`), `dependencies/DEPS_INVENTORY.yaml`, SECURITY.md,
   90-case C++ + 37-test Rust suites, fleet-audit workflows.

## 3. Migration decision table

| Existing component | Action | Reason |
|---|---|---|
| `chromium_integration/blackbox/**` (C++ product layer, BUILD.gn) | **Port, then freeze** | Logic (BrowserClient overrides, startup metrics, theme tokens, features flags) ports to `native/browser-core` as CEF handlers. Files stay in repo untouched (reference + license-clean porting source) |
| `patches/PATCH_MANIFEST.yaml`, `build/apply_patches.py`, `build/make_patches.sh` | **Freeze (keep, no longer used)** | Patch machinery exists to modify the Chromium tree. CEF path never patches upstream — differences live in our own process/handlers |
| `build/bootstrap.sh` (depot_tools → GN) | **Freeze** | depot_tools bootstrap only needed for fork compiles (Tier 3 contingency) |
| `PINNED_REVISIONS.md` (Chromium 162.0.8238.1) | **Supersede** | Replaced by `engine/cef/cef_manifest.json` (CEF 158.0.7 / Chromium 158.0.8127.108, stable, SHA-256 recorded on first verified download). File kept for history |
| `browser/**` (sandbox-track JS shell) | **Retain as reference + interim demo** | Runs today with real test data; UX semantics (omnibox policy, tab lifecycle, Net Accelerator, themes) are ported to `ui/shell` (TS+React) + `native/browser-core`. Test harness becomes the regression baseline |
| `services/**` (Rust: workspace-core, download-queue) | **Retain unchanged** | Engine-independent — fits Layer 2 of the CEF architecture as-is |
| `tools/sbom/**`, `dependencies/DEPS_INVENTORY.yaml`, `sbom/` | **Retain + extend** | Supply-chain gates extend to CEF artifacts (add CEF dist SHA-256 + Chromium component licenses) |
| `.github/workflows/ci-{linux,windows,macos}.yml` | **Retain during transition** | Still gate repo hygiene; replaced per-workflow as CEF equivalents land (see `cef-ci.yml`, `cef-security.yml`, `cef-release-gate.yml`) |
| `.github/workflows/chromium-build.yml` | **Disable at merge** | Assumes fork compile; rename to `.disabled` extension at merge time (kept in history) |
| `.github/workflows/own-hardware-*.yml` | **Retain** | Fleet inventory feeds `docs/implementation/CEF_INFRASTRUCTURE.md` |
| `docs/01-…09`, `docs/implementation/**` | **Retain; annotate** | Phase-1 research and fork-track implementation records stay for provenance; CEF-track docs added alongside |
| `design/**`, `assets/**` (Graphite Glass tokens, 9 themes) | **Retain** | Token system is engine-independent; ports to `ui/shell` (React) and CEF theme handler |
| `.gitignore`, `SECURITY.md`, `LICENSE.md` | **Retain + extend** | Extend for CEF build artifacts (`build/cef/`, `build/app/`) |

**Nothing is deleted.** Freeze = keep in place, marked superseded in this table. The fork
directory remains compilable for the Tier-3 contingency without repo surgery.

## 4. External repository audit (directive §2 — verdicts)

Deep per-repo research already exists in `docs/01-research/repo-discovery-*.md` (trees,
licenses, patch layouts read directly). CEF-track verdicts:

| Repo | Role | License | Verdict |
|---|---|---|---|
| chromiumembedded/cef | **Foundation** — Layer 1 | BSD-3-Clause + Chromium components | Adopt prebuilt stable dist (158.0.7); never modify upstream |
| chromiumembedded/cef-project | Reference only | BSD-3-Clause | Read CMake integration patterns; no code copied |
| tauri-apps/cef-rs | Candidate wrapper | Apache-2.0/MIT (verify at PoC) | Evaluate in Phase A; unsafe-C++ still needed at handler layer; do not block PoC on it |
| cef-ui | Reference | per-project (verify) | Study UI-in-CEF windowing patterns |
| tauri-apps/wry | Reference only | Apache-2.0/MIT | Multi-webview patterns; not our engine |
| tauri-apps/tauri | Reference only | Apache-2.0/MIT | Bundling/update patterns |
| electron/electron | Reference only | MIT | NOT adopted — bundles own Chromium, violates single-engine goal |
| electron-userland/electron-builder | Optional tool | MIT | Packaging reference only; final packaging is ours |
| minbrowser/min | UX reference | Apache-2.0 | Minimal-browser UX ideas |
| 560320534/lightweight-browser | Study | verify at adoption | Small repo; treat as inspiration only |
| zen-browser/surfer | Study (Firefox track) | MPL-2.0 | Firefox fork tooling — retired track, read-only |
| Gluon | Study (Firefox track) | verify | Retired track |
| Melon | Study (Firefox track) | verify | Retired track |
| ungoogled-chromium-binaries | Reference | BSD-3-Clause + per-distro | Verify provenance model for our distribution story |

**Redistribution gate (checked before any public build):** CEF = BSD-3-Clause (commercial
redistribution OK, attribution required); Chromium inside CEF ships its own license bundle —
we re-ship CEF's `LICENSE.txt` + Chromium third-party licenses in every package.

## 5. Verified CEF release facts (read from cef-builds.spotifycdn.com index, 2026-12-31)

- Stable channel: **CEF 158.0.7 (`+g8900448`), Chromium 158.0.8127.108**, released 2026-12-02.
- Newer builds exist (156.x stable rebuild 2026-12-22; 160.x beta) — pin stays on 158.0.7
  stable until `scripts/cef/check_cef_update.py` flags a newer **stable** branch, then the
  72 h adoption SLA starts.
- Artifact sizes (windows64): minimal ≈ 132 MB tar.xz; standard ≈ 272 MB; full debug symbols
  ≈ 723 MB. App builds link the **minimal** distribution.

## 6. Branch and PR protocol

- All migration work lands on `migration/cef` via normal commits (no force-push, no history
  rewrite, no deletions).
- PR `migration/cef → main` ships when the five referenced docs, the three CEF workflows and
  the PoC gate runbook exist (this PR).
- PoC gates G1–G5 (`docs/implementation/POC_AND_ROADMAP.md`) must pass **on real hardware**
  before Phase A feature work starts.
