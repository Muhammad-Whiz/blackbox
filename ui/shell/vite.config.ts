import { defineConfig } from "vite";

// The UI shell is built as a static bundle that the native core loads inside
// the CEF UI surface (browser UI is NOT web content — it runs in a separate,
// privileged context; see docs/architecture/BLACKBOX_CEF_ARCHITECTURE.md §3).
export default defineConfig({
  base: "./",
  build: {
    outDir: "dist",
    sourcemap: true,
    target: "es2022",
  },
  server: {
    // Dev harness only. In production the bundle is loaded locally by the core.
    port: 5183,
    strictPort: true,
  },
});
