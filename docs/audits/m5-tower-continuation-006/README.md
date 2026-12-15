# M5-TOWER-CONTINUATION-006 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/m5-tower-continuation-006.md). This record
grants no merge, Ready status, publication or default change. Raw logs, per-interval traces
and evidence JSON are kept outside the checkout, in the investigator's WSL `tower-006/runs`
directory. The positive comparator used is #1038's audit, read from Git at
`origin/claude/fragment-continuity-005` (`d5d0b9ef8`). Its Tower and Recut statements
are the starting point below.

## Admission-review correction (2026-12-15, second pass)

**Review.** The independent review of `f0285768` (containing `e37351f6` on admitted `31eff9fb`)
reproduced two defects with Arrest on. Both its motion and acknowledgement calls returned
Accepted (complete roster serial 100):

1. **Follower overlap.** Two 3×3 Wood owners both moved +2 into a six-grain Wall-ended chain.
   Only the leader was rewound, leaving a one-cell rigid overlap.
2. **Capacity treated as support.** A 65-grain chain with a free tail closed only by the
   64-member cap (reason 7), yet was arrested.

The review also asked to:
- seed the compact frontier on installation, reuse and recut;
- fence mode changes during stepping, dispatch and Prepared;
- charge the skin and embed checks to bounded work;
- narrow the energy and worker claims.

The witness fixture `tower-review-f028/native/tests/test_object_shard_contact_arrest.inc`
(sha256 prefix `ba765c09b2987f79`) was read only. It was rebuilt unchanged in a scratch copy
against the corrected sources:

| Case | Outcome |
|---|---|
| Follower | `arrests=2`; final origins (29, 29) and (25, 29), no overlap; acknowledgement Accepted |
| 65-grain chain | refused with `contact_chain_destination_unavailable` (the fixture's old `Accepted` expectation now reports FAIL, as intended) |

### Corrections

- **Proven support.** An arrest is now allowed only with proven support (see the guide). These
  keep the explicit refusal:
  - capacity (7), reservation (5), an unmovable or stale claim (6);
  - soft matter (new reason 15), a reserved or ingress member destination (new 14);
  - an exhausted run (9) or short reach (11);
  - the three `contact_quantization_*` refusals, which no longer trigger an arrest.
- **Induced-overlap closure.** Exact oriented-rectangle depths are compared across every full
  and compact owner. An induced overlap cascades the arrest (at most 4 owners), otherwise the
  cohort refuses atomically before commit. The slack is 1/64 cell. The 1×10⁻⁹ first attempt
  cascaded on resting backend contact: the depth was 0.0505 at the rewound pose, against 0.0502
  submitted and 0.0502 previous. That hit the arrest limit at 8 segments, tick 96.
- **Compact frontier.** It is recorded at every prepared segment while arrest is on, and seeded
  on original and microfragment installation and on split children, and cleared on slot release.
  The segment readback no longer copies a stale completed transform into the previous frontier.
- **Fencing.** Mode changes are refused by:
  - the owner while `_stepping`, `_interval_dispatch`, or in the phases `prepared`,
    `dispatching` and `awaiting_native`;
  - native code in Prepared or Constraint, or during an internal operation.
- **Bounded work.** The skin sample and every embedded-shape test are charged to the probe budget
  (`contact_embed_probe_budget`); overlap work is charged to the same budget.
- **Opt-in reach and support for near-tangential directions.** These were added to keep
  continuation where support is proven:
  - a supported chain may use the law's 8-cell translation cap;
  - a direction that cannot separate even at that cap neither proves nor disproves support.

### Corrected Tower matrix

Candidate native `f8a3ecffc019a63f…`, run with `tools/m5_tower_continuation/run_matrix.py`:
3 concurrent processes on CPU sets 2-5, 6-9 and 10-11 (12-CPU host; the requested 10-13 lane resolves to 10-11), 360 intervals each.

| Segments | Jam | End tick | Refusal | Arrests (cascade / persistent) | Reorders, embed, skin | p50 / p95 / p99 / max ms | Final hash |
|---|---|---|---|---|---|---|---|
| 1 | Off | 83 | `claim_already_penetrated` | 0 | 0, 0, 0 | 4.5 / 6.8 / 9.8 / 9.8 | `7fe0bec97170` |
| 1 | Arrest | 83 | `contact_chain_destination_unavailable` (reservation) | 0 | 2, 2, 0 | 4.4 / 6.4 / 9.7 / 9.7 | `7fe0bec97170` |
| 1 | Bounce | 83 | same | 0 | 2, 2, 0 | 4.4 / 6.3 / 6.9 / 6.9 | `7fe0bec97170` |
| 2 | Off | 83 | `contact_sweep_budget` | 0 | 0, 0, 0 | 5.3 / 7.5 / 8.8 / 8.8 | `41cbdce8f5b1` |
| 2 | Arrest | 361 | — | 507 (1 / 498) | 2, 0, 0 | 7.4 / 10.2 / 11.1 / 14.7 | `e7633b3708f9` |
| 2 | Bounce | 361 | — | 8 (1 / 1) | 2, 1, 0 | 5.6 / 8.0 / 10.4 / 12.6 | `d3bdfd199b2f` |
| 4 | Off | 85 | `contact_chain_destination_unavailable` | 0 | 0, 0, 0 | 7.5 / 11.5 / 16.4 / 16.4 | `338f92fb5da9` |
| 4 | Arrest | 89 | `contact_quantization_adds_energy` | 1 | 1, 0, 0 | 7.5 / 12.0 / 14.7 / 14.7 | `8ed2ebb4f65d` |
| 4 | Bounce | 89 | same | 1 | 1, 0, 0 | 7.6 / 12.1 / 15.8 / 15.8 | `e38ef4f81694` |
| 8 | Off | 84 | `contact_chain_destination_unavailable` | 0 | 0, 0, 0 | 12.3 / 18.9 / 22.6 / 22.6 | `76b3bed79b44` |
| 8 | Arrest | 361 | — | 4,248 (0 / 4,227) | 1, 0, 4 | 22.0 / 26.5 / 30.1 / 48.0 | `fd7b8b385e99` |
| 8 | Bounce | 361 | — | 2,057 (0 / 2,045) | 1, 0, 0 | 19.0 / 22.5 / 24.5 / 31.3 | `b9a6e66d8360` |
| 16 | Off | 83 | `contact_chain_destination_unavailable` | 0 | 0, 0, 0 | 21.6 / 25.5 / 28.2 / 28.2 | `0b7a7b8c3ef4` |
| 16 | Arrest | 361 | — | 2,605 (0 / 2,598) | 2, 0, 0 | 24.6 / 37.3 / 42.1 / 53.3 | `775ab9654f6b` |
| 16 | Bounce | 361 | — | 119 (0 / 95) | 2, 0, 0 | 19.2 / 25.8 / 34.3 / 37.9 | `121f6dc0c41c` |

What these runs measured:
- **Reference hashes.** The Off hashes equal those of the committed base binary and of the
  locally built base (pre-correction reference table below).
- **Reference prefix.** Every opt-in run has the same World physical-state hash as Off at every
  interval before Off's hold.
- **Determinism.** 1 vs 4 workers, and a repeat 1-worker matrix, give identical per-interval
  World hash traces and final hashes for all 15 combinations.
- **Settlement.** For completed runs, the maximum full-body kinetic energy (translational plus
  rotational, Rapier bodies only) over the last 10 intervals is:
  - Arrest: 0.011, 0.040, 0.115 (2, 8, 16 segments);
  - Bounce: 1.836, 0.024, 0.153.
- **Unchanged by the correction.** The 8- and 16-segment hashes equal the pre-correction build's,
  so those runs never relied on a path the correction removed.

### Corrected tests (Linux, final sources)

| Suite | Result |
|---|---|
| Native `objectshard-test` | coordinator 563,783 checks, 0 failures; every other object-shard suite 0 failures |
| Native `objectshard-sanitize` (ASan, UBSan) | all object-shard suites, 0 failures (`san_rc=0`) |
| New native regressions (`test_object_shard_contact_arrest.inc`) | see the list below the table |
| Reviewer witness rebuilt unchanged | follower: 2 arrests, no overlap, acknowledgement Accepted; 65-grain chain: refused |
| 72 existing M5 GDScript suites + Timber/Acid 337, cumulative workbench, mechanical material, activation-sleep, owner playthrough (base vs candidate) | all pass. Check counts are identical except the scene gallery (+10 layout checks for the Jam response picker). `graphical_lifecycle` varies between runs on both trees (base 541/542, candidate 541/543 across four runs each), so it is timing-dependent, not a code difference. |
| `test_object_shard_m5_tower_jam_response.gd` | 31 checks, 0 failures |
| Recut (delays 1–600, Off and Arrest), Footing, Acid | both receipts committed in all 14 Recut runs; Footing and Acid hashes identical Off and Arrest (`8bdf10a51d74`, `176c26385324`) |
| Python `unittest`: native admission, compiled coverage, botanical optimisations, build custody, water fidelity | OK |
| `check_docs`, `check_m11_consistency`, `git diff --check`, retrieval (20 / 31 / 0.733; MT6-001…004 at rank 1) | pass. `check_repository` still reports native provenance drift until runtime publication. |

The new native regressions in `test_object_shard_contact_arrest.inc`:
- the follower cascade without overlap, including the repeat contact;
- a capacity-limited cascade with atomic rollback;
- proven support (65-grain free tail, reason 7; Sand blocker, reason 15);
- a compact-owner rewind;
- exact embed and skin thresholds with their budgets;
- the original packed-jam regression (restitution 0 and 0.5).

The Godot Tower regression checks:
- Off holds at tick 85 (4 segments) and 84 (8 segments);
- Arrest and Bounce at 8 segments complete 160 intervals, with the reference World hash at all
  83 pre-jam intervals, settled energy and determinism;
- the opt-in keeps its lattice refusal at 4 segments (tick 89);
- mode changes are refused in a prepared segment by both Godot and native code.

## Pre-correction evidence (build `98468514…`, superseded; retained)

Everything below this heading describes the first submission (`e37351f6`). Its opt-in completions at 1 and 4 segments depended on arrests the review showed to be unsafe.

### Identities

| Item | Value |
|---|---|
| Base | published combined `be51b82d939682c38842fb4282a94ace60223802` (#1037) |
| Committed base Linux native | `0b59843aab4fe53bd3da845ac84ec6554f9bfa287d5ed6ece4358a138cb2e2e3` (unchanged) |
| Locally built base native | `64d102cc5fecc1d2c04f1298247da2acaceee391470140801d3d99b6d5d5ffb4` (same toolchain as the candidate) |
| Candidate native (local, unpublished) | `9846851442daa3b46117afac352748bdb626d40a20d7506b2481ad8c151e25a1` |
| Rapier Linux library | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` (unchanged) |
| Godot | 4.7-stable official, Linux, headless |
| Host | WSL2 Ubuntu 24.04. `taskset` CPU subsets; at most three Godot processes at once; 900–1,200 s timeout per run; native build jobs 2 |

**Replay.** The replay is `test_owner_playthrough_m5.gd --case=tower`, as a generated copy.
The copy has these overrides: segment count, jam mode, worker count, and a route
perturbation. It records the refusal's motion diagnostic, an occupancy map and per-interval
timings: wall time, cumulative arrests, full-body kinetic energy and positions. The original
test is unchanged.

### Reference and first failing interval

| Segments | Hold tick | Predicate | Owner | Diagnosis |
|---|---|---|---|---|
| 1 | 83 | `claim_already_penetrated` | full body 2 | Grain (182,173) overlaps the starting pose by 0.192 px. It is in the proposed raster but not in the previously accepted occupancy. |
| 2 | 83 | `contact_sweep_budget` | full body 2, ω 12.2 rad/s | Gap 6.25×10⁻⁹ px at fraction 0.581 after 128 conservative-advancement steps (grazing). |
| 4 | 85 | `contact_chain_destination_unavailable` | compact slot 0, vy 146 px/s | Normal (−0.429, 0.903); maximum translation 2. Down: 3 grains, then foreign body. Left: 2 grains, then a reserved cell. |
| 8 | 84 | same | compact slot 0 | Down: 4 grains, then foreign body. Left: reserved. |
| 16 | 83 | same | compact slot 0 | Down: 5 grains, then foreign body. Left: reserved. |

Planning the blocked contact first (the bounded reorder) moved the 8- and 16-segment holds
to tick 85. There, both directions end at the foreign full body: a genuine packed dead end.

Reference equivalence (option Off): the committed base binary, the locally built base, and
the candidate with Off give identical final physical-state hashes at all five segment counts:

| Segments | 1 | 2 | 4 | 8 | 16 |
|---|---|---|---|---|---|
| Hash | `7fe0bec97170…` | `41cbdce8f5b1…` | `338f92fb5da9…` | `76b3bed79b44…` | `0b7a7b8c3ef4…` |

### Mechanisms uncovered while continuing (opt-in on)

Each mechanism was traced from its refusal, in order of appearance:

1. Packed jam → contact arrest.
2. Godot readback of a restored rotation basis differing by up to 3.6×10⁻⁶ → bounded 1×10⁻⁵
   comparison with an exact origin.
3. Native-tick grain wedged between two owners (`native_contact_incompatible_tie`, previously
   reported as `native_contact_identity_or_tied_boundary`) → grain arrest.
4. Push quantization adding energy → arrest.
5. A grain that started embedded → admission.
6. Grazing sweeps exhausting at gaps of 3.4×10⁻⁶ to 0.05 cell → extended advancement plus skin.
7. A second consecutive compact arrest targeting a stale transform → the adapter frontier is
   now updated on acknowledgement. This was a defect in this change, fixed.
8. Native-tick reciprocal impulse quantization (`native_contact_quantized_energy`) → absorb.
9. Velocity accumulating on a body held by repeated arrests (kinetic energy rising to 7.7×10⁵) →
   Coulomb friction, then full rest for persistent jams.

### Final matrix (candidate native `98468514…`, 360 continuation intervals)

| Mode | Segments | End tick | Arrests | Grain arrests | Reorders | Embed / skin admissions | Interval p50 / p95 / p99 / max (ms) | Final hash |
|---|---|---|---|---|---|---|---|---|
| Arrest | 1 | 361 | 561 | 10 | 4 | 7 / 0 | 6.10 / 7.81 / 9.13 / 9.61 | `2dd5e54a51a5…` |
| Arrest | 2 | 361 | 5 | 11 | 3 | 0 / 0 | 6.09 / 8.52 / 10.11 / 10.93 | `de129fec3742…` |
| Arrest | 4 | 361 | 1,258 | 10 | 1 | 2 / 0 | 12.60 / 16.02 / 18.08 / 25.59 | `8aa10b0ee94d…` |
| Arrest | 8 | 361 | 4,248 | 40 | 1 | 0 / 4 | 22.54 / 27.04 / 29.60 / 39.18 | `fd7b8b385e99…` |
| Arrest | 16 | 361 | 2,605 | 13 | 2 | 0 / 0 | 26.72 / 40.07 / 45.45 / 51.63 | `775ab9654f6b…` |
| Bounce | 1 | 361 | 263 | 1 | 2 | 16 / 1 | 5.79 / 7.49 / 8.73 / 8.96 | `1fd1eee8283f…` |
| Bounce | 2 | 361 | 19 | 12 | 2 | 1 / 0 | 5.81 / 8.21 / 10.79 / 12.61 | `0310cfb0cb73…` |
| Bounce | 4 | 361 | 2 | 5 | 1 | 0 / 0 | 8.02 / 10.52 / 13.02 / 15.73 | `a0fa048e2e28…` |
| Bounce | 8 | 361 | 2,057 | 12 | 1 | 0 / 0 | 19.53 / 22.11 / 26.38 / 27.48 | `b9a6e66d8360…` |
| Bounce | 16 | 361 | 119 | 8 | 2 | 0 / 0 | 19.20 / 25.58 / 34.91 / 36.35 | `121f6dc0c41c…` |

"Grain arrests" are the debris lane's tie arrests.

- **Settlement.** Full-body kinetic energy over the last 10 intervals is ≤ 0.15 in every run
  except Arrest at 1 segment, which is still oscillating (169 → 3,031 → 0.47).
- **Arrest cost.** Intervals that contain arrests cost, at p50:
  - Arrest 4: 13.1 vs 11.1 ms
  - Arrest 16: 38.0 vs 23.1 ms
  - Bounce 8: 19.8 vs 14.0 ms
  - Bounce 16: 29.7 vs 19.1 ms
- **Pre-jam prefix.** Positions, energies and arrests are identical to Off up to the first jam:
  82 intervals at 2 and 16 segments, 84 at 4 and 83 at 8. Prefix p50 is unchanged (for example
  7.55 vs 7.96 ms at 4 segments).
- **Determinism.** Repeat runs give identical hashes, and 4 native workers give the same hashes
  as 1. Checked: Arrest at 4 and 16 segments, Bounce at 8.

### Comparators and perturbations

- **Recut** (`--recut-delay` 1, 10, 30, 60, 120, 300, 600 at 4 segments, Off and Arrest): both
  receipts accepted, material committed, phase Complete, with no hold in all 14 runs.
- **Footing / Acid** (4 segments): complete without a hold. Off and Arrest give identical hashes
  (`8bdf10a51d74…`, `176c26385324…`) with 0 arrests.
- **Tower, releases swapped:** identical to the forward route, since both releases land at the
  same tick.
- **Tower with 20 intervals between releases:** no jam at any segment count. Off and Arrest give
  identical hashes (2: `63bcfa4c9066…`, 4: `70be46039cf8…`, 8: `de3046e02981…`,
  16: `e9dedbc2cb0b…`).

### Tests

| Suite | Base (built) | Candidate |
|---|---|---|
| Native `make objectshard-test` | coordinator 563,100 checks, 0 failures; all other object-shard suites 0 failures | coordinator **563,268**, 0 failures (new arrest regression); others identical |
| Native `make objectshard-sanitize` (ASan, UBSan) | — | all object-shard suites, 0 failures |
| 72 existing `test_object_shard_m5_*.gd` + Timber/Acid 337, cumulative workbench, mechanical material, activation-sleep, owner playthrough | all pass | all pass with identical check counts, except the scene gallery: 4,197 → 4,207. The extra checks are its on-screen layout checks for the new Jam response picker; all pass. |
| New `test_object_shard_m5_tower_jam_response.gd` | — | 20 checks, 0 failures |
| Python (`unittest`): native admission, compiled coverage, botanical optimisations, build custody, cumulative and development water fidelity | OK | OK |

The new tests cover:
- **Native arrest regression.** Default off. Invalid configurations are refused, and the
  reference refusal is kept. With arrest on: no relocation, an exact previous pose, an impulse,
  no energy gain, and material, claims and tick unchanged. An unrewound acknowledgement is
  refused. A persistent jam comes to full rest, and disabling restores the refusal.
- **Godot Tower regression.** Off holds at tick 85 with `contact_chain_destination_unavailable`.
  Arrest and Bounce complete 160 intervals, keep the reference prefix, settle, and are
  deterministic.

### Gaps

- Windows/MSVC native build, GUI or desktop runs, and hosted CI were not run. No binary is
  published.
- The gallery has no mirrored layout; mirrored scenes were not tested.
- Momentum is not conserved locally for arrests, grain arrests and absorbs; energy is never
  increased.

## Integrated Windows control

2026-12-15. Source f2c4f4c9bc924766bc190cb728d4a3cc9dce1f28 integrates 01b2ec6c
on 31eff9fb with the codex/admit-tower branch added to delivery controls. Native
[producer 49569922680](https://github.com/techrote/cybersand/actions/runs/49569922680)
supplied Windows 16895482898 and Linux 16895368304. Both archive digests and input custody
were verified before selection. Godot 4.7 stable Windows x86_64 headless console and Rapier
from the c8ea005c Windows delivery, fresh Git archive with the produced native DLL.
SHA-256 values in native, Rapier and console order:

- B6690C828F93F86B8C169A6153A597231FF80F71EC53F6608EB4BE0D8BA3032E
- 8643A3178A1EB6FF66E298F4792D6B0DB0811E0A7B5F6C4C277FC578B1BFFD22
- D8055FB8C7E7F5010D7439EC69BE051554055DAE55A265F8647BD7301C34161C

After headless editor import, the Tower jam response and Workbench repeat Split scripts
passed 31 and 552 checks respectively (no explicit local deadline). The only subsequent
gameplay script edit for this integration was tooltip guidance.

`python tools/m5_tower_continuation/run_matrix.py --godot <console> --out <fresh> --workers 1 4 --timeout 150`
ran 30 isolated processes. Repeated with `--workers 1 --segments 2 8 --jam 1 2`.
Final ticks on this cut route, with one-worker median and p99 interval time in ms for
the optional modes. These are sequential samples on a Ryzen 5 5600X, without graphical
frame costs. A hold truncates the sample and prevents an equal-duration cost comparison.

| Segments | Off | Arrest tick (median / p99) | Bounce tick (median / p99) |
|---|---:|---:|---:|
| 1 | 83 | 83 (5.36 / 9.22) | 83 (5.77 / 9.55) |
| 2 | 83 | 108 (6.12 / 10.40) | 361 (7.99 / 16.24) |
| 4 | 85 | 89 (9.98 / 20.26) | 89 (9.73 / 20.97) |
| 8 | 84 | 361 (27.32 / 30.82) | 361 (26.12 / 28.29) |
| 16 | 83 | 361 (29.16 / 50.95) | 361 (26.23 / 48.82) |

All 15 worker pairs agreed on recorded tick, World hash, arrest and sampled energy traces.
Two-segment Arrest reported `contact_chain_destination_unavailable` at 108 in all three Windows runs.
Eight-segment Arrest counted 4,249 arrests, one more than reported on Linux.
Cross-platform trajectory equivalence is unproven. Four segments retain the energy refusal.

Independent WSL GCC replay of the original review probes stopped both 3×3 bodies at
x=29 and 25 with y=29, acknowledgement accepted. The unsupported 65-grain line refused with
`contact_chain_destination_unavailable`. A fresh build of the stock coordinator test
(`make -j2 build/test_object_shard_coordinator`, then
`timeout 300 ./build/test_object_shard_coordinator`) passed 563,783 checks with
compiler warnings. These checks supplement the retained adverse record.
