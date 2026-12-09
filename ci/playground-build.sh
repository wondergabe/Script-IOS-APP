#!/usr/bin/env bash
# Checks the committed Swift Playgrounds project matches the sources, then compiles it for iPad as Playgrounds would.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
ci/make-playground.sh >/dev/null
if [ -n "$(git status --porcelain -- ScriptStudy.swiftpm)" ]; then
  echo "ScriptStudy.swiftpm is out of date with the sources. Run ci/make-playground.sh and commit it:" >&2
  git status --porcelain -- ScriptStudy.swiftpm >&2
  exit 1
fi
cd ScriptStudy.swiftpm
xcodebuild build \
  -scheme "Script Study" \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$root/build/PlaygroundDerivedData" \
  CODE_SIGNING_ALLOWED=NO
