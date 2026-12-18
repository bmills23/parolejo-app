#!/bin/bash
# Writes a public copy of the committed tree to the folder given (default
# ../parolejo-public): no git history, no internal docs/, no Apple team ID.
# Review it (see the checks at the end) before pushing it anywhere.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:-$repo/../parolejo-public}"
mkdir -p "$out"
# Replace the tracked contents but keep the public copy's own .git.
find "$out" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
git -C "$repo" archive HEAD | tar -x -C "$out"
rm -rf "$out/docs"
# Builders set their own team in Xcode.
sed -i '' -E 's/DEVELOPMENT_TEAM = [A-Z0-9]+;/DEVELOPMENT_TEAM = "";/' \
  "$out/ios/Runner.xcodeproj/project.pbxproj"
echo "wrote $out"
echo "checks (each should print nothing):"
grep -rnIE "/Users/|@gmail\.com|BEGIN [A-Z ]*PRIVATE|DEVELOPMENT_TEAM = [A-Z0-9]{6,}" "$out" \
  --exclude-dir=.git --exclude=export_public.sh || true
