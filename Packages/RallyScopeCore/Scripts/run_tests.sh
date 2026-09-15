#!/bin/bash
# Compiles and runs RallyScopeCore's test suite via bare `swiftc`, bypassing
# SwiftPM (`swift build`/`swift test`) and the default active SDK, both of
# which are broken on this machine as of 2026-09-15 — see docs/progress.md
# for the captured errors. Once Xcode is installed and this is fixed,
# prefer `swift test` again; this script is a documented, temporary
# workaround, not a replacement.
set -euo pipefail
cd "$(dirname "$0")/.."

SDK="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
if [ ! -d "$SDK" ]; then
  echo "Expected SDK not found at $SDK -- adjust Scripts/run_tests.sh" >&2
  exit 1
fi

BUILD=".manualbuild"
mkdir -p "$BUILD"

echo "== Compiling RallyScopeCore library =="
swiftc -sdk "$SDK" \
  -module-name RallyScopeCore \
  -emit-module -emit-module-path "$BUILD/RallyScopeCore.swiftmodule" \
  -emit-library -o "$BUILD/libRallyScopeCore.dylib" \
  Sources/RallyScopeCore/**/*.swift

echo "== Compiling test runner =="
swiftc -sdk "$SDK" \
  -I "$BUILD" -L "$BUILD" -lRallyScopeCore \
  -Xlinker -rpath -Xlinker "$BUILD" \
  Tests/RallyScopeCoreTests/*.swift Scripts/ManualRunner/main.swift \
  -o "$BUILD/testrunner"

echo "== Running tests =="
"$BUILD/testrunner"
