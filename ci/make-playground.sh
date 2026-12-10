#!/usr/bin/env bash
# Assembles the Swift Playgrounds app project (ScriptStudy.swiftpm, committed) from the repo's sources.
# Run it after changing any source, and commit the result; CI fails if the committed copy is out of date.
# Playgrounds builds one module, so ScriptCore's files join the app module and `import ScriptCore` is dropped.
# Usage: ci/make-playground.sh [output-dir]
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-ScriptStudy.swiftpm}"
case "$out" in /*) ;; *) out="$PWD/$out" ;; esac
rm -rf "$out"
mkdir -p "$out/ScriptCore" "$out/App"
cp ci/playground/Package.swift "$out/Package.swift"
cp ci/playground/AdditionalInfo.plist "$out/AdditionalInfo.plist"
cp -R App/Resources/Assets.xcassets "$out/Assets.xcassets"
cp Packages/ScriptCore/Sources/ScriptCore/*.swift "$out/ScriptCore/"
(cd App/Sources && find . -name '*.swift' -print0 | while IFS= read -r -d '' f; do
  mkdir -p "$out/App/$(dirname "$f")"
  grep -v '^import ScriptCore$' "$f" > "$out/App/$f"
done)
if grep -rn '^import ScriptCore$' "$out" >/dev/null; then echo "import ScriptCore left in $out" >&2; exit 1; fi
want=$(find App/Sources Packages/ScriptCore/Sources -name '*.swift' | wc -l)
got=$(find "$out" -name '*.swift' ! -name Package.swift | wc -l)
if [ "$want" -ne "$got" ]; then echo "expected $want Swift files in $out, found $got" >&2; exit 1; fi
echo "$out"
