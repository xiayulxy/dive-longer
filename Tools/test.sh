#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcrun swiftc Sources/Gesture.swift Tests/main.swift -o .build/check
.build/check
xcrun swiftc -warnings-as-errors -typecheck Sources/*.swift
xcrun swiftc Tests/Localization.swift -o .build/check-localization
.build/check-localization
