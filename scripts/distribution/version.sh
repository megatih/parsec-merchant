# SPDX-License-Identifier: GPL-2.0-or-later
# Read the resolved literal shared by the three targets, before invoking Xcode.
project=SpaceTraderMac.xcodeproj/project.xcproj
release_setting() {
  local values
  values="$(sed -nE 's/^[[:space:]]*"'"$1"'": "([^"]+)",.*/\1/p' "$project" | sort -u)"
  [[ "$values" =~ ^[0-9]+(\.[0-9]+)*$ ]] || { echo "Missing or inconsistent $1" >&2; return 1; }
  printf '%s' "$values"
}
VERSION="$(release_setting MARKETING_VERSION)"
BUILD_NUMBER="$(release_setting CURRENT_PROJECT_VERSION)"
TAG="v$VERSION"
NAME="Parsec Merchant"
STEM="Parsec-Merchant-$VERSION"
REPO=megatih/parsec-merchant
FILES=("$STEM.dmg" "$STEM.dmg.sha256" "$STEM.zip" "$STEM.zip.sha256")
