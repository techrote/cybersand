# TRACKED-GROUND-002 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/pixeltanks-tracked-ground-002.md). This
record grants no merge, Ready status, publication or default change. Raw traces are kept
outside the checkout, in the investigator's WSL `tracked-002/runs` directory.

## Identities

| Item | Value |
|---|---|
| Base | #1033 `639534a29a1b676f4e016c15cf17098c2556405f`, with #1030 `c2cfa764a478ec2487f0e2781d4459c83ea56010` merged (`d766ec5c497ff4f2cf51c991445901716a03aa8e`; one retrieval-corpus conflict kept both entries) |
| Linux native runtime | `61ecbc46845e439a0feb4f62ed257810a926c7d8b3e6b711c06975ad8cb721cf` (committed at the base; unchanged) |
| Rapier Linux | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` (unchanged) |
| Godot | 4.7-stable official Linux, headless |
| Host | WSL2 Ubuntu 24.04; observer runs pinned to CPU sets 6–8 and 9–11 (two at a time); tests on CPUs 2–5 |

## Route protocol

A diagnostic observer, kept outside the repository, builds the ordinary runtime
(`runtime.configure`). It steps the runtime with `runtime.step(action, true)` and reads
only observations. Before the first turn it may:
- paint a fixture into the native canvas with `diagnostic_fill_rect`;
- set a run, terrain mode or traction control;
- switch runs on at a chosen tick.

It also records:
- **run contacts:** soil class and whether each lies inside the hull;
- **terrain:** load forwarded or unforwarded to terrain, and the native terramechanics
  receipts (sinkage, moved cells);
- **drive and suspension:** a motor-work bound, chassis energy, rejected-normal and
  saturated-suspension counts;
- **cost:** step costs.

The programs, fixtures and modes are listed in `route-summary.json`.

## Files

`route-summary.json` contains:
- **`baseline_merged_1030`:** the reproduced bypass.
- **`first_coupled_without_tc`:** the first coupled runs.
- **`ablation_temporary_build`:** support multiplier only, fusion only, rigid-only; the
  switches are removed from the final source.
- **`activation_energy`:** runs switched on mid-route, with and without the engagement
  ramp.
- **`routes_final`:** Granular and Owner Workyard, four machines × modes.
- **`fixture_matrix_final`:** 100 runs.
- **`fixture_matrix_first_pass`:** 60 runs, kept as evidence.

## Adverse and superseded results kept

- **First fixture pass:** suppressed every steep native face, concrete risers included,
  through a soil-classification bug.
- **Second pass:** let runs press on 6-cell concrete risers. Scout fell from 514 to 178
  on steps and Mammoth from 359 to 168.
- **Final rule:** risers bear no run load unless a probe shows a stepped slope.
- **Hard 45°:** Scout reached 436 in passes 1–2 only by climbing vertical pixel risers.
  The final result is 218. Mammoth overturns with runs on hard 45°; with them off it
  stalls upright at 203.
- **Rigid-only Mammoth on Granular:** in the first pass it stalled earlier than off
  (126 against 146).

## Gates (headless, candidate and base)

| Test | Candidate | Base |
|---|---|---|
| `test_track_runs_terrain.gd` (new) | 51 checks, 0 failures | — |
| `test_track_approach_runs.gd` (updated) | 28, 0 | 24, 0 (old expectations) |
| `test_tracks`, `test_owner_contact_boundaries`, `test_owner_suspension_reach`, `test_owner_loaded_work`, `test_mechanogenesis_locomotion`, `test_mechanogenesis_traversal`, `test_bearing_traffic_comparison`, `test_mechanogenesis_soil_mobility`, `test_engineering_work_cycles` | pass | pass |
| `test_runtime` | 190, pass | 190, pass |
| `test_fleet` | 49, pass | 49, pass |
| `test_owner_equipment_controls` (qualification args) | 208, 0 | 208, 0 |
| `test_owner_workshop_work` (qualification args) | 128 captured, 12/0 | identical |
| `test_terrain` | 123, 1 failure | **same failure on base** (pre-existing) |
| Loaded-work route with coupled runs (diagnostic subclass) | 129 cells, 4,054 turns, peak 0.140 rad; the same with traction control; 4,076 turns with traction control only | — |
| Parse check of the Workshop, vehicle, model and definition scripts | pass, both toggles present | — |

## Unavailable

- Graphical Workshop play, screenshots and render frame cost (`test_workshop` is
  graphical-only).
- Windows.
- Owner acceptance.
