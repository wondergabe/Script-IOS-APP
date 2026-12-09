#!/usr/bin/env bash
# Generates the Swift Playgrounds app project and compiles it for iPad, as Playgrounds would.
set -euo pipefail
cd "$(dirname "$0")/.."
dir=$(ci/make-playground.sh)
cd "$dir"
xcodebuild -list
xcodebuild build \
  -scheme "Script Study" \
  -destination "generic/platform=iOS" \
  -derivedDataPath ../PlaygroundDerivedData \
  CODE_SIGNING_ALLOWED=NO
