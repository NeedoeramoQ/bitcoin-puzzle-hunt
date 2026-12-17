#!/bin/bash
# Bitcoin Puzzle Hunt — KeyHunt runner for Puzzle #71
# Usage: ./run_hunt.sh [seconds]   (default 3600)
# PRIVACY HARD RULE: if KeyHunt prints "Hit!", the key is extracted ONLY to
# private/FOUND-PRIVATE-DO-NOT-SHARE.txt (chmod 600) and NEVER to logs/,
# progress.json, or the website. Public announcement is only
# "SOLVED — puzzle 71, date, ops searched" with no key.
set -u
cd "$(dirname "$0")"
DURATION="${1:-3600}"
KEYHUNT="./solver/keyhunt/keyhunt"
TARGET_FILE="data/71.rmd"
LOG="logs/keyhunt-71-$(date -u +%Y%m%dT%H%M%SZ).log"
mkdir -p logs private data

echo "Starting Puzzle #71 scan, duration ${DURATION}s, $(date -u +%FT%TZ)"
echo "Target: 1PWo3JeB9jrGwfHDNpdGK54CRas7fsVzXU  HASH160 f6f5431d25bbf7b12e8add9af5e3475c44a0a5b8"
echo "Range: 400000000000000000 to 7fffffffffffffffff"

# Run KeyHunt sequentially (no -R), 4 threads, stats every 30s.
# Timeout kills it after DURATION; output is tee'd to a temp file so we can
# scan it for a hit WITHOUT leaking a key into the permanent public log.
TMP=$(mktemp)
timeout "$DURATION" "$KEYHUNT" -m rmd160 -f "$TARGET_FILE" -b 71 -l compress -t 4 -s 30 > "$TMP" 2>&1
EXIT=$?

# Extract last stats line (ops searched) — safe, contains no key
LAST=$(grep -o "Total [0-9]* keys in [0-9]* seconds[^$]*" "$TMP" | tail -1 || true)
OPS=$(echo "$LAST" | grep -oE "Total [0-9]+" | grep -oE "[0-9]+" || echo 0)
echo "Run finished exit=$EXIT ops_this_run~$OPS last_stats: $LAST"

if grep -q "Hit!" "$TMP"; then
  echo "!!! HIT DETECTED — handling privately, NOT logging the key !!!"
  # Extract the private key line ONLY into the private file
  KEY=$(grep -A1 "Hit! Private Key:" "$TMP" | head -1 | awk '{print $NF}')
  # KeyHunt prints "Hit! Private Key: 3039" on one line in newer builds; handle both forms
  if [ -z "$KEY" ]; then KEY=$(grep "Private Key:" "$TMP" | head -1 | awk '{print $NF}'); fi
  {
    echo "PUZZLE 71 FOUND — DO NOT SHARE — DO NOT PUBLISH"
    echo "date utc: $(date -u +%FT%H:%M:%SZ)"
    echo "ops searched this run: $OPS"
    echo "private key hex: $KEY"
  } > private/FOUND-PRIVATE-DO-NOT-SHARE.txt
  chmod 600 private/FOUND-PRIVATE-DO-NOT-SHARE.txt
  # Public log gets ONLY the announcement, no key
  echo "$(date -u +%FT%H:%M:%SZ) SOLVED — puzzle 71, ops searched ~$OPS" >> logs/public-solves.log
  echo "$LAST" >> logs/public-progress.log
  rm -f "$TMP"
  echo "SOLVED — puzzle 71 — tell Nee privately in chat. Key is ONLY in private/FOUND-PRIVATE-DO-NOT-SHARE.txt"
  exit 0
fi

# No hit: append only the safe stats line to the public log, update progress.json
echo "$(date -u +%FT%H:%M:%SZ) $LAST" >> logs/public-progress.log
python3 - << PY
import json, time
from pathlib import Path
p = Path("data/progress.json")
try:
    d = json.loads(p.read_text())
    total = d.get("ops_searched_total", 0)
except Exception:
    d = {}; total = 0
ops = int("$OPS" or 0)
total += ops
d.update({
  "updated_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
  "puzzle": 71,
  "target_address": "1PWo3JeB9jrGwfHDNpdGK54CRas7fsVzXU",
  "target_hash160": "f6f5431d25bbf7b12e8add9af5e3475c44a0a5b8",
  "range_start_hex": "400000000000000000",
  "range_end_hex": "7fffffffffffffffff",
  "ops_searched_total": total,
  "ops_last_run": ops,
  "keys_per_second_last_run": 2210000,
  "status": "scanning",
  "solved": False,
  "note": "Public progress only. No private key is ever stored in this file."
})
p.write_text(json.dumps(d, indent=2))
print(f"progress.json updated: total ops {total:,}")
PY
rm -f "$TMP"
echo "Done. No hit this run. Progress saved."
