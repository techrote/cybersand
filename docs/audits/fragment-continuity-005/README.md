# FRAGMENT-CONTINUITY-005 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/fragment-continuity-005.md). This
record grants no merge, Ready status, publication or default change. Raw logs are
kept outside the checkout, in the investigator's WSL `continuity-005/runs`
directory. The owner's witness directory
`CyberSand-Assessments/Consolidation-001/assists-wake-060036` was read only and left
unchanged.

## Identities

| Item | Value |
|---|---|
| Base | admitted main `17aa60ac769669b5faf667de286cc1232e271702`, tree `a2170ef82d2ff76decb2b42f8eab312ce482e749` |
| Owner witness script | `godot/tests/repeat_split.gd`, sha256 `78023f78e325e23e25828a452509d058bd863e6eb301fbc856f085d0de896d09` (run unchanged, copied as `owner_repeat_split.gd`) |
| Owner witness log | `repeat_split.log`, sha256 `949762a031bdb0ff97145f2f0af514f36d942bce6aaaf0dd83bd66966b812943`; Windows native `b6d87525ccdfdb62d6314c3b76607480747fac2cc82e0176130557551a0b30cc` |
| Linux native runtime | `61ecbc46845e439a0feb4f62ed257810a926c7d8b3e6b711c06975ad8cb721cf` (committed; unchanged) |
| Rapier Linux library | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` (committed; unchanged) |
| Godot | 4.7-stable official, Linux, headless |
| Host | WSL2 Ubuntu 24.04; `taskset` CPU subsets; at most three Godot processes at once; 900 s timeout per run |

## Reproduction (base)

The owner script ran unchanged and gave rc 1 in 12 s, with 1,939 checks and 2
failures ("accepted split must commit at least one cell"). Values: body 1, width 34.
Attempt 1: accepted, 8 cells, mass 256 → 128. Attempts 2 and 3: accepted, 0 cells,
mass 128. All three reasons were `material_population_current`. This is identical to
the Windows log.

Geometry dump (generated copy of the owner script with a roles-grid printer): after
attempt 1, the parent's carrier stays 34 × 10, with structural cells in columns
1–16 and rows 1–8. Column 17 (`width / 2`) holds no structural cell. Attempts 2 and
3 iterate that empty column, erase nothing, then synchronise (1.4 ms each).

## Candidate

The same generated route was run with 7 attempts and 120 follow-on intervals in
three modes:

| Mode | Committed per attempt | Final | 120 intervals |
|---|---|---|---|
| rest (owner selection) | 8, 8, 8, 4, 4, 2 | `material_split_too_small` | no fault; median 14.4 ms, max 28.5 ms; 10 bodies; total mass 1,355 |
| moving (Pulse before each Split; vy −15 → −107 px/s) | 8, 8, 8, 4, 4, 2 | `material_split_too_small` | no fault; median 15.2 ms, max 24.9 ms |
| cycle (next body each attempt) | body 1: 8; body 5 (242 wide, ground contact): 5; bodies 7, 14 (1 cell): refused; body 16: 8; body 17: 5; body 18: 7 (row) | — | no fault; median 18.0 ms, max 32.7 ms; 14 bodies |

Each accepted Split costs 9.9–26.8 ms; the rest-mode sequence above is 19.2, 19.0,
20.2, 12.7, 13.3 and 9.9 ms. A refusal costs 0.5–0.7 ms. Every accepted Split
reported `split_outcome` `separated` and a new body ID.

An early diagnostic variant stepped with `bench.step_once` after Pulse. That stalled
the harness: Structures owns the interval and Pulse already advances one. This was
a harness error, not a game stall, and that variant was discarded.

## Related tests (Linux, same runtime)

| Test | Base | Candidate |
|---|---|---|
| `test_workbench_mechanical_repeat_split` (new) | does not load (`_split_plan` absent) | 552 checks, 0 failures |
| owner `repeat_split.gd` | 1,939 checks, 2 failures | 1,939 checks, 0 failures |
| `test_workbench_mechanical_material` | 439 / 0 | 439 / 0 |
| `test_workbench_mechanical_biology_capacity` | 24,389 / 0 | 24,389 / 0 |
| `test_workbench_mechanical_biology_return` | 27,069 / 0 | 27,069 / 0 |
| `test_cumulative_mechanical_workbench` | 124 / 0 | 124 / 0 |
| `test_timber_acid_fragment_contact` | 1,936 / 0 | 1,936 / 0 |
| `test_material_activation_sleep_contact` | 26,784 / 0 | 26,784 / 0 |
| `test_workbench_mechanical_material_ecosystem` | 392 / 0 | 392 / 0 |
| `test_workbench_mechanical_retirement` | 45 / 0 | 45 / 0 |
| `test_cumulative_mechanical_gallery` | 1,368 / 0 | 1,368 / 0 |
| `test_object_shard_m5_recut_gallery` | 35 / 0 | 35 / 0 |
| `test_object_shard_m5_compact_recut` | 5,051 / 0 | 5,051 / 0 |

In the new regression, 16 × 4 Wood slabs (floating, floor-resting after 76
intervals, and pulsed) each commit 4, 4, 4 and 2 cells. Each then refuses
`material_split_too_small`, with physical hash and tick unchanged.

## Fragmentation Tower (base, unchanged by this work)

`test_owner_playthrough_m5.gd --case=tower` (generated copy with a segment override
and a material dump around the refusal source):

| Segments | Hold tick | Predicate | Body |
|---|---|---|---|
| 1 | 83 | `claim_already_penetrated` | 2, vx 20, vy −8 |
| 2 | 83 | `contact_sweep_budget` | 2, ω 12.2 rad/s |
| 4 | 85 | `contact_chain_destination_unavailable` (999 probes, 2 planned relocations, source 182,170) | 0, vy 146 |
| 8 | 84 | `contact_chain_destination_unavailable` | 0, vy 145 |
| 16 | 83 | `contact_chain_destination_unavailable` | 0, vy 149 |

Intervals before the hold tick complete. At the 4-segment hold, the cells around
the source are only Empty and masonry (ID 43). The falling compact body's swept
contact reaches protected debris, and the bounded chain search (≤ 8 cells, 64 links)
finds no free terminal run. This is native motion custody, independent of the
Workbench Split.

## M5 recut (base)

`--case=recut` with `--recut-delay` 1, 10, 30, 60, 120, 300 and 600 completed
without a hold every time. Both recut receipts were accepted with
`material_committed` true, phase Complete. The string
`micro_split_actual_contact_free_source_required` occurs nowhere in the main
source.

## Checks

`check_docs.py`, `check_repository.py` and `check_m11_consistency.py` report no
errors. `git diff --check` is clean. The retrieval evaluation is unchanged against
the base: 33 questions, hit@1 20, hit@k 31, MRR 0.7333. Q32 misses on the base too.
The FRAGMENT-CONTINUITY-005 questions rank 1, 2 and 1.

## Gaps

* Windows was not rerun. The owner's Windows log matches the Linux base values
  exactly.
* No GUI run; status-line text is checked through the controller's `bench.message`.
* No hosted CI dispatch.


## Independent Windows follow-up

On 15 December 2026, Windows 11, Godot 4.7 Compatibility, TITAN RTX,
source d5d0b9ef8a57585e1b27d79670ce74518a87e4d5 with matching LFS
native b6d87525 and Rapier 8643a317. The headless script
`res://tests/test_workbench_mechanical_repeat_split.gd` passed 552 checks.
The original diagnostic at interval 480 changed from 8,0,0 committed cells
on the #1033 delivery to 8,8,8. No fixture timeout override.

Desktop `--workbench` → Structures / Mechanics → Timber and Acid →
Load scene with Structures off → enable → Play with one worker and four
segments → pause at interval 740 → Inspect first body → Split selected.
Six clicks reduced body 1 from 256 structural cells to 128, 64, 32,
16, 8 and 4. Click seven refused with guidance to erase single cells.
The selected body stayed at four cells and geometry revision 41 after
resuming through interval 1204. This verifies the ordinary selected-body
path only. Fragmentation Tower and the Recut Workshop remain separate.

The combined candidate registers codex/admit-split for the existing
manual upstream qualification workflows under their existing restrictions.
