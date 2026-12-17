# Bitcoin Puzzle Hunt — Nee / Muse

Primary: Puzzle #71 (7.10 BTC, address-only, brute force)
Secondary: Puzzle #140 (14.0 BTC, public key exposed, Kangaroo/BSGS)

## Tools built (2026-11-10)
- `solver/keyhunt/keyhunt` — KeyHunt 0.2.230519, built from source with gcc -Ofast, verified end-to-end: it found test key 0x3039 in range 1..32767, matching HASH160 1520f087720e1811802ded9bc38018da99111f90.
- `solver/hunt.py` — Python checker (coincurve), self-test passes, ~29,747 keys/s. Use for verification, not main search.
- `run_hunt.sh [seconds]` — KeyHunt runner, checkpointed via stats, privacy-safe hit handling.
- `data/71.rmd` — target HASH160 for #71. `data/140.txt` — pubkey for #140, BSGS table builds OK.
- `data/puzzles.json`, `data/progress.json` — public progress, no keys ever.

## Benchmarks (this VM, no GPU)
- KeyHunt, 4 threads: ~2,210,000 keys/s
- KeyHunt, 2 threads: ~1,520,000 keys/s
- Python coincurve: ~29,747 keys/s
- At 2.21M keys/s, Puzzle #71 (1.18e21 keys) = ~17 million years alone. Community pool at ~57.3B keys/s = ~422 years. No honest ETA for a solve — this is a lottery ticket with a real, running scanner.

## Privacy rule
See RULES.md — found key goes ONLY to Nee privately in chat. Public site never carries a key, ever. Only "SOLVED — puzzle #, date, ops searched".

## Run it
```
./run_hunt.sh 3600
python3 solver/hunt.py self-test
```
