#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p build/Modules
source ./rust-build.sh
app="build/AI 额度重置日历.app"
temp="$(mktemp -d "$PWD/build/build.XXXXXX")"
trap 'rm -rf "$temp"' EXIT
contents="$temp/AI 额度重置日历.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp Resources/Info.plist "$contents/"
plutil -lint "$contents/Info.plist"
cp Resources/Calendar.{icns,ico} "$contents/Resources/"
xcrun swiftc -swift-version 6 -module-cache-path "$PWD/build/Modules" -target arm64-apple-macos13.0 \
  -O -whole-module-optimization -warnings-as-errors "${rustflags[@]}" Sources/*.swift -o "$contents/MacOS/CodexResetCalendar"
strip -x "$contents/MacOS/CodexResetCalendar"
codesign --force --timestamp=none --options runtime --sign - "$temp/AI 额度重置日历.app"
codesign --verify --strict --deep --verbose=2 "$temp/AI 额度重置日历.app"
if [[ -e "$app" ]]; then
  [[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == "io.github.ruaridh1014.quota-watch" ]] || exit 1
  mv "$app" "$temp/old.app"
fi
mv "$temp/AI 额度重置日历.app" "$app"
echo "已构建 $PWD/$app"
