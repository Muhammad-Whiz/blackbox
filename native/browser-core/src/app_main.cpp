// BLACKBOX browser core — PoC skeleton.
//
// Goal of Phase P1 (docs/implementation/POC_AND_ROADMAP.md):
//   a native window containing one CEF browser that loads a page, on Windows
//   and Linux, built ONLY against the prebuilt CEF distribution (no Chromium
//   source compile), with the Chromium sandbox enabled.
//
// STATUS: skeleton. The structure follows the CEF application lifecycle
// (CefMainArgs -> CefSettings -> CefBrowserHost::CreateBrowserSync) using the
// documented CEF API; platform windowing code is intentionally minimal and is
// hardened/validated by the PoC acceptance tests before anything ships.

#include "blackbox/app.h"

#include <string>

#if defined(BLACKBOX_PLATFORM_WINDOWS)
#include <windows.h>
#endif

namespace {

constexpr char kDefaultStartUrl[] = "https://example.com";

}  // namespace

namespace blackbox {

void BlackboxApp::OnBeforeCommandLineProcessing(
    const CefString& process_type,
    CefRefPtr<CefCommandLine> command_line) {
  // Policy: never append flags that weaken the sandbox or disable process
  // isolation. Anything added here must be justified in SECURITY review.
  CEF_REQUIRE_COMMAND_LINE();
}

CefRefPtr<CefDisplayHandler> BlackboxClient::GetDisplayHandler() {
  return new BlackboxClient::DisplayHandler();
}

int RunBrowserMain(int argc, char* argv[]) {
  CefMainArgs main_args(argc, argv);

  CefSettings settings;
  // Security: sandbox stays ENABLED (default). We never set
  // settings.sandbox_disabled = true. See docs/architecture/SECURITY.
  settings.no_sandbox = false;
  settings.multi_threaded_message_loop = false;
  settings.log_severity = LOGSEVERITY_WARNING;

  CefRefPtr<BlackboxApp> app = new BlackboxApp();

  // Sub-process dispatch: if this process is a CEF helper (renderer, GPU,
  // utility...), run it and exit. Same args on all platforms here.
  if (CefExecuteProcess(main_args, app.get(), nullptr) >= 0) {
    return 0;
  }

  if (!CefInitialize(main_args, settings, app.get(), nullptr)) {
    return 1;
  }

  // PoC scope: single browser, default window. Phase A replaces this with
  // the BLACKBOX window manager + UI shell integration.
  CefWindowInfo window_info;
  CefBrowserSettings browser_settings;
  CefRefPtr<BlackboxClient> client = new BlackboxClient();

  CefBrowserHost::CreateBrowser(window_info, client.get(),
                                kDefaultStartUrl, browser_settings,
                                nullptr, nullptr);

  CefRunMessageLoop();
  CefShutdown();
  return 0;
}

}  // namespace blackbox

#if defined(BLACKBOX_PLATFORM_WINDOWS)
int APIENTRY wWinMain(HINSTANCE, HINSTANCE, LPWSTR, int) {
  // PoC: ANSI entry for brevity; Phase A switches to wWinMain argv handling.
  return blackbox::RunBrowserMain(__argc, __argv);
}
#else
int main(int argc, char* argv[]) {
  return blackbox::RunBrowserMain(argc, argv);
}
#endif
