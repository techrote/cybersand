# HYDROMECHANICS-003 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/pixelboats-hydromechanics-003.md). This
record grants no merge, Ready status, publication or default change. Raw per-run JSON
(per-tick rows) is kept outside the checkout, in the investigator's WSL `hydro-003/runs`
directory.

## Identities

| Item | Value |
|---|---|
| Base | admitted `31eff9fb5c7d815a0daf17fab2c69552552138ad` |
| Committed Linux native | `0b59843aab4fe53bd3da845ac84ec6554f9bfa287d5ed6ece4358a138cb2e2e3` |
| Local base rebuild | `64d102cc…` (same toolchain as the candidate) |
| Candidate native (local, unpublished, instrumentation only) | `7d6cdd0158380599…` |
| Rapier Linux | `e2be5d38…` (unchanged) |
| Godot | 4.7-stable official, Linux, headless |
| Host | WSL2 Ubuntu 24.04, 12 CPUs. At most three Godot processes, on CPU sets 2-5, 6-9 and 10-11. C: had 6–11 GB free throughout, so the footprint was kept to two worktrees. |

## Non-perturbation

- **Matched 300-tick runs, candidate vs committed base runtime:** Inlet Runner v1
  `9d9a8453ef408fad` and v2 `e12c595b9e3d65ea` are identical.
- **Both instrumented builds:** the two instrumented builds (`9ec8e229…`, then `7d6cdd01…`
  with the Water moment) gave identical hashes on all seven 1,200-tick baseline cases.
- **Against the prior published baseline:** Inlet Runner v1 reproduces HYDROMECHANICS-002's
  late heave 9.78, peak 17.18, pitch 0.360 and drift −42.1. v2 reproduces 7.72, 14.52, 0.148
  and +42.3.
- **Water quantity** was exact in every run.

## Baseline ledger (1,200 ticks, seed x=168, spray full, ordinary Wave Flow)

| Case | Relocated Water q | Lift / q | Refused targets | Spray launches | ΣW buoyancy | ΣW resistance | ΣW total | Late buoyancy work /s | Late relocation ΔPE /s | Spray energy Σ |
|---|---|---|---|---|---|---|---|---|---|---|
| Inlet Runner v1 | 5,765 | 3.25 | 32,458 | 7,989 | +2,374 | −25,757 | −19,072 | +2,186 | 3,840 | 229,010 |
| Inlet Runner v2 | 5,153 | 2.99 | 26,332 | 6,153 | +1,395 | −18,639 | −18,145 | +513 | 2,028 | 147,673 |
| Platform v1 | 5,456 | 4.45 | 51,542 | 17,567 | −9,962 | −45,887 | −51,349 | −2,025 | 3,431 | 637,063 |
| Platform v2 | 5,455 | 4.66 | 54,471 | 16,487 | −8,103 | −44,276 | −54,169 | −2,885 | 3,994 | 586,432 |
| Inlet Runner v1, Wave Hybrid | 4,932 | 2.28 | 20,729 | 4,229 | −12,016 | −14,895 | −23,615 | +4 | 1,985 | 95,808 |
| Dry hull (no Water contact) | 0 | — | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

Notes on the ledger:
- **Work proxy.** Work terms are impulse · midpoint velocity of the hull, using the summed
  response of the hull and its attached equipment.
- **Units.** ΔPE is ρ·g·Σ(q·lift), with ρ = 0.02 and g = 156. Spray energy is
  ρ·Σ(½·q·(60·v)²), with v in cells/tick.
- **Displacement reaction.** Applied and excluded displacement were both 0 in every run.

Stage medians per step (µs):

| Case | Total | Native tick | Coupling prepare | Rapier + controller | Apply | p99 total |
|---|---|---|---|---|---|---|
| Inlet Runner v1 | 8,952 | 6,798 | 195 | 629 | 629 | 14,910 |
| Platform v1 | 9,318 | 6,961 | 289 | 651 | 671 | 15,362 |
| Wave Hybrid | 14,464 | 12,166 | 176 | 647 | 740 | 23,266 |
| Dry | 8,076 | 6,409 | 123 | 541 | 436 | 10,217 |

Latency (cross-correlation over the last 240 ticks):

| Case | Relocation lift → buoyancy | Heave → buoyancy |
|---|---|---|
| Inlet Runner v1 | 37 ticks (r 0.75) | 9 ticks (r 0.79) |
| Inlet Runner v2 | 25 (0.64) | 6 (0.71) |
| Platform v1 | 38 (0.60) | 11 (0.72) |
| Platform v2 | 27 (0.61) | 7 (0.70) |
| Wave Hybrid | 22 (0.66) | 6 (0.80) |

v1 non-hydro impulse means: Inlet Runner (−21.8, +164.5)/s, platform (−12.0, +206.1)/s.
v2: (≈0, ≈0).

Stored-Water quantity is not closed against parcels: its range is 196–332 cells with a hull
and 63 in the dry basin. Basin Water ΔPE rates are therefore not used as a closed ledger.

## Matched matrix

There were 186 runs, each 1,200 ticks, with three start seeds (x = 166, 168, 170):
- arms: Off, calm 0.4, calm 0.6 and 0.8 (selected cases), exchange 0.5, calm 0.4 + exchange
  0.25;
- the full medians and ranges are in [matrix-medians.txt](matrix-medians.txt).

Input corrections during the matrix:
- **Bow-rise:** the first bow-rise and offset-cargo arms did not reach the controller. They
  were bit-identical to throttle and neutral, and were rerun after the correction.
- **Offset cargo:** uses ballast 1 with trim +0.8.

Headline medians (late heave / peak |vy| / drive distance):

| Case | Off | Calm 0.4 | Calm 0.8 | Exchange 0.5 | Calm 0.4 + exchange 0.25 |
|---|---|---|---|---|---|
| Inlet Runner v1 neutral | 10.82 / 20.05 | 2.04 / 4.81 | 1.73 / 3.13 | 5.43 / 10.84 | 1.67 / 3.89 |
| Inlet Runner v1 throttle | 9.99 / 20.89 / 72.4 | 2.42 / 4.76 / 80.9 | 1.65 / 3.04 / 91.6 | 3.23 / 7.81 / 88.3 | 1.47 / 2.91 / 94.9 |
| Platform v1 neutral | 10.38 / 17.51 | 2.93 / 5.97 | 2.66 / 4.25 | 4.71 / 12.10 | 3.24 / 6.50 |
| Platform v1 throttle | 9.96 / 18.42 / 92.5 | 3.14 / 6.50 / 101.5 | 1.45 / 3.84 / 112.3 | 6.98 / 13.75 / 92.9 | 1.85 / 4.48 / 111.9 |
| Inlet Runner v2 neutral | 7.72 / 18.15 | 2.65 / 5.70 | 1.65 / 5.42 | 4.90 / 10.57 | 2.11 / 3.96 |
| Inlet Runner v1, Wave Hybrid | 5.44 / 13.87 | 0.78 / 3.71 | — | 1.78 / 5.20 | 1.13 / 3.59 |
| Inlet Runner v1, loaded (1.6) | 13.85 / 15.97 | 3.56 / 4.20 | — | 3.56 / 6.66 | 2.58 / 3.14 |
| Inlet Runner v1, disturbance (600: +60 down) | 11.97 / 22.03 | 3.76 / 6.19 | — | 5.50 / 14.22 | 2.11 / 6.47 |

Step cost medians were 8.6–9.3 ms in every arm (Wave Hybrid about 14 ms), with p99
14.4–15.4 ms (one platform v2 exchange outlier at 35.4 ms).

**Rejected first exchange form (full relative velocity, Inlet Runner v1, single seed):**

| Exchange gain | Throttle distance (Off 72.4) | Top speed (Off 30.2) | Neutral drift (Off −42.1) |
|---|---|---|---|
| 0.25 | 54.6 | 22.0 | +9.5 |
| 0.5 | 56.4 | 20.7 | +108.6 |

## Tests

These were run on the committed base and on the candidate, with identical outcomes:
- `test_pixelboat_flotation_damping`
- `test_pixelboats_hydromechanics`
- `test_pixelboats_maritime_hydrodynamics`
- `test_pixelboats_hydro_geometry`
- `test_pixelboats_hydro_cavities`
- `test_owner_playthrough_flotation_readback`
- `test_owner_playthrough_flotation_ui`

The rejected exchange's unit contract (112 checks, passing on its patch) is in the retained
patch.

## Gaps

- Not run: Windows, GUI frame cost and hosted CI. No runtime is published.
- Not covered: the amphibious hull and Fast Lip.
- Basin Water energy is not closed against parcels.
