#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/Modules
source ./rust-build.sh
cargo test --offline --locked --manifest-path Core/Cargo.toml
xcrun swiftc -swift-version 6 -module-cache-path "$PWD/build/Modules" -target arm64-apple-macos13.0 -warnings-as-errors "${rustflags[@]}" -O -whole-module-optimization Sources/{Clock,Notices,Storage,BrandMarks,Canvas,Renderer,Panels,Controller,Widget}.swift Tests/*.swift -o build/CalendarTests
TZ=America/Los_Angeles build/CalendarTests
