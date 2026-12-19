#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# ART-052 spot check: the idle CPU of a docked Bridge with the planet turning, in the Release build.
# Use a disposable test account. System Events requires Accessibility permission.
# The target is the PID started here. Never send a shortcut to an existing player session.
set -euo pipefail
APP="${1:?usage: scripts/idle-cpu.sh /path/to/Parsec Merchant.app}"
if pgrep -x "Parsec Merchant" >/dev/null; then
  echo "Quit Parsec Merchant before running this test." >&2
  exit 1
fi
"$APP/Contents/MacOS/Parsec Merchant" &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
sleep 6
osascript - "$pid" <<'APPLESCRIPT'
on run argv
    set testPID to item 1 of argv as integer
    tell application "System Events"
        tell (first process whose unix id is testPID)
            set frontmost to true
            delay 0.5
            if frontmost is false then error "Game window is not focused"
            key code 36
        end tell
    end tell
end run
APPLESCRIPT
sleep 8
cpu() { ps -o time= -p "$pid" | awk -F: '{ s = 0; for (i = 1; i <= NF; i++) s = s * 60 + $i; print s }'; }
ok=0
for n in 1 2; do
  a="$(cpu)"; t0="$(date +%s)"; sleep 10; b="$(cpu)"; t1="$(date +%s)"
  pct="$(awk -v a="$a" -v b="$b" -v d=$((t1 - t0)) 'BEGIN { printf "%.2f", (b - a) / d * 100 }')"
  echo "IDLE-CPU ${pct}% (budget 5%)"
  awk -v p="$pct" 'BEGIN { exit !(p <= 5) }' || ok=1
done
if [ $ok -eq 0 ]; then echo "IDLE-CPU PASSED"; else echo "IDLE-CPU FAILED"; fi
exit $ok
