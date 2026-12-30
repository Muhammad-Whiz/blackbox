# modules/ — First-Party Feature Modules

Layer 4 of the BLACKBOX architecture. Each feature module owns one domain and
exposes a documented interface; modules never reach into each other's internals.

## Module contract (every module must provide)

| Artifact | Requirement |
|---|---|
| `README.md` | Scope, dependencies (at most: shared + engine facade), non-goals |
| `api.ts` (or `.h`) | The public interface — everything else is private |
| `tests/` | Unit tests runnable in CI without display |
| `docs/threat-notes.md` | Security/privacy notes for the security review |

## Phase A modules (essentials)

tabs, bookmarks, history, downloads, settings, profiles, session-restore.

## Phase B+ modules

workspaces, vertical-tabs, split-view, privacy, extensions, ai, sync, reader-mode.

## Rules

1. A module may depend on `shared/` and the engine facade — never on another
   module's internals (cross-module calls go through published interfaces).
2. UI (ui/shell) consumes module APIs; modules never import UI code.
3. Cloud-dependent features (sync, ai) MUST degrade to full functionality
   offline; the browser stays usable with no network (architecture section 6).
