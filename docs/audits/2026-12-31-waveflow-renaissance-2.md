---
title: WaveFlow Renaissance II journal
status: Current
document-kind: audit
scope: Chronological WIP journal of the December 2026 Wave performance, fidelity-tier and Water character work; draft branch only, no owner acceptance implied
last-reviewed: 2026-12-31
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
