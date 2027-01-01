---
title: WaveFlow Renaissance II behavioural witness
status: Current
document-kind: audit
scope: How Gameplay Wave Water behaves on 31 December 2026, how a candidate is compared with it, and which historical defects still reproduce; draft branch only, no owner acceptance implied
last-reviewed: 2026-12-31
related-documents: [2026-12-31-waveflow-renaissance-2.md, ../architecture/wave-flow-v1.md, 2026-12-13-waveflow-hybrid-004.md, 2026-11-19-wave-water-face-004.md]
---

# WaveFlow Renaissance II: does Water still feel the same?

The owner likes how Water feels now, above all the glugging of a tight drain,
the waves, the surges and the falls. This record fixes that behaviour in numbers
and pictures before anything is tuned. A change to the solver is then held
against it in one of two ways:

- **exact**: every cell of every tick is the same, or the change fails;
- **character**: the numbers stay within what the present law does to itself
  when its start is changed by one cell of Water.

The law measured is the shipped default (`profile=game`: two rounds a tick,
spill, sheet rate 64, full-face release, flux smoothing 16, parcels on) on
source identical to main `e05f658fb`. No solver source was changed.

## How is a candidate checked?

In WSL, from the candidate's tree, with `W=tools/water_renaissance/witness.py`
and `R=docs/audits/waveflow-renaissance-2/witness-reference-game.json`:

```sh
make wave-witness                                      # build/wave_witness
python3 $W run out/cand --starts 0-2                   # 34 scenes, 102 runs
python3 $W exact $R out/cand                           # for a change that claims to be exact
python3 $W character $R out/cand                       # for a change that does not
python3 $W run out/tier --starts 0-2 --law "w.coast=40"   # any profile= or w./ws. field
```

The 102 runs took about six minutes on Main while timing runs shared it. Exit 0 is a pass, 1 a fail, 2 an unusable input. `exact` needs only the starts
that were run. `character --groups glug,fall,surface` judges a change that is
meant to alter the other groups. Pictures: `run ... --frames 25`, then `sheet`
and `clip` in Windows Python, which has Pillow and ffmpeg. `run` wraps each
simulation in `~/wf2/share` when that exists.

## What is watched?

34 scenes ([pictures](waveflow-renaissance-2/witness-scenes.png)), each a real
native World of 48,000 to 1.3 million cells, run for 200 to 4,000 ticks:

| Kind | Scenes |
|---|---|
| Tight drains | necks 3, 5, 9 and 16 wide; neck 5 under a sealed lid, 48 long, below a cone, under shallow Water, behind shelves; a side slot; three leaking rooms; a neck shut and opened by a moving body; a 4-wide plughole |
| Falls | 96-deep and 12-deep reservoirs on a ledge; three pools spilling into each other |
| Waves | returning wave in a closed tank; two crossing waves, and each alone; joined vessels; a sheet running into a deep pool; a dropped block of Water; a puddle |
| Bodies | a hull crossing a pool; a block pushed under and pulled out |
| Fronts | dam break on a dry floor; a wedge let go |
| Owner canvases | `water-silly`, `water-silly-adv2` |
| Must do nothing | neck never opened; neck open but blocked by a body; gate never opened; level pool |

The measures and their one-sentence meanings are in `MEANING` in `witness.py` and
`COLUMNS` in `wave_witness.cpp`. They fall into groups: drain, glug, fall,
surface, wave, level, front, rest and pressure. Sizes, shapes and gaps of
falling pieces, spray distance and ripple speed are compared as whole
distributions, not averages. The Water total must match to the unit on every
tick of every run.

## Where do the tolerances come from?

Ten starts that a player could not tell apart: one cell of Water added or taken
away, the whole scene moved by 1, 2, 37 or 64 columns or by 1 or 19 rows, the
gate a tick later. The runs drift apart as they go, and what then differs between
them is chance. A measure may go as far as those ten
went, plus half their range on either side, and never less than the smallest
step it can show (one tick, one cell, 1/255 of a cell).

Six other starts of the same law were held back to test that rule:

| Judged on | Checks | Fell outside | Furthest (1 = edge) |
|---|---:|---:|---:|
| one run a scene | 6,834 | 2.0% | 3.3 |
| median of three | 22,780 | 0.45% | 2.4 |
| median of six | 1,139 | 0.18% | 1.3 |

So a few strays are expected from an unchanged law. A candidate fails when more
checks stray than that rate explains in 99 of 100 cases, or when one strays half
as far again as the worst held-back run. Three starts a scene are enough; one is
a quick look.

## Can the comparison fail?

Every law below is a real setting of the present solver, run from two or three
starts. All of them fail; the shipped law from two sets of unseen starts passes.

| Changed | Checks outside (allowed) | What gives it away |
|---|---:|---|
| nothing, held-back starts 11-13, then 14-16 | 5 (11), 2 (11) | passes |
| sheet rate 64 to 60 | 15 of 367 (14) | narrow drains hold more dense packets; only just caught |
| Coast 32 to 28 | 68 of 367 (14) | neck 9 passes 26.1 cells a tick instead of 27.1 |
| parcels not caught by falling Water | 66 of 367 (14) | neck 9: 178 loose pieces instead of 48, 3.3 pulses per 100 ticks instead of 9.4 |
| flux smoothing 16 to 64 | 224 of 614 (8) | arriving wave 5.9 cells instead of 7.0; short ripples gone |
| settling after 180 ticks | 119 of 367 (14) | returning wave 0.4 cells instead of 4.6 |
| damping 1/65,536 to 1/128 | 175 of 367 (14) | arriving wave 0.7 cells instead of 7.0 |
| nothing thrown (launch budget 0) | 236 of 367 (14) | pulses at neck 9 stop altogether; the ledge spray is gone |
| falls 1 cell a round, not 3 | 364 of 573 (7) | neck 9 does not drain within the run; no detached pieces |
| one round a tick | 270 of 367 (14) | everything at about half speed |
| Fast Lip | 283 of 367 (14) | ledge half empty in 407 ticks instead of 883, spray 280 columns wide instead of 111 |
| Hybrid | 321 of 367 (14) | ledge half empty in 426 ticks; falling Water dense, not a shower |

![The same moment under six laws](waveflow-renaissance-2/witness-laws.png)

Exact mode: one and four workers match the two-worker reference on all 34 scenes
(102 runs); Coast 28 differs in 18 of 18, from the first few ticks. In all 64 runs
of the scenes that must do nothing, no Water left the vessel. In the starts with no
added or missing cell, no cell changed at all.

## What does the glugging consist of?

![Glugging under the shipped law](waveflow-renaissance-2/witness-glug.png)

Looking at the frames changed the measure. The falling stream is a sheath of
half-full cells, and the glugs are bright, dense, elongated packets travelling
inside it. Counting detached pieces alone misses them, so dense packets (cells
five eighths full or more) are counted separately.

| Drain | Pulses per 100 ticks | Weakest / strongest tenth of ticks, over the local mean | Dense packets at once | Real pauses |
|---|---:|---|---:|---|
| neck 5, full head | 4.7 | 0.91 / 1.08 | 50 | none |
| neck 9 | 9.4 | 0.84 / 1.15 | 62 | up to 2 ticks |
| neck 16 | 10.6 | 0.83 / 1.16 | 76 | none |
| neck 5, shallow Water | 16.1 | 0.78 / 1.21 | 9 | none |
| behind shelves | 17.6 | 0.73 / 1.27 | 23 | up to 10 ticks |
| three leaking rooms | 14.1 | 0.74 / 1.27 | 19 | up to 19 ticks |
| neck shut and opened by a body | 1.2 | 0 / 1.58 | 11 | 61 ticks, as driven |

- A deep vessel over a narrow neck does **not** glug: a 5-wide neck runs at its
  ceiling of 30 cells a tick with 0.6% variation, as one smooth jet. The pulses
  in the table come as the level drops.
- Glugging comes with a low head, a wide neck, or a drain fed by another drain.
  Throughput then swings by a quarter about every six ticks. Packets are mostly
  under 8 cells, the largest near 20; about half are taller than wide and one in
  ten is over 2.5 times as tall. The gaps between them are 3 to 5 rows at the
  median and 10 to 30 in the widest tenth.
- At the end of every drain the stream breaks into separate beads.
- **In this law, glugging is made by thrown Water.** Parcels thrown into the funnel above the
  neck are caught by the falling stream and become the packets. Without throws
  the pulses at neck 9 drop from 9.4 to 0 per 100 ticks; without catching, to
  3.3. Launch order, launch budget and catching are therefore part of the feel.
- Hybrid glugs too (6.8 pulses at neck 9), with denser packets and longer pauses.
- A sealed vessel drains like an open one. Wave has no air, so nothing holds the
  Water back. True air-lock pauses do not exist in this law and never did.

A change that smooths the flow at a neck removes the owner's favourite effect.
The pulse and packet measures are there to catch that.

## Which old defects are still there?

![Defects that still reproduce](waveflow-renaissance-2/witness-defects.png)

| Historical defect | Reproduces today? | Evidence |
|---|---|---|
| Flat reservoir up to a vertical waterwall | **No.** The surface now draws down to the brink | ledge at tick 300: 95 cells deep far back, 69 near, 30 at the brink |
| Water that stands as a heap | **Yes** | `water-silly` keeps 75% of its Water after 900 ticks with flanks of 50 to 66 degrees; the ledge brink stays 27 to 30 cells deep for 1,000 ticks |
| Thin straight curtain under a lip | **Yes** | two to five cells wide and half full, ruler-straight, beside the thrown spray on every ledge, pool and both canvases; unbroken for 227 rows on the ledge |
| Surface teeth (sharkfins) | **Yes**, mostly where a mound drains over a crest | stacked pools 0.77 teeth per 100 columns, `water-silly` 0.64, narrow drains about 0.4; tank, crossing waves and shallow ledge 0 |
| Grid ripples climbing upstream | **Yes** | on the ledge 93% of measured ripples travel away from the brink, median 0.65 columns a tick; the space-time picture matches December's; height 0.12 cells RMS, 0.27 in the roughest twentieth of ticks |
| Vertical jets and stalks | **No** | tallest thin column 6 cells in any drain, fall, front or canvas after the first 40 ticks; no fountain at the plughole |
| Submerged dark cuts | **Barely** | 2 to 6 nearly empty cells beside a narrow drain, runs up to 22 rows; none on ledges |
| Thin seam inside the Water | **Yes, everywhere Water slopes** | a one-cell line exactly 32 rows under the surface holding 191 of 255 units; `water-silly` holds about 340 part-full cells under its surface. Faint: the engine's own copy shows it as a sparse row of holes |
| Shallow sheet into a deep pool | **No fault found** | the surface steps by about one cell at the join, no teeth, no jet |
| Joined vessels that level slowly | **Yes** | started 160 cells apart, 32 to 62 apart after 1,500 ticks; a longer run crossed level near tick 1,800 and then stayed mostly within 3 cells (corrected 1 January 2027) |
| Outlet that fails to restart | **No** | the neck passes nothing while covered and its full 30 cells on the first tick after |
| Overflow or lost Water | **No** | total exact in every run, no refused chunk |

New findings:

- **Pools never come to rest.** A splashed 392-wide pool still changes 7,000
  cells a tick after 16,000 ticks, with the surface level to 0.13 cells. A
  puddle is level to a tenth of a cell by tick 2,000 and still moves 1,200 cells
  a tick at 16,000. The older document promises about a thousand ticks; that held
  for the older damping (1/128), not for the shipped 1/65,536. Nobody can see
  this motion, and every tick of it is solved. `set_wave_settling` is no cure:
  at 180 ticks it also halves the arriving wave and removes the returning one.
- **Parcels get buried.** A parcel covered by more than 64 rows of Water
  (`kBallisticColumnReach`) cannot rejoin it and hangs there: 145 on average in
  `water-silly`, up to 450 above a narrow drain, one tenth of the pool of 4,096.
  They are not drawn, but they hold slots, and `water-silly`, the ledge and the
  stacked pools all fill the pool.
- **A body squeezes Water.** Pushing a 48-wide block under puts 1,200 cells of
  Water into cells already full, up to 16 cells' worth in one. It returns as a
  swell 8 to 10 cells high when the block leaves. Shelves over a chamber do the same
  (10 cells' worth). This reads as weight, not as a fault.

## What is worth fixing?

In order of what a player would notice, all as opt-in candidates because each
changes the look:

1. The heap and the brink held near 30 rows. Only the top 32 rows of a column
   respond to head, and a brink is fed no faster than that.
2. The seam at row 32. The lowest responding row gives 64 units a round to its
   downhill neighbour and is refilled only in the next column pass, so every
   published tick shows it a quarter empty (255 - 64 = 191). The seam and the heap
   probably share one cause, the hard edge of the responding band; that is a
   reading of the code and the pictures, not a tested fix.
3. Sharkfins, which hang from that same band: each fin stands over a vertical
   seam that ends at row 32.
4. Endless invisible motion. It costs time, not looks. A rule that acts only on
   motion under about a tenth of a cell would leave the waves alone, and the tank,
   splash and puddle scenes can show whether it does.
5. Buried parcels, because they hold slots that new throws need, and the throws
   make the glugging.

Leave the upstream ripples: they are a tenth of a cell high. Flux smoothing 64
barely changes them (0.118 to 0.102 cells RMS on the ledge) and takes 15% off the
wave, though it does cut the teeth on `water-silly` by two thirds.

## What is not established?

- No rendered Godot frame was compared. `look=engine` uses the engine's own
  `copy_rgba`; the lit palette shader treats part-full cells differently.
- Bodies here are masks only. The game also moves Water out of a body's way, so
  bow waves and buoyancy are not covered.
- The owner has not said which scene shows the glugging he means. The scenes
  cover every kind of restriction found on his canvases.
- Character compares with the shipped law. It says a profile is distinguishable,
  not that it is worse.
- Native Linux build only: GCC 13.3, `-O3`, Ubuntu 24.04 under WSL 2.

## Files

- `native/bench/wave_witness.cpp`, `tools/water_renaissance/witness.py`
- [`witness-reference-game.json`](waveflow-renaissance-2/witness-reference-game.json):
  ten starts of 34 scenes; every measure, tolerance source, distribution, state
  hash chain and stray rate. Rebuilt with `run out/ref --starts 0-9`,
  `run out/held --starts 11-16` and `pack out/ref REF.json --held out/held`.
