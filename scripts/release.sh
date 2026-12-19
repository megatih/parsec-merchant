#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Build and test a fresh archive locally. Publishing is a separate, explicit step.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/distribution/version.sh
mkdir -p build/release dist
case "$*" in
  --publish) exec scripts/distribution/github.sh publish ;;
  "") ;;
  *) echo "usage: $0 [--publish]" >&2; exit 2 ;;
esac
command -v uv >/dev/null || { echo "Install uv for the dmgbuild packaging step." >&2; exit 1; }
work="$(mktemp -d "$PWD/build/release/$VERSION.XXXXXX")"
out="$work/packages"
mkdir "$out"
echo "Building $NAME $VERSION ($BUILD_NUMBER) in $work"
head="$(git rev-parse HEAD)"
dirty="$(git status --porcelain)"
xcodebuild -project SpaceTraderMac.xcodeproj -scheme SpaceTraderMac -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$work/DD" -archivePath "$work/Game.xcarchive" \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ARCHS=arm64 \
  ENABLE_HARDENED_RUNTIME=YES CLANG_COVERAGE_MAPPING=NO SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
  archive > "$work/archive.log" 2>&1 || {
    tail -25 "$work/archive.log"; exit 1
  }
scripts/warnings-gate.sh "$work/archive.log"
app="$work/Game.xcarchive/Products/Applications/$NAME.app"
scripts/distribution/check-app.sh "$app"
swift -warnings-as-errors scripts/distribution/InstallerBackdrop.swift "$work"
uv tool run --from dmgbuild==1.6.7 dmgbuild -s scripts/distribution/layout.py \
  -D app="$app" -D background="$work/Install.png" "$NAME" "$out/$STEM.dmg"
ditto -c -k --sequesterRsrc --keepParent "$app" "$out/$STEM.zip"
for kind in dmg zip; do
  (cd "$out" && shasum -a 256 "$STEM.$kind" > "$STEM.$kind.sha256")
done
scripts/distribution/check-packages.sh "$out"
for file in "${FILES[@]}"; do cp "$out/$file" dist/; done
# Only a clean checkout produces the local receipt required for publication.
if [[ -z "$dirty" && -z "$(git status --porcelain)" && "$head" == "$(git rev-parse HEAD)" ]]; then
  (echo "$head"; cd dist; shasum -a 256 "${FILES[@]}") > "build/release/$TAG.receipt"
else
  echo "Development build only. Use a clean commit for publication."
fi
echo "Verified distribution in dist/"
cat "dist/$STEM.dmg.sha256" "dist/$STEM.zip.sha256"
