#!/bin/bash
# Bitcoin Puzzle Hunt — REVERSE scanning for the 5 pubkey puzzles
# Puzzles: 140, 145, 150, 155, 160 — all with exposed public keys.
# Reverse = KeyHunt BSGS -B both (forward + backward from the top of the range),
# i.e. tame kangaroos from the low end, wild kangaroos from the high end, meeting in the middle.
# Usage: ./run_reverse.sh [seconds_per_puzzle] [puzzle...]  (default 600s, all 5)
# PRIVACY HARD RULE: on a hit, the key goes ONLY to private/FOUND-PRIVATE-DO-NOT-SHARE.txt
# (chmod 600) and to Nee privately in chat. NEVER to logs/, progress.json, or the website.
# Public announcement is only: "SOLVED — puzzle #, date, ops searched" with no key.
set -u
cd "$(dirname "$0")"
SECS="${1:-600}"
shift || true
PUZZLES="${*:-140 145 150 155 160}"
KEYHUNT="./solver/keyhunt/keyhunt"
mkdir -p logs private data/pubkey

# A leftover KEYFOUNDKEYFOUND.txt means a hit was written by KeyHunt but
# never sealed (the pre-2026-12-17 detection bug). Seal it privately and
# stop — never leave a possible real key in plaintext in the hunt dir.
if [ -f KEYFOUNDKEYFOUND.txt ] && [ ! -f private/FOUND-PRIVATE-DO-NOT-SHARE.txt ]; then
  STALE_KEY=$(awk '/Key found privkey/{print $NF; exit}' KEYFOUNDKEYFOUND.txt)
  if [ -n "$STALE_KEY" ]; then
    {
      echo "PUZZLE UNKNOWN (stale KEYFOUNDKEYFOUND.txt) FOUND — DO NOT SHARE — DO NOT PUBLISH"
      echo "date utc: $(date -u +%FT%H:%M:%SZ)"
      echo "method: reverse BSGS (KeyHunt), sealed by stale-hit guard"
      echo "private key hex: $STALE_KEY"
    } > private/FOUND-PRIVATE-DO-NOT-SHARE.txt
    chmod 600 private/FOUND-PRIVATE-DO-NOT-SHARE.txt
    rm -f KEYFOUNDKEYFOUND.txt
    echo "SOLVED — stale hit sealed — tell Nee privately in chat. Key is ONLY in private/FOUND-PRIVATE-DO-NOT-SHARE.txt"
    exit 0
  fi
fi

for N in $PUZZLES; do
  case "$N" in
    140) BITS=140;;
    145) BITS=145;;
    150) BITS=150;;
    155) BITS=155;;
    160) BITS=160;;
    *) echo "unknown puzzle $N, skipping"; continue;;
  esac
  # Draw the next fresh subrange from the coverage queue (alternating
  # low/high ends; ledger data/coverage-ledger.json via coverage.py).
  # Only a slice that runs to completion ("End", exit 0) is recorded as
  # covered; a timeout/kill returns the subrange to the queue uncounted.
  read -r SR_START SR_END SR_LABEL SR_SIZE <<< "$(python3 coverage.py next "$N")"
  if [ "$SR_START" = "EXHAUSTED" ]; then
    echo "Puzzle #$N: queued range exhausted, skipping."
    continue
  fi
  echo "=== Puzzle #$N ($BITS-bit), queued subrange $SR_START:$SR_END ($SR_LABEL end, $SR_SIZE keys), ${SECS}s ==="
  echo "$(date -u +%FT%H:%M:%SZ) puzzle $N assigned subrange $SR_START:$SR_END $SR_LABEL-end $SR_SIZE keys" >> logs/public-progress.log
  echo "pubkey: $(cat data/pubkey/$N.txt)"
  TMP=$(mktemp)
  timeout "$SECS" "$KEYHUNT" -m bsgs -f "data/pubkey/$N.txt" -r "$SR_START:$SR_END" -B sequential -n 268435456 -t 4 -s 30 -q > "$TMP" 2>&1
  EXIT=$?
  # KeyHunt 0.2.230519 reports a hit as "Thread Key found privkey <hex>"
  # (verified 2026-12-17 with a known test key) and also writes plaintext
  # KEYFOUNDKEYFOUND.txt in the cwd. The old grep for "Hit!|Private Key:"
  # matched NEITHER, so a real hit would have been missed, left in
  # plaintext, and the slice re-queued. Check all three sources.
  KEY=""
  if grep -q "Key found privkey" "$TMP"; then
    KEY=$(awk '/Key found privkey/{print $NF; exit}' "$TMP")
  fi
  if [ -z "$KEY" ] && grep -q "Private Key:" "$TMP"; then
    KEY=$(grep "Private Key:" "$TMP" | head -1 | awk '{print $NF}')
  fi
  if [ -z "$KEY" ] && [ -f KEYFOUNDKEYFOUND.txt ]; then
    KEY=$(awk '/Key found privkey/{print $NF; exit}' KEYFOUNDKEYFOUND.txt)
  fi
  if [ -n "$KEY" ]; then
    echo "!!! HIT on puzzle $N — handling privately, NOT logging the key !!!"
    {
      echo "PUZZLE $N FOUND — DO NOT SHARE — DO NOT PUBLISH"
      echo "date utc: $(date -u +%FT%H:%M:%SZ)"
      echo "method: reverse BSGS (KeyHunt -B both)"
      echo "private key hex: $KEY"
    } > private/FOUND-PRIVATE-DO-NOT-SHARE.txt
    chmod 600 private/FOUND-PRIVATE-DO-NOT-SHARE.txt
    echo "$(date -u +%FT%H:%M:%SZ) SOLVED — puzzle $N, reverse BSGS" >> logs/public-solves.log
    rm -f "$TMP" KEYFOUNDKEYFOUND.txt
    echo "SOLVED — puzzle $N — tell Nee privately in chat. Key is ONLY in private/FOUND-PRIVATE-DO-NOT-SHARE.txt"
    exit 0
  fi
  # Safe stats only — no key material in the public log
  if [ "$EXIT" -eq 0 ] && grep -q "^End" "$TMP"; then
    python3 coverage.py complete "$N" "$SR_START" "$SR_END"
    echo "$(date -u +%FT%H:%M:%SZ) puzzle $N subrange $SR_START:$SR_END $SR_LABEL-end COMPLETED $SR_SIZE keys exit=$EXIT" >> logs/public-progress.log
    echo "Puzzle #$N: subrange completed and recorded in coverage ledger. exit=$EXIT"
  else
    python3 coverage.py interrupt "$N" "$SR_START" "$SR_END"
    echo "$(date -u +%FT%H:%M:%SZ) puzzle $N subrange $SR_START:$SR_END $SR_LABEL-end INTERRUPTED (returned to queue, uncounted) exit=$EXIT" >> logs/public-progress.log
    echo "Puzzle #$N: slice interrupted, subrange returned to queue uncounted. exit=$EXIT"
  fi
  rm -f "$TMP"
done
echo "Reverse scan slice done for: $PUZZLES"
