# PR #800 delivery handover: Workbench admission performance (WB800-08A)

Dated handover, 30 November 2026. **Production optimisation is frozen at this
checkpoint.** This document is for Codex (integration, publication, CI) and for
later local sessions. It grants no merge, publication or acceptance.

## 1. Delivery checkpoint

| Item | Identity |
|---|---|
| PR | techrote/cybersand#800, Draft, branch `perf/workbench-native-admission-phases` |
| **Qualified application source** | `87fe0b7aa5d79bf5ed9c74c05d07816faf578bf1`: the last native, GDExtension or GDScript change |
| Later commits | Docs, tools and evidence only (`c162fbf14` WB800-06C record, then this handover); the application bytes equal `87fe0b7aa` |
| Base | `ac17b84c2`. `main` is at `2e8d81dd9` (+2 test-only commits, no #800 file touched) |
| Baseline for comparison | `68f08f8081c5d8ee31e494211605ad880e089813` (WB800-05) |
| Measured local runtimes (not CI custody) | B `36253ed7be0a4a92cf2392f8a733b2eb2c90aaa8e8a00a53a8e6567895d305e9`, C `54d7a9e152ac962cd8a42bf619bfb82e13b7839666907953743e15b754037f0d` |
| Committed runtimes on the branch | Stale for the changed native inputs (`check_repository.py` lists 26 rebuild entries): expected, blocking |

**Implementation scope.** All changes are exact: every receipt, policy identity,
physical hash and refusal is byte-identical.
- **Diagnostics.** Typed, token-bound phase marks in the `terrain_packet` and
  `physical_adopted` spawn rows; native preparation and commit clocks; retired-release
  sub-laps.
- **Construction.**
  - lazy retained capture;
  - 128-chunk / 4 ms frozen Workbench terrain budget;
  - SHA-NI SHA-256 with portable fallback;
  - payload-only builder capture and setup-hash reuse;
  - bulk `copy_stored_cells` with a streaming capture;
  - bit-scan collider tiles and candidate-hash reuse;
  - the converged Restore authored-run memo.
- **WB800-06A.** Exact zero-run FNV-1a physical fingerprint with all-zero Wave spans,
  plus a permanent per-byte oracle in the main, sanitizer, TSan and Wave native test
  builds and in the MSVC qualification.
- **WB800-06B.** The runtime-file evidence SHA-256 streams through native SHA-256, is
  read fresh on every call and keeps its schema. The MSVC source lists are fixed.
- **Hardening.** Boundary checks in `copy_stored_cells`, `copy_hard_surface_bits`,
  `bit_rows::position` and `Sha256::update`.
- **Protected sources.** `native/src/world.cpp` (6 reviewed steps),
  `world_pressure.inc` and `world_quantity.inc`, all recorded in
  `tools/material_catalogue/compatibility.py`.

**Performance (WB800-06C, owner machine, local DLLs, medians).**

| | B `68f08f808` | **C `87fe0b7aa`** |
|---|---:|---:|
| Mixed2048 Place/Reset/Restore admission, recording on / off | 557.7 / 551.9 ms | **414.0 / 424.7 ms** |
| Mixed2048 worst frame | ≈ 75 ms | **≈ 39 ms** |
| Wave512 admission, recording on / off | 204.4 / 186.4 ms | **162.2 / 135.4 ms** |

At the start of PR #800, Mixed2048 admission was 0.93–1.05 s. Draw-gap p50/p95,
post-admission tick rates and peak RSS are unchanged. The 250 ms objective is
**unmet**. Machine-readable results are in [`results-06c.json`](results-06c.json),
and identities in [`identities-06c.json`](identities-06c.json).

**Correctness evidence (local).**
- **Native:** 197 tests on WSL g++, ASan/UBSan, 32-bit Windows and MSVC. 40,019
  production hashes were oracle-checked, with 0 differences.
- **Godot:** 20 suites pass on the measured C DLL.
- **Digest witness:** 105/105 lines identical between the B and C DLLs
  ([`digest-witness-06c.txt`](digest-witness-06c.txt)).
- **Hosted:** the PressureFlow MSVC qualification passes after `8dee4e041`.

**Local versus CI custody.** Every physical number above comes from **local**
llvm-mingw DLLs with a local godot-cpp `04864a7d…` (CI uses `5310c2ed…`). They show
source-level performance and identity. They are **not** runtime custody,
publication, extracted-evaluator or owner acceptance evidence, and must never be
committed as published runtimes.

**Outstanding gates.**
1. Mainline convergence, with #797 as the provisional target; see §3.
2. A source-matched Windows and Linux runtime publication of the integrated native
   inputs, through the existing Codex pipeline.
3. Ready-for-review, then exact-head Documentation/provenance, full Native,
   GDExtension/Godot and applicable Water/scoped gates (Draft suppresses them).
4. Packaging and execution of the extracted Windows evaluator on the published
   runtime.
5. Owner physical acceptance of Mixed2048/Wave512 Place/Reset/Restore.
6. A merge with a **merge commit**. The `REVIEWED_TRANSITIONS` source commits must
   stay reachable from `main`, so squash or rebase breaks `compatibility.py`.

## 2. Reproducibility

The package is in [`tools/wb800_admission/`](../../../tools/wb800_admission/README.md):
- local runtime build;
- the B-C-C-B campaign runner;
- the reducer that writes `results-*.json`;
- the cross-runtime digest witness;
- the isolated hash benchmark.

The README gives exact commands for each step. The committed reducer re-derives the
06C tables exactly, and the committed witness runner reproduced
`IDENTICAL: 105 lines` with lines equal to `digest-witness-06c.txt`. Raw campaign
logs, profiles and DLLs are deliberately not committed.

## 3. Convergence

[ObjectShard #797 analysis](objectshard-797-convergence.md) covers the ten
overlapping files, one textual conflict (`commit_liquid_world`, keep both) and
eight semantic interactions. Of the latter, the decisive ones are:
- the linear `world.cpp` transition chain, which needs one merge transition;
- the shared need for a single new runtime publication;
- the shard-retirement versus retired-release ordering, which is compatible.

## 4. Remaining sequence

Each step is owned as stated. Codex owns publication and CI mechanics.
1. **Choose the landing order.**
   - If #797 lands first: when owner acceptance arrives, merge #797, then merge
     `main` into #800 with a merge commit. Resolve the one hunk, keep #797's
     `world.cpp` chain, and add one #800 merge transition plus its record.
   - If #800 lands first: #797 performs the symmetric reconciliation.
   - Either way, run the integrated regression set in the analysis document.
2. **Publish** source-matched runtimes for the integrated head using the existing
   publication workflow; do not hand-commit DLLs. Confirm `check_repository.py`
   passes at the exact head.
3. **Mark Ready and run CI.** Record the exact-head Documentation/provenance result
   and every applicable Native, GDExtension/Godot and scoped gate. Fix forward;
   never bypass the stale-runtime gate.
4. **Run the extracted Windows evaluator** on the published runtime: Workbench
   Mixed2048 and Wave512 Place/Reset/Restore. Optionally re-run
   `tools/wb800_admission/run_digest_witness.ps1` with the published runtime as
   candidate.
5. **Owner acceptance** on the physical machine. Merging, Ready and defaults stay
   owner actions.

## 5. Deferred follow-up work (not started)

| Priority | Opportunity | Measured cost (C, Mixed2048) | Plausible saving | Notes |
|---|---|---:|---:|---|
| 1 | **Bulk candidate cell install** in `PreparedWorldBuilder`: one chunk lookup per row run, mirroring `World::copy_stored_cells` | builder install 58 ms | 20–35 ms | Protected `world.cpp`/builder transition; receipts must stay byte-identical; reserve for its own focused mission |
| 2 | Fuse the candidate facts capture's non-hash traversals with input materialization | 41 + 31 ms | 15–30 ms | Identity-bearing capture code |
| 3 | Main terrain install pacing for the frozen prepared owner | 28.6 ms | 10–20 ms | Trades against the 39 ms worst frame |
| 4 | Remaining retained hash + commit guard | 40.8 ms | ≤ 40 ms | Only with proof that cheaper fences cover every World mutation; architectural |
| 5 | Retired-World release | 18.8 ms (World 17.7) | ≤ 18 ms | **Not recommended**: Windows heap release; any change would be an allocator strategy, not async destruction |

The 250 ms objective probably needs an architectural change, such as incremental
preparation from the retained World. That is a separate owner-level design decision.
