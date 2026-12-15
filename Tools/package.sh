#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./Tools/test.sh
./Tools/build.sh
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Tools/Info.plist)
name="Dive-Longer-$version"
stage=$(mktemp -d "$PWD/.build/package.XXXXXXXX")
mkdir "$stage/dive-longer"
cp -R README.md README.zh-CN.md LICENSE .github .gitignore Resources Sources Tests Tools docs "$stage/dive-longer/"
COPYFILE_DISABLE=1 ditto --norsrc --noextattr --noacl -c -k --keepParent "$stage/dive-longer" "dist/$name-source.zip"
COPYFILE_DISABLE=1 ditto --norsrc --noextattr --noacl -c -k --keepParent "dist/Dive Longer.app" "dist/$name-$(uname -m).zip"
(cd dist && shasum -a 256 "$name-source.zip" "$name-$(uname -m).zip" > SHA256SUMS)
