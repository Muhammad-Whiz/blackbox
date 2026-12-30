# MIGRATION STATUS — Firefox-fork plan → CEF-based BLACKBOX

**Decision (owner directive, 2026-12-30):** BLACKBOX is now built on
**CEF (Chromium Embedded Framework)** — the product is our own browser
application compiled against **prebuilt CEF binary distributions**.
Compiling CEF itself, or Chromium source, is a contingency, not the path.

- Full audit + component-by-component table: `docs/migration/CEF_MIGRATION.md`
- New architecture: `docs/architecture/BLACKBOX_CEF_ARCHITECTURE.md`
- PoC acceptance gates + phased roadmap: `docs/implementation/POC_AND_ROADMAP.md`
- PC fleet + cloud: `docs/implementation/CEF_INFRASTRUCTURE.md`
- Pinned engine: `engine/cef/cef_manifest.json` (CEF 158.0.7 / Chromium 158.0.8127.108, stable, 2026-12-02)
- Archived fork track: `archive/fork-track-2026-12/README.md`

Nothing was deleted. The Chromium-fork assets (`chromium_integration/`,
`patches/`, `build/bootstrap.sh`, pin 162.0.8238.1) are frozen in place and
documented as superseded; the working CI/SBOM/security infrastructure is
retained and extended. This migration ships on the branch `migration/cef`
via pull request — no force-push, no visibility change.
