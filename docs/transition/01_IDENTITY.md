# 01 — New BLACKBOX Identity

Directive item §7.1. Status: proposal (no file is renamed or edited until approval).

## 1. Names

| Surface | Value |
|---|---|
| Product name | **BLACKBOX** |
| Short name / binary | **BBX** / `bbx` |
| Internal pages | `bbx://` scheme candidates: `bbx://home`, `bbx://privacy`, `bbx://vault`, `bbx://wormhole`, `bbx://settings` |
| Package identifiers | Linux: `blackbox-browser` (already used by the v1.0.0 .deb); Windows: `Blackbox.BBX` |
| User-agent prefix | unchanged Chromium user-agent (never spoof, never brand the UA) |

## 2. Taglines — owner decision D-1

The two directives of 2026-12-28 state different taglines:

* Vision expansion: **"The Internet, Under Your Control."**
* Architecture transition: **"The Intelligent Internet Environment."**

They are not mutually exclusive. Proposal:

* **Primary tagline** (store listings, installer, README headline): *"The Internet, Under Your Control."*
* **Secondary descriptor** (docs, about page): *"The Intelligent Internet Environment."*
* The current README headline ("The Internet, Reimagined.") is retired at the same
  approved edit — a single reviewed commit, nothing else touched.

## 3. Identity audit — what is already BLACKBOX (verified 2026-12-28)

The repo state is already largely transitioned; the audit found **no blocking
renames**:

| Surface | State |
|---|---|
| GitHub repository | `Muhammad-Whiz/blackbox` (renamed; old `mr-searchy` URL redirects) |
| `chromium_integration/blackbox/` | already the product C++ tree |
| Rust crates | already `blackbox-workspace-core`, `blackbox-net-accel`, `blackbox-download-queue` |
| README / docs | already present as "Blackbox" |
| GN args | `build/gn_args/` carries the blackbox-named arg files (low-RAM profile staged) |

Residual legacy cleanup, executed only in the approved B1 milestone, one reviewed
commit: a repo-wide string sweep for `mrsearchy` / `mr_searchy` leftovers
(identifiers, comments, test names), plus removal of the macOS CI badge from
README at the same time (D-3, see [09_PLATFORM_STRATEGY.md](09_PLATFORM_STRATEGY.md)).

## 4. Brand rules (binding once approved)

1. No Chromium/Google marks in product UI, promo or installer artwork (licensing
   duty already recorded in [docs/07-business/licensing.md](../07-business/licensing.md)).
2. "Bitwarden" and "Tor" are used only as truthful compatibility/attribution
   statements, never as endorsement or implied affiliation; exact naming duties in
   [07_LICENSING_ASSESSMENT.md](07_LICENSING_ASSESSMENT.md).
3. All design comps remain labeled as comps until they render from the product.
4. The mascot/banner assets carry no third-party marks; theme names are original.

## 5. What does NOT change

* Chromium pin `162.0.8238.1` @ `c9d7d871aabc1d893ba4ccffefe0b0482afd1285`
  ([PINNED_REVISIONS.md](../../PINNED_REVISIONS.md)) — unchanged; any retarget is a
  standalone reviewed commit per its rules.
* Milestone 0/1 modules, their tests, the patch manifest, SBOM pipeline.
* The engine-runtime browser (v1.0.0) and its harness — it becomes the BBX
  application shell of record.
