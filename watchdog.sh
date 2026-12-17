#!/bin/bash
# Bitcoin Puzzle Hunt — Watchdog
# Checks if a reverse BSGS scan is running; if not, starts the next slice.
# Usage: ./watchdog.sh [check|loop]   — check = one check now, loop = keep checking forever
# PRIVACY HARD RULE: a found key goes ONLY to private/FOUND-PRIVATE-DO-NOT-SHARE.txt
# (handled by run_reverse.sh) and to Nee privately in chat. Never to logs or the website.
set -u
cd "$(dirname "$0")"
MODE="${1:-check}"
SLICE_SECS="${2:-300}"

check_once() {
  if [ -f private/FOUND-PRIVATE-DO-NOT-SHARE.txt ]; then
    echo "$(date -u +%FT%H:%M:%SZ) WATCHDOG: FOUND file exists — stopping, tell Nee privately." | tee -a logs/watchdog.log
    return 2
  fi
  # pgrep -x matches the keyhunt process name only — the old -f pattern could
  # match any shell whose command line merely contained the pattern string.
  if pgrep -x keyhunt > /dev/null; then
    echo "$(date -u +%FT%H:%M:%SZ) WATCHDOG: scan alive (keyhunt running)." | tee -a logs/watchdog.log
    return 0
  fi
  echo "$(date -u +%FT%H:%M:%SZ) WATCHDOG: no scan running — starting slice ${SLICE_SECS}s per puzzle." | tee -a logs/watchdog.log
  ./run_reverse.sh "$SLICE_SECS" 140 145 150 155 160 >> logs/reverse-scan-20261110.log 2>&1
  # rc 3 = a full cycle just ran; loop again immediately instead of idling
  # 60s between cycles (~8% of wall time at ~126s/slice x5). FOUND inside
  # run_reverse still exits the cycle; next check_once sees FOUND file -> rc2.
  return 3
}

mkdir -p logs private
if [ "$MODE" = "loop" ]; then
  # Single-instance guard: a second loop used to run alongside the first and
  # start duplicate slices. The running loop (PID 10968, started 2026-11-10
  # 06:36 WIB) was launched before this guard existed, so it is unaffected.
  exec 9>logs/watchdog.lock
  if ! flock -n 9; then
    echo "$(date -u +%FT%H:%M:%SZ) WATCHDOG: another loop already holds the lock — exiting." | tee -a logs/watchdog.log
    exit 0
  fi
  # The loop must survive a failed or killed slice: only a FOUND file
  # (check_once returns 2) stops it. A killed run_reverse.sh used to return
  # non-zero and `check_once || break` exited the whole loop — that is how a
  # single killed slice silently killed the watchdog too (found 2026-12-05).
  while true; do
    check_once
    rc=$?
    if [ "$rc" -eq 2 ]; then
      break
    fi
    if [ "$rc" -ne 3 ]; then
      sleep 60
    fi
  done
else
  check_once
fi
