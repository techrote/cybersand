# M5-TOWER-CONTINUATION-006 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/m5-tower-continuation-006.md). This record
grants no merge, Ready status, publication or default change. Raw logs, per-interval traces
and evidence JSON are kept outside the checkout, in the investigator's WSL `tower-006/runs`
directory. The positive comparator used is #1038's audit, read from Git at
`origin/claude/fragment-continuity-005` (`d5d0b9ef8`). Its Tower and Recut statements
are the starting point below.

## Identities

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

## Reference and first failing interval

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

## Mechanisms uncovered while continuing (opt-in on)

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

## Final matrix (candidate native `98468514…`, 360 continuation intervals)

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

## Comparators and perturbations

- **Recut** (`--recut-delay` 1, 10, 30, 60, 120, 300, 600 at 4 segments, Off and Arrest): both
  receipts accepted, material committed, phase Complete, with no hold in all 14 runs.
- **Footing / Acid** (4 segments): complete without a hold. Off and Arrest give identical hashes
  (`8bdf10a51d74…`, `176c26385324…`) with 0 arrests.
- **Tower, releases swapped:** identical to the forward route, since both releases land at the
  same tick.
- **Tower with 20 intervals between releases:** no jam at any segment count. Off and Arrest give
  identical hashes (2: `63bcfa4c9066…`, 4: `70be46039cf8…`, 8: `de3046e02981…`,
  16: `e9dedbc2cb0b…`).

## Tests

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

## Gaps

- Windows/MSVC native build, GUI or desktop runs, and hosted CI were not run. No binary is
  published.
- The gallery has no mirrored layout; mirrored scenes were not tested.
- Momentum is not conserved locally for arrests, grain arrests and absorbs; energy is never
  increased.
