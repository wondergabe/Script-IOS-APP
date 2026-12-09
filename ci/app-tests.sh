#!/usr/bin/env bash
# Generates the Xcode project and runs the app's unit tests on an iPad simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate
udid=$(ci/ipad-simulator.sh)
echo "Testing on simulator $udid"
rm -rf build/AppTests.xcresult
xcodebuild test \
  -project ScriptStudy.xcodeproj \
  -scheme ScriptStudy \
  -destination "id=$udid" \
  -resultBundlePath build/AppTests.xcresult
