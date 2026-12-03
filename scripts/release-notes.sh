#!/bin/bash
# Print GitHub Release notes for the version in VERSION: that version's
# CHANGELOG section followed by install steps.
#
# Used by .github/workflows/release.yml; run it locally to preview the notes.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(head -1 "$ROOT/VERSION" | tr -d '[:space:]')"

SECTION="$(
  awk -v ver="$VERSION" '
    $0 ~ "^## \\[" ver "\\]" { want = 1; next }
    want && /^## \[/ { exit }
    want { print }
  ' "$ROOT/CHANGELOG.md"
)"

if [[ -z "$(printf '%s' "$SECTION" | tr -d '[:space:]')" ]]; then
  echo "error: CHANGELOG.md has no '## [$VERSION]' section to quote" >&2
  exit 1
fi

printf '%s\n' "$SECTION"

cat <<NOTES
## Install

\`\`\`sh
unzip AgentHUD-$VERSION.zip -d /Applications
# Ad-hoc signed, not notarised, so macOS quarantines the download:
xattr -cr "/Applications/Agent HUD.app"
open "/Applications/Agent HUD.app"
\`\`\`

Universal (arm64 + x86_64), macOS 13 or later. Requires
[Herdr](https://herdr.dev) to be running: the HUD reads its local socket and
never reads or stores SSH credentials.
NOTES
