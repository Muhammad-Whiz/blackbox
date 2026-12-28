# BLACKBOX (BBX) Transition — Proposal Set

**Status: PROPOSAL — awaiting explicit owner approval (directive §8 approval gate).**
Nothing in this directory changes the repository's behavior. Every existing file,
Milestone 0 artifact, Milestone 1 module, the v1.0.0 engine-runtime browser and all
Phase-1 research are preserved untouched. Implementation starts only after the
owner approves this proposal, in small tested milestones (§15).

Directive input: *BBX — Product Vision Expansion & Engineering Master Directive*
+ *Official Product Vision and Architecture Transition* (owner message, 2026-12-28).

## Document index

| # | Document | Directive item |
|---|---|---|
| 01 | [Identity](01_IDENTITY.md) | §7.1 New BLACKBOX identity |
| 02 | [Product requirements](02_PRODUCT_REQUIREMENTS.md) | §7.2 Updated product requirements |
| 03 | [Architecture](03_ARCHITECTURE.md) | §7.3 Architecture, §7.4 subsystem map (structure) |
| 04 | [Subsystem map — all 17 systems](04_SUBSYSTEM_MAP.md) | §7.4 Complete subsystem map |
| 05 | [Repository structure](05_REPOSITORY_STRUCTURE.md) | §7.5 Updated repository structure, §6 preservation audit |
| 06 | [Technology selection](06_TECHNOLOGY_SELECTION.md) | §7.6 Technology selection report |
| 07 | [Licensing assessment](07_LICENSING_ASSESSMENT.md) | §7.7 Licensing assessment |
| 08 | [Threat model](08_THREAT_MODEL.md) | §7.8 Security & privacy threat model |
| 09 | [Platform strategy](09_PLATFORM_STRATEGY.md) | §7.9 Windows & Linux platform strategy |
| 10 | [Performance strategy](10_PERFORMANCE_STRATEGY.md) | §7.10 Performance strategy |
| 11 | [Roadmap](11_ROADMAP.md) | §7.11 Development roadmap |
| 12 | [Milestone acceptance criteria](12_MILESTONE_ACCEPTANCE.md) | §7.12 Milestone acceptance criteria |
| 13 | [Hardware & infrastructure](13_HARDWARE_INFRASTRUCTURE.md) | §7.13 Hardware & infrastructure requirements |
| 14 | [Risks & dependencies](14_RISKS_DEPENDENCIES.md) | §7.14 Risks and dependencies |
| 15 | [Implementation order & first release](15_IMPLEMENTATION_ORDER.md) | §7.15 Prioritized implementation order + smallest useful first release |
| A | [Appendix A — sandbox build check](APPENDIX_A_SANDBOX_BUILD_CHECK.md) | Owner question: can the main build run in the sandbox? |
| B | [Appendix B — UX concepts](APPENDIX_B_UX_CONCEPTS.md) | Directive §5 user-experience concepts |

## Headline findings (read these first)

1. **The sandbox cannot compile the native Chromium fork** — measured 2026-12-28:
   2 vCPU, 3.9 GB RAM, 7.1 GB free disk vs a documented minimum of ~150 GB disk and
   32 GB RAM ([Appendix A](APPENDIX_A_SANDBOX_BUILD_CHECK.md)). The native build must
   run on the owner's machines, using the already-delivered zero-cost path
   ([FREE_BUILD_RUNBOOK.md](../../FREE_BUILD_RUNBOOK.md), self-hosted runners,
   manual approval per run).
2. **The product already runs and is packaged** — v1.0.0 engine-runtime track
   (ADR-001): real Chromium engine (Blink/V8/network stack), 100% of the browser
   shell is our code, AppImage/.deb shipped, Lite Mode measured at −55% wall-clock
   on a tracker-heavy page over a slow link. The transition builds **on** this, not
   from scratch.
3. **Platform scope changes are consistent with the fleet**: Windows 10/11 + Linux
   are exactly what the fleet can build and test; macOS was never buildable here
   (no Mac hardware) and is formally retired from initial delivery; mobile stays
   out of the current release.
4. **Two owner decisions are required** beyond "approve": (D-1) tagline — the two
   directives state different taglines; (D-2) smallest first BBX release cut
   ([15_IMPLEMENTATION_ORDER.md](15_IMPLEMENTATION_ORDER.md) proposes BBX 1.1
   "Privacy Core").

## Approval gate

Per directive §8: present proposal → **STOP** → wait for explicit approval →
implement in small, tested, independently verifiable milestones. Reviewing this
directory costs nothing and changes nothing. The owner may approve as-is, approve
with amendments, or reject items individually — each document lists its decisions.
