#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Publish the tested files once, or verify the public Latest release. Never overwrite assets.
set -euo pipefail
source scripts/distribution/version.sh
mode="${1:?expected publish or verify}"
[[ "$mode" == publish || "$mode" == verify ]] || exit 2
head="$(git rev-parse HEAD)"
[[ "$(git branch --show-current)" == main && -z "$(git status --porcelain)" ]]
[[ "$(git rev-parse "$TAG^{commit}")" == "$head" ]]
for ref in main "$TAG"; do
  [[ "$(gh api "repos/$REPO/commits/$ref" --jq .sha)" == "$head" ]] || {
    echo "Remote $ref does not match HEAD" >&2; exit 1
  }
done
mkdir -p build/release
work="$(mktemp -d "$PWD/build/release/github.XXXXXX")"
compare_downloads() {
  local file dest="$1"
  gh release download "$TAG" --repo "$REPO" --dir "$dest"
  for file in "${FILES[@]}"; do cmp "dist/$file" "$dest/$file"; done
  [[ "$(find "$dest" -type f | wc -l)" -eq "${#FILES[@]}" ]]
}
if [[ "$mode" == publish ]]; then
  (echo "$head"; cd dist; shasum -a 256 "${FILES[@]}") | cmp - "build/release/$TAG.receipt"
  assets=()
  for file in "${FILES[@]}"; do assets+=("dist/$file"); done
  gh release create "$TAG" --repo "$REPO" --draft --verify-tag --title "$NAME $VERSION" \
    --notes-file "docs/releases/$TAG.md" "${assets[@]}"
  compare_downloads "$work/draft"
  gh release edit "$TAG" --repo "$REPO" --draft=false --latest
fi
[[ "$(gh api "repos/$REPO/releases/latest" --jq .tag_name)" == "$TAG" ]]
compare_downloads "$work/public"
scripts/distribution/check-packages.sh "$work/public"
gh release view "$TAG" --repo "$REPO" --json url --jq .url
