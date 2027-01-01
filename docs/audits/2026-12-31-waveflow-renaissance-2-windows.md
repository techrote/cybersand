---
title: WaveFlow Renaissance II on Windows
status: Current
document-kind: audit
scope: Windows library identity, native fuzz and hash comparison, and real Godot measurements of the rewritten Wave solver against main on one machine, 31 December 2026 and 1 January 2027; draft branch only, no owner acceptance implied
last-reviewed: 2027-01-01
related-documents: [2026-12-31-waveflow-renaissance-2.md, 2026-12-31-waveflow-renaissance-2-witness.md, ../operations/destruction-at-scale.md, ../operations/workbench-water-lab.md]
---

# WaveFlow Renaissance II on Windows

The journal's numbers come from Linux under WSL. This page asks the same source
two questions on Windows: does it compute the same Water, and what does a player
get in the game?

## Which binaries were compared?

| | Main | Candidate |
|---|---|---|
| Source | `e05f658fb41845a35e2cb6573b4443c8fce071ca` | `163290b00a` (native source of `cb4dc9cd08`) |
| Library SHA-256 | `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496` | `e6983cd204f2d725c20fed659edbd0a28027fcc155876d9f99e0157f60c5c1b2` |
| Bytes | 14,684,160 | 14,750,208 |

Both were built locally by `tools/build_native_extension_windows.sh` with
LLVM-MinGW 20260826 (Clang 23.1.0) and godot-cpp `101ae38034`, two compile jobs,
no drift flag. godot-cpp was the source archive with its revision, archive and
file markers, which the script verifies. **The local build of main is byte for byte the official
library in the repository**, so the toolchain and the recipe are the right ones.
The candidate library is not committed; official libraries come from CI.

Rapier `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`, Godot
4.7 stable `5b4e0cb0fd`. Machine: Ryzen 5 5600X (6 cores, 12 threads), TITAN RTX
with driver 581.80, Windows 11, 1920 x 1080, Vulkan Forward+, lighting on, balanced.

Main chooses 6 workers on this machine and the candidate 8, so that change is
inside every comparison below unless a row says otherwise.

## Does Windows compute the same Water?

Yes, wherever it was compared.

- **Kernels and random Worlds.** `test_wave_rows`, built for Windows with the same
  compiler and run natively: 40,000 random rows agree between AVX2 and the plain
  code, and seeds 1 to 1,000 at 60 ticks match the literal full solve. No failure.
- **Linux against Windows.** `wave_renaissance` with 12 scenes, 4 laws, 1, 6 and 12
  workers and a state hash every 20 ticks to 60: all 48 cases are the same on both
  systems, hash for hash.
- **Main against candidate.** All 11 bench scenes below and every game run ended
  in one physical state hash on both libraries.

The first candidate (`280821daab`) failed the fuzz at seed 127, tick 44, on both
platforms: a Hybrid cell kept a speed it should have lost. The journal's entry 4
has the fix; the numbers here are from the corrected source.

## How much faster is the solver itself?

`wave_renaissance`, 60 ticks after 30, main first and then last. Mean ms per tick
of the two runs, p99 in brackets. Nothing else was running on purpose.

| Scene | Main, 6 workers | Candidate, 6 | Candidate, 8 | At 6 |
|---|---|---|---|---:|
| flood | 3.27 / 3.51 (4.5 / 9.5) | 1.15 / 1.26 (1.6 / 1.8) | 1.08 / 1.03 (1.4 / 2.5) | 2.8x |
| slosh | 1.45 / 1.32 (3.6 / 1.6) | 0.29 / 0.29 (0.4 / 0.3) | 0.29 / 0.43 (0.4 / 2.3) | 4.8x |
| deep | 7.21 / 7.30 (11.6 / 10.8) | 1.90 / 1.60 (2.8 / 2.5) | 1.27 / 1.47 (1.6 / 4.9) | 4.1x |
| rooms | 23.86 / 22.82 (28.2 / 28.1) | 6.00 / 6.13 (10.2 / 8.3) | 5.11 / 5.19 (12.1 / 6.6) | 3.8x |
| glug | 3.87 / 3.83 (9.6 / 8.8) | 1.57 / 1.42 (2.3 / 1.9) | 1.56 / 1.50 (2.5 / 2.3) | 2.6x |
| curtain | 4.15 / 4.53 (5.2 / 5.7) | 1.25 / 1.26 (1.8 / 1.7) | 1.25 / 1.26 (1.7 / 1.7) | 3.5x |
| light | 1.64 / 1.59 (2.3 / 1.8) | 0.34 / 0.32 (0.5 / 0.5) | 0.33 / 0.33 (0.5 / 0.5) | 4.8x |
| bodies | 6.74 / 6.96 (8.2 / 8.3) | 1.86 / 2.62 (2.5 / 4.9) | 1.67 / 2.10 (2.3 / 3.5) | 3.1x |
| mixed, 3.4 million cells | 22.77 / 25.45 (27.4 / 33.2) | 5.01 / 5.06 (6.8 / 6.5) | 4.79 / 4.70 (6.7 / 6.5) | 4.8x |
| owner water-silly | 2.05 / 2.09 (2.8 / 2.6) | 0.83 / 0.79 (1.2 / 1.0) | 0.83 / 0.78 (1.7 / 1.0) | 2.5x |
| owner water-silly-adv2 | 3.32 / 3.21 (5.4 / 4.8) | 1.19 / 1.20 (1.4 / 1.5) | 1.19 / 1.09 (1.7 / 1.4) | 2.7x |

## What does a player get?

`tools/water_renaissance/game/run.py` plays the Busy Worlds cases of
`tools/destruction/capture.gd`, unchanged, and reads the World's state hash after
the last measured turn. Both sides run the same scripts; the trees differ only in
the native sources, one worker benchmark and two tests. One new process per
sample, alone on the machine. **A** ran main first, **B** the candidate first.
Each cell reads main → candidate. "Pictures" counts how often the drawn World was
a new one; it is explained below.

| Scene | Turns/s | Frame p95 / p99, ms | Worst second, turns/s | Worst frame, ms | Pictures/s |
|---|---|---|---|---|---|
| Flood A | 53.5 → 57.2 | 29.2 / 36.4 → 21.8 / 27.6 | 35.3 → 45.5 | 38.2 → 30.7 | 38.9 → 33.6 |
| Flood B | 54.3 → 57.3 | 27.9 / 32.7 → 22.8 / 27.0 | 37.0 → 45.4 | 36.5 → 31.0 | 38.1 → 34.3 |
| Shelter A | 27.2 → 30.9 | 44.1 / 57.1 → 42.9 / 59.1 | 18.4 → 21.3 | 70.6 → 65.5 | 26.5 → 28.8 |
| Shelter B | 27.4 → 32.2 | 44.5 / 60.3 → 42.0 / 55.7 | 20.3 → 22.1 | 78.6 → 63.0 | 27.0 → 29.7 |
| Shutter A | 59.6 → 59.6 | 17.5 / 25.4 → 17.7 / 19.0 | 58.3 → 57.8 | 49.7 → 30.5 | 24.6 → 24.0 |
| Shutter B | 59.6 → 60.2 | 17.1 / 25.9 → 17.3 / 19.1 | 58.2 → 59.0 | 49.2 → 30.0 | 23.1 → 23.5 |
| Flood, both at 6 workers, A | 51.2 → 58.0 | 32.4 / 38.3 → 21.5 / 26.9 | 30.2 → 48.1 | 45.5 → 29.2 | 42.6 → 34.2 |
| Flood, both at 6 workers, B | 53.7 → 58.2 | 30.3 / 40.3 → 20.9 / 27.2 | 33.4 → 50.5 | 42.3 → 30.7 | 36.2 → 34.5 |

Flood and Shutter run against the display's 60 Hz, which hides most of the gain.
Without display and clock limits (`--uncapped`, Engine Lab's own two settings):

| Scene | Turns/s | Frame p99, ms |
|---|---|---|
| Flood A | 55.5 → 102.3 | 34.0 → 26.7 |
| Flood B | 54.4 → 101.9 | 31.9 → 26.7 |
| Shutter A | 140.8 → 165.9 | 21.4 → 12.2 |
| Shutter B | 152.4 → 187.2 | 18.8 → 12.4 |

The owner's canvases in the ordinary Workbench, lit, whole canvas in view, 2,400
ticks with the World's clock set to 1,000 Hz:

| Canvas | Turns/s A | Turns/s B | Worst second A | Worst second B |
|---|---|---|---|---|
| water-silly | 219 → 371 | 212 → 455 | 201 → 245 | 194 → 405 |
| water-silly-adv2 | 186 → 466 | 168 → 427 | 165 → 377 | 149 → 399 |

At the ordinary 60 Hz both libraries hold 60 turns/s on both canvases.

Adverse: Shelter A's p99 rose from 57.1 to 59.1 ms, and in the instrumented pair B
its worst frame rose from 62.8 to 78.0 ms. The other Shelter pairs improved. That
scene is limited by the falling roof, not by Water.

## Where does the time go now?

Instrumented runs, separate from the ones above, both orders. Mean ms per turn.

| Window | Worker turn | Owner waits for it | Wave columns | Flux | Apply | Owner commit | `head_flow` |
|---|---|---|---|---|---|---|---|
| Flood 41-100 A | 14.52 → 5.95 | 7.65 → 0.49 | 7.92 → 1.92 | 2.97 → 0.56 | 1.21 → 0.24 | 3.54 → 3.45 | 1.24 → 2.13 |
| Flood 41-100 B | 14.08 → 5.24 | 6.90 → 0.31 | 7.63 → 1.52 | 2.75 → 0.43 | 1.21 → 0.18 | 2.95 → 3.50 | 1.32 → 2.09 |
| Flood 181-360 A | 13.29 → 5.79 | 4.93 → 0.00 | 6.73 → 2.08 | 2.73 → 0.46 | 1.18 → 0.20 | 0.35 → 0.33 | 1.52 → 2.09 |
| Shelter 102-280 A | 19.68 → 12.98 | 3.51 → 0.75 | 7.61 → 3.91 | 3.68 → 1.27 | 1.16 → 0.37 | 9.81 → 10.40 | 2.14 → 2.81 |
| Shutter 2-160 A | 1.79 → 0.67 | 0.08 → 0.04 | 0.51 → 0.11 | 0.31 → 0.17 | 0.11 → 0.03 | 0.21 → 0.20 | 0.05 → 0.05 |

Publishing one changed World costs the same as before: in Flood about 0.9 ms to
patch the picture on the processor, 0.4 to pack and 0.1 to submit, for 1.1 MiB.

Two costs now stand out, and neither is the Wave solver:

- **Water pushed aside by a falling slab.** On 46 turns of Flood (81 to 126) the
  owner's `mechanical_segment_commit` takes 11 ms on average and up to 21. About
  three quarters of it is the search for room for displaced Water
  (`destination_ns`, `object_shard_coordinator.cpp`): 8.5 million probes for
  55,000 cells in turns 101 to 180. These are now Flood's slowest turns.
- **`head_flow` got slower**, by half a millisecond or more a turn in every Flood
  and Shelter pair. Its own code did not change. A likely cause, not tested: the
  old solver had just read every cell of the pool into the caches, and the new one
  skips them, so this scan now pays for the reading. Or the new pool gives it
  fewer workers.

## Why did Water look less smooth than the counter said?

Found while checking the runs, and true of main as well. With 60 turns and 60
frames a second, the drawn World changed only about **39 times a second**. A
new picture was due 16,667 µs after the last one *arrived*; World turns come a
little early or late around that same interval, and every early one waited a
whole turn more. A faster solver made it worse: main's Flood was often late
enough to be let through.

Commit `76ced0c29d` measures from when the picture was due. Same library on both
sides, before → after:

| Scene | Pictures/s A | Pictures/s B | Frame p99, ms, A | Frame p99, ms, B |
|---|---|---|---|---|
| water-silly, 60 Hz | 39.6 → 60.0 | 39.0 → 59.7 | 17.7 → 17.2 | 17.8 → 17.8 |
| water-silly-adv2, 60 Hz | 39.6 → 59.5 | 39.4 → 60.0 | 17.5 → 17.5 | 17.5 → 17.6 |
| Flood | 34.3 → 58.2 | 33.8 → 58.1 | 28.2 → 24.7 | 25.5 → 24.3 |
| Shelter | 30.4 → 32.4 | 30.9 → 32.5 | 53.2 → 56.5 | 52.1 → 50.8 |
| Shutter | not run | 25.5 → 33.8 | not run | 17.4 → 17.4 |

Shutter's World often does not change at all, so it has fewer pictures to show.
The simulation is untouched: all state hashes are the same. `test_render_picture_beat`
covers the rule; the old one gives 37.7 to 40 pictures a second in it.

## Do the Godot suites still pass?

Each registered headless case ran on both sides with the suite's own flags and verdict
rules, four at a time.

| Sides | Cases | Both pass | Only one side fails | Both fail |
|---|---:|---:|---:|---|
| Main against candidate: Water, liquids, workers, Water Lab, breakable switch | 86 | 85 | 0 | `test_workbench_water_composition` |
| Candidate without and with the picture rule: publication, cadence, pause, step | 80 | 78 | 0 | `test_play_life010_acrobat`, `test_play_life011_acrobat` |

The two `play_life` cases want inputs that only their qualification runner supplies.
`test_workbench_water_composition` fails six script-level checks on this machine
with the official library too; its cause was not looked for. The suites that need a
display were not run.

## What does changing the law of a running World cost?

Flood in the game with the live law of the
[Character page](../operations/workbench-water-lab.md#character-change-water-while-it-runs),
library `8a10d72bc7509327cbb4f81ae9032ae5327b2215ea236ce31bbaa6b0e38afc41`, 8 workers.
At turn 90, with both slabs falling, the law moves to Waves -40, Flow 40, Spray 40.
At turn 200 it goes back. Six runs, forward and then reverse; each cell holds both.

| Change | Turns/s, 90-150 | p95 ms, 90-150 | Longest frame ms, 90-150 | Turns/s, 200-260 | Final state |
|---|---|---|---|---|---|
| none | 52.9, 53.8 | 24.6, 23.9 | 29.9, 25.3 | 59.9, 59.9 | `465d97c8e9849e18`, as main |
| at once | 53.5, 54.5 | 24.8, 22.8 | 26.1, 25.3 | 60.0, 60.0 | `56fd5b7a4825141d` twice |
| over 60 ticks | 50.8, 50.8 | 27.7, 26.8 | 34.0, 27.9 | 60.2, 60.3 | `e18f1ccaabeaf892` twice |

A change at once cost nothing measurable. A ramp cost about 5% of the turns while it
ran: each of its steps wakes all Water. The same request on the same turn gave the
same World both times. Repeat with `run.py ... flood --sides SIDE --live ramp`.

## Design choices

**Pictures are measured from when they were due.** Chosen: commit `76ced0c29d`, for
every Workbench session and every material, not only Water. What changes for
everyone: at 60 turns a second the drawn World is new about 60 times a second
instead of 39, so motion looks smoother, and the graphics card receives more
uploads, about 1.4 ms of processor time for each extra one in a large World. The
alternative was to keep measuring from the last arrival, which holds uploads down by
dropping every third picture. Chosen because the owner judges by motion, and no clear
cost showed in frame times. The rate still cannot pass the chosen one, 60 by default.
To reverse it, let `_last_render_snapshot_usec` take `now_usec` again in
`_compose_snapshot` of `simulation_worker.gd` and remove `render_beat` and its test.

## How is this repeated?

```sh
python tools/water_renaissance/game/run.py ROOT C:/Godot47 OUT flood shutter shelter [--reverse] [--ledger] [--uncapped]
python tools/water_renaissance/game/run.py ROOT C:/Godot47 OUT silly adv2 --hz 1000 --ticks 2400
```

`ROOT/Main/godot` and `ROOT/Cand/godot` are the two projects, each with its own
library. The run fails when the two state hashes, the piece counts of any turn or
the order of releases differ.

## What is not established?

- One machine, one graphics card. DevRig and XeonRig were not used.
- Two samples per row. Differences of a few percent mean nothing here.
- Water's look was not judged by a person; equal state hashes say the simulation
  is the same, and the pictures change more often.
- The display itself was not observed. Frame times end when Godot has drawn.
- CI has not built this source, and the library is a local one.
