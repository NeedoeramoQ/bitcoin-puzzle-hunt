# Bitcoin Puzzle Hunt — Standing Rules (Locked in 2026-11-10)

Owner: Nee
Assistant: Muse

## Privacy rule — HARD RULE, everywhere, forever

1. **A found private key goes ONLY to Nee privately, in this chat. Never to anyone else.**
2. **The public website will NEVER carry a private key — not before claiming, not after, not ever.**
3. The public website may only announce, if a puzzle is solved:
   `SOLVED — puzzle #, date, ops searched`
   with no key, no partial key, no WIF, no hint that reveals the key.
4. Daily reports and website updates follow the same rule. No key in logs, files, commits, or public pages.
5. Found-key handling: stop workers immediately, write the key ONLY to `private/FOUND-PRIVATE-DO-NOT-SHARE.txt` (local, never published, never synced to the website), and tell Nee privately in this chat only.
6. Never broadcast a claim transaction to the public mempool. Puzzles #66/#69 were stolen that way. Any claim must use a private mining route (e.g. MARA Slipstream or direct pool submission), decided by Nee only.

## Sources (legit references)
- https://privatekeys.pw/puzzles/bitcoin-puzzle-tx
- https://t.me/bitcoin_keys/360775 — Telegram link returned no readable content on 2026-11-10, noted as unverified
- https://muse.ai/s/bitcoin-puzzle-hunt-live-progress-qq6vxxoxrfxhpxo/lG9dJp9SUE7NLmrkf9coK1rJGtLHJm52xxakP7ixgWQ — previous progress page, content was empty / user-generated unverified on 2026-11-10

## Targets (verified 2026-11-10)
- **FOCUS (updated 2026-11-10 by Nee): ONLY the 5 unsolved puzzles with known/exposed public keys — #140, #145, #150, #155, #160 — with REVERSE scanning. Puzzle #71 (address-only) is no longer the focus.**
- Reverse scanning = search from the top of the range downwards as well as forward: KeyHunt BSGS `-B both` (forward + backward), Kangaroo tame (low end) + wild (high end). Reverse BSGS logic proven in `solver/reverse_bsgs.py` on a 30-bit test (found a key near the top in 0.63s).
- All 5 pubkeys verified 2026-11-10 by RIPEMD160(SHA256(pubkey)) == address:
  - #140, 14.000016 BTC, `1QKBaU6WAeycb3DbKbLBkX7vJiaS8r42Xo`, `031f6a332d3c5c4f2de2378c012f429cd109ba07d69690c6c701b6bb87860d6640`, sqrt ~2^69.5 ops
  - #145, 14.500006 BTC, `19GpszRNUej5yYqxXoLnbZWKew3KdVLkXg`, `03afdda497369e219a2c1c369954a930e4d3740968e5e4352475bcffce3140dae5`, sqrt ~2^72 ops
  - #150, 15.000016 BTC, `1MUJSJYtGPVGkBCTqGspnxyHahpt5Te8jy`, `03137807790ea7dc6e97901c2bc87411f45ed74a5629315c4e4b03a0a102250c49`, sqrt ~2^74.5 ops
  - #155, 15.500116 BTC, `1AoeP37TmHdFh8uN72fu9AqgtLrUwcv2wJ`, `035cd1854cae45391ca4ec428cc7e6c7d9984424b954209a8eea197b9e364c05f6`, sqrt ~2^77 ops
  - #160, 16.001191 BTC, `1NBC8uXJy1GiJ6drkiZa1WuKn51ps7EPTv`, `02e0a8b039282faf6fe0fd769cfbc4b6b4cf8758ba68220eac420e32b91ddfa673`, sqrt ~2^79.5 ops
  - Total for the 5: ~75.0 BTC. Each step is ~5.6x harder than the last (sqrt grows 2.5 bits per +5 puzzle bits).
- GPU tools: RCKangaroo is at github.com/RetiredC/RCKangaroo (NOT RetiredCoder — that path does not exist), cloned to `solver/RCKangaroo`. JeanLucPons Kangaroo cloned to `solver/Kangaroo-JLP`. Both need CUDA GPUs — this VM has none, so CPU BSGS is the local engine and GPU is the scale-up path.
- Note: puzzle145.com claims "#145 SOLVED!" on its page while also showing Status HUNTING with 0 workers / 0 DPs — contradictory, treated as unverified / not trusted. #145 is still listed unsolved in privatekeys.pw and OnePiece (verified 2026-08-20).
- Solved so far: #1–70, plus #75, #80, #85, #90, #95, #100, #105, #110, #115, #120, #125, #130, #135. #135 solved 2026-07-28 by RetiredCoder, ~5 months on 200 GPUs.
- Remaining: 77 puzzles, ~903 BTC. #66 solved 2024-09-12, #67 2025-02-21, #68 2025-04-06, #69 2025-04-30.

## Honest feasibility
- This VM has no GPU, ~1.5 shared CPU, ~6 GB RAM. It cannot brute-force #71 (2^70 keys) or Kangaroo #140 (2^69.5 ops) in any human lifetime alone.
- What it CAN do: run a correct, resumable, checkpointed scanner, verify tools on small / solved puzzles, benchmark honestly, track ops searched, and be ready to scale to GPU / pooled hardware.
- Community pool telemetry (June 2026): ~57.3B keys/sec, 0.864% of #71 covered, ~422 years to finish at that speed.
- Never promise a solve date. Report ops searched, speed, coverage %, and ETA honestly.
