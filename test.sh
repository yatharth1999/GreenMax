#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc -swift-version 5 -o build/swipe-tests tests/main.swift Swipe.swift
./build/swipe-tests
