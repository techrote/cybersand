# Independent completed-publication comparison

The owner-only optimization removes a duplicate dynamic-state refresh after the
base physics step has already collected completed linear velocity, angular
velocity and sleep state. It retains a fresh transform read for every body,
including sleeping bodies and query-flush edits, and preserves every detached
publication. The independent comparison completed **96/96 positive processes,
17,280 measured ticks, all 12 exact sampled physical traces, and four specifically
detected omitted-sleep/spurious-wake controls**.

## Sources and physical controls

Reference source is `76532204c61f51640a34ad3bff91900bd9e166bc`, tree
`cb77334f33577f1881e795a2a763cacd894bd323`. Candidate source is
`d546087429cd73ce8fe046b790e1a20ea6ed1afa`, tree
`09152d471ad9fa2de2c7b681a7f3d45ae47dc866`; its owner blob is the
`a0bc833ea` optimization. The sole application-file difference is
`godot/scripts/rapier_owned_session.gd`.

Both sources execute identical backend bytes
`902f32a576defb153ef659783a69825dc1e3fc7a1d2cdd4f71ac015bd6e48baf`,
native bytes `e8592177725abb9b0bb12e720599062dbce29ee2927e5f25d3be1e8ed2ab09fc`,
and pinned Godot `4.7.stable.official.5b4e0cb0f`. The backend source is independently
admitted at `98a07013f5d90cfe115669290ad273c1511df9b6`; the two application
checkpoints do not claim to be its build source. Native compiled inputs and build
tooling match both application variants.

`run_owned_comparison.py` checks source identities, allows precisely the owner
application change, and uses separate immutable Git-archive projects. The
inherited synthesis probe and active-motion tolerances remain byte-for-byte
unchanged. An additive sleeping scenario uses the same geometry, empty cellular
World and zero-gravity bodies, with sleep delivered through the owned command
queue. It verifies actual sleep bits, zero velocity and exact stationary poses.
Each source must reject omitted sleep and a deliberately injected wake before
timing is admitted. All original semantic-step, native-tick, publication and
physical-motion checks remain active. Final stage inventories were unchanged.

An initial admission attempt correctly refused the specialist's working tree
because it contained untracked executable source. The run used a fresh exact
source checkout instead; the custody guard was preserved. An eight-process
preflight and four negative controls passed before the full comparison.

## Measured result

Each profile uses four balanced interleaved repetitions, 60 warmup ticks and
180 measured ticks. The table reports the ratio of median whole-transaction
throughput and median publication duration. Neither the 0.02-pixel active oracle
nor earlier long-horizon failure exclusions were changed.

| Native workers | Bodies | State | Throughput ratio | Publication µs, before → after |
| ---: | ---: | --- | ---: | ---: |
| 1 | 32 | Active | 1.001283 | 42.0 → 25.5 |
| 1 | 32 | Sleeping | 1.131470 | 45.25 → 29.0 |
| 1 | 128 | Active | 0.954687 | 139.0 → 94.5 |
| 1 | 128 | Sleeping | 0.919419 | 142.5 → 84.0 |
| 1 | 256 | Active | 1.141152 | 289.25 → 150.0 |
| 1 | 256 | Sleeping | 1.120372 | 288.75 → 148.5 |
| 4 | 32 | Active | 1.183994 | 44.0 → 25.75 |
| 4 | 32 | Sleeping | 0.821988 | 64.5 → 37.0 |
| 4 | 128 | Active | 1.062700 | 188.5 → 108.25 |
| 4 | 128 | Sleeping | 1.342856 | 206.0 → 83.25 |
| 4 | 256 | Active | 0.910053 | 299.0 → 164.75 |
| 4 | 256 | Sleeping | 0.884319 | 309.75 → 188.25 |

Publication duration decreases in all 12 profiles, supporting the causal
reduction in repeated state reads. Whole-transaction ratios remain noisy:
median 1.031992, range 0.821988–1.342856, including the adverse four-worker
256-body results. Repetition ratios and full p50/p95/p99/worst phase distributions
are retained in the raw summary; they must not be replaced by the single median.

All four mission agents avoided other local engine/compiler/audit work during
09:16:07–09:19:34 UTC on 2 December 2026. The nine-CPU host's load nevertheless
rose from 2.57 to 5.22. External contention was not controlled. This supports
removing redundant work while preserving behavior; it does **not** establish a
general throughput improvement or performance equivalence. Fresh hosted
five-configuration comparisons remain necessary. No rendering-FPS, Windows or
physical-owner claim is made by this local campaign.

## Retained evidence

`owned-publication-abba-v1/summary.json` retains exact source/runtime/engine
identities, every positive and negative original process receipt, raw timing
samples, unchanged physical observations, configuration order, imports and source
inventory. `owned-publication-preflight-v1` preserves the smaller positive run,
and `owned-publication-preflight-refusal-v1.json` preserves the original source
admission refusal. Disposition remains Draft/HOLD.
