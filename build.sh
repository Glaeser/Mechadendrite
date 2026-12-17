#!/bin/zsh
set -eu
cd "$(dirname "$0")"
app=Mechadendrite.app/Contents
mkdir -p "$app/MacOS"
swiftc -parse-as-library -module-cache-path "$PWD/.build/cache" Sources/*.swift -o "$app/MacOS/Mechadendrite"
cp Info.plist "$app/"
xattr -cr Mechadendrite.app
codesign --force -s - Mechadendrite.app
"$app/MacOS/Mechadendrite" --check
