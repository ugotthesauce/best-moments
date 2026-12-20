#!/bin/bash
# Local, explicit release preparation. No publishing or account changes.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
scripts/build.sh release
app="dist/best moments.app"
version="$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")"
arch="$(lipo -archs "$app/Contents/MacOS/BestMoments" | tr ' ' '-')"
name="best-moments-$version-mac-$arch.zip"
codesign --verify --deep --strict "$app"
SAMPLE_FOLDER="$root/.build/fixtures" swift test -c release
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$app" "$stage/$name"
ditto -x -k "$stage/$name" "$stage/check"
codesign --verify --deep --strict "$stage/check/best moments.app"
diff -qr "$app" "$stage/check/best moments.app"
mv "$stage/$name" "dist/$name"
cd dist
shasum -a 256 "$name" > "$name.sha256"
shasum -a 256 -c "$name.sha256"
echo "$root/dist/$name"
