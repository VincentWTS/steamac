#!/bin/bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
output=$(mktemp -d)
trap 'rm -rf "$output"' EXIT
cat "$here/../../Sources/steamac-vm/ControlArrowCapture.swift" "$here/tests.swift" > "$output/main.swift"
swiftc -module-cache-path "$output/cache" "$output/main.swift" -o "$output/tests"
"$output/tests"
