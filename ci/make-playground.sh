#!/usr/bin/env bash
# Assembles a Swift Playgrounds app project (build/ScriptStudy.swiftpm) from the repo's sources.
# Playgrounds builds one module, so ScriptCore's files join the app module and `import ScriptCore` is dropped.
# Usage: ci/make-playground.sh [output-dir]
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-build/ScriptStudy.swiftpm}"
rm -rf "$out"
mkdir -p "$out/ScriptCore" "$out/App"
cp ci/playground/Package.swift "$out/Package.swift"
cp -R App/Resources/Assets.xcassets "$out/Assets.xcassets"
cp Packages/ScriptCore/Sources/ScriptCore/*.swift "$out/ScriptCore/"
(cd App/Sources && find . -name '*.swift' -print0 | while IFS= read -r -d '' f; do
  mkdir -p "../../$out/App/$(dirname "$f")"
  grep -v '^import ScriptCore$' "$f" > "../../$out/App/$f"
done)
if grep -rn '^import ScriptCore$' "$out" >/dev/null; then echo "import ScriptCore left in $out" >&2; exit 1; fi
echo "$out"
