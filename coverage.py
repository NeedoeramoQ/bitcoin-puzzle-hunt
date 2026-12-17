#!/usr/bin/env python3
"""Coverage ledger + subrange queue for puzzles 140/145/150/155/160.

Each puzzle range is [2^(N-1), 2^N). Slices draw fresh subranges alternating
low/high ends. Only fully completed subranges count as covered; interrupted
slices return to the queue uncounted. Ledger: data/coverage-ledger.json
(atomic tmp+rename writes, survives reboots).

Usage:
  coverage.py next <puzzle>       draw next subrange, mark in-progress
                                  prints: <start_hex> <end_hex> <end> <size>
  coverage.py complete <puzzle> <start_hex> <end_hex>
  coverage.py interrupt <puzzle> <start_hex> <end_hex>
  coverage.py report              cumulative coverage per puzzle (human)
  coverage.py report-json
"""
import json, os, sys, tempfile
from datetime import datetime, timezone

HERE = os.path.dirname(os.path.abspath(__file__))
LEDGER = os.path.join(HERE, "data", "coverage-ledger.json")
PUZZLES = [140, 145, 150, 155, 160]
DEFAULT_SLICE_BITS = 41  # 2^41 keys/slice; calibrated 2026-12-15: 2^40 finished
# in 79.5s under full rig load, 2^42 did not finish in 280s; 2^41 ~= 160s < 300s slice


def now():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def fresh():
    led = {"version": 1, "created_utc": now(), "puzzles": {}}
    for n in PUZZLES:
        led["puzzles"][str(n)] = {
            "range_start": hex(1 << (n - 1)),
            "range_end": hex(1 << n),
            "slice_bits": DEFAULT_SLICE_BITS,
            "next_end": "low",
            "low_cursor": hex(1 << (n - 1)),   # next unsearched from low end
            "high_cursor": hex(1 << n),        # next unsearched from high end (exclusive top)
            "completed": [],                   # [{start,end,end_label,keys,completed_utc}]
            "in_progress": None,               # {start,end,end_label,started_utc}
            "interrupted_count": 0,
            "consecutive_interruptions": 0,
        }
    return led


def load():
    if os.path.exists(LEDGER):
        with open(LEDGER) as f:
            return json.load(f)
    return fresh()


def save(led):
    os.makedirs(os.path.dirname(LEDGER), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(LEDGER), suffix=".tmp")
    with os.fdopen(fd, "w") as f:
        json.dump(led, f, indent=2)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, LEDGER)


def cmd_next(n):
    led = load()
    p = led["puzzles"][str(n)]
    # A stale in-progress (reboot/kill) returns to queue uncounted.
    if p["in_progress"]:
        p["interrupted_count"] += 1
        p["consecutive_interruptions"] += 1
        p["in_progress"] = None
        maybe_shrink(p)
    size = 1 << p["slice_bits"]
    low, high = int(p["low_cursor"], 16), int(p["high_cursor"], 16)
    if high - low <= 0:
        print("EXHAUSTED")
        save(led)
        return
    end_label = p["next_end"]
    if end_label == "low":
        start, end = low, min(low + size, high)
    else:
        end, start = high, max(high - size, low)
    p["in_progress"] = {"start": hex(start), "end": hex(end),
                        "end_label": end_label, "started_utc": now()}
    save(led)
    print(f"{start:x} {end:x} {end_label} {end - start}")


def maybe_shrink(p):
    # Repeated interruptions: shrink slice so completion is achievable.
    if p["consecutive_interruptions"] >= 3 and p["slice_bits"] > 36:
        p["slice_bits"] -= 1
        p["consecutive_interruptions"] = 0
        p.setdefault("slice_adjustments", []).append(
            {"utc": now(), "new_slice_bits": p["slice_bits"],
             "reason": "3 consecutive interruptions"})


def _match(p, start_hex, end_hex):
    ip = p["in_progress"]
    return ip and int(ip["start"], 16) == int(start_hex, 16) \
        and int(ip["end"], 16) == int(end_hex, 16)


def cmd_complete(n, start_hex, end_hex):
    led = load()
    p = led["puzzles"][str(n)]
    if not _match(p, start_hex, end_hex):
        print("ERROR: no matching in-progress subrange", file=sys.stderr)
        sys.exit(1)
    start, end = int(start_hex, 16), int(end_hex, 16)
    if any(int(c["start"], 16) == start and int(c["end"], 16) == end
           for c in p["completed"]):
        print("ERROR: already recorded", file=sys.stderr)
        sys.exit(1)
    label = p["in_progress"]["end_label"]
    p["completed"].append({"start": hex(start), "end": hex(end),
                            "end_label": label, "keys": end - start,
                            "completed_utc": now()})
    if label == "low":
        p["low_cursor"] = hex(max(int(p["low_cursor"], 16), end))
    else:
        p["high_cursor"] = hex(min(int(p["high_cursor"], 16), start))
    p["next_end"] = "high" if label == "low" else "low"
    p["in_progress"] = None
    p["consecutive_interruptions"] = 0
    save(led)
    print(f"recorded puzzle {n} {label} subrange {start:x}:{end:x} "
          f"({end-start} keys), completed slices={len(p['completed'])}")


def cmd_interrupt(n, start_hex, end_hex):
    led = load()
    p = led["puzzles"][str(n)]
    if _match(p, start_hex, end_hex):
        p["in_progress"] = None
    p["interrupted_count"] += 1
    p["consecutive_interruptions"] += 1
    maybe_shrink(p)
    save(led)
    print(f"puzzle {n} subrange {start_hex}:{end_hex} interrupted, "
          f"returned to queue uncounted (slice_bits={p['slice_bits']})")


def summary(led):
    rows = []
    for n in PUZZLES:
        p = led["puzzles"][str(n)]
        total = (1 << n) - (1 << (n - 1))
        covered = sum(c["keys"] for c in p["completed"])
        rows.append({
            "puzzle": n,
            "completed_subranges": len(p["completed"]),
            "keys_covered": covered,
            "range_keys": total,
            "coverage_fraction": covered / total,
            "next_end": p["next_end"],
            "slice_bits": p["slice_bits"],
            "interrupted_count": p["interrupted_count"],
            "in_progress": p["in_progress"],
            "low_cursor": p["low_cursor"],
            "high_cursor": p["high_cursor"],
        })
    return rows


def cmd_report():
    led = load()
    print("Coverage ledger (completed subranges only; interrupted slices never count):")
    for r in summary(led):
        print(f"  Puzzle #{r['puzzle']}: {r['completed_subranges']} completed subrange(s), "
              f"{r['keys_covered']:,} keys covered of {r['range_keys']:.4g} "
              f"({r['coverage_fraction']:.3e} of range), next slice from {r['next_end']} end, "
              f"slice size 2^{r['slice_bits']} keys, interrupted {r['interrupted_count']}x")


if __name__ == "__main__":
    args = sys.argv[1:]
    if not args:
        print(__doc__); sys.exit(2)
    cmd = args[0]
    if cmd == "next":
        cmd_next(int(args[1]))
    elif cmd == "complete":
        cmd_complete(int(args[1]), args[2], args[3])
    elif cmd == "interrupt":
        cmd_interrupt(int(args[1]), args[2], args[3])
    elif cmd == "report":
        cmd_report()
    elif cmd == "report-json":
        print(json.dumps(summary(load()), indent=2))
    elif cmd == "init":
        if not os.path.exists(LEDGER):
            save(fresh()); print("ledger initialized")
        else:
            print("ledger already exists")
    else:
        print(__doc__); sys.exit(2)
