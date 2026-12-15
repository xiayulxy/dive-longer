#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcrun swiftc Sources/{Controller,Gesture,Keys,Localization,Skydive}.swift Tests/Integration/main.swift -o .build/integration
.build/integration "$@"
