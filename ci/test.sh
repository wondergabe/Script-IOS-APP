#!/usr/bin/env bash
# The gate: every test in the repo. Needs macOS with Xcode 16+ and XcodeGen (brew install xcodegen).
set -euo pipefail
cd "$(dirname "$0")/.."
swift test --package-path Packages/ScriptCore
ci/app-tests.sh
ci/playground-build.sh
