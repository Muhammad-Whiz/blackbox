# ui/shell — BLACKBOX Browser Interface (Layer 3)

TypeScript + React UI shell: navigation bar, tabs, sidebar, workspaces,
settings, downloads, bookmarks, dashboard.

## Why React + TypeScript

- The existing `browser/` Electron harness already validated this UI stack and
  its shell logic is portable; React's component model fits the tab/workspace
  state graph; TypeScript gives the module-boundary enforcement the
  architecture requires. No exotic framework risk.

## Security boundary (critical)

The UI shell runs in a **privileged browser-UI context**, separate from web
content. Rules:

1. UI pages are loaded locally (never from the network).
2. Web content can never call UI/native functions except through the
   documented, reviewed bridge (same model as Chromium's WebUI: no direct
   DOM/script exposure of privileged APIs to web origins).
3. Untrusted strings are never injected into privileged pages as HTML.

## Development loop

```bash
cd ui/shell && npm ci
npm run dev      # standalone against a mocked bridge
npm test         # unit tests (vitest), CI-runnable headless
npm run build    # static bundle consumed by the native core / harness
```

Phase P2 wires `dist/` into the CEF PoC; until then the `browser/` Electron
harness remains the visual development environment.
