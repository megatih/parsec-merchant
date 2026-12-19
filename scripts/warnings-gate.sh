#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Check all Xcode diagnostics, including linker, asset, metadata and test warnings.
# Report runtime warnings too. The hosted test sandbox cannot register with the system Shortcuts service.
set -euo pipefail
LOG="${1:?usage: warnings-gate.sh <xcodebuild-log>}"
/usr/bin/python3 -I - "$LOG" <<'PY'
import re, sys
diagnostic = re.compile(r'(?:^|\s)(?:fatal error|error|warning):', re.I)
runtime = re.compile(r'^\d{4}-\d\d-\d\d [\d:.]+[+-]\d{4} (?:Parsec Merchant|SpaceTraderMacUITests-Runner)\[')
def system_registry(line):
    return runtime.match(line) and "[Connection]" in line and "Code=4097" in line and "com.apple.linkd.autoShortcut" in line
with open(sys.argv[1], errors="replace") as log:
    diagnostics = [line.rstrip() for line in log if diagnostic.search(line)]
registry = [line for line in diagnostics if system_registry(line)]
if registry:
    print(f"System Shortcuts registry connection messages in the hosted test log: {len(registry)}")
issues = sorted(set(diagnostics).difference(registry))
print("Xcode warnings and errors:", len(issues))
for issue in issues:
    print(issue)
sys.exit(bool(issues))
PY
