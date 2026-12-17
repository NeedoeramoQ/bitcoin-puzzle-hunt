# Scanner optimization audit — 2026-12-17 08:27–08:36 WIB

Real classical scanner only. Slice size locked 2^41, solo, targets/privacy unchanged.

## Measured losses
- Inter-cycle idle: watchdog `sleep 60` after every 5-puzzle cycle. Slice avg 126.0s (median 124.5, n=808 completed in log tail), cycle ~630s scan + 60s idle = ~8.7% wall-time loss. Inter-puzzle gap 0–1s (fine). Last old-code gap verified 01:34:43Z→01:35:44Z = 61s.
- CPU contention (20s /proc sample, before): nfsw 37.6%, chrome 21.3%, keyhunt 14.3% (incl. benchmark), npm 14.3%, hatch 5.7%; total 0.96 cores of 1.5 quota. Load avg 11.79→15.42, 4 vCPU visible, 1.5 shared CPU quota. All processes nice 0.
- Memory: 7,147/7,997 MB used, 850 MB available, swap 478 MB used — chrome-driven; keyhunt RSS only ~9.5 MB, nfsw ~1.7 MB.
- Log I/O: negligible (reverse log 853K, public-progress 12M append-only), except keyhunt thread-spam to TMP per giant-step chunk (2.1 MB in one benchmark log) — suppressed with -q.
- Reboot downtime: gaps >30s = 182/838 in log tail, 35,708s total gap vs 101,848s scan — reboot/restart recovery is the largest loss, outside scanner scripts (30-min watchdog-check cron + main-chat restart).

## Benchmark (non-puzzle test range, generator pubkey, nice 19)
- Range 2^35, -t 4: -n 16,777,216 → 7.86s/7.11s; -n 67,108,864 → 5.12s/2.63s; -n 268,435,456 → 3.00s/6.65s; -n 1,073,741,824 → 2.09s/5.66s. Larger -n looks faster but very noisy under live load.
- NOT deployed: known-key hit test (privkey 1, range 0:2^32) found no Hit at current -n either (edge case), so hit-detection at larger -n is unvalidated. Needs proper known-key validation at realistic offset before any change.
- Benchmarks stopped early: they slowed live slice #155/#160 (204s/259s vs 126s avg; both still COMPLETED under 300s cap).

## Changes applied (atomic tmp+rename; running bash kept old inode)
1. `watchdog.sh`: cycle-ran returns rc3 → immediate next cycle, no 60s idle; external-scan-alive still sleeps 60; FOUND still rc2/stop. Takes effect at next watchdog restart (reboot or main-chat restart in the 60s gap — background restart die-fast rule means NOT restarted from subagent).
2. `run_reverse.sh`: keyhunt `-q` added (same -n 16777216 -t 4, range, targets). Live from 01:35:44Z cycle, keyhunt 78.1% CPU at 11s (was ~40%).
3. `run-nfsw.sh`: `nice -n 10 ./nfsw ...` (future restarts); live nfsw reniced 0→10.
4. `~/workspace/scripts/restart-all.sh`: captcha machine `nice -n 5` (exec, anchored pgrep unchanged).
5. Live: chrome processes reniced 0→5. KeyHunt cannot be raised: renice -5 permission denied (no CAP_SYS_NICE), so gain is via demoting competitors. After sample: keyhunt 27.7% share, nfsw 35.4%, chrome 14.5% (confounded by benchmark removal + npm install).

## Verification
- bash -n OK all 4 scripts. Anchored processes alive: watchdog loop, keyhunt #140 -q, nfsw.
- Ledger: 816 completed subranges total (#140 170, #145 167, #150 164, #155 160, #160 155), 0 overlaps, slice_bits 41 all, no FOUND/HIT files.
- Expected gain once watchdog restarts: +~8.7% cycles/day from gap removal, plus priority share shift toward KeyHunt.

## Options needing Nee decision (not done)
- Validate + raise -n (67M/268M): potential ~30–50% slice speedup, unproven under load, hit-detection must be proven first.
- Demote nfsw further (+19) or pause nfsw: KeyHunt is the 5-puzzle focus; nfsw covers all 77 at ~0.2–0.9 Mkeys/s. Killing it frees ~35% CPU share.
- -t thread tuning: -t 4 on 1.5 shared CPU; test showed -t4 > -t1, noisy vs -t2. Keep 4.
