// BLACKBOX browser core — PoC skeleton header.
// Layer 2 (native browser core) of the BLACKBOX architecture.
//
// STATUS: skeleton for the CEF proof-of-concept (Phase P1). Acceptance tests
// are defined in docs/implementation/POC_AND_ROADMAP.md. Do not treat as
// production code until the PoC gates pass.

#pragma once

#include "include/cef_app.h"
#include "include/cef_client.h"
#include "include/cef_browser.h"

namespace blackbox {

// Implements CefApp: process-type entry points for the whole suite.
class BlackboxApp : public CefApp {
 public:
  BlackboxApp() = default;

  // CefApp overrides (PoC: default behaviour only).
  void OnBeforeCommandLineProcessing(
      const CefString& process_type,
      CefRefPtr<CefCommandLine> command_line) override;

 private:
  IMPLEMENT_REFCOUNTING(BlackboxApp);
  DISALLOW_COPY_AND_ASSIGN(BlackboxApp);
};

// Implements CefClient: routes browser callbacks to per-context handlers.
class BlackboxClient : public CefClient {
 public:
  BlackboxClient() = default;

  // PoC scope: display handler only (window title / address updates).
  CefRefPtr<CefDisplayHandler> GetDisplayHandler() override;

 private:
  class DisplayHandler;
  IMPLEMENT_REFCOUNTING(BlackboxClient);
  DISALLOW_COPY_AND_ASSIGN(BlackboxClient);
};

// Launches the browser process against a prebuilt CEF distribution.
// Sandbox note: CefSettings::sandbox_disabled is NEVER set to true.
int RunBrowserMain(int argc, char* argv[]);

}  // namespace blackbox
