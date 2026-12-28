# 02 — Updated Product Requirements

Directive item §7.2. Sources: the 2026-12-28 BBX directives; existing specs
([core-specs](../04-features/core-specs.md), [system-architecture](../02-architecture/system-architecture.md),
[ai-adapter-layer](../02-architecture/ai-adapter-layer.md)) are preserved and extended, not replaced.

## 1. Platform scope (binding change)

| Platform | Initial delivery | Notes |
|---|---|---|
| Windows 10/11 x64 | **Yes** | Chromium-supported matrix; native build on a Windows host (VS 2022 Community + SDK, free) |
| Linux x64 (major distros) | **Yes** | Ubuntu 22.04/24.04 build baseline; Wayland + X11; deb/rpm/AppImage |
| macOS | **Removed from initial delivery** | Supersedes Phase-1 three-OS scope; retirement plan in [09](09_PLATFORM_STRATEGY.md) |
| Android / iOS | **Not in current release** | Android remains a documented post-MVP option (fleet can cross-compile it); iOS requires Mac hardware — out of scope until one exists |

Every platform claim stays gated on actual builds and runtime tests (existing rule).

## 2. The 17 systems and their requirement tiers

Priority tiers: **T0** = release-defining core, **T1** = first-year scope,
**T2** = program scope, **T3** = long-tail. MVP scope = smallest useful slice;
full requirement lists live in the per-system map ([04](04_SUBSYSTEM_MAP.md)).

| # | System | Tier | MVP (smallest useful) |
|---|---|---|---|
| 1 | BBX Browser Core | T0 | Full Part-2 feature list already mostly live in v1.0.0; close gaps: split view, workspaces, profiles, session restore hardening, reader mode, full-page screenshots, translation |
| 2 | BBX Privacy | T0 | Native Rust filter engine, user-controllable levels, per-site allowlists, cosmetic filtering, stats with explanations, filter-list management + updates |
| 3 | BBX Search | T1 | Local-first universal search over history, bookmarks, tabs, downloads + cached page text; live-web clearly separated |
| 4 | BBX Intelligence | T1 | Provider adapter + registry (BYOK), 1,000+ configurable endpoints, OS-keychain credential storage, cited answers, token meter, local-only mode |
| 5 | BBX Files | T1 | Intelligent file manager: indexed local search, tags, duplicate detection, safe-delete |
| 6 | BBX Living Workspace | T1 | Spatial workspace canvas binding tabs/notes/files per project (module exists: `blackbox-workspace-core`) |
| 7 | BBX Vault | T2 | Bitwarden-compatible integration via researched official path; no insecure substitute |
| 8 | BBX Wormhole | T2 | Secure P2P file transfer (magic-wormhole protocol family), verified-recipient UX |
| 9 | BBX Onion | T2 | Separate Tor-backed browsing environment, isolated profile, no cross-state |
| 10 | BBX Agent | T2 | AI-assisted automation on explicit task approval; sensitive actions require confirmation |
| 11 | BBX Agent Browser | T2 | Isolated headless environment: dedicated profile/storage/permissions/resource limits |
| 12 | BBX Memory Intelligence | T3 | Measurable tab memory policies (lifecycle module exists), no disk-as-RAM claims |
| 13 | BBX Universal Continuity | T3 | Encrypted, owner-hosted session/device continuity |
| 14 | BBX Accessibility Engine | T3 | WCAG-AA gating (already machine-gated for themes), screen-reader contracts, reduced motion |
| 15 | BBX Studio | T3 | Integrated developer tools: console, network, storage inspectors for BBX surfaces |
| 16 | BBX Intel | T3 | Website/knowledge extraction into local, cited knowledge base |
| 17 | BBX Launchpad | T3 | Curated sites and mini-apps, vetted, offline-capable where honest |

## 3. Cross-cutting requirements (apply to every system)

1. **Honesty clauses are requirements, not style.** No anonymity claims for private
   windows; no "discover uncached internet content offline"; BYOK external charges
   disclosed; Tor environment ≠ ordinary private mode; performance numbers only as
   measured.
2. **Accessibility**: keyboard-reachable, focus-visible, ARIA-labeled, reduced-motion
   honored, WCAG-AA contrast gated in CI (theme gate already enforces this).
3. **Ordinary hardware**: every surface must run on integrated GPUs and 8 GB RAM
   class machines; no-GPU degradation path is already implemented and stays.
4. **Security architecture unchanged**: Chromium sandbox, site isolation, process
   isolation are never weakened; product services run with least privilege.
5. **Every feature ships with**: loading states, error handling, recovery, empty
   states, and a test plan entry — the existing definition of done
   ([CODING_STANDARDS.md](../implementation/CODING_STANDARDS.md)) applies.

## 4. Explicit non-goals (from the directives, restated as gates)

* No whole-engine rewrite in Rust; no experimental HTML/CSS/JS engine as a
  prerequisite (Chromium renders; Rust serves).
* No hardcoded provider list masquerading as "1,000+ providers" — a registry the
  owner can extend is the requirement.
* No silent blocking without user controls; no telemetry by default.
* No public-repo conversion for CI minutes; repo stays private.
* No copying of GPLv3 filter-engine code into the proprietary layer without a
  licensing decision ([07](07_LICENSING_ASSESSMENT.md)).
