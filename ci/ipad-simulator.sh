#!/usr/bin/env bash
# Prints the UDID of an available iPad simulator on the newest installed iOS runtime.
set -euo pipefail
udid=$(xcrun simctl list devices available -j | jq -r '
  [.devices | to_entries | sort_by(.key) | reverse | .[]
   | select(.key | test("iOS")) | .value[] | select(.name | startswith("iPad"))]
  | first | .udid // empty')
if [ -z "$udid" ]; then
  echo "No iPad simulator is available. Installed devices:" >&2
  xcrun simctl list devices available >&2
  exit 1
fi
echo "$udid"
