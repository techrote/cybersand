---
title: PRESSUREFLOW-PERFORMANCE-RENAISSANCE-001 — PressureFlow performance candidate
status: Planned
document-kind: evidence
scope: Draft/HOLD PressureFlow performance candidate on 2026-12-03 main; current-source bottleneck analysis, exact optimizations O1/O2/P2a, owner-directed approximate gas modes G2/G3/G4, optimization register with rejected experiments, local Windows/Linux qualification and gaps
canonical-for: []
last-reviewed: 2026-12-03
related-documents: [../architecture/pressure-optimization.md, ../architecture/pressure-flow-v1.md, ../reference/configuration-reference.md, 2026-11-06-workbench-pf-tick-cost.md, 2026-11-04-lcb201-pressure-idle-cost.md]
---

# PF renaissance 001 — PressureFlow performance candidate (Draft/HOLD)

## Disposition

Draft/HOLD branch `claude/pressureflow-performance-renaissance-001` from main
`7b991938a` (#845). No default physics changes, no runtime publication and no
merge. Exact changes keep the physical hash stream identical for the default
configuration. The approximate gas modes are opt-in and owner-directed
(2026-12-03: gas only needs rough trapped-air preservation; volumes above a
size may be treated as ~STP; open air need not be re-flooded every tick).
Owner physical acceptance and the ready-PR Native/GDExtension/Godot/
documentation gates remain required.

## Commits

| Commit | Kind | Change |
|---|---|---|
| `ffe827891` | bench | `native/bench/pf_renaissance_bench.cpp` and Godot-exported canvases (`native/bench/data/pf_renaissance`) |
| `e8e60a5f0` | exact | O2 inline hot cell-lookup path |
| `094b0e677` | exact | O1 head-repair budget 4 Mi → 2^28 cells (identity digests change) |
| `b2daf62bf` | exact | O1b execution v5 dense-repair rule (identity digests change again) |
| `233a652bb` | exact | P2a warm cache across fixed-point gas passes |
| `83dd1380f` | approximate, opt-in | G2 `pressure_gas_cadence` |
| `9b4e75390` | approximate, opt-in | G3 `pressure_gas_atmosphere_cells`, G4 `pressure_gas_atmosphere_recheck` |
| `c9a265a31` | wiring/tests | Workbench **Fast PF gas** (cadence 4, recheck 8), adapter options, native regression |
| `8fded24c6` | experimental | B1 Wave engine + PressureFlow air pockets |
| `f528e4190`, `8a20cf6dd` | experimental | B2 PressureFlow bulk transport, Workbench **PF bulk** |

## Method and identities

- Host: Windows 11, Ryzen 5 5600X (6C/12T), 6 native workers unless stated.
  The host was shared with other interactive work (browser, another session's
  builds), so single runs varied by up to ±10%; an identical-code A/A pair
  measured −9.6%…+0.4%. Decisions use same-host ABBA ordering at high process
  priority with medians of per-run means (n = 4 per arm) unless stated.
- Compiler: pinned LLVM-MinGW 20260826 / Clang 23.1.0, `-O3 -DNDEBUG`, no LTO
  (the shipped GDExtension flags). Profiles: Linux g++-13 `-O3 -g` under WSL2
  with an `ITIMER_PROF` sampler (gprofng under WSL2 under-sampled) and scratch
  stage timers that are not committed.
- Baseline binary: main `7b991938a` sources with the same bench driver built
  `-DPF_RENAISSANCE_BASELINE`. Candidate: branch sources at `c9a265a31`.
- Workloads: actual `my-canvas`, `bench-canvas`, `stress-canvas` (2048×1024)
  and `reservoir-lab` exported from `WorkbenchSetup.rectangles()` with headless
  Godot 4.7, plus synthetic reservoir, communicating vessels, deep column,
  rain and sealed rooms. Body masks are a scripted native approximation of
  eight barrels, not Rapier; this is not a graphical FPS measurement.
- Exactness: per-checkpoint physical hash plus gas digest stream; the gas
  ledger must close at every checkpoint.

## Bottleneck analysis (current main)

1. **Settled large Worlds ran reference preparation every tick.** A complete
   cached repair is estimated as dirty column cells plus the resident row
   closure (≈2× resident cells). Above 2048×1024 (C128) the warm-up estimate
   exceeded the 4 Mi `head_repair_cell_budget`; the tick fell back to
   reference, colded the cache, rebuilt the index and repeated forever. A
   settled 2048² reservoir cost 30–37 ms/tick, all in head preparation.
2. **Gas-off Workbench canvases are kernel-dominated.** stress-canvas at 6
   workers: kernel dispatch 12.7 ms, pressure preparation 4.7 ms, ballistic
   face release 0.8 ms, merges 0.4 ms (per tick). Worker scaling 1→6 is
   4.76× (93 → 19.6 ms); SMT beyond 6 adds nothing. ~2020 of 2048 columns are
   recomputed every tick because any Water change dirties its whole column.
3. **Gas-on cost is one serial flood fill.** stress-canvas C2048: of a
   12.1 ms gas pass, 9.7 ms is the serial seed/BFS loop (prefilter 1.2 ms and
   relabel 1.0 ms are already pooled). Per pass 3,207 fills cover 196 k cells,
   of which nine open-air regions explored to the 16,385-cell limit are ~75%.
4. **Moving bodies made settled gas-on water expensive.** Each mask edit forces
   a gas pass; every gas pass marked all columns dirty and reset all wake bits
   even when the pass changed nothing (1024² reservoir + 8 bodies: 26 ms).

## Results

Final matrix: main `7b991938a` vs branch `b2daf62bf` (Windows, 6 workers, ABBA
n = 4 per arm, medians of run means; native tick only, scripted masks). "Exact"
means the per-checkpoint physical hash + gas digest streams were identical.

| Workload | Baseline mean (p95) ms | Candidate mean (p95) ms | Change | Correctness |
|---|---:|---:|---:|---|
| Settled reservoir 2048², gas off | 28.14 (29.98) | 0.27 (0.34) | −99.0% | exact PASS |
| Reservoir 2048² + periodic barrier edits | 67.92 (104.9) | 59.00 (105.2) | −13.1% | exact PASS |
| Active communicating vessels 2048×1024 | 104.82 (118.5) | 99.24 (112.6) | −5.3% | exact PASS |
| Deep column 1024×8192 | 247.50 (336.6) | 220.95 (330.7) | −10.7% | exact PASS |
| stress-canvas, gas off | 26.48 (28.28) | 26.51 (28.62) | +0.1% (noise) | exact PASS |
| stress-canvas, moving region + bodies | 17.71 (20.70) | 17.12 (20.14) | −3.3% | exact PASS |
| bench-canvas, gas off | 8.35 (9.64) | 8.37 (9.56) | +0.3% (noise) | exact PASS |
| my-canvas + bodies + edits, gas off | 5.61 (6.94) | 5.29 (6.37) | −5.7% | exact PASS |
| stress-canvas C2048, gas on | 39.43 (43.49) | 39.02 (43.92) | −1.1% | exact PASS |
| my-canvas + bodies + edits, gas on | 8.85 (10.23) | 8.52 (9.71) | −3.7% | exact PASS |
| Reservoir 1024² + bodies, gas on | 14.70 (18.63) | 9.19 (13.56) | −37.5% | exact PASS |
| stress-canvas C2048, gas on, **Fast PF gas** | 41.89 (44.68) | 27.56 (32.43) | −34.2% | approximate (opt-in) |
| my-canvas + bodies + edits, **Fast PF gas** | 8.38 (10.16) | 5.62 (6.94) | −33.0% | approximate (opt-in) |
| Reservoir 1024² + bodies, **Fast PF gas** | 14.59 (18.46) | 4.13 (10.23) | −71.7% | approximate (opt-in) |
| Sealed rooms 1024² + bodies, **Fast PF gas** | 27.41 (31.03) | 10.08 (28.74) | −63.2% | approximate (opt-in) |

Solver-specific: O1/O1b, P2a and G2–G4. Shared infrastructure: O2 (every
material kernel and Wave use the inlined lookups; measured −2…−7% kernel time).
The host was busier during this matrix than during development runs, so
absolute times are higher than earlier single runs; the per-row ABBA pairs are
the comparison. Earlier development runs that showed O2 at −10.6% on
stress-canvas were not reproduced under ABBA bisection (stress neutral,
vessels −3.9%); the register uses the bisection figure.

Approximate gas behaviour (cadence 1 → 4, recheck 0 → 8; 600 ticks): the
reservoir-lab sealed tank keeps its 600-cell pocket; 64 sealed rooms keep all
compartments (~241 k cells); stress-canvas keeps comparable live pocket gas
while fewer transient splash bubbles become compartments (533 → 168–234). A
smaller atmosphere threshold (G3) alone treats pockets above it as open air
(stress-canvas pocket volume 9,979 → 7,756 cells at 2,048).

## Alternate performance-first solvers (owner request, 2026-12-03)

The owner asked for a fresh alternate implementation of the pressure system
that prioritizes performance. Context measurement (6 workers, single runs):
the existing bulk `wave_flow_v1` engine moves active Water 3–10× faster than
the per-cell PressureFlow kernel (vessels 86 → 13 ms, dam break 18.7 → 1.9 ms).

**B1 — Wave engine with PressureFlow air pockets** (`8fded24c6`). Works and is
fast (my-canvas 2.0 ms, stress-canvas 18.4 ms, vessels 16.8 ms, sealed rooms
8.6 ms with Fast PF gas) and keeps sealed pockets, but Wave responds to head
only in the top 32 rows of a stack: a diving bell under a deep pool fills to
9.4 k of 25.2 k cells exactly as plain Wave does (PressureFlow: 19.3 k with a
compressed 5.9 k-cell pocket). Retained as a native-only experiment.

**B2 — PressureFlow head field with bulk transport** (`f528e4190`,
`8a20cf6dd`). PressureFlow's heads, lids, gas gauges and overfill relay drive
a column/row strip-parallel conservative transport. Diving bell: 16.0 k cells
with a kept 5.5 k-cell pocket (gas off: 21.1 k; PressureFlow 24.3 k). Final
ABBA against exact PressureFlow in the same binary (n = 4, medians):

| Workload | PressureFlow mean (p95) ms | B2 mean (p95) ms | Change |
|---|---:|---:|---:|
| Communicating vessels 2048×1024 | 86.27 (104.3) | 48.79 (56.2) | −43.4% |
| Deep column 1024×8192 | 166.13 (232.2) | 65.54 (87.1) | −60.5% |
| Dam break 2048×1024 | 21.12 (31.2) | 10.83 (14.6) | −48.7% |
| Diving bell 512², gas on | 15.95 (19.0) | 8.82 (10.1) | −44.7% |
| my-canvas + bodies + edits, gas on | 8.70 (9.93) | 6.02 (6.86) | −30.7% |
| my-canvas, Fast PF gas | 3.98 (5.24) | 2.84 (3.64) | −28.6% |
| Reservoir 1024² + bodies, Fast PF gas | 3.27 (7.78) | 2.17 (4.62) | −33.8% |
| bench-canvas, gas off | 5.75 (6.79) | 5.50 (6.62) | −4.2% |
| stress-canvas, gas off | 19.03 (22.72) | 20.64 (25.82) | +8.4% |
| stress-canvas C2048, Fast PF gas | 20.84 (27.49) | 21.47 (27.37) | +3.0% |

(The first five rows come from the `f528e4190` run; the row-major column pass
in `8a20cf6dd` is hash-identical and re-measured vessels −42.6%, my-canvas
−30.7%, stress rows as listed.) B2 wins wherever Water dominates; on
stress-canvas, where Water is a small part of many materials, its separate
barriers and setup cost slightly more than the per-cell kernel's share.

B2 qualification: Water quantity conserved and ledger closed every tick,
1/4/6-worker hash equality, restore continuity (after fixing a solve-set
capacity defect that dropped neighbours in hash-map order), array stencil
equal to `pressure_lateral_gradient` on every cell, refusals; native suite
193/193; Godot pressure/Rapier/microscenario tests pass on DLL
`947c4bd18eb373a70b715abacfc898efef0b4130eab09f16baf58f48cbce2ce7`.
Not PressureFlow-exact: no diagonal falls, coherence countdown, Water-kernel
reactions or flow mixing; physical owner evaluation is required.

### B2 owner-feedback revision (2026-12-04, `9d8306e75`)

Owner Workbench evaluation of PF bulk on DLL `947c4bd1…`: water looked
porous and striped, with spikes and columns shooting up; pour-over-edge
behaviour was liked. The owner's scene (`setup-water-silly.json`, rasterized
to a 1024×512 bench canvas, kept out of the repository) reproduced it:

| Symptom | Cause | Fix |
|---|---|---|
| Porous / striped body | Gravity merged one cell pair per column per tick; fast lateral flux kept re-fragmenting, so 27% of interior cells held under half a cell (PF 0.2%) | Touching runs compact downward each tick (overfill first); PF diagonal falls for uncovered cells, and for covered cells into shallow notches (≤8 rows deep) |
| Spikes / exploding columns | Acceptance let every receiver compress into overfill (~700 k units/tick created); the relay vented one cell per column per tick straight up | Incompressible-chain acceptance (visible room + own accepted outflow; resting cells compress fully, moving cells 1/16 cell per tick); refused pushes slow and hand their momentum to the cell ahead; run-level relay vents ≥½ cell per tick into the lowest nearby open surface cell, never into a pocket whose gauge exceeds the push; B2-only overfill stiffness head (4 per unit) |

Rejected along the way (all measured on the owner scene plus vessels, dam
break and bell): diagonal falls for every cell (deep 1024×8192 +57%: each
fall opens a hole the whole column above refills); damping without
momentum hand-over (vessels stall: a slow receiver throttles the channel);
full intake for moving cells (vessels fine but 5–6 M hidden overfill);
multi-cell vents (thin spikes return); a no-peak vent rule that blocks flat
surfaces (bell loses its level); vents ignoring gas pockets (bell floods to
93%).

Outcome (512×256 unless noted, 600 ticks): vessels equalize at PressureFlow
speed (first chamber 24.25 k → 22.0 k cells by tick 300; PF 22.7 k); diving
bell water inside 7.9 k (PF 7.8 k); hidden overfill 11 k (dam break) to 210 k
(bell) units; owner scene interior holes 132 vs 202 before (PF 28). New
regression `bulk_transport_keeps_bodies_whole_and_transmits`: 1/4-worker
hash equality, ≥600 cells pushed under a divider, ≤4 interior holes and ≤16
thin interior cells (old B2: 28 holes, 3,454 thin cells).

ABBA against exact PressureFlow in the same binary (n = 4, medians):

| Workload | PressureFlow mean (p95) ms | B2 mean (p95) ms | Change |
|---|---:|---:|---:|
| Communicating vessels 2048×1024 | 99.43 (110.4) | 61.94 (67.8) | −37.7% |
| Deep column 1024×8192 | 148.91 (212.1) | 118.40 (142.3) | −20.5% |
| Dam break 2048×1024 | 20.96 (34.5) | 14.06 (19.2) | −32.9% |
| Diving bell 512², gas on | 14.86 (19.0) | 11.68 (14.3) | −21.4% |
| my-canvas + bodies + edits, gas on | 5.66 (6.88) | 4.61 (5.58) | −18.6% |
| Owner scene 1024×512, gas on | 11.05 (13.7) | 10.36 (12.6) | −6.2% |
| Owner scene, Fast PF gas | 9.14 (11.4) | 7.25 (9.23) | −20.7% |
| stress-canvas, gas off | 19.44 (24.3) | 23.00 (26.7) | +18.3% |

The correctness fixes cost part of the earlier (glitchy) margin. Native
suite 193/193 (Linux g++-13 -O2); Godot PF bulk apply, pressure
optimization/reference, C2048, Rapier, policy and microscenario tests pass
on DLL `6a29c2fb013c9fa930bc0f7d88f9bd5b49629ac321f0586fc763b6f7a7eb3014`.
Remaining gaps: thin streaks while blobs are still falling, a few surface
notches in turbulent water, and a deep (512²) bell still leaks air through
pocket fragmentation (fill 23.4 k vs PF 19.5 k). Owner re-evaluation needed.

### B2 pour and waterwall follow-up (2026-12-04, `c11b4c5ee`, `a7c135251`)

Owner feedback on DLL `6a29c2fb…`: water pouring off an edge fell as evenly
spaced flat mounds ("uniform flat globbing"). Reproduced on the owner scene
rasterized at full height (1024²). Causes: run compaction packed the falling
stream into blobs; mid-air surface levelling flattened each blob; head
gradients and friction kept acting on Water in the air; and the world's edge
read as open air, so a pile there never compacted and grew upward. Fix
(`c11b4c5ee`): a bottom-up sweep marks Water in a falling run (a touching run
whose lowest cell has open, resident Empty below); it keeps its sideways
velocity, never compresses or compacts, and its lowest cell never levels;
vents never stack above both neighbouring surfaces. The pour now leaves the
lip as one coherent stream. Tried and rejected on the way: whole-cell
sideways drift of falling cells (a fan of droplets), no sideways motion at all
in falling runs (a one-cell trickle; the basin barely pours), and no motion
for only the run's lowest cell (sheared sawtooth packets).

Waterwall survey (512², 600 ticks, source Water left of 31.4 k cells for the
open-sided block, 13 k for the platform falls):

| Scene | PressureFlow | B2 | Wave (no spill) |
|---|---:|---:|---:|
| Open-sided block | 19.1 k | 8.9 k | 29.9 k |
| Platform falls | 8.0 k | 7.2 k | 11.7 k |

PressureFlow and B2 do not keep a standing waterwall (PF sheds faces through
WCX-FR face release); Wave without spill does. The remaining over-lip issue
in B2 is the fall itself: one cell per tick, so a pour looks slow and arcs at
about 45°. **Ballistic pour** (`a7c135251`, opt-in, Workbench "Bulk ballistic
pour" = 8 per band) converts sideways-moving falling-stream cells into
Ballistic Water carrying their velocity, and lets Ballistic Water pass
through B2 falling streams (the WAVE-WATERWALL-001 B′ rule). The pour then
accelerates and falls steeply like a real waterfall with low lip speed;
drain rate is unchanged because the lip outflow, not the fall, limits it.
Converting only lip cells flowing into open air was tried first: almost no
cell qualifies, because the stream itself occupies the cells past the lip,
and its parcels landed straight back in the stream until pass-through was
added. Not yet done: launching with extra outward speed for a visible arc,
and the existing face release that sheds curtain water backwards under a
platform (present in exact PressureFlow too). Native 193/193; Godot PF bulk
apply (now including the pour readback), pressure, C2048, Rapier, policy and
microscenario tests pass on DLL
`de2485787abcc24b75920abb308eb7f39024c37a9f2a99d5421aecaeca22f0cd`.

### B2 gravity and brink follow-up (2026-12-04)

Owner feedback on DLL `de248578…`: a milder waterwall remained at the lip of
the owner scene, and a large falling body of Water slid down as an upright
wall ("not so subtle"); the owner asked for better gravity emulation of
falling liquid. Cause: every B2 fall moved exactly one row per tick, so a
falling body kept its shape and speed, and a pour's sideways speed (also at
most one cell per tick) made it slant at about 45° as a curtain in front of
the face. Changes, all inside B2:

- **Accelerated falls.** A per-cell fall speed (`PressureChunk::fall`, one
  byte, 1/16 cell per tick, allocated only in B2 Worlds) gains 1/16 cell per
  tick² (Ballistic Water's gravity, rounded) up to 6 cells per tick (its cap).
  A falling run (Water over open, resident Empty) moves as a unit: bottom-up,
  its lowest cell checks its path and moves up to its speed in rows; the
  cells above follow by the same shift into cells the run vacated (re-checked
  for intervening diagonal falls). One rounding draw per tick keeps runs at
  one speed level with each other. Lateral moves of falling Water hand their
  speed to the cell they fill. The speed is hashed (Water cells only) and
  serialized with the pressure sidecar.
- **Landing splash.** A cell that stops after falling faster than two cells
  per tick turns that speed into sideways flow, so pours spread where they
  land instead of piling into cones.
- **Brink spill.** A covered cell beside an open drop at atmospheric
  pressure (Empty beside and below-beside, gas gauge ≤ 0) spills diagonally
  out; the column above follows it down in the same sweep, so a face over a
  lip draws down. Not into a pressurized gas pocket.
- Falling Water no longer levels sideways in mid-air, and WCX-FR face release
  skips B2 falling Water (it had shed parcels backwards from curtains and
  falling bodies as if they held hydrostatic pressure).

Evidence (bench `drop` scene added: a 80×300 free block over a floor, 512×1024):
the block now falls intact, lands at about tick 145 instead of about tick 670 (one row per tick), and
has spread to a low layer by tick 400. On the owner scene (1024², B2,
6 workers) the pour drops as a near-vertical stream and the slanted curtain
is gone; the basin drains faster. Bell probe after 600 ticks 85.6 k cells
(86.8 k before; the pocket still holds). New native regression
`bulk_falls_accelerate_and_stay_whole` (lowest row ≥ 139 at tick 50, block
whole, landed pile ≤ 16 rows by tick 300, conserved, one and four workers
agree). Cost, ABBA against the `a7c135251` build (LLVM-MinGW -O3, 6 workers,
600 ticks, n=2, hashes differ by design): owner scene −6.7% mean, vessels
+0.0%, deep +4.6%, dam break +3.0% (an interior fast path skips the notch and
brink tests when both cells diagonally below are filled). Still open: a landed body collapses at the one-cell-per-tick lateral
cap (like the dam-break block), and the very first tick of a scene can still
face-release before any fall speed exists.

### B2 open-face (waterwall) follow-up (2026-12-04)

Owner feedback on DLL `37e483d6…`: the overpour "looks really good now" but a
waterwall was "still quite present" — a tilted tank draining over its open
end held a full-depth vertical face at the lip. Diagnosis (bench `ledge`
scene added: 436×140 Water on a shelf open at one end, 768×512; and the owner
scene): (1) B2's sideways push uses PF's constants, which amount to about 1/8
of Ballistic Water's gravity, while falls now use the full gravity, so a body
spreads far more sluggishly than it falls; (2) at the owner tank's lip the
Water already hanging over the drop is a falling sheet moving out at about
0.6 cell per tick, and the tank Water behind it can only push into that
sheet as fast as the sheet leaves, so the lip column stays full. Changes, all
inside B2:

- **Stronger sideways push.** Head and air-gauge samples count 4× in the
  lateral gradient (half Ballistic Water's gravity); overfill stiffness keeps
  its weight. 8× was tried and rejected: velocities flip cell to cell and
  open vertical slits (the speed cap of one cell per tick cannot carry
  gravity waves that fast).
- **Open faces.** Water with at least 4 rows of head beside open
  atmospheric Empty or beside Water already falling over a lip takes at least
  its Torricelli speed (v² = 2gd with Ballistic Water's gravity, integer
  square root, capped at one cell per tick) toward that side. Not toward a
  pressurized gas pocket.

Rejected along the way (code kept out of the commit): two full row passes
per tick (doubles B2's cost); a second sweep per row moving the excess of
cells faster than one cell per tick (up to 2 cells/tick; drains the ledge
2.1× faster than before but leaves streaky horizontal spray and costs +29%
on the owner scene, making B2 no faster than exact PF there); viscosity
blending (did not damp the 8× instability).

Evidence (LLVM-MinGW -O3, 4 workers): `ledge` after 150 ticks keeps 52.1 k
of 60.2 k cells on the shelf (55.2 k before; the drawdown now reaches the far
wall); owner scene at tick 900: lip surface 25 rows lower than before
(y 299 vs 274) and the pour leaves the lip as a thrown sheet instead of a
vertical curtain hugging the face. Bell probe after 600 ticks 58.0 k cells
(82.7 k before, exact PF 32.9 k): the air pocket resists better. New native
regression `bulk_open_face_draws_down` (shelf ≤ 4000 cells at tick 120, was
4624; far column ≤ 45 rows, was 50; conserved; one and four workers agree;
restore at tick 60 continues identically). Native 193/193 (WSL g++-13 -O2);
Godot 7/7 against DLL `d8b4f14b…`. Cost, ABBA against the `c886129de` build
(n=2, 4 workers, hashes differ by design): owner scene +8.9% mean (+0.6%
p95), vessels +0.1%, deep −4.1%, dam break −1.6%, stress-canvas +4.6%, bell
+3.1%. Still open: the lip of a deep tank still shows a steep face (lower than
before) because sideways motion stays capped at one cell per tick; the owner
may judge whether the faster but streakier 2-cells-per-tick variant is worth
its cost.

### B2 fast spread and owner test default (2026-12-04)

Owner feedback on DLL `d8b4f14b…`: the waterwall at the tank lip was "still
present", and future handovers should open with the water setting under test.
Lip row dumps on the owner scene show the tank's lower layer already at the
one-cell-per-tick cap everywhere, so the lip column must stay deep to pass the
flow (surface drawdown is bounded by about u_cap²/2g). With **Bulk ballistic
pour** the falling sheet becomes a clean arc but the body still stands square
to the lip. Three passes per tick are unstable (slits); two are stable and
remove the wall.

- **`pressure_bulk_substeps` (1 or 2, default 1; Workbench PF bulk fast
  spread).** Two passes run the covered and row passes twice before gravity
  (covered/airborne bits re-derived, ballistic-pour launches and band
  accumulators folded after each pass). Each pass moves at most one cell and
  counts the head once instead of 4×, giving the same half-Ballistic gravity
  with a two-cells-per-tick limit; the open-face Torricelli speed is per pass.
  Validated (1..2, needs bulk transport), hashed when 2, carried through the
  Godot construction options, retained-setup equality, Workbench restart/apply
  keys and microscenario host.
- **Owner test default (Draft branch only).** A `--workbench` launch stages
  `pressure_bulk_transport = true` and `pressure_bulk_substeps = 2`, so a
  PressureFlow setup (the owner's water-silly) runs PF bulk with fast spread
  without toggling. Other launches, including the Godot tests, are unchanged
  (headless probe: absent without `--workbench`, true/2 with it). Revert or
  obtain owner approval before any merge.

Evidence: owner scene at tick 400 the surface curves down into the lip; at
tick 900 a step of about 12 rows remains (one pass: about 68 rows). One pass
is hash-identical to `1f6529228` (ledge stream `004e022aff2b412b`). New native
regression `bulk_two_passes_spread_faster` (100-row shelf ≤ 5800 cells left at
tick 120, one pass 6089; conserved; one and four workers agree; restore at tick
60 continues; 0, 3 and two passes without bulk transport refuse). Native
193/193 (WSL g++-13 -O2); Godot 7/7 against DLL `2528a268…`. Cost, ABBA (4
workers, hashes differ by design; this host was slower than in earlier runs):
one pass vs `1f6529228` vessels +0.3%; two passes vs one: owner scene +56%
(15.5 → 24.3 ms; exact PF 17.1 ms), vessels +44%, deep +35%, dam break +35%.

### B2 edge zones; fast spread withdrawn (2026-12-04)

Owner feedback on DLL `2528a268…`: the launch default was not the setting
under test, the waterwall remained, and with PF gas + PF bulk + Bulk ballistic
pour + fast spread the native World failed at tick 347 with "pressure gas
compartment capacity exhausted" over a spiky hump in the tank. Findings:
(1) a `--workbench` launch still opened with Wave Water, so the staged PF bulk
keys never applied; (2) two full sideways passes open voids inside the body
(bench, gas on, tick 347: 149 compartments with fast spread vs 6 without), so
`pressure_bulk_substeps` (`c5666fcc8`) is **withdrawn** — config, validation,
hash, Godot plumbing, switch and test removed; (3) the lip wall is bounded by
the sideways speed only in the last stretch before the lip.

Changes, all inside B2:

- **Edge zones.** In each row band, sweep 0 marks open faces (the open-face
  rule fired and the open side stays open four cells out, so slits and holes
  in a churning body do not count). Each zone (16 cells either side; faces
  within two zone widths share one) then gets six transport-only sweeps over
  just its cells: supported Water moves again at its velocity, never across
  the zone's ends (a first version leaked Water there and was fixed before any
  evaluation used it), never out of a cell with Water above it (rechecked live
  except on a band's first row, which keeps the start-of-tick bit for
  worker-count determinism), and falling Water is left alone (shoving sheets
  and splashes sideways trapped air). Scratch clears cover only the zone.
- **Owner test default (Draft branch only).** A `--workbench` launch now
  starts the first canvas with PressureFlow `cached_dormant` Water (the water-
  silly law), Wave off, Ballistic Water on, PF bulk and Bulk ballistic pour 8
  (headless probe confirmed the native construction options). Revert or
  obtain owner approval before any merge.

Evidence (LLVM-MinGW -O3): owner scene with ballistic pour, tick 400: the
surface curves down into the lip and the sheet arcs clear (lip top y 326 vs
upstream 298–217; previous build a flat 294 face); tick 900: lip 332 vs
upstream 301–254. Gas on + pour, compartments at ticks 347/600/1200: 91/15/32
(previous build 6/19/48; capacity 1024). Ledge and the one/six-worker stream
agree; Water conserved. Native 193/193 (WSL g++-13 -O2; `bulk_open_face_draws_down`
unchanged thresholds hold: 3223 cells, far column 29); Godot 7/7 against DLL
`80bca8c1…` in a separate project copy (the owner's Godot held the usual
copy). Cost, ABBA against `1f6529228` (n=2, 4 workers): vessels +14.1%, deep
+0.4%, dam break +6.4%, stress-canvas +8.3%, bell +10.5%, owner scene +11.5%
(+30.9% with ballistic pour, where more Water now pours and flies). Still open:
a short step remains at the lip of a deep tank late in a drain.

### ADAPTIVE-SPILL-HYDRODYNAMICS-001: Salva reference and B2 inertia (2026-12-04)

Owner brief: resolve the residual lip waterwall in the owner's `water-silly`
tank, use Salva (techrote/cybersand#893; the owner's extracted Windows copy of
evaluator `ac49070b`, run unmodified from a scratch copy) as a comparative
reference, improve the existing native solvers rather than add a new one.
Owner clarification during the run: Salva's advantage is horizontal inertia
(a slosh throws Water over the lip), not gravity; native gravity stays.

**Apparatus** (`native/bench/spill/`): `salva_silly_probe.gd` loads the saved
water-silly setup with its native Water edits turned into erases and admits
the same Water cells (exported canvas) as a spacing-8 particle lattice (1,490
particles; 64 cells each, Salva's own particle volume is 51.2 cells, a 20%
volume mismatch) plus one free-fall tracer; positions every 15 steps for 1,200
steps (20 s; Salva advances 1/60 s per step). Native runs: bench
`silly-canvas` (`framedir=` PGM + Ballistic parcels every 15 ticks, one tick =
1/60 s assumed), 6 workers, Ballistic Water + Bulk ballistic pour 8 (owner
default). `spill_metrics.py`: tank geometry from the canvas (lip x 377, floor
367), column Water quantity above the floor (ragged surfaces do not count as
walls), waterwall ratio R = depth 2–10 cells from the lip / depth 64–128 cells
upstream (≈1 wall; ≈0.48 ideal free overfall), lip step, discharge efficiency
C = q / H^1.5 against the 2D free-overfall value 0.544·sqrt(g), throw reach
120 rows below the lip.

**Findings.**

- Salva gravity measured on the tracer: 0.2722 cells/step² (980/s²) = 3.87×
  native Ballistic Water's 18/256; most of Salva's faster drain is gravity.
- Discharge efficiency (median, ticks ≥ 150): exact PF 14%, B2 without edge
  zones 28%, B2 edge zones (`166143ddb`) 35%, Salva 76% (of its own gravity's
  value). Native Water left the lip at a third of the physical rate.
- Lip row dumps: velocity fell toward the lip (−0.75 → −0.17 cells/tick) and
  the far half of the tank was still (±0.1, random sign). A refused push into
  the slow falling sheet braked the lip; the body never built a surge.
- Head samples across the hump at one row jumped by ~80 rows between columns
  25 cells apart: column heads under a ragged surface are cell-scale noise, and
  the 2-cell PF stencil let that noise swamp the body's real slope (a heap
  stayed standing > 5 s; Salva levels in ~2 s).

**Changes (B2, opt-in `pressure_bulk_inertia`, Workbench PF bulk inertia;
off is hash-identical to `166143ddb`).**

1. Sideways inertia up to 3 cells per tick: each cell per tick above one is a
   transport sweep over runs of supported Water that fast (excess only; falling
   Water and the zone ends excluded, as in the edge zones).
2. Body pressure gradient smoothed over 8 cells inside Water (window stops at
   solids/gaps; within two cells of air the stencil stays). Tested 4/8/16
   (C 40/43/45%); 8 chosen.
3. Open-face launch with Bulk ballistic pour: face cells become Ballistic
   Water thrown horizontally at sqrt(2 g d + u²) (Bernoulli; own per-band
   budget; spawn in the face cell). Initially every launch was refused (spawn
   cell must be empty or falling, and sheet launches used the shared budget
   first); fixed. Throw reach 120 rows below: 62 → 117 cells.
4. Extra (zone) sweeps keep velocity; two zone sweeps instead of six; landing
   splash up to 3 cells per tick. 6 zone sweeps lowered R further, 0 raised it
   (0.71).

Rejected along the way: full two-pass B2 (withdrawn earlier); head scale 6/8
with inertia (smoother brink but lower discharge, C 23/18%).

**Results, water-silly, ballistic pour 8, 6 workers** (inertia off → on):
C 35% → 41%; Water left in the tank at 20 s 49.8 k → 33.1 k cells; R at
5/10/15/20 s 0.31/0.55/0.54/0.57 → 0.49/0.56/0.47/0.52; reach 63 → 146; the
landed heap levels by ~2.5 s instead of persisting past 5 s (frame series and
comparison images retained in the session scratch). Gas on: 59/10 compartments
at ticks 347/1200 (capacity 1024). One/six workers agree; quantity exact.
Cost, ABBA (n=2, off vs on): owner scene −5.8% (pour) / −4.2%, vessels −8.8%,
deep +5.1%, dam break +1.4%, stress-canvas +3.4%, bell −10.5%. Native 193/193
(WSL g++-13 -O2, new `bulk_inertia_carries_water_over_the_edge`: drains below
6,050 cells by tick 120 vs 6,192 off, velocity above one cell per tick
observed, restore at tick 60 exact, four workers agree, refused without bulk
transport).

**Retained limitations.** Discharge stays below Salva's efficiency (41% vs
76%); a short lip step remains late in a drain; the face-launch fan is sparser
and noisier than Salva's coherent nappe. The gas-on diving bell fills more
with inertia (B2 already vented most of the bell's air before: 641 k vented
by tick 600 at `166143ddb`); exact PF keeps the bell's air. Salva-assisted
discharge (#893's FreeMass mass8 journal) was not wired to PressureFlow: the
native fix addressed the measured cause first; a PressureFlow transfer
contract, smaller particle radius and momentum handoff remain proposals.

### B2 inertia: tapered edge zone, blobs and coyote time (2026-12-04)

Owner feedback on DLL `546558f8…`: "much better", but a "double wall" at the
lip. Frame zooms showed the second face exactly at the 16-cell edge-zone
boundary: inside the zone Water moved three times per tick, outside once, so
the zone drained ahead of the body and left a step. New metric `wall2` (the
largest 3-column rise in column Water 6–60 cells from the lip, median over
ticks ≥ 300). Owner ideas during the work: release blobs off faces, and use
the earlier coyote-time concept.

- **Tapered zone (inertia only).** Each zone sweep scales a cell's move by
  (zone − distance to the nearest face) / zone: full at the face, nothing at
  the zone end. Variants (zone/sweeps): 24/3 wall2 8.3, C 51%; 32/4 8.8, 50%;
  48/4 7.7, 49% (roundest approach; chosen). Untapered: wall2 28.
- **Blob release.** Once a face cell spills diagonally over an open,
  atmospheric drop in the column pass, the Water above it in that column keeps
  peeling outward and down in the same sweep (into atmospheric Empty only), so
  a whole face column starts falling instead of one cell per column per tick.
- **Coyote time.** Inertia face launches fly six ticks gravity-free, peeled
  stream launches three (BallisticParcel::coyote_left, now saved and hashed in
  inertia Worlds; Apply-time transfer keeps up to six). Variants 4/0, 8/0, 6/3
  changed discharge by ≤ 1 point; the throw arcs further out (reach 153 → 160).
  A larger launch budget (32 per band) lowered discharge (34–39%): the limit is
  Water reaching the face, not leaving it.

Result (water-silly, pour 8, 6 workers, vs `50b5fe8db` inertia): wall2 28 →
7.8, C 41% → 48%, Water left at 20 s 33.1 k → 27.9 k, reach 146 → 160; gas on
65/1 compartments at ticks 347/1200; one/six workers agree; inertia off still
hash-identical to `166143ddb`. A short brink face remains at the lip itself
(the physical brink depth, R 0.55–0.72 against the ideal 0.48).

### Torrent-landing spikes: Ballistic Water capacity (2026-12-04)

Owner feedback on DLL `1239a3e4…` with a richer canvas (`water-silly-adv`):
"amazing", but "vertical spiking" where the first torrent hits the lower level;
keep the thin-pipe horizontal splitting/throw. Exported the canvas
(`Setup.rectangles`, 1280×1024 window) and reproduced at ticks 120–180: the
torrent reaches the lower level partly as one-cell grid strands that stack
into spikes on the landing heap. Present before the taper/blob/coyote changes
(also at `50b5fe8db`).

Tried and rejected: a landing "plunge" (deep pool only; the heap sits on a
slope, no effect), a torrent-only plunge (no measurable roughness change), and
a 4× stream launch budget (smooth heap, but the water-silly drain fell from
48% to 25–35% of the free-overfall rate: more stream launches, some thrown
back into the tank, competing for a saturated pool).

Cause: Ballistic Water saturates. The Workbench default capacity 4,096 (the
owner's Water Lab showed live 4096/4096 with ~292 k refused launches) refuses
face and stream launches, which then fall as grid strands. Bench at the
Workbench settings (capacity 4,096, face release off): strands and a spiky
heap; at 32,768: 12–15 k parcels in flight, no strands, a smooth heap, mean
12.1 vs 13.0 ms (single runs). water-silly drain unchanged (27.6 k vs 27.2 k
cells left at 20 s). Change: with PF bulk inertia and Ballistic Water, the
Workbench construction raises capacity to at least 32,768 (headless probe:
capacity 32768 at an owner launch). Pipe outflows looked unchanged at the
larger budget. Bench options `bcap=` and `facerel=` added.

### Faster drain: pre-emptied, overpacked face launches (2026-12-04)

Owner: "absolutely amazing"; asked for a drain "a few times faster", and
suggested 6- or 4-bit fill accounting plus 8-bit "overpacked" Ballistic Water.
Apparatus: water-silly-adv frames every 150 ticks; drain counted as grid
Water plus in-flight parcels inside the upper tank (counting grid Water only
misread internal throws as drainage).

- **Fill bits** (`WaterExperimentPolicy` mass_bits, bench `massbits=`): 6 bits
  drained like 8; 4 bits stalled the drain (49.1 k vs 27.8 k cells left at
  20 s: small transfers round to zero); cost mixed and single-run only. No
  engine-wide gain established; not adopted.
- **Measured cause.** Mid-depth Water within ~40 cells of the lip was nearly
  still (|flow| < 0.15 cells/tick vs 0.5–0.8 behind): face launches happened
  after the row pass, so during it the face was full and the refused pushes
  braked the approach; gravity then refilled the emptied face from above.
  Stronger push (16x), a 5–6 cell cap, overpacking and a larger budget alone
  each changed the 20 s level by ≤ 2 k cells.
- **Pre-emptied face launches.** In a band's first sweep, before proposals,
  face cells (and with overpacking up to three cells behind) leave the grid
  (B2 records the visible-to-in-flight move in the quantity ledger after the
  pass and creates the parcel then); per-band allowance = min(4x pour, free
  slots / bands) so no Water is left without a parcel.
- **Real drops only.** Faces inside the basin (heap and slosh fronts) threw
  Water back into the same pool and cost budget; launches now need the open
  side to stay open for eight rows below. A first version read start-of-tick
  bits from other chunks: deterministic across workers once fixed but not
  restore-stable (slot activity is not saved); the final check reads only this
  band's not-yet-moved rows (Empty, or Water with fall speed; a non-resident
  chunk counts as open).

Results (owner Workbench settings: Ballistic capacity 32,768, face release
off, pour 8, 6 workers): water-silly-adv upper tank 76.3/59.9/50.1/37.5/27.8 k
→ 69.1/48.5/38.9/23.6/15.8 k cells at 2.5/7.5/10/15/20 s (the old 20 s level
at ~12.5 s); water-silly discharge 48% → 103% of the 2D free-overfall value,
15.1 k vs 27.9 k cells left at 20 s, lip step 11.7 rows, wall2 6.0. Gas on:
25/12 compartments at ticks 347/1200. One/six workers agree; ledgers close;
inertia off hash-identical to `166143ddb`. Native 193/193 (inertia test
threshold 5,600; the inertia-pour test saves and restores with overpacked
parcels in flight).

Cost (ABBA ×2, pinned LLVM-MinGW -O3, inertia on, `90bc645d0` → candidate,
mean ms/tick): vessels −1.3%, deep −7.8%, dambreak +4.3%, stress-canvas
+4.7%, bell −0.1% (4 workers); water-silly-adv with pour 8 +16.4% (11.4 →
13.3 ms, 6 workers): about twice as much Water is in flight at once, so the
cost per cell drained falls. Each band's lip list now reserves room for
stream plus face lips (5x the 32-lip bound) so pour up to 32 does not grow it
during a tick.

### Spout and drain spikes (2026-12-04)

Owner (DLL `86116d7e…`, water-silly-adv): "spout spikes" (a tall thin column
with a fountain over drains and where the waterfall lands) and "drain spikes"
(narrow slits down from the tank surface that kill surface waves).
Apparatus: bench `framedir` with new `framefrom`/`frameto`/`parcelvel` and
`ledger=1` (Ballistic ledger counters); frames every 10 ticks, 6 workers.
Reproduce: the owner's canvases are bench scenes `water-silly-canvas` and
`water-silly-adv-canvas` (`native/bench/data/pf_renaissance/`); metrics with
`native/bench/spill/spike_metrics.py`, tick cost with `native/bench/spill/abba.py`.
Metrics over ticks 120–900 of the upper tank and the right drain: slits =
surface columns ≥ 5 rows deeper than the surface three columns either side;
holes = Empty cells below the tank surface; stalk = tallest column over the
drain above the 15-column median surface.

- **Spout spikes, cause.** Ballistic Water passes through falling Water.
  A parcel that lands while inside a falling stream (the waterfall, or a
  drain's column, which counts as falling from the pipe up through the pool)
  had no room within the deposit radius, so its remainder climbed the Water
  column, up to 64 cells, to the first free cell: a one-cell column grew about
  12 rows per tick, and its sides then launched as Torricelli faces (the
  fountain). 212 k of 581 k deposit writes in 600 ticks went this way.
  Face launches beside a drain's falling column (counted as open) fed it.
- **Fix.** In inertia Worlds that remainder joins the full Water it hit as
  overfill (at most one cell's worth per cell, as the relay allows; the relay
  vents it at the lowest nearby surface with its no-spike rule), and a real
  open face needs open air or a falling run eight cells out with true air
  within the first four. Column writes 212 k → 10.7 k (of 344 k writes in
  1,200 ticks, gas on); stalk 20.5 → 2.1 rows (before the drain work 1.8);
  the small-scene regression goes from a 60-row spike to 4.
- **Drain spikes, cause.** Not face launches (they stay with launches off):
  the 16x push across the whole body pulled the surface apart into slits.
  A 16x push only within 160 cells of a real open face, tapering to 8x, keeps
  most of the drain gain.
- **Save/restore (found by the inertia pour test, pre-existing since Bulk
  ballistic pour).** A World saved at ticks 10, 20, 30 or 50 of the pour scene
  diverged on its next tick, with and without inertia (`90bc645d0` and
  `1cba552d6` too; the test's single restore at tick 40 happened to pass).
  Ballistic Water advances before the bulk pass and asked whether Water is
  falling from last tick's covered-pass bits, which are not saved; and a cell
  emptied or filled outside the bulk pass kept a stale fall speed, which is
  saved only for Water. Now the covered bits answer only while the bulk pass
  runs; otherwise the query reads the current cells (Water down to open,
  resident Empty within 96 cells), and every material change clears the fall
  speed. Plain PF bulk without pour also changes hash (stale fall speeds).
  Regression: the pour scene restores at every tenth tick to 100, inertia on
  and off.
- Rejected: launching only into Empty (stalks gone, but the drain lost most of
  its gain: lip faces sit beside the falling sheet); spawning face parcels one
  cell out (no change); full eight-row drop checks (fewer launches, slits
  unchanged); 3–4 cells per tick (no change); a rule stopping cells from
  leaving a narrow gap (no change: whole runs separate); for the restore fix,
  using only saved fall speeds outside the pass (drain 18.9 → 21.1 k cells
  left at 20 s).

Results (slits / holes / stalk / upper tank left at 20 s): before the drain
work 1.05 / 25 / 1.8 / 27.8 k; `1cba552d6` 5.11 / 232 / 20.5 / 15.8 k; this
change 2.15 / 38 / 2.1 / 18.9 k; wave height (surface std) 1.86 → 2.20.
water-silly discharge 103% → 94% of the free-overfall value (before 50%),
18.8 k cells left at 20 s (before 27.6 k), wall2 6.7. One/six workers agree;
gas on runs 1,200 ticks.

Cost vs `1cba552d6` (ABBA ×2, pinned LLVM-MinGW -O3, inertia on, mean
ms/tick): vessels +18.3%, deep +15.6%, bell +11.0%, dambreak +5.6%,
stress-canvas +5.4% (4 workers); water-silly-adv with pour 8 −2.2% (6
workers). Water far from an open face is pushed half as hard, so it keeps
moving longer (deep: +7% active blocks); the face scan (skipping chunk
segments the row pass did not read, distances only in rows with a face, a
taper table) is the rest. The push is still twice that before the drain work.

## Optimization register

| ID | Hypothesis | Result | Correctness | Disposition |
|---|---|---|---|---|
| O1 | Budget fallback is never cheaper than a cached full rebuild | Settled 2048² −98.8%; but dense large repairs pay cached bookkeeping | exact | **Superseded by O1b** |
| O1b | Above 4 Mi cells: cached unless dense (≥3/4 columns dirty); admitted warm-up with backoff | Settled 2048² −99.0%; edits −13.1%; deep −10.7%; ≤2048×1024 unchanged from v4 | exact | **Selected** |
| O2 | Inline address/directory/material/mask lookups | ABBA bisection: stress neutral, vessels −3.9%, kernel −2…−7% across matrix | exact | **Selected** (modest) |
| P2a | Fixed-point gas pass need not revoke derived state | 1024² reservoir + bodies gas-on −34.6%; others neutral | exact | **Selected** |
| G2 | Run gas topology every K ticks | mean −20…−64% gas-on; p95 improves less (periodic pass) | approximate | **Opt-in** |
| G3 | Treat regions > N cells as atmosphere | stress −12% at 2,048; drops large pockets | approximate | **Opt-in, not in Fast PF gas** |
| G4 | Reuse known open-air labels; full flood every N passes | stress gas 11.1 → 4.5 ms; with G2 p95 also falls | approximate | **Opt-in (Fast PF gas)** |
| O3 | Same-chunk neighbour cursor inside the Water kernel | vessels +14.5%, deep +10% | exact | **Rejected** (branches/captures cost more than O2-cheap lookups) |
| O3g | Same-chunk samples in `pressure_lateral_gradient` only | −0.3% / −4% (noise) | exact | **Rejected** (no measurable gain) |
| G1 | Local BFS counters to avoid aliasing stores | no gain (+5…6%, noise) | exact | **Rejected** |
| — | Finer column tasks for head preparation | 16 equal-ish tasks on 6 workers already ~89% efficient; ≤0.4 ms available | — | Not implemented |
| — | Narrowed revocation for changing gas passes (full P2) | Needs per-compartment cell sets; gas-on head cost equals gas-off on stress | — | Deferred |
| — | Exact parallel/bounded atmosphere BFS | Labels depend on BFS order and region indices allocate compartment ids | — | Rejected as exact; replaced by owner-approved G4 |

Historical #476 (incremental run repair) remains a valid negative: the
column-dirty pattern on active canvases leaves little to repair cheaply.

## Qualification

- Native suite (Linux g++-13 `-O2`, WSL2): 193/193 pass at `b2daf62bf`
  sources, including the new `PF renaissance warm fixed-point gas and
  approximate gas modes`. Debug suite on O1+O2: 192/192.
- Godot 4.7 Windows (local DLL `e61f50308b46ca6fee601fa1b2e54434051c9d9ed665081517906fc1db5278ed` at `b2daf62bf`; earlier `837e384d…` at `c9a265a31`,
  `rebuild_and_test.sh`): `test_lcb_pressure_optimization` (4152 assertions),
  `test_pf_c2048_prepared`, `test_liquid_pressure_rapier` (3589),
  `test_lcb_pressure_reference` (1934), `test_liquid_solver_policy` (642),
  `test_microscenario_workbench` — all 0 failures.
- Every exact candidate run in this record matched the baseline hash stream.

## Gaps for review and integration

- Not run: ASan/UBSan, TSan, Windows MSVC build, Linux GDExtension, Web, full
  Godot suite, Water apparatus, hosted CI. The retained LFS runtimes are stale
  relative to this source; publication is left to the integrator.
- No graphical FPS was measured; the owner Workbench copy carries the
  candidate DLL for physical evaluation (toggle **Fast PF gas**).
- O1/O1b change the optimization identity digests and execution version 4 → 5
  (native, Godot and PLAY-LIFE-011 verifier pins updated);
  downstream receipts that pin them need the new values.
- Approximate gas values enter the physical hash but are not serialized; a
  save made with them must be restored with the same execution configuration.
- Integration with #815/#878/#864/#876/#863 is untested; O2 touches shared
  lookup helpers used by every material kernel and Wave.
