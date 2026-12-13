---
title: WaveFlow hybrid hydrodynamics 004 — waterwall diagnosis and native-discharge candidate
status: Current
document-kind: audit
scope: Dated #1015 evidence for the opt-in hybrid Wave transport; Draft/HOLD, no default change, no owner acceptance implied
last-reviewed: 2026-12-13
related-documents: [../architecture/wave-flow-v1.md, ../operations/water-dynamics-evaluation.md, 2026-11-19-wave-water-face-004.md, wave-waterwall-002-2026-11-19/grid-comparison.md]
---

# WaveFlow hybrid hydrodynamics 004 (13 December 2026)

**Result.** One opt-in Wave law, [hybrid transport](../architecture/wave-flow-v1.md#hybrid-transport-experimental-1015),
removes the upstream waterwall on the measured ledges with **no parcels, sheet
shedding, full-face release or Ballistic Water**. It keeps Wave's contained waves
(stronger returning wave than Gameplay), drains a plughole at Gameplay speed and
equalises communicating vessels that Gameplay never equalises. It costs more per
tick than Gameplay while water is moving. Surface teeth on tall free-standing
bodies and a donor-cell-diffuse nappe remain. Owner acceptance is open.

## Identity

| Item | Value |
|---|---|
| Base | main `bd060b2c8da15a69c1f00b68fdb26e88c92591c5` |
| Branch | `claude/cybersand-water-physics-237c7c` |
| Checkpoints | `3f375eae9` (transport), `60d3b3368` (throughflow reconcile, deep flow, Workbench), `7bc3564ca`, `f72ea37e5` (Workbench pass-through) |
| Native/extension inputs of the DLL | identical to `f72ea37e5` (`git diff f72ea37e5 -- native/src native/include godot/native_extension godot/scripts` is empty) |
| Windows DLL | `cybersand_native.windows.x86_64.dll` SHA-256 `8e48b7d7eb443215d8777f7844aaee121762f796a5327a9d777192470d606b8b`, LLVM-MinGW 20260826 / Clang 23.1.0, local `rebuild_and_test.sh` |
| Rapier (LFS) | `libgodot_rapier.windows.x86_64-pc-windows-msvc.dll` `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` |
| Evaluator ZIP | `CyberSand-WaveHybrid-1015-win64.zip` SHA-256 `a0e3b50b7a518755f777426dd6b77ad4a6a8b9e74ae65e7c2f6457ede3ff0956`, 100,747,261 bytes; Godot 4.7 exe `b2ca888d…a6bf8`. Locally assembled, **not** produced by the GitHub-hosted publication workflow |
| Machine | Windows 11, NVIDIA TITAN RTX via ANGLE/D3D11, 6 pool workers unless stated |

## First divergence: why the waterwall stands

Native dumps of mass and retained flux at the brink of a 96-deep, 316-wide reservoir
(`wave_hybrid lip`, Gameplay Wave with supplementary releases off, tick 300):

1. **Bulk velocity cap (established).** Every face in the top 32 rows carried
   exactly 64 units per round, the `deep_draw` limit; Fast Lip's faces sit at 127,
   the two-face donor bound. Rows below the responding band carry nothing. The
   flux is clipped, not driven by head, so the surface stays flat up to the
   brink: there is no drawdown because velocity cannot respond to the slope.
2. **Curtain choke (established).** The brink face carried 31–32 units per round
   because the falling cells beside it held about 190 units: half the free room.
   Falling Water drops a constant `fall` cells per round with no sideways speed,
   so the curtain stays one to four cells wide against the wall and fills up.
3. Upstream supply (32 rows × 64) and brink capacity (about 70 rows × 32) were
   almost equal, so fixing either alone does little. This matched the drain rate
   (8 cells per round).

**Shark-climbers (established on the Gameplay ledge).** Space-time profiles of
the surface minus its 9-column mean show 4–6-column ripples that start at the
brink and travel upstream at roughly 0.1–0.2 columns per tick
([image](waveflow-hybrid-004-2026-12-13/shark-climbers-spacetime-gameplay.png)).
Raising the feed cap doubles their amplitude. In the first hybrid prototype,
with face velocity uncapped, the same mode grew into 40-cell spikes migrating
upstream about one column per tick. They are a grid-scale instability of fast,
clipped surface flow, linked to the bulk cap rather than independent of it.

**Fully inertial Water (IN).** IN drains a deep ledge by eroding a roughly 45°
corner and throwing whole cells outward with retained velocity, so its lip
looks natural and its curtain leaves the wall. It has no pressure: the reservoir
behind the corner does not flow (86% remained after 1,500 ticks), a raised block
in a closed tank never moves, and vessels never communicate. Its lip advantage
is shape and outward momentum, not throughput.

**PressureFlow bulk + inertia.** Fastest native discharge on the deep ledge
(half in 290 ticks without pour) because falling runs keep their velocity and
gain gravity, transfers are accepted as an incompressible chain, and its
sideways cap is six cells per tick. Its closed tank never settles (1.0–1.7-cell
probe swings persist): the twitching the owner reported.

## Candidate

See the [architecture section](../architecture/wave-flow-v1.md#hybrid-transport-experimental-1015)
for the law. In order of discovery:

| Step | Effect on the deep ledge (half-drain ticks) |
|---|---|
| Gameplay, releases off | 950 |
| Falling velocity + brink carry only | 990 (curtain detaches; bulk still capped) |
| + one-sided allocation, coast 255 | 820 (now curtain-room limited) |
| + full receiver room | 560, but shark-climbers grow into spikes |
| + flux smoothing 64, coast 128 | 480, serration back near Gameplay |
| + receiver reconcile with tight throughflow credit | 520; drain geyser and brink jets removed |
| + deep flow 4 (final) | 430 |

**Rejected or negative (kept as evidence):**

- Falling Water injecting into full resting Water (overfill carried up as spikes).
- Shared receiver room whenever the far neighbour is wet (halves nappe throughput).
- Surface convergence cap alone, and a cap on all unsealed cells (vessels stop
  communicating: 151.9 cells difference after 1,500 ticks).
- Deep convergence cap 16–64 with deep flow: does not remove the surface teeth
  and slows or stops vessels. Left at 65535.
- Credit for a receiver's full nominal outflow: overfill under a throttled
  curtain became vertical jets at the brinks of the owner canvas.

## Matched native results

`native/bench/wave_hybrid.cpp`, 6 workers. Half-drain is ticks for the Water
above the ledge (or above the drain floor) to halve after the gate opens;
`-1` means not within the run. Tank envelope is the far-probe height range in
ticks 300–400 / 1,100–1,200 (crest arrival, returning wave).

| Law | Deep ledge | Shallow ledge | Plughole | Tank envelope | Vessels diff / equal tick | Ledge ms/tick | Tank ms/tick |
|---|---:|---:|---:|---|---|---:|---:|
| Raw Wave | -1 | -1 | -1 | 0.00 / 0.00 | 124.8 / never | 1.16 | 0.79 |
| Gameplay Wave | 880 | 550 | 530 | 6.83 / 2.49 | 30.2 / never | 2.44 | 1.62 |
| Gameplay, releases off | 950 | 580 | 510 | 6.77 / 2.38 | 61.2 / never | 2.17 | 1.65 |
| Fast Lip | 410 | 360 | 390 | 0.27 / 0.07 | 0.06 / 640 | 3.69 | 2.87 |
| Fast Lip, releases off | 570 | 390 | 340 | 0.23 / 0.08 | 0.02 / 640 | 3.24 | 2.52 |
| IN Water | -1 | -1 | -1 | 0.00 / 0.00 | 160 / never | 2.12 | asleep |
| PF bulk + inertia (pour 8) | 200 | 370 | 550 | 0.67 / 1.17 | -0.05 / 700 | 4.25 | 3.19 |
| PF bulk + inertia, no pour | 290 | 360 | 660 | 1.00 / 1.21 | -0.17 / 710 | 4.04 | 3.15 |
| PF reference, gas off | -1 | -1 | -1 | 0.00 / 0.00 | 55.5 / never | 6.00 | 3.52 |
| **Wave Hybrid** | **430** | **460** | **660** | **6.78 / 4.84** | **11.5 / 960** | 4.14 | 2.27 |

Fast Lip's coast 256 flattens the contained wave (0.27 then 0.07 cells); the
hybrid keeps the Gameplay crest and returns a stronger reflection. All laws
conserve exactly (zero ledger drift) and the level surface over a ramp stays
perfectly still for every law. Wedge-release serration is worse for the hybrid
(0.48 cells RMS vs 0.17–0.28 for Gameplay).

**Owner canvas** `water-silly-adv2` (1280×1024, upper half 115,001 cells; ms are
two repeated runs):

| Law | Half drained | Left at 1,200 ticks | Median ms/tick |
|---|---:|---:|---|
| Gameplay Wave | not by 1,200 | 56% | 7.07, 7.09 |
| Gameplay, releases off | not by 1,200 | 56% | 6.48, 6.52 |
| Fast Lip | 500 | 8% | 10.94, 11.20 |
| Fast Lip, releases off | 580 | 20% | 9.63, 9.83 |
| PF bulk + inertia | 660 | 26% | 15.66, 15.50 |
| PF bulk, no pour | 650 | 31% | 13.93, 14.11 |
| **Wave Hybrid** | **470** | **5%** | 11.36, 11.42 |

Water Lab `lip-006` (bench reproduction, 600 ticks): Hybrid half-drains at 380,
Fast Lip 430 (8,058 parcels), PF bulk no pour 520, Gameplay not by 600.

Cost: on the sloshing tank the hybrid costs 2.27 ms per tick against 1.65 for
Gameplay with releases off (+38%); the reconcile row skip removed about half of
the fourth pass's cost. On the draining ledge the column pass (more falling
Water, more solved chunks) and the reconcile pass make up the difference. On the
owner canvas it matches Fast Lip's cost and is about 27% cheaper than PF bulk.
Performance work remains open: the column pass dominates every Wave variant
(about 60%).

## Rendered evidence

The ordinary Workbench, real GPU, `test_water_dynamics_graphical.gd` with all 13
profiles passing on `lip-006`, `spillway-006` (240 ticks) and, from the extracted
evaluator ZIP, `reservoir-006` (120 ticks):

- [lip-006 at t+240](waveflow-hybrid-004-2026-12-13/workbench-lip-006-t240.png):
  Gameplay, Fast Lip, PF bulk + inertia, Hybrid.
- [spillway-006 at t+240](waveflow-hybrid-004-2026-12-13/workbench-spillway-006-t240.png).
- Native frames: [baseline ledge](waveflow-hybrid-004-2026-12-13/baseline-lip-native.png),
  [hybrid ledge and plughole](waveflow-hybrid-004-2026-12-13/hybrid-lip-plughole-native.png),
  [hybrid on the owner canvas](waveflow-hybrid-004-2026-12-13/hybrid-owner-canvas-native.png).

The owner saw an earlier hybrid plughole (with a drain fountain) and judged it
"cool and exciting" compared with Gameplay's drain. The fountain was later
traced to overfill carried up a throttled run and removed; splash and spray at
the outlet remain.

## Remaining deficiencies

- On `lip-006` at t+240 the Workbench capture shows a steep face at the brink and
  a jagged reservoir surface. Deep cells beside the brink hold 300–344-unit
  overfill under deep flow, and the excess rises as teeth.
- The hybrid's dam-break front is slower to reach the lip than Gameplay's thrown
  spray (about 60 ticks on `lip-006`), so early frames look like a wall.
- Falling Water moves sideways by donor-cell transport, so a nappe smears into
  spray rather than staying a coherent sheet.
- Trapped-gas compartments: **not started** in this campaign. #975 remains HOLD.
- Hybrid Worlds refuse CYPS6 continuation (format 0).

## Tests and reproduction

```sh
make wave-hybrid-test          # 5 contract tests: conservation, 1/2/4/6 workers, edits, paused region, refusals
make wave-flow-test            # 34/34 unchanged
make wave-hybrid-bench
build/wave_hybrid lip variant=hyb ticks=1500 every=10
build/wave_hybrid canvas variant=hyb ticks=1200 open=-1 file=native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt
```

`test_wave_spill` fails three pinned checks on unmodified main `bd060b2c8` and on
this branch identically; they are pre-existing. Godot:
`tests/pixeltanks/test_cumulative_water_configuration.gd` passes (13 profiles,
Rapier-coupled tanks). Sanitizer, Linux and hosted CI gates have not run.
