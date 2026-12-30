cmake_minimum_required(VERSION 3.21)

project(blackbox-browser-core LANGUAGES CXX)

# ---------------------------------------------------------------- CEF root
# CEF_ROOT must point at an extracted CEF binary distribution (see
# engine/cef/README.md). It is normally injected by scripts/cef/build_app.py
# via -DCEF_ROOT=..., or by the setup-cef composite action in CI.
if(NOT DEFINED CEF_ROOT AND DEFINED ENV{CEF_ROOT})
    set(CEF_ROOT "$ENV{CEF_ROOT}")
endif()
if(NOT DEFINED CEF_ROOT)
    message(FATAL_ERROR
        "CEF_ROOT is not set. Run scripts/cef/fetch_cef.py first, then "
        "scripts/cef/build_app.py (which passes -DCEF_ROOT=...).")
endif()

list(APPEND CMAKE_MODULE_PATH "${CEF_ROOT}/cmake")
find_package(CEF REQUIRED)
add_subdirectory(${CEF_ROOT} libcef_dll_wrapper)

set(BLACKBOX_CXX_STANDARD 20)

# ------------------------------------------------------------ BLACKBOX core
add_executable(blackbox
    src/app_main.cpp
)

target_compile_features(blackbox PRIVATE cxx_std_${BLACKBOX_CXX_STANDARD})
target_include_directories(blackbox PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/include
    ${CEF_ROOT}
)
target_compile_definitions(blackbox PRIVATE
    $<$<PLATFORM_ID:Windows>:BLACKBOX_PLATFORM_WINDOWS>
    $<$<PLATFORM_ID:Linux>:BLACKBOX_PLATFORM_LINUX>
    $<$<PLATFORM_ID:Darwin>:BLACKBOX_PLATFORM_MACOS>
)

SET_EXECUTABLE_TARGET_PROPERTIES(blackbox)
ADD_LOGICAL_TARGET("libcef_lib" "${CEF_LIB_RELEASE}" "${CEF_LIB_DEBUG}")
target_link_libraries(blackbox PRIVATE libcef_lib libcef_dll_wrapper)

# Security posture: the Chromium sandbox MUST NOT be disabled to ease
# development. On Windows/macOS a sandbox-enabled build requires linking the
# sandbox support (CEF >= M138 uses bootstrap executables instead of the old
# cef_sandbox.lib). This build never defines CEF_DISABLE_SANDBOX.
target_compile_definitions(blackbox PRIVATE BLACKBOX_SANDBOX_REQUIRED=1)

set(blackbox_resources_dir "${CMAKE_CURRENT_BINARY_DIR}")
COPY_FILES(blackbox "${CEF_BINARY_FILES}" "${CEF_RESOURCE_DIR}" "${blackbox_resources_dir}")
