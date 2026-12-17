#!/bin/zsh
set -eu
cd "$(dirname "$0")"
mkdir -p .build
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
app="$stage/Mechadendrite.app"
mkdir -p "$app/Contents/MacOS"
swiftc -parse-as-library -module-cache-path "$PWD/.build/cache" Sources/*.swift -o "$app/Contents/MacOS/Mechadendrite"
cp Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
cp AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/Mechadendrite" --check
ditto --noextattr "$app" Mechadendrite.app
codesign --verify Mechadendrite.app
