#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
BUILD="${LUMAFORM_BUILD:-$(mktemp -d "$TMPDIR/LumaformCheck.XXXXXX")}"
mkdir -p "$BUILD/cache"
swiftc -swift-version 5 -module-cache-path "$BUILD/cache" -D PLAYBACK_CHECK Sources/{Scene,MetalEngine,Playback}.swift Tools/PlaybackCheck.swift -o "$BUILD/PlaybackCheck"
"$BUILD/PlaybackCheck"
