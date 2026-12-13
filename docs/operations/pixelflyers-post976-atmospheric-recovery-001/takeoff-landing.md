---
title: PixelFlyers calm native-pad takeoff and controlled landing
status: Current
document-kind: research
scope: Exact-source local ordinary-key Wisp departure, measured contact, controlled landing and retained diagnostic limitations
canonical-for: [pixelflyers-post976-takeoff-landing-evidence]
last-reviewed: 2026-12-13
related-documents: [README.md, atmosphere.md, ../pixelflyers-post976-owner-guide.md]
---

# Calm native-pad takeoff and controlled landing

**Local diagnostic Linux result: PASS, 13 December 2026.** The strengthened
[actual-host fixture](../../../godot/tests/pixelflyers/test_post976_takeoff_landing.gd)
completed 7,154 checks with no failures. It uses the production launcher, Main,
cellular World, current physical owner and pinned Rapier. This establishes one
compact calm Wisp operation; hosted Windows qualification and owner assessment
remain separate gates.

The scenario authors a stock manual Wisp 0.25 cells above a finite native Wall
pad at `[64,416,384,16]` in a 512 × 512 world. After setup, ordinary P/W input
events provide the only pilot commands. Bounded feedback chooses the W key
from observed height and velocity. The fixture never writes a body pose,
velocity, sleeping state, gravity, terrain or solver state during flight.
Stock gravity remains 156 cells/s², mass remains 2, the thrust limit remains
760, and hover assistance remains off.

## Observed physical operation

| Required witness | Executed observation |
| --- | --- |
| Initial ground support | Eight reported contacts with summed measured impulse 21.183121 at physical tick 4; 60 stable observations through tick 63. |
| Force-driven departure | Ordinary W produces measured thrust up to 751.755798; clearance exceeds 40 cells at tick 126 with no contacts. |
| Airborne hold | 183 successive airborne observations; the final 90 hold observations satisfy height 90 ± 8 cells and vertical speed below 10 cells/s. Hold completes at tick 308, clearance 88.562256. |
| Controlled touchdown | First **nonzero measured contact impulse** at tick 737: eight contacts, summed impulse 13.493832, bottom clearance 0.009247 cells. |
| Pre-contact approach speed | **5.131941 cells/s** at immediately preceding completed tick 736, below the unchanged 16 cells/s limit. This is the observed preceding-step speed, not a claimed substep impact velocity. |
| Settled landing | 60 stable observations through tick 797; final clearance −0.000183 cells and velocity approximately `(9.3e-10, 4.2e-9)` cells/s. |
| Calm and attitude bounds | Maximum sampled wind 0; maximum clearance 88.566101 cells; maximum absolute tilt 0.000479495 radians. |
| Physical/native continuity | Both copied native and physical ticks advance from 4 to 797. There are 793 observations and one unobserved intervening tick, between 643 and 645 during descent. The touchdown observations 736/737 are consecutive. |
| Duration | Fixture receipt: 19.754616 wall seconds; complete wrapper process: 24.779743 seconds. These are not rendered FPS measurements. |

Ordinary automatic sleep remains permitted. The observed initial and final
resting bodies were awake, so this run does not independently qualify waking
an already sleeping aircraft.

## Exact source and runtime identities

| Item | Identity |
| --- | --- |
| Executed integrated source | `1968f2d2cb45e9ede1ac97e0305ecf46b6d1d7cf` |
| Fixture SHA-256 | `43559ae08730deea928e8dd91fd7edccb4441057c56be28a04dbed582fbb5df9` |
| Runner SHA-256 | `a7a6f85c299d7b5afa96d2535877c59a20fcb6d7af98d5ba7f8abac2377c3dae` |
| Executing native library SHA-256 | `12410b12b406bad710ab6d5f914060ca3f6c89774568959ea5ebb2590fa301a1` |
| Godot | `4.7.stable.official.5b4e0cb0f`, full revision `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88` |
| Godot executable SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Rapier | `0.35.2`; Linux binary SHA-256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| godot-cpp | `101ae38034304346a46ea9ea84ae156d3e860496` |

The local native build preserves repository `-O3` settings. It used GCC 14.2
with external compiler garbage-collection memory parameters; the hosted Linux
gate uses GCC 13. This local result does not replace pinned hosted build
custody. The diagnostic native identity retains that compiler difference and
the earlier compiler-memory failures. Application/test hashes and executing
native bytes were verified unchanged across this run.

## Retained evidence and earlier observation

The execution bundle is retained at
`/tmp/pixelflyers-post976/qualification-takeoff/`; raw logs and full traces are
excluded from Git. The strengthened run is `attempt-2-measured-support/`.

| Evidence | SHA-256 |
| --- | --- |
| Strengthened `receipt.json`, including every observed step | `1285cae1148c2a2c90b1dd2b30d0f0943ae79f6fd365d3f1df615c3c60e34b37` |
| Strengthened `verified.json` | `f16a4fb44c8c6a7cd1c08f94f5be2036c650373b4f1833c8c77eb7589c49ff8e` |
| Strengthened `takeoff-landing.log` | `c7ac739669ed2f518fa917244ffdffe01248d78a942d7c73a689547b2f63298e` |
| Original `attempt-1/receipt.json` | `3c472fb11d0e9d79ae8bda3e9e4a6e4929d54a12447754fe0c558918a041e3dd` |
| Original `attempt-1/takeoff-landing.log` | `02637679f1d185b835cf7af546663686a6a7af4613f136e7b071f902b708cf71` |
| Retained killed editor `import/import.log` | `b6354f16b8459dc19d5193c3f40a595a1e52931f8a415b10b2ef42cc1ba6c3a8` |

The original run at source `408e2a55a3693b6754d1311e5063c39ab1238096`
passed its then-current conditions. Trace review showed that Rapier first
reported speculative contacts with zero impulse at tick 722. Its 2.664105
cells/s reading preceded that manifold, not load-bearing touchdown. The same
retained trace shows actual support impulse 19.478518 at tick 729, preceded by
speed 7.605587 at tick 728. The fixture and independent runner were therefore
strengthened to require nonzero measured support impulse. The repeated run
above passes this stronger criterion; none of the original physical limits
were relaxed.

## Import provenance and reproduction

A fresh isolated editor import was terminated by SIGKILL (exit −9) after
5.331728 seconds, before fixture execution. Its original log and result remain
separate from the flight results. The subsequent executions reused only the
completed import metadata from specialist C's source
`408e2a55a3693b6754d1311e5063c39ab1238096` project at
`/tmp/pixelflyers-post976/qualification-repair/godot/.godot`. The transition to
the strengthened source changes executable fixtures only; production scripts
and native bytes are unchanged. Identical immutable Rapier files were
hardlinked within this mission's workspace to reduce duplicate memory use.

| Reused metadata | SHA-256 |
| --- | --- |
| `extension_list.cfg` | `74559a1fa37f0cc3ec8cdd83901f0ff4a1c98deff995b88509ff252dca7c1f4a` |
| `global_script_class_cache.cfg` | `526d077a82e2ce4ed959a74a90dd1201688a40bb9d14f6ae4dbdce83a8e91a5f` |
| `uid_cache.bin` | `c067435ef9ebc20301de1f172182905566f917378494970b326e6d7ee789a0ed` |

After preparing the exact source and pinned runtime, invoke the
[focused runner](../../../tools/pixelflyers/run_post976_takeoff_landing.py)
with `CYBERSAND_SOURCE_REVISION` set to the executed full commit and
`--godot`, `--project`, and a new `--output` directory. Its 180-second process
bound retains failures and partial traces; the fixture has its own
150-second bound. Hosted Windows and Linux workflows execute this distinct
gate in addition to the original qualification population.

This headless result supplies no screenshot, conventional fixed-wing landing,
crosswind landing, payload-delivery arrival, damaged-aircraft landing, or
owner-machine performance claim. Those remain separately qualified or
explicitly unresolved in the mission register.
