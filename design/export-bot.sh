#!/bin/sh
# Writes the assistant's shapes and colours (from the GNOME extension's bot.js) for the Mac app.
# bot.js imports Cairo from GNOME; a copy with it stubbed out is enough to read its tables.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
sed "s#^import Cairo from 'cairo';#const Cairo = {};#; s#from './botMascots.js'#from '$ROOT/gnome-extension/src/botMascots.js'#" \
    "$ROOT/gnome-extension/src/bot.js" > "$TMP/bot.mjs"
cp "$ROOT/design/export-bot.mjs" "$TMP/dump.mjs"
node --no-warnings "$TMP/dump.mjs" "$ROOT/macos/Sources/Cove/Resources/bot.json"
