# TRACKED-GROUND-003 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/pixeltanks-tracked-ground-003.md). This
record grants no merge, Ready status, publication or default change. Raw traces are kept
outside the checkout, in the investigator's WSL `tracked-003/runs` directory.

## Identities

| Item | Value |
|---|---|
| Base | #1025 head `a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726`, tree `67d958b9c47ca6cece075af281172de5f9bdcb05` |
| Linux native runtime | `ec1e363b20fd59717c7d8d0c17031f8d9bded7a9d703336c2e34fd95d442bd50` (committed; unchanged, no native edits) |
| Godot | 4.7.stable.official.5b4e0cb0f (Linux, workflow-pinned zip) |
| Host | WSL2 Ubuntu 24.04, headless, one run at a time on CPUs 6–9 |

## Files

`route-summary.json` holds every route run: baseline, the superseded nominal-rest
iteration (A*/B1, retained as negative evidence), the reach sweep, alternating pairs, 4
workers and the Owner Workyard forward/reverse matrix. Each run lists its settings and
runtime.

## Route protocol

`route_observer.gd`, kept outside the repository, builds the ordinary PixelTanks runtime
with `runtime.configure` and steps it synchronously with `runtime.step(action, true)`.
It reads only `runtime.observation(false)`. It supplies no pose, force, terrain or cargo.
Granular Laboratory: brake 120, drive 0.65 for 1,140, brake 180. Owner Workyard: brake
60, drive 0.65 for 1,500, brake 60, drive −0.65 for 1,500, brake 60. The 1024 × 512
canvas is used in both. Track runs are switched on through `vehicle.set_approach_run`
after construction.

## Gates (candidate and base, headless)

| Test | Candidate | Base |
|---|---|---|
| `test_track_approach_runs.gd` (new) | 24 checks, 0 failures | — |
| `test_tracks`, `test_owner_contact_boundaries`, `test_owner_suspension_reach`, `test_owner_loaded_work`, `test_mechanogenesis_locomotion`, `test_mechanogenesis_traversal` | pass | pass |
| `test_runtime` | 190 checks, pass | 190, pass |
| `test_fleet` | 49 checks, pass | 49, pass |
| `test_owner_equipment_controls` (qualification args) | 208, 0 failures | 208, 0 |
| `test_owner_workshop_work` (qualification args) | 128 cells, 5,497 turns, 12/0 | identical |
| `test_terrain` | 123 checks, 1 failure | **same failure on base**: "ordinary Workbench does not silently enable experimental hydro" (pre-existing) |
| `test_workshop` | graphical-only. Headless it fails its display precondition and waits; stopped on both arms. | same |

Loaded work with runs on: the unchanged `test_owner_loaded_work` route, through a
diagnostic subclass that enables runs before the first turn, delivers 128 cells in 4,047
turns at peak pitch 0.140 rad with 0 failures. Off, it delivers 129 cells in 4,076 turns at
the same peak pitch.

## Unavailable

Graphical play, frame cost and screenshots; Windows; the sampled and linked-track
architectures (untouched); owner acceptance.
