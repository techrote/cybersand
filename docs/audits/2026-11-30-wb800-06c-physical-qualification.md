# WB800-06C: combined physical qualification of the fingerprint and evidence optimisations

Dated measurement record, 30 November 2026, Draft PR #800. It measures, end to end,
[WB800-06A](2026-11-30-world-physical-hash-zero-run-transition.md) (exact zero-run
physical fingerprint) and [WB800-06B](2026-11-30-wb800-06b-runtime-evidence-and-release.md)
(streamed runtime-file SHA-256 and release attribution) against the WB800-05 head.

No production source changed in this pass. Local DLLs only: this is not CI custody,
runtime publication or acceptance.

## Custody and method

| | B (baseline) | C (candidate) |
|---|---|---|
| Source commit | `68f08f8081c5d8ee31e494211605ad880e089813` (WB800-05) | `87fe0b7aa5d79bf5ed9c74c05d07816faf578bf1` (WB800-06B) |
| Staged source tree | `d03fb1e76bff…` | `ccc9e4e65089…` |
| Local DLL SHA-256 | `36253ed7be0a4a92cf2392f8a733b2eb2c90aaa8e8a00a53a8e6567895d305e9` | `54d7a9e152ac962cd8a42bf619bfb82e13b7839666907953743e15b754037f0d` |

Both arms share the following:

**Build.** Each DLL was built from `git archive` of its exact commit in WSL with the
same command (llvm-mingw clang 23.1, `-O3 -DNDEBUG`, local godot-cpp `04864a7d…`).
Neither DLL contains the oracle (no `CYBERSAND_PHYSICAL_HASH_ORACLE`; its abort
message is absent from both binaries).

**Fixed inputs.**
- Engine: Godot 4.7 stable, `b2ca888d5115a6ce…`.
- Rapier runtime: the committed LFS pointer.
- `main.gd`: `2df44f7fbf3226d1…`. No `godot/scripts` file differs between B and C.
- Witness, driver and fixtures: the committed `tools/pubpres_mainline/run_spawn.py`
  of `87fe0b7aa`, so the measurement procedure is identical for both arms. Only the
  runtime custody reader is replaced, by the local-DLL wrapper `run_spawn_local.py`.

Each arm staged its own detached checkout.

**Campaign.**
- **Order:** B1, C1, C2, B2, on 30 November 2026, 02:16–02:42.
- **Hardware:** Windows 11, Ryzen 5 5600X, TITAN RTX, graphical.
- **Coverage per arm:** Mixed2048 and Wave512, recording on and off, six cases
  each: two Places, two Resets, one Restore and the Place that follows it.
- **Outcome:** all 16 processes passed with `failures: []`.

Below, *B* is the median over B1 + B2 and *C* is the median over C1 + C2, each taken
across all 12 cases per scene and mode. Diagnostic phases come from recording-on.

## Owner-observed results

| Mixed2048 (ms, median [range]) | B | C | Change |
|---|---:|---:|---:|
| Owner admission, recording on | 557.7 [515–651] | **414.0** [344–510] | **−143.8** |
| Owner admission, recording off | 551.9 [514–673] | **424.7** [345–518] | **−127.2** |
| First coherent draw, on / off | 553.4 / 547.0 | 409.4 / 419.9 | −143.9 / −127.1 |
| Physics freeze (maximum physical gap), on | 583.2 | 439.1 | −144.1 |
| Worst draw frame, on / off | 74.7 / 74.2 | **39.0 / 39.5** | −35.7 / −34.7 |
| Draw gap p50 / p95 / p99, on | 16.7 / 18.6 / 23.0 | 16.7 / 18.6 / 22.4 | ≈ 0 |
| Main synchronous request, on | 15.6 | 16.5 | +0.9 (noise) |

| Wave512 (ms) | B | C | Change |
|---|---:|---:|---:|
| Owner admission, recording on / off | 204.4 / 186.4 | **162.2 / 135.4** | **−42.2 / −51.0** |
| First coherent draw, on / off | 202.2 / 184.5 | 159.5 / 134.1 | −42.7 / −50.5 |
| Draw gap p95, on / off | 18.3 / 17.9 | 18.3 / 18.0 | ≈ 0 |
| Worst draw frame, on / off | 21.3 / 18.9 | 23.8 / 19.5 | +2.5 / +0.6 (see noise) |

By case (Mixed2048, recording on, two arms each):

| Case | B | C | B worst frame | C worst frame |
|---|---|---|---|---|
| Place (first) | 628 / 591 | 510 / 377 | 73 / 80 | 56 / 37 |
| Reset | 564 / 515 | 344 / 360 | 76 / 73 | 36 / 30 |
| Reset (fire on) | 545 / 552 | 418 / 379 | 67 / 64 | 47 / 29 |
| Place (near material) | 648 / 533 | 437 / 444 | 78 / 66 | 43 / 39 |
| Restore | 581 / 537 | 431 / 437 | 79 / 76 | 49 / 49 |
| Place (after Restore) | 651 / 519 | 401 / 410 | 78 / 69 | 39 / 39 |

For Mixed2048, every C sample is faster than every B sample of the same case, with
recording on and off. For Wave512, the case medians improve in 11 of 12 case/mode
pairs. The exception is the fire-on Reset with recording off, where C is 163/195 ms
against B's 166/168 ms, within noise.

## Where the saving came from (recording on, medians)

| Mixed2048 phase (ms) | B | C | Change | Predicted |
|---|---:|---:|---:|---:|
| Candidate facts capture (contains one physical hash) | 78.9 | 40.9 | −38.0 | |
| Retained-World preparation hash | 60.8 | 21.5 | −39.3 | |
| Commit fingerprint guard | 59.2 | 19.3 | −39.9 | |
| **Fingerprint total (three hashes)** | | | **−117.2** | ≈ −120 |
| Host evidence, preparation turn | 26.7 | 9.1 | −17.6 | |
| Host evidence, commit turn | 26.9 | 9.0 | −17.9 | |
| **Evidence total (two observations)** | | | **−35.5** | −30 to −32 |
| Native preparation total | 294.0 | 216.0 | −77.9 | |
| Native commit total | 76.8 | 38.3 | −38.5 | |
| Commit turn (re-observation → first snapshot) | 122.2 | 64.4 | −57.8 | |
| Retired release | 17.6 | 18.8 | +1.2 (unchanged) | 0 |
| First snapshot | 15.1 | 14.2 | −0.9 | 0 |
| Builder / input / owner sample | 98.0 / 30.5 / 21.2 | 98.0 / 31.0 / 21.5 | ≈ 0 | 0 |

The fingerprint savings match the isolated benchmark: 57.6 → 18.0 ms per hash
predicted, 59–61 → 19–22 ms measured.

The evidence saving is slightly above prediction. In game the old observation cost
23–34 ms (prediction basis 21–24 ms), and the new one costs 8–14 ms, with the 5.5 ms
SHA stream plus extension-config and manifest reads.

The measured end-to-end Mixed2048 saving, 127–144 ms, is about 150 ms of phase saving
less noise; the two figures agree within the B arms' own spread (B1 and B2 differ by
up to 130 ms on a case).

**Wave512:**
- Fingerprints: −3.5, −3.3 and −2.9 ms.
- Evidence: −14.1 and −16.6 ms.
- Commit turn: −17.8 ms.
- Admission: −42 to −51 ms, against a prediction of about −45 ms.

**Nesting and tokens.** Every case's preparation and commit rows carry the same
`preparation_token_id`. On every C commit the four release sub-laps sum to no more
than `retired_release_duration_usec`, and the diagnostic overhead stays at 47 µs
(preparation) and 31 µs (commit).

**Post-admission witness.** The first three seconds after admission show no displaced
cost:

| Over the 3 s after admission | B | C |
|---|---:|---:|
| Mixed2048 physical steps/s, recording on | 30.9 | 32.1 |
| Mixed2048 native ticks/s, recording on | 13.7 | 13.5 |
| Wave512 physical steps/s, recording on | 54.8 | 53.6 |
| Wave512 native ticks/s, recording on | 27.6 | 29.5 |

All four C rates are within the B arms' spread.

**Memory: unchanged.**

| | B | C |
|---|---:|---:|
| Mixed2048 peak RSS (MB) | 869–883 | 870–903 |
| Mixed2048 maximum commit (MB) | 984–998 | 958–1018 |
| Mixed2048 late-run commit after the six admissions (MB) | 713–722 | 717–722 |
| Wave512 peak RSS (MB) | 742–749 | 747–750 |
| Wave512 late-run commit (MB) | 438–448 | 443–515 |

Final-sample RSS is not comparable (Windows trims the working set at exit).

**Noise and anomalies.**
- The B arms disagree with each other by up to 130 ms on single Mixed2048 cases. B1's
  first Place and B2's near-material Place are the slow outliers, with native
  preparation 308–344 ms.
- In Wave512 recording-on, C2's worst frames are 26–34 ms against about 20 ms in C1
  and both B arms. C1 shows no such rise, and the code changes touch no Main-thread
  path, so this reads as session noise.
- In Wave512, C's builder install is 12.9 ms against 10.0 in B, also within noise:
  the builder code is unchanged.

## Correctness against the measured runtimes

**Deterministic digest witness.** A scratch, uncommitted Godot script ran under both
measured DLLs. It prepared and committed three Workbench Worlds through the
production `prepare_liquid_world` / `commit_liquid_world` path, using the Mixed2048
stamps and the FreeMass reference definition:
- Mixed2048 with Wave Flow, then ticked 30;
- Mixed2048 without Wave, then ticked 20;
- a 512² Wave World, then ticked 60.

It printed every applied construction receipt field (non-scalars as SHA-256 of their
text) and the physical hash every 10 ticks. **All 105 lines are identical between B and
C.** These include, for Mixed2048 with Wave, `physical_state_hash=7e7ecf60b450f60b`
(version 6), `receipt_hash=58b8dabe…`, `policy_hash=4b7922ad…` and the hash after 30
ticks, `a51d13073edd2b25`. For Wave512 they include `626d307a70ac5498` and, after 60
ticks, `3875d2c3e9b5d863`.

**Regressions on the measured C DLL** (`54d7a9e1…`). These 20 Godot suites pass with 0
failures:
- runtime file observation (215 assertions);
- host evidence (58);
- prepared admission diagnostics (192);
- native SHA-256 paths (75);
- physical transaction (119);
- Workbench authoring patch (131) and host claims (109);
- prepared host (72) and owner observation (29);
- LCB pressure reference (1934), including default goldens and the physical-state hash;
- default demo preparation (167) and sampled preparation (71);
- LCB inertial adapter (10192), with CYPS continuation;
- liquid solver policy (642), with restore-hash continuation;
- rectangles memo (22);
- desktop default (86), tower (41) and water feel (76) hosts;
- failed World status (215);
- hard-surface incremental packet (477).

**Allowed versus prohibited differences.** The only intended difference between the
arms is runtime provenance:
- the native DLL SHA-256 and source commit in each witness `IDENTITY.json`;
- the host evidence `path_file.current_file_sha256`.

No physical identity differs: construction receipts, receipt and policy hashes,
physical hashes before and after ticks, refusal contracts (the transaction and host
suites), readiness, and the ownership tests.

## Residual costs after WB800-06 (C, Mixed2048, recording on, medians)

Owner admission is 414 ms. Between the first and last diagnostic mark, 356 ms is
attributed:

| Residual | ms | Notes |
|---|---:|---|
| Candidate construction: builder | 98 | install 58, capture 20, ledger 11, setup 7 |
| Candidate facts capture | 41 | about 20 for its physical hash; the rest is non-hash facts |
| Input (runs to cells) | 31 | |
| Candidate owner sample | 21.5 | |
| Retained preparation hash | 21.5 | |
| Main terrain install (values to ready) | 28.6 | frame-paced at 128 chunks / 4 ms |
| Commit guard | 19.3 | |
| Retired release | 18.8 | World 17.7, render exchange 1.0, Workbench 0.1, storage 0.0 |
| First snapshot | 14.2 | |
| Worker latch after request | 12.9 | |
| Main ready to worker ready seen | 10.8 | |
| Host evidence, two turns | 9.1 + 9.0 | |

Outside the marks: the Main request (~16 ms) and present/draw latency (~40 ms).

**Retired-World release: no further engineering recommended.**
- It is 18.8 ms, 4.5 % of admission, and 94 % of it is the old World itself. The render
  exchange is only 1.0 ms, which retires the WB800-05 inference that the ~25 MB
  exchange dominated.
- The same World is destroyed in 0.3–4.8 ms offline under glibc, so the in-game cost is
  Windows heap release of its large chunk and Wave-sidecar blocks.
- Deferring it whole moves the stall into the first ticks. Releasing it in bounded
  pieces needs new worker-owned lifetime, drain-on-stop and quit fences for at most
  about 18 ms.
- If it is ever revisited, the right lever is allocation strategy (pooled or reused
  chunk storage), not asynchronous destruction.

**Ranked remaining opportunities.**

| # | Opportunity | Measured cost | Plausible exact saving | Risk / complexity |
|---|---|---:|---:|---|
| 1 | Bulk candidate cell install in the builder (one chunk lookup per row run, like `copy_stored_cells`) | 58 | 20–35 | Medium: protected `world.cpp`/builder, reviewed transition, receipts must stay identical |
| 2 | Fuse the candidate facts capture's non-hash traversals and input materialization | 41 + 31 | 15–30 | Medium: receipt-capture code is identity-bearing |
| 3 | Main terrain install pacing (raise the frozen-owner budget) | 28.6 | 10–20 | Low code risk; trades against worst frame (now 39 ms) |
| 4 | Remaining fingerprints (retained preparation hash + guard) | 40.8 | up to ~40 | High: only with proof that fences cover every World mutation (architectural) |
| 5 | Retired release | 18.8 | ≤ 18 | High lifetime complexity for small gain; not recommended |
| 6 | First snapshot, latch, ready hand-off | 38 | small | Scheduling; low value per change |

## Recommendation: delivery preparation

The two WB800-06 optimisations are exact and measured, with no displaced costs, so
they are worth delivering now:
- **Mixed2048:** every Place, Reset and Restore went from about 0.55 s to about
  0.41–0.42 s. Since the start of PR #800 (0.93–1.05 s) the total reduction is about
  55–60 %, and the worst Mixed2048 frame is now about 39 ms.
- **Wave512:** about 0.19 s down to about 0.14–0.16 s.
- **Still unmet:** the 250 ms objective. The remaining cost is spread across
  candidate construction; no single exact item exceeds about 60 ms.

Recommended next step: delivery preparation for PR #800. That is source-matched
runtime publication through the normal pipeline, CI custody and the Ready
transition, which Codex owns. Item 1, an exact bulk candidate install, is the best
focused follow-up afterwards, as its own scope. Reaching 250 ms would need an
architectural change, such as incremental preparation from the retained World or
fence-proven guard removal; that is a separate design decision.

## Retained scratch evidence

The following are kept outside the repository in the session notes folder
`wb800-05-prototypes/wb800-06c/`:
- reductions `wb06c.py`, `wb06c_timeline.py`, `wb06c.txt` and `wb06c-reduced.json`;
- the digest witness and its B/C outputs;
- per-arm `IDENTITY.json`, `SUMMARY.json` and `REDUCED.json`.
