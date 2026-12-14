#!/bin/bash
# Checks that files come out of Semikolon as they went in. Usage: ./scripts/test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
out=.build/test
mkdir -p "$out"
# The app's own entry point has to make room for the one of the checks.
sed 's/^@main$//' Sources/Semikolon/AppDelegate.swift > "$out/AppDelegate.swift"
sources=()
for file in Sources/Semikolon/*.swift; do
    [[ $file == */AppDelegate.swift ]] || sources+=("$file")
done
xcrun swiftc -O -swift-version 5 -o "$out/run" "${sources[@]}" "$out/AppDelegate.swift" Tests/main.swift
"$out/run"
