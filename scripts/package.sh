#!/bin/bash
# Build a universal Agent HUD and package it for a GitHub Release.
#
# Usage:
#   scripts/package.sh            # writes dist/AgentHUD-<version>.zip + .sha256
#
# Used by .github/workflows/release.yml and runnable locally to reproduce the
# release artifact. Does not publish anything.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(head -1 "$ROOT/VERSION" | tr -d '[:space:]')"
DIST="$ROOT/dist"
APP="$ROOT/agent-hud/build/Agent HUD.app"
ZIP_NAME="AgentHUD-$VERSION.zip"

ARCHS="arm64 x86_64" "$ROOT/agent-hud/build.sh"

# Fail rather than ship a single-architecture "universal" release.
ARCHES_FOUND="$(lipo -archs "$APP/Contents/MacOS/AgentHUD")"
for arch in arm64 x86_64; do
  case " $ARCHES_FOUND " in
    *" $arch "*) ;;
    *) echo "error: release binary is missing $arch (has: $ARCHES_FOUND)" >&2; exit 1 ;;
  esac
done
codesign --verify "$APP"

rm -rf "$DIST"
mkdir -p "$DIST"
# ditto keeps the bundle structure, symlinks and code signature intact; a plain
# `zip -r` can break the signature.
ditto -c -k --keepParent "$APP" "$DIST/$ZIP_NAME"
(cd "$DIST" && shasum -a 256 "$ZIP_NAME" > "$ZIP_NAME.sha256")

echo "packaged: $DIST/$ZIP_NAME  [$ARCHES_FOUND]"
cat "$DIST/$ZIP_NAME.sha256"
