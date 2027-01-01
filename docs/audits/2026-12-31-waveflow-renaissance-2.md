---
title: WaveFlow Renaissance II journal
status: Current
document-kind: audit
scope: Chronological qualification journal of the December 2026 Wave performance, fidelity-tier and Water character work; draft branch only, no owner acceptance implied
last-reviewed: 2027-01-01
related-documents: [../architecture/wave-flow-v1.md, 2026-12-13-waveflow-hybrid-004.md, 2026-12-29-active-water-source-transition.md, ../operations/destruction-at-scale.md]
---

# WaveFlow Renaissance II journal

Branch `claude/waveflow-renaissance-2`, from admitted main
`e05f658fb41845a35e2cb6573b4443c8fce071ca` (31 December 2026). Draft. The
shipped Workbench default is Gameplay Wave: two rounds per tick, spill, sheet
rate 64, full-face release, flux smoothing 16, ballistic parcels on. That law is
the exact reference throughout.

## How are the numbers made?

`native/bench/wave_renaissance.cpp` runs one real World per worker count, uncapped,
forward and then reverse, and requires one physical state hash across all of
them. The Water quantity must match to the unit. Times below are ms per tick.

Main is a Ryzen 5 5600X (6 cores, 12 threads). Native numbers here come from
Ubuntu 24.04 under WSL 2, GCC 13.3, `-O3`. They compare builds on one machine and
say nothing about another. Windows results are kept separately.

## Entry 1 · where does current main spend its time?

Six workers, 60 ticks after 30, one pass, with job clocks on:

| Scene | Water cells | Tick | Column | Flux | Apply | Outside Wave | Rows walked | Faces |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| flood, two reservoirs burst | 1,297,440 | 3.73 | 1.45 | 1.17 | 0.35 | 0.61 | 381,655 | 1,213,781 |
| slosh, broad pool | 527,680 | 1.71 | 0.63 | 0.49 | 0.21 | 0.33 | 120,545 | 349,594 |
| deep shafts | 890,656 | 7.04 | 4.13 | 1.56 | 0.55 | 0.66 | 1,616,526 | 2,408,230 |
| rooms, 56 leaking | 706,888 | 20.90 | 10.07 | 6.67 | 2.32 | 1.68 | 1,531,577 | 3,121,152 |
| glug, tight necks | 156,032 | 3.53 | 1.38 | 1.08 | 0.43 | 0.58 | 267,686 | 1,019,522 |
| curtain, tall falls | 365,400 | 4.43 | 1.90 | 1.35 | 0.35 | 0.69 | 236,218 | 1,145,120 |
| light, one corner touched | 2,043,600 | 1.67 | 0.72 | 0.42 | 0.20 | 0.25 | 207,034 | 439,040 |
| settled | 2,040,000 | 0.07 | 0 | 0 | 0 | 0 | 0 | 0 |
| bodies, ten moving hulls | 674,624 | 6.21 | 3.59 | 1.34 | 0.62 | 0.51 | 1,068,627 | 1,565,862 |
| mixed, 6144 x 2048 | 3,374,480 | 23.28 | 9.82 | 8.32 | 2.92 | 1.40 | 2,130,962 | 8,226,524 |
| owner water-silly | 95,127 | 2.56 | 0.97 | 0.58 | 0.30 | 0.65 | 192,567 | 428,179 |
| owner water-silly-adv2 | 115,001 | 3.37 | 1.39 | 0.87 | 0.40 | 0.58 | 237,409 | 602,253 |

The column pass is now 35 to 59% of a tick, not the historical 60%. Where Busy
Worlds' deep run applies it is cheap; `rooms`, full of shallow broken stacks,
pays about 36 ns of CPU per walked row and 12 ns per face.

Scaling, 40 ticks, two interleaved passes:

| Scene | 1 | 2 | 4 | 6 | 8 | 10 | 12 workers |
|---|---:|---:|---:|---:|---:|---:|---:|
| flood | 10.86 | 5.29 | 3.68 | 3.34 | 3.44 | 3.04 | 3.51 |
| slosh | 2.14 | 1.72 | 1.58 | 1.53 | 1.57 | 1.65 | 1.64 |
| deep | 21.01 | 13.29 | 8.90 | 6.04 | 6.75 | 5.75 | 5.42 |
| rooms | 70.65 | 38.26 | 25.88 | 20.15 | 19.54 | 17.82 | 17.42 |
| curtain | 10.47 | 5.51 | 4.02 | 3.84 | 3.65 | 3.66 | 4.00 |
| glug | 8.45 | 5.03 | 3.75 | 3.40 | 3.36 | 3.42 | 3.55 |
| light | 2.66 | 2.06 | 1.62 | 1.75 | 1.80 | 1.74 | 2.01 |
| mixed | 73.16 | 43.50 | 26.58 | 23.53 | 22.57 | 20.10 | 19.73 |

Large live fluids gain about 15% beyond six workers on this CPU and small pools
lose. The part outside Wave grows with every thread (slosh 0.06 at one worker,
0.43 at twelve): each barrier wakes and waits for every worker, busy or not.

Wave regressions on unmodified main: `test_wave_flow` 39/39, `test_wave_spill`
47/47, `test_wave_hybrid` 10/10, `test_wave_body_boundary` 0 failures,
`test_wave_empty_derived` exit 0.

## Entry 2 · exact work reduction

Everything in this entry returns the same World as unmodified main. Two judges:
`same`, 42 pairs of scene and law whose state hash is compared with a build of
main every 5 ticks; and `test_wave_rows`, random Worlds solved with the
shortcuts and with the literal full solve, compared after **every** tick (state
hash, body pushes, public counters). Unmodified main passes that fuzz too, so it
judges the new code and not old faults.

| Step | What stopped being done | `rooms` ms | `mixed` ms |
|---|---|---:|---:|
| main | | 20 to 22 | 23 to 26 |
| Rows as 64-bit masks; settled pools as surface and remainder | walking each cell of a pool to settle it and weigh it | 16.8 | 23.2 |
| Faces and transfers eight at a time | the literal law on faces inside pools | 12.0 | 19.9 |
| Packing under falling Water, tails under every floor | walking 50 rows because one drop hangs above | 7.8 | 17.0 |
| Deep rows left alone, heads on demand | rereading and rewriting the inside of a pool each round | 7.1 | 10.3 |
| Quiet edges; rows with nothing that could react | one cache miss per quiet row; the generic scheduler's scan | 7.5 | 10.1 |
| One chained dispatch | six sleeping barriers a tick | 7.9 | 9.3 to 11 |
| No flux snapshot | copying the whole flux field every round | 6.0 | 5.7 |

Six workers, main against the candidate, both orders, whole tick:

| Scene | Main | Candidate | |
|---|---:|---:|---:|
| flood | 2.84 | 1.10 | 2.6x |
| slosh | 1.35 | 0.31 | 4.4x |
| deep | 6.33 | 1.81 | 3.5x |
| rooms | 20.83 | 5.96 | 3.5x |
| glug | 3.28 | 1.42 | 2.3x |
| bodies | 5.85 | 2.03 | 2.9x |
| mixed, 3.4 million cells | 25.43 | 5.66 | 4.5x |
| owner water-silly-adv2 | 2.79 | 1.49 | 1.9x |

### How does each shortcut stay exact?

- **Pool.** One unbroken run of Water on a solid, every cell under its top Full
  before. Support passes down all of it, so the settle fills gaps from above at
  any distance, and the result is the same Water packed from the floor. Where a
  cell was not Full, what lies above falls at most `fall` rows, so the gaps
  below must add up to no more than that many cells.
- **Solids part clusters.** Water over a solid cannot fall past it, so what is
  above and below settles separately.
- **Deep row.** Solids and exact full cells below every responding band, with no
  body. Its faces carry nothing, and a head there is one number per column plus
  255 a row. The first and last column and the last row of a chunk stay stored,
  because neighbours read them. `head_at` answers for the hash and the save.
- **Faces.** Zero faces (a solid, no Water, or both sides deep), pairs of full
  resting cells, sealed pairs, falling pairs, and falling beside air follow the
  same integer law in AVX2. A flux too large for 32 bits goes to the literal law.
  Processors without AVX2, and the Web, use the literal law for every face.
- **Chaining.** A strip starts its next pass when it and the strips beside it
  have finished the last one. A waiting worker takes any strip that is ready.

### What went wrong on the way

| Fault | Found by |
|---|---|
| The band restarts under a body; the first bound ignored it | `same`, moving hulls |
| A window rising against a solid overwrote the last row above that solid | `same`, Oil canvas |
| The look-ahead of a rising window reloaded rows already packed above it | fuzz, 9% of Worlds |
| Row transfers ignored a face closed by a paused region | fuzz |
| Marks kept from a solid that had since turned to Water | fuzz |
| The fuzz itself could not see the scheduler shortcut, because both Worlds used it | review; the reference World now ignores it |
| Twelve workers were twice as slow as eight while waiting workers spun | scaling runs; they now take ready strips |

### Tried or considered, and left out

- A signature per row to skip unchanged responding rows: it would rest on a hash
  not colliding, which is not exact.
- Splitting a tick into trapezoids to save cache traffic: needs far wider Worlds
  than these for enough parallel blocks. The chained dispatch took its place.

## Entry 3 · what the witness found

The [behaviour witness](2026-12-31-waveflow-renaissance-2-witness.md) and the
[worker study](2026-12-31-waveflow-renaissance-2-workers.md) are separate
records. Two findings steer the rest of this work. Glugging is made by thrown
parcels caught in the falling stream, so launch order, budget and catching are
part of the character. And a disturbed pool under the shipped damping never comes
to rest: level to a tenth of a cell, and solved for ever.

## Entry 4 · pause point, 31 December, 22:30

- The exact-mode witness passed on the rewritten solver before the pool's last
  merge was measured: 102 of 102 runs, 34 scenes, every cell and parcel.
- The fuzz had stopped at 40 ticks. At 60, seed 127 differed at tick 44: a Hybrid
  cell that arrived sideways and became the top of a packed run kept its speed.
  Fixed; seeds 1 to 130 pass at 60 ticks, and that is now the default range.
- `World::retune_wave` changes the law of a running World and keeps Water and
  motion. It compiles and is **not tested yet**, and neither is saving with the
  new options (extension bit 128 of CYPS6).
- `rest_ripple` (default 0, off) lets waves too small to see end. The first gate,
  the largest transfer through any single face, did not work: surface cells
  jitter by more than that. With it a splashed 2,048-wide pool slept at 6,000
  ticks for a value of 64 and not at all for 32 or less. The gate now measures the
  flow through a whole column of faces. That version is **not measured yet**, nor
  is its effect on visible waves.
- Distance tiers are designed and not written.

## Entry 5 · the long run, 1 January 2027

2,000 random Worlds of 90 ticks: no difference. One (seed 2238) stops with a mass
its carrier cannot hold; main stops on the same tick, and the fuzz now requires
both Worlds to stop alike. ThreadSanitizer found that the two halves of a chunk
both stored the same constant; the owner stores it now, and 36 fuzzed Worlds run
clean.

Main against the candidate, 240 ticks after 60, both orders, mean ms per tick
(p99 in brackets). Every scene has one final state hash over both builds and all
worker counts.

| Scene | 1 worker | 6 workers | 12 workers |
|---|---|---|---|
| flood | 13.60 to 3.03 | 4.14 to 1.09 (5.8 to 1.7) | 4.04 to 1.16 |
| slosh | 3.95 to 0.70 | 1.73 to 0.28 (2.9 to 0.5) | 1.97 to 0.30 |
| deep | 20.60 to 5.59 | 6.17 to 1.59 (8.5 to 3.3) | 6.01 to 1.31 |
| rooms | 71.52 to 23.27 | 18.97 to 5.53 (24.6 to 12.1) | 16.34 to 4.65 |
| glug | 12.74 to 4.63 | 4.79 to 1.63 (9.8 to 2.7) | 4.68 to 1.83 |
| curtain | 16.22 to 3.57 | 5.30 to 1.39 (11.0 to 2.4) | 4.94 to 1.49 |
| light | 2.77 to 0.51 | 1.39 to 0.24 (2.1 to 0.4) | 1.62 to 0.28 |
| bodies | 20.78 to 5.94 | 5.74 to 1.98 (7.6 to 3.8) | 5.41 to 1.76 |
| mixed | 102.95 to 25.02 | 26.19 to 8.24 (43.3 to 15.5) | 28.09 to 17.95 |
| water-silly | 5.46 to 2.19 | 2.63 to 1.30 (4.6 to 3.3) | 2.77 to 1.20 |
| water-silly-adv2 | 11.09 to 3.89 | 3.80 to 1.09 (8.4 to 2.0) | 3.07 to 1.10 |

Quiet rest compares the flow through columns of faces, averaged over sixteen
neighbours, with a limit. Solved chunks every 2,000 ticks to 20,000:

| Scene | Off | Limit 96 | Limit 192 |
|---|---|---|---|
| slosh | 64 throughout | 64, then 52 and 36 | asleep by 12,000 |
| glug | 40, then 24 throughout | asleep by 20,000 | asleep by 12,000 |
| light | 58 to 99, 96 at the end | 30 at the end | 18 at the end |

The waves left at 4,000 ticks are one to three cells high, so they ought to
continue: quiet rest saves minutes-old pools, not fresh ones.

## Entry 6 · spikes, and what was thrown away, 1 January 2027

Pictures of `vast-007` showed disturbed pools standing up as tall columns with
gaps down to the floor. The owner asked which law made them before any more work
on columns.

| Panels | Solver and settings | Shipped? |
|---|---|---|
| `vast-007`, distant half torn | Gameplay with `lod` 1: a doubled round with gain 96 instead of 32 | no, this branch only |
| `water-silly`, torn columns | Gameplay with a prototype slope push below 32 rows | no, never committed |
| `vast-007`, detail off | Gameplay as shipped | yes, and calm |

Both tears were made by experiments. The witness finds no jets or stalks under
shipped Gameplay, so there is no stock spike defect to repair, and neither the
[anti-spike trial](../operations/wave-hybrid-anti-spike-trial.md) (#1066, which
acts only inside Hybrid) nor PressureFlow's B2 discharge (`7c961abb5f`) was needed
or copied. The record already said that a raised gain is unstable; this was that
failure again.

Discarded:

- **The doubled-round law for distant Water.** All tiers now use the one Gameplay
  law, and distant Water takes fewer rounds of it. It moves more slowly there.
- **Smoothing bulk flow** (`bulk_smoothing`): fewer teeth, but 13 to 21% fewer dense
  packets at a narrow neck and a funnel. It costs glugging.
- **Rejoining buried parcels** (`parcel_rejoin`): no visible gain.
- **Filling holes inside pools** (`firm_pools`): a faint seam went, and ripples
  appeared behind a moving hull.

Kept from that work: joined vessels do level under shipped Gameplay, by about tick
1,800. The witness stopped at 1,500, so its "never level" was wrong.


## Entry 7 · Reconciliation on 1 January 2027

The lead at `6e447fcd3f` was already a parent of gameplay `bcb8c8e811`.
The latter supplies the [Windows journal](2026-12-31-waveflow-renaissance-2-windows.md),
the live Workbench page, the ramp measurement and the independent picture beat.
The [character study](2026-12-31-waveflow-renaissance-2-character.md)
at `c7b5b990da` contributes its findings and head-flow probe. The probe now sets
a simulation region so that levelling actually runs. No rejected laws were imported.
The [pool journal](2026-12-31-waveflow-renaissance-2-workers.md) includes both
528-row sweeps and the corrected paced comparison.

Displacement `ddc6e2d930` plus the pending vacancy-word cache answered the
same ordered searches as the reference in [69,866 checks](waveflow-renaissance-2/room-donor.txt).
Default slab destination work fell from 362 to 65 ms in that run. The
[early levelling trial](waveflow-renaissance-2/hft.txt) slowed mixed.
The [later trial](waveflow-renaissance-2/head-donor.txt) reduced the same
window within that comparison from 21–22 to 14–15 ms with matching hashes.
The same receipt records a failure to sleep at 24,000 ticks. Keeping far
settling during coarse promotion alone did not fix it. When no stretch was
due, the phase itself could stop advancing. A far-only pool then froze
with work outstanding. The phase now advances on those skipped rounds.
In the [instrumented WSL probe](waveflow-renaissance-2/integrated-far.txt)
the pool was moving at 9,000 ticks and asleep by the 17,000 sample. Changing
damping alone did not bring sleep by 9,000. The higher-gain law behind
that earlier expectation is rejected. The test keeps the pending lead's
24,000-tick deadline for the slower law, checks phase progress after
9,000 and requires exact quantity. The second failure came from retaining
a dry skip across a live retune that a restored World had to recompute.
Both paths now invalidate that proof. Turning detail off and saving also
preserves any spent loss allowance.

The [gallery failures](waveflow-renaissance-2/gallery-donor.txt) prompted
explicit checks of all 23 entries, including the original owner's slot and
the six appended starts. Earlier [Windows timings](waveflow-renaissance-2/measure.txt),
[picture cadence](waveflow-renaissance-2/measure-beat.txt),
[retuning](waveflow-renaissance-2/measure-live.txt) and
[native ticks](waveflow-renaissance-2/native.txt) describe the donor builds.
See the [protected source transition](2027-01-01-waveflow-ii-source-transition.md).


## Entry 8 · Integrated Windows checks on 1 January 2027

The tested source is `b1eb57909e45550e97be18f17d2c373c95c7031f`.
The baseline is admitted main `e05f658fb41845a35e2cb6573b4443c8fce071ca`.
Local donor snapshots remain at `refs/recovery/wf2/` under the five
original worktree names. The [paced replay](waveflow-renaissance-2/decide.sh)
passes arguments directly. The failed invocation remains in the pool record.

### How much faster was Gameplay?

The [raw Windows rows](waveflow-renaissance-2/integrated-native.txt) use
the retained admitted bench and fresh `native/bench/wave_renaissance.cpp`,
llvm-mingw 20260826, C++20, -O3 -DNDEBUG -DWINDOWS_ENABLED -pthread,
static link. Each process had a 120 s limit. Six workers, 40 warm ticks,
160 timed ticks, one repeat per process in main, candidate, candidate,
main order. Means below average the two samples. Each scene gave one
final hash across those four samples and the additional candidate runs
requesting one and 24 workers.

| Scene | Main ms/tick | Candidate ms/tick | Ratio |
| --- | ---: | ---: | ---: |
| Flood | 3.463 | 0.963 | 3.60× |
| Glug | 4.062 | 1.529 | 2.66× |
| Deep connected shafts | 6.083 | 1.311 | 4.64× |
| Water Silly | 2.033 | 1.056 | 1.93× |
| Water Silly Advanced | 1.794 | 0.774 | 2.32× |
| Water Silly Advanced 2 | 2.532 | 0.998 | 2.54× |

These are short native windows on one Ryzen 5 5600X. With 24 requested,
the solver used six to eight in these scenes. Glug slowed to 1.715 ms.
The desktop Auto policy chooses six here. No large-host scaling claim.

[Godot Flood results](waveflow-renaissance-2/integrated-flood.jsonl) compare
the two projects with their own DLLs. The [forward main](waveflow-renaissance-2/flood-074709-fwd-w6-Main.json)
and [forward candidate](waveflow-renaissance-2/flood-074709-fwd-w6-Cand.json)
runs delivered 34.8 and 59.6 fresh pictures/s. Turn interval p95 fell from
22.0 to 17.3 ms. In [reverse candidate](waveflow-renaissance-2/flood-074808-rev-w6-Cand.json)
and [reverse main](waveflow-renaissance-2/flood-074808-rev-w6-Main.json)
order those pairs were 59.6 versus 35.7 and 17.3 versus 23.5 ms.
All four finished at tick 361 with hash `465d97c8e9849e18`, matching
turn and release comparisons and 354,984,480 units, including 272,589
airborne. These runs used `tools/water_renaissance/game/run.py ROOT ENGINE OUT flood --workers 6`
with and without `--reverse`, 600 s per process, Godot 4.7 stable
5b4e0cb0f, 1920×1080 Forward+ Vulkan on TITAN RTX. The candidate still
misses some 16.67 ms intervals. Earlier play negatives remain in the
[Windows journal](2026-12-31-waveflow-renaissance-2-windows.md).

### What stayed exact?

The [test record](waveflow-renaissance-2/integrated-tests.txt) includes
the two initial failures, fresh executable hashes and final results.
The supported Windows build used the pinned godot-cpp and llvm-mingw
through `tools/build_native_extension_windows.sh`, two jobs and a
1,200 s limit. This local DLL is
`add39079a4ac06d3f5200e66d066007850b6c0a654a8e9b1a17dd494fecf2674`.
Hosted builds have separate provenance.

- Run `test_wave_options.exe` and `test_wave_rows.exe` with defaults.
  Eleven options, 40,000 kernel rows and 130 seeds of 60 ticks passed.
  Under WSL GCC 13 the room differential with seed 1, 400 cases and
  300 s limit passed 69,866 checks. Worker policy and pool tests passed.
- Run `tools/water_renaissance/witness.py run OUT --bin EXE --starts 0 --scenes glug3,glug5,glug9,ledge,vessels,silly,adv2 --jobs 3 --law workers=6`,
  then `exact` against the [saved reference](waveflow-renaissance-2/witness-reference-game.json).
  All seven matched. The separate `vessels ticks=1900 headflow=16 settling=180 workers=6`
  probe retained 5,752,800 units, last moved at 579 and refused no chunks.
  It does not change the default.
- Headless Godot with isolated profile and `-- --desk --pilot-by-instance`
  passed Auto boundaries, picture beat, gallery, original access (16),
  Character (209) and breakable lifetime (22). Focused standalone tests
  had no separate watchdog unless noted above. No fresh Web, second
  machine, long-route replay or owner visual acceptance is claimed.

For the portable evaluator run `python tools/water_renaissance/package_windows.py OUT ENGINE`
against the published pair, or append a locally built DLL and its
compilation JSON. Extract the zip to a short writable folder and run
`Open WaveFlow II.cmd`. It uses an isolated Profile and requires Vulkan.

## Entry 9 · Linux compatibility and second Windows comparison

The [first hosted producer](https://github.com/techrote/cybersand/actions/runs/53108486255)
reproduced the local Windows DLL byte for byte. The Linux library
`b957c4b21eaa08838d979f4ecb586d797e5c6bc178118cf436deb6db9898802d`
failed `bash tools/check_linux_runtime_floor.sh` with GLIBCXX 3.4.31.
Disassembly located calls to `_M_replace_cold` in processor topology
path construction and retune refusal text. A fixed buffer for the bounded
Linux path and direct string construction for refusal keep the older ABI.
This changes no Water coefficients or worker policy.

The [replacement producer](https://github.com/techrote/cybersand/actions/runs/53110256459)
uses `24564d6064ce4efef2da4f64fa2a381c4293cccb`.
Both native producer workflows are intentionally stopped after the build
jobs to avoid running downstream cases against an uncommitted selection.
The application run uses the committed pair. The updated Windows DLL is
`deaf977550268c9d35a4181aefd8dfd16b9efccc4940ea6f195d7334353dcf0c`.

[Repeated checks](waveflow-renaissance-2/qualified-tests.txt) used the
same commands as Entry 8. All eleven options and seven exact traces passed
again, including refusal and resume. The room reference and worker policy
also passed. The [second Windows rows](waveflow-renaissance-2/qualified-native.txt)
use the same main executable and paired order. Both arms ran more slowly
in several scenes. Compare within a window. A request for 24 workers used
six to twelve and gave no consistent advantage on the tight openings.

| Scene | Main ms/tick | Candidate ms/tick | Ratio |
| --- | ---: | ---: | ---: |
| Flood | 4.247 | 1.468 | 2.89× |
| Glug | 5.363 | 1.919 | 2.79× |
| Deep connected shafts | 7.464 | 1.610 | 4.64× |
| Water Silly | 2.433 | 1.130 | 2.15× |
| Water Silly Advanced | 2.372 | 0.943 | 2.52× |
| Water Silly Advanced 2 | 3.142 | 1.160 | 2.71× |

The [second Vulkan summary](waveflow-renaissance-2/qualified-flood.jsonl)
again matches all four states at tick 361 and the same Water total.
Fresh pictures/s rose from 38.1 to 59.6 in the
[first main](waveflow-renaissance-2/flood-080342-fwd-w6-Main.json)
and [candidate](waveflow-renaissance-2/flood-080342-fwd-w6-Cand.json)
comparison. Turn interval p95 fell from 24.3 to 17.4 ms.
In [candidate](waveflow-renaissance-2/flood-080432-rev-w6-Cand.json)
then [main](waveflow-renaissance-2/flood-080432-rev-w6-Main.json)
order, fresh pictures/s were 59.6 and 35.8, p95 17.3 and 25.5 ms.

The hosted Windows archive reproduced the updated DLL exactly. The hosted
Linux library `edc106e432212676161438ec6ce8aa0cb37bb75246294e79143cb10c14ea3fd9`
passed the same floor check with GLIBC 2.33, GLIBCXX 3.4.30 and CXXABI 1.3.9.
The combined floor is GLIBC 2.34 with the unchanged Rapier library.
Both archive IDs and ZIP digests are pinned in the
[runtime selection](../../tools/cumulative_mechanical/runtime-selection.json).

## Entry 10 · Scalar fallback and selected candidate

[Hosted UBSan](https://github.com/techrote/cybersand/actions/runs/53110263478/job/164462669477)
caught a shift by 64 when a 256-wide chunk bypassed the vector row
kernels. A zero mask still cannot be shifted by its width. The scalar
path now skips the mask test for halves wider than 64. The existing
`make CXX=g++-13 wave-rows-sanitize` passed in WSL with the original
60 seeds, 40 ticks and 40,000 kernel comparisons. No assertion changed.
The superseded application run was stopped. Before it stopped, the
[Windows retained Water fault probe](https://github.com/techrote/cybersand/actions/runs/53112149230/job/164468276957)
failed initial Barrel presentation and both draw probes. The
[previous Structures selection](https://github.com/techrote/cybersand/actions/runs/52630084922/job/162865920130)
failed the same two checks. Retain this gap separately from the passing
Water Lab coverage.

The [candidate producer](https://github.com/techrote/cybersand/actions/runs/53113069984)
uses `86e0901856c5a90be4b69332e2bca0d78bac956f`. The supported Windows
build produced `f5f9ad5aa255851f0e84c0aaa3ee3cb87f21fe50fda94ccc832e3d7547c4af83`.
[Tests](waveflow-renaissance-2/candidate-tests.txt) repeat the options and
seven exact witnesses. [Native rows](waveflow-renaissance-2/candidate-native.txt)
use Entry 8's protocol. State agreed for both arms and one and 24 requested
workers. At 24 requested, six to twelve were used, with Glug at 1.823 ms.

| Scene | Main ms/tick | Candidate ms/tick | Ratio |
| --- | ---: | ---: | ---: |
| Flood | 3.982 | 1.125 | 3.54× |
| Glug | 4.784 | 1.744 | 2.74× |
| Deep connected shafts | 7.366 | 1.637 | 4.50× |
| Water Silly | 2.212 | 1.043 | 2.12× |
| Water Silly Advanced | 2.082 | 0.890 | 2.34× |
| Water Silly Advanced 2 | 2.916 | 1.161 | 2.51× |

The [Vulkan Flood repeat](waveflow-renaissance-2/candidate-flood.jsonl)
matched the previous tick 361 state and total across all four processes.
[Main](waveflow-renaissance-2/flood-083439-fwd-w6-Main.json) and
[candidate](waveflow-renaissance-2/flood-083439-fwd-w6-Cand.json) delivered
35.7 and 59.6 fresh pictures/s, turn interval p95 25.5 and 17.2 ms.
In [candidate](waveflow-renaissance-2/flood-083518-rev-w6-Cand.json)
then [main](waveflow-renaissance-2/flood-083518-rev-w6-Main.json) order,
fresh pictures/s were 59.6 and 36.8, p95 17.3 and 25.2 ms.

The hosted Windows DLL matched byte for byte. The Linux build
`d204cc302bcf4ca5b312d783bdb7560dcafab0c6a3a541cb97ff1f5c362142fa`
passed the same floor check. Both build jobs succeeded before cancellation
of downstream work in favour of the selected application workflow.
