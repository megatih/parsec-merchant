#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Test actual copies, never the installed game. The smoke scenario creates and removes a unique slot.
set -euo pipefail
source scripts/distribution/version.sh
dir="$(cd "${1:-dist}" && pwd)"
mkdir -p build/release
work="$(mktemp -d "$PWD/build/release/check.XXXXXX")"
mounted=0
cleanup() {
  if [[ "$mounted" == 1 ]]; then hdiutil detach "$work/mount" || return 1; fi
  /bin/rm -rf "$work"
}
trap cleanup EXIT
for kind in dmg zip; do
  (cd "$dir" && shasum -a 256 "$STEM.$kind" | cmp - "$STEM.$kind.sha256")
done
hdiutil verify "$dir/$STEM.dmg" -quiet
mkdir "$work/mount" "$work/dmg"
hdiutil attach "$dir/$STEM.dmg" -readonly -nobrowse -mountpoint "$work/mount" -quiet
mounted=1
[[ "$(readlink "$work/mount/Applications")" == /Applications ]]
[[ -f "$work/mount/.DS_Store" && -f "$work/mount/.background.tiff" ]]
ditto "$work/mount/$NAME.app" "$work/dmg/$NAME.app"
hdiutil detach "$work/mount" -quiet
mounted=0
unzip -tq "$dir/$STEM.zip"
ditto -x -k "$dir/$STEM.zip" "$work/zip"
diff -qr "$work/dmg/$NAME.app" "$work/zip/$NAME.app"
for kind in dmg zip; do
  app="$work/$kind/$NAME.app"
  scripts/distribution/check-app.sh "$app"
  /usr/bin/python3 -I - "$app/Contents/MacOS/$NAME" <<'PY'
import subprocess, sys
subprocess.run([sys.argv[1], "-PMScenario", "smoke"], timeout=60, check=True)
PY
  echo "$kind installed copy passed save/load smoke test"
done
