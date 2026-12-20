#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
INSTALL=false
if [[ "${1:-}" == "--install" ]]; then
    INSTALL=true
    shift
elif [[ $# == 0 && -f .install-locally ]]; then
    INSTALL=true
fi
APP="$PWD/../Lumaform.app"
if ! $INSTALL && [[ $# -gt 0 ]]; then APP="$1"; fi
BUILD="${LUMAFORM_BUILD:-$(mktemp -d "$TMPDIR/Lumaform.XXXXXX")}"
if [[ -e "$APP" ]]; then
    [[ ! -L "$APP" && -f "$APP/Contents/Info.plist" && "$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist")" == studio.lumaform.wallpapers ]] || {
        echo "The destination is not a Lumaform app." >&2
        exit 1
    }
fi
mkdir -p "$BUILD/Lumaform.iconset" "$BUILD/cache"
swiftc -swift-version 5 -target arm64-apple-macos26.0 -module-cache-path "$BUILD/cache" -O -whole-module-optimization Sources/*.swift -o "$BUILD/Lumaform"
if [[ ! -f "$BUILD/Lumaform.icns" || Tools/Icon.swift -nt "$BUILD/Lumaform.icns" ]]; then
    swift -module-cache-path "$BUILD/cache" Tools/Icon.swift "$BUILD"
    iconutil -c icns -o "$BUILD/Lumaform.icns" "$BUILD/Lumaform.iconset"
fi
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
cp "$BUILD/Mark.png" "$BUILD/Lumaform.icns" Resources/Lights.metal "$APP/Contents/Resources/"
cp "$BUILD/Lumaform" "$APP/Contents/MacOS/"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $APP"
if $INSTALL; then
    swift -module-cache-path "$BUILD/cache" Tools/Install.swift "$APP" "$@"
    touch .install-locally
fi
