#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Check a candidate before tagging. --published checks the remote revision and installed copies from GitHub.
set -euo pipefail
cd "$(dirname "$0")/.."
case "$*" in
  --published) exec scripts/distribution/github.sh verify ;;
  --benchmarks|"") ;;
  *) echo "usage: $0 [--benchmarks|--published]" >&2; exit 2 ;;
esac
if [[ $# == 0 ]]; then scripts/verify.sh --ui; fi
swift run --package-path Packages/ParsecKit -c release pmsim scenario --ruleset all
swift run --package-path Packages/ParsecKit -c release pmsim bot --ruleset all
swift run --package-path Packages/ParsecKit -c release pmsim bench --check
scripts/bench-audio.sh
scripts/bench-map.sh
scripts/warnings-gate.sh build/logs/bench-map.log
if [[ $# == 0 ]]; then scripts/release.sh; fi
echo "FINAL CHECK PASSED"
