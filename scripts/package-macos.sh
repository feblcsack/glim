#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds Glim for macOS as one universal app (Apple Silicon and Intel) and a .dmg. Needs Rust (with the
# aarch64-apple-darwin and x86_64-apple-darwin targets) and Swift 5.9+ (Xcode or the Command Line Tools).
#
#   scripts/package-macos.sh            # dist/Glim.app, dist/Glim.dmg and dist/glim-<version>-macos-universal.dmg
#   SIGN_IDENTITY="Developer ID Application: …" scripts/package-macos.sh   # signed with a Developer ID
#
# Without SIGN_IDENTITY the app is signed ad hoc: macOS asks the first time it opens (right-click, Open).
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT=$PWD
VERSION=$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -1)
DIST=$ROOT/dist
APP=$DIST/Glim.app
export PATH="$HOME/.cargo/bin:$PATH"

echo "==> Rust core for arm64 and x86_64"
for target in aarch64-apple-darwin x86_64-apple-darwin; do
    MACOSX_DEPLOYMENT_TARGET=13.0 cargo build --release -p cove-ffi --target "$target"
done
mkdir -p target/universal
lipo -create target/aarch64-apple-darwin/release/libcove_ffi.a target/x86_64-apple-darwin/release/libcove_ffi.a \
    -output target/universal/libcove_ffi.a

echo "==> Swift for arm64 and x86_64"
(cd macos
 swift build -c release --triple arm64-apple-macosx13.0
 swift build -c release --triple x86_64-apple-macosx13.0)

echo "==> Glim.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
lipo -create macos/.build/arm64-apple-macosx/release/Cove macos/.build/x86_64-apple-macosx/release/Cove \
    -output "$APP/Contents/MacOS/Glim"
cp -R macos/Sources/Cove/Resources/. "$APP/Contents/Resources/"
cp packaging/macos/Glim.icns "$APP/Contents/Resources/"
# The licences of what the app ships from others (the assistant face's shapes and expressions, GPL for Glim itself).
cp LICENSE gnome-extension/NOTICE-bloub.txt gnome-extension/NOTICE-open-bot-avatar.txt "$APP/Contents/Resources/"
sed "s/@VERSION@/$VERSION/g" packaging/macos/Info.plist > "$APP/Contents/Info.plist"
# What any app is playing, read through /usr/bin/perl (see macos/Helper/CoveMedia.m).
clang -dynamiclib -arch arm64 -arch x86_64 -mmacosx-version-min=13.0 -fobjc-arc -O2 \
    -framework Foundation -framework AppKit \
    -o "$APP/Contents/Frameworks/CoveMedia.dylib" macos/Helper/CoveMedia.m

echo "==> Signing"
if [ -n "${SIGN_IDENTITY:-}" ]; then
    codesign --force --timestamp --sign "$SIGN_IDENTITY" "$APP/Contents/Frameworks/CoveMedia.dylib"
    codesign --force --options runtime --timestamp --entitlements packaging/macos/Cove.entitlements \
        --sign "$SIGN_IDENTITY" "$APP"
else
    # A designated requirement by bundle id, not by the build's hash: macOS keeps the camera, calendar and
    # location choices across updates instead of asking again after every new build.
    REQ='designated => identifier "io.github.feblcsack.glim"'
    codesign --force --sign - "$APP/Contents/Frameworks/CoveMedia.dylib"
    codesign --force --sign - --requirements "=$REQ" --entitlements packaging/macos/Cove.entitlements "$APP"
fi
codesign --verify --strict "$APP"
lipo -info "$APP/Contents/MacOS/Glim"

echo "==> Disk image"
DMG=$DIST/glim-$VERSION-macos-universal.dmg
STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname Glim -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"
if [ -n "${NOTARY_PROFILE:-}" ]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
fi
cp "$DMG" "$DIST/Glim.dmg"
shasum -a 256 "$DMG"
echo "Done: $DMG"
