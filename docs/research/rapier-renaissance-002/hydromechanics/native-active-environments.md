---
title: RAPIER-RENAISSANCE-002 active Water and mask workloads
status: Current
document-kind: reference
canonical-for: [rr002-native-water-and-mask-workload-research]
scope: Draft/HOLD diagnostic builds and prescribed-mask experiments
last-reviewed: 2026-11-30
related-documents: [README.md, source-models.md]
---

# Active Water, reactive materials and body-mask work

An unchanged prescribed body mask can keep otherwise settled Wave Water computation active even when the body is dry and separated from Water. A retained-mask experiment removes that repeated work, but a reactivation test exposes different later cell contents. Work amplification is measured; a semantics-preserving optimisation is not established.

## Scope and reproducibility

The [native harness](../../../../tools/rapier_renaissance_002/hydromechanics/native_water_probe.cpp) compiles unchanged native World sources from accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c` into a standalone diagnostic executable. It uses GCC 14.2.0, C++20, `-O2` and pthreads. The [runner](../../../../tools/rapier_renaissance_002/hydromechanics/run_native.py) hashes native inputs, its own source, probe source, compile command and binary. Source identity is checked before building; repeated configurations run in reversed order on alternating repeats.

There is no Godot, Rapier, renderer, adapter overlap ejection or live rigid-body dynamics. The body is a prescribed transient mask, so it does not autonomously respond to force. Direct raw-mask treatment does not model displacement of overlapped authoritative cellular material. This isolates native scheduling and material workload; it is not an integrated boat benchmark.

Each world is 256 by 256 cells with fixed Wall boundaries, a 248-wide Water pool, reserved cell/thermal capacity and Wave substeps=2. Full settings and source snapshots are retained. One and four native workers are compared on hosted Linux, not the owner's Ryzen/Windows machine. Per-tick timers cover only `World.tick` and mask preparation separately; ledger reads, contact reads and output are outside those timers. Results are descriptive measurements with two or three repeats, not a platform-wide speed prediction.

| Evidence set | Completed runs | Warm-up / measured ticks | Purpose |
|---|---:|---:|---|
| [native-mixed-01](evidence/native-mixed-01/native-metadata.json) | 48 | 60 / 240 | Flat, solid intrusion, quench and mixed reactive material activity |
| [native-retained-01](evidence/native-retained-01/native-metadata.json) | 16 | 120 / 360 | Repeated versus retained masks while Water is already active |
| [native-dry-clearance-01](evidence/native-dry-clearance-01/native-metadata.json) | 18 | 120 / 240 | A dry stationary mask above settled Water |
| [native-reactivation-01](evidence/native-reactivation-01/native-metadata.json) | 12 | 120 / 240 | Identical material event after the idle prefix |

Every set passed bounded execution, per-tick Water ledger closure, final independent Water/material census, and equality of full final physical hashes across repeated runs and tested worker counts within each scenario/mask configuration. Those are useful exact controls, not proof of equivalence between different protocols. No timed chunk or thermal-field allocation occurred.

## Representative active and reactive workloads

The flat control has no added material. The solid case drops a 32 by 8 Stone region above Water. The quench case uses Lava instead. The mixed reactive case combines Lava, submerged Sodium, Gunpowder and Rocket, a Wood platform, and an Acid region. Intermaterial rules, thermal effects and geometry revisions therefore coexist with moving boundaries. This is not a claim that this exact composition is an everyday owner scene.

Mask modes are absent, stationary but cleared/reinstalled every tick, and prescribed translation/rotation. The moving pose uses the same analytic function of semantic tick in each worker-count comparison. Different modes perform different mechanical/material work; they cannot be compared as equivalent optimisations.

The table reports means of per-run median `World.tick` times. [Raw per-tick arrays](evidence/native-mixed-01/native-results.jsonl.gz) and the [reduction](evidence/native-mixed-01/analysis.json) retain individual repeat medians, p95 values, contact observations and material totals.

| Material scenario | Mask | One worker, ms | Four workers, ms |
|---|---|---:|---:|
| Flat | None | 0.0005 | 0.0009 |
| Flat | Stationary | 3.4333 | 2.3115 |
| Flat | Moving | 3.4820 | 2.3962 |
| Stone | None | 3.6418 | 2.6618 |
| Stone | Stationary | 3.6526 | 2.6984 |
| Stone | Moving | 3.8376 | 2.8902 |
| Quench | None | 3.7353 | 2.6838 |
| Quench | Stationary | 3.8148 | 2.5083 |
| Quench | Moving | 5.3086 | 3.1169 |
| Mixed reactive | None | 4.3084 | 2.8837 |
| Mixed reactive | Stationary | 4.3940 | 3.0298 |
| Mixed reactive | Moving | 4.6488 | 3.1382 |

Active mixed cases produce reaction events, Steam and repeated hard-surface revisions; the workload is not an inert pool with decorative material. Quench cases record 225–256 pair events and peak Steam cell counts of 206–256; mixed reactive cases record 523–564 pair events, peak Steam 488–548 and 22 measured ticks with hard-surface revision changes. Values differ with the prescribed mask because it changes the physical workload.

Native phase timing limits worker-scaling interpretation. Across 240 moving-flat ticks, one worker spends mean total 883.9 ms in `World.tick`, including 473.4 ms column work, 274.7 ms flux work and 90.7 ms apply work. Four workers reduce total to 602.7 ms, with 258.5, 170.0 and 93.9 ms in those phases. In the moving reactive case, total time changes from 1196.6 to 776.7 ms; apply work changes much less than column/flux work. These are phase distributions, not evidence of perfectly parallel execution or equal whole-application latency gains.

## Negative control: retaining the mask while Water remains active

In flat and quench retained-mask runs, Water is already active. `static_retained` installs the same stationary mask once, then clears only transient contact observations at each later tick. The ordinary comparison clears and reinstalls the mask every tick. At these exact fixtures, final full physical/content/quiescent hashes and recorded per-tick contact, Water and Steam observations agree.

Retaining the mask reduces preparation from roughly 0.025 ms to 0.0015 ms. It does not consistently reduce `World.tick`: repeat-to-repeat differences change sign. This is a useful negative result. Removing invalidation calls is not evidence of a large whole-tick benefit while the same Water work must continue. [Raw results](evidence/native-retained-01/native-results.jsonl.gz), [paired checks](evidence/native-retained-01/analysis.json)

## Causal idle-work amplification

The dry-clearance fixture lowers the free surface to `y=160`. The 24 by 12 stationary mask remains centred at `(128,126)`, lower edge 132, leaving 28 cells of vertical clearance. It straddles chunk boundaries at x=128 and y=128. Water and body do not touch. After 120 warm-up ticks, all measured modes have zero Water movement and zero transient contacts, and identical final material-content hash `8dcfa03aef569ee3`.

| Mask protocol | One-worker median mean, ms | Four-worker median mean, ms | Wave chunks solved over 240 ticks |
|---|---:|---:|---:|
| No mask | 0.000471 | 0.000474 | 0 |
| Clear/reinstall stationary mask | 3.084852 | 1.904523 | 960 |
| Retain stationary mask | 0.001099 | 0.001102 | 0 |

Repeated masking executes 5,760 Wave tasks. Mask preparation itself is about 0.025–0.027 ms, much smaller than the reactivated World work. The major difference is after the mask boundary, within native Wave work that the update wakes. This does not implicate Rapier solver cost. [Raw result](evidence/native-dry-clearance-01/native-results.jsonl.gz), [repeat distributions](evidence/native-dry-clearance-01/analysis.json)

The source mechanism is explicit: accepted-main `World::clear_transient_obstacles` and `set_transient_obstacle` invalidate pressure input and wake Wave chunks and nearby cell work. Wave active-chunk selection includes active neighbourhoods. A stationary mask is not recognised as unchanged geometry by this protocol. [Accepted mask implementation](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world.cpp)

Full physical and quiescent hashes nevertheless differ. Equal material cells do not mean equal future-affecting state: Wave sleep, cache, flux and rounding state enter those hashes. The retained-mask protocol remains an experiment.

## Reactivation rejects premature equivalence

The next experiment repeats the dry idle prefix and inserts four Water cells at `(80..83,159)` at tick 240. It advances another 120 ticks. Each mode continues its own mask protocol after the insertion.

Repeated and retained masks have equal total Water quantity, 5,819,100 units at the end; all contact observations remain zero. Final cell contents differ:

| Protocol | Final content hash | Measured moved-cell count |
|---|---|---:|
| No mask | `73f5ba67bc26a7d7` | 155,705 |
| Retained dry mask | `73f5ba67bc26a7d7` | 155,705 |
| Repeated dry mask | `eaa93ed3047a0649` | 152,152 |

The difference repeats exactly across both runs and one/four workers. Per-tick Water totals, Steam counts and contact histories agree between repeated and retained modes; those observables alone would have missed it. [Raw results](evidence/native-reactivation-01/native-results.jsonl.gz), [paired checks](evidence/native-reactivation-01/analysis.json)

The computational investigator identified an essential limitation: because post-event mask handling still differs, this result does not isolate latent state from the idle prefix. Continued clear/reinstall can also cause divergence. A common-suffix experiment, with identical handling after the material event, is needed to distinguish those explanations.

A source-backed candidate mechanism is Wave rounding phase. `advance_wave_flow` returns before incrementing `state.round` when no tasks exist; active substeps increment that phase, and `wave_transfer` uses it for low-discrepancy rounding. Repeated zero-motion work can advance a future-affecting arithmetic phase while a sleeping control does not. Other cache/sleep state also differs. Current records do not expose the phase directly, so this is a hypothesis requiring a diagnostic, not an exclusive explanation. [Wave implementation](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world_wave.inc)

## Opportunity and qualification requirements

The subsequent [52-run common-suffix and phase study](continuation-phase-findings.md) resolves the bounded reactivation mechanism: the idle prefix changes Wave's retained round phase, and aligning that one variable removes the material/flux difference. It also quantifies the difference at 535 cells and 698 Water quantity units of L1 distance while total quantity remains identical. This strengthens causal understanding without qualifying retention as a production optimisation.

The candidate opportunity is reducing redundant geometry invalidation and consequent native work for unchanged dry boundaries. It is not yet ranked as a qualified optimisation. A successor must preserve intended wake, observation and future-state semantics, distinguish physical state from deterministic scheduling policy/cache maintenance, and retain correct behaviour after real geometry changes.

The next experiment should record Wave rounds and per-cell differences, compare different idle prefixes with a common continuation, then separately align arithmetic phase or wake policy in explicitly labelled diagnostic variants. Retain reactivation, reactive-material contact and body movement cases. A faster path is not equivalent if it changes required deterministic continuation, drops observations or misses a real boundary change.

A new Rapier solver cannot remove native Wave work triggered by the application-side mask transaction. Conversely, native worker allocation cannot be selected from standalone timings: Godot, Rapier, presentation, owner CPU topology and synchronisation compete in the complete application.

## Reproduction

```sh
python3 tools/rapier_renaissance_002/hydromechanics/run_native.py \
  --output /absolute/path/to/new-mixed-record

python3 tools/rapier_renaissance_002/hydromechanics/run_native.py \
  --scenarios dry_clearance --masks none,static,static_retained \
  --warmup 120 --measured 240 --repeats 3 \
  --output /absolute/path/to/new-dry-record

python3 tools/rapier_renaissance_002/hydromechanics/run_native.py \
  --scenarios dry_reactivation --masks none,static,static_retained \
  --warmup 120 --measured 240 --repeats 2 \
  --output /absolute/path/to/new-reactivation-record
```

The runner bounds each process, retains failures, verifies accepted source identity, and keeps compiled output outside the repository. JSONL is losslessly compressed for this research mission; manifests bind original and stored hashes. The [reduction script](../../../../tools/rapier_renaissance_002/hydromechanics/analyze_evidence.py) reads either representation.
