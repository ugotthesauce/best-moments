#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
config="${1:-release}"
case "$config" in release|debug) ;; *) echo 'expected debug or release' >&2; exit 2 ;; esac
swift build -c "$config"
binary="$(swift build -c "$config" --show-bin-path)/BestMoments"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
app="$stage/best moments.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$root/dist"
swift scripts/Icon.swift "$stage/Pearl.iconset"
iconutil -c icns "$stage/Pearl.iconset" -o "$app/Contents/Resources/Pearl.icns"
cp "$binary" "$app/Contents/MacOS/"
# Remove compiler debug paths and local symbols before signing a distributable.
if [[ "$config" == release ]]; then
    xcrun strip -S -x "$app/Contents/MacOS/BestMoments"
fi
cp Resources/Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
if [[ ! -s ".build/fixtures/golden hour.mp4" || ! -s ".build/fixtures/portrait.mp4" || ! -s ".build/fixtures/tiny.mp4" || "scripts/MakeSamples.swift" -nt ".build/fixtures/golden hour.mp4" ]]; then
    swiftc -parse-as-library -O scripts/MakeSamples.swift -o "$stage/make"
    "$stage/make" "$stage/generated"
    mkdir -p ".build/fixtures"
    cp "$stage/generated/"*.mp4 ".build/fixtures/"
fi
cp ".build/fixtures/golden hour.mp4" "$app/Contents/Resources/"
xattr -cr "$app"
codesign --force --sign - --identifier com.zoe.best-moments "$app"
codesign --verify --strict "$app"
ditto --noextattr --norsrc --noqtn "$app" "$root/dist/best moments.app"
codesign --verify --strict "$root/dist/best moments.app"
echo "$root/dist/best moments.app"
