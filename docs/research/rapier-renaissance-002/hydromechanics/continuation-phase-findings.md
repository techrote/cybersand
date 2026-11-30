---
title: Causal Wave continuation-phase findings
status: Current
document-kind: reference
canonical-for: [rr002-wave-continuation-phase-findings]
scope: Source-rebuilt native diagnostics and a one-variable experimental intervention; no production optimisation
last-reviewed: 2026-11-30
related-documents: [README.md, native-active-environments.md, continuation-experiment-protocol.md, requirements-and-opportunities.md]
---

# Idle boundary work changes a later Wave trajectory through continuation phase

The observed later material-state difference between repeated and retained dry masks is caused by a specific Wave continuation variable in the bounded fixture. Different idle prefixes produce different executed-round counts. Aligning only `state.round` before the common Water insertion removes the material and face-flux difference. With the same subsequent mask protocol, the recorded full physical hash also agrees. This is a causal diagnostic result, not a qualified production retention policy.

## Evidence and exact identities

The [verification summary](evidence/phase-intervention-summary.json) binds all raw, metadata, apparatus and binary identities and contains 36 cross-run assertions over 52 successful native runs. The source is accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. The unchanged-source standalone diagnostic binary is SHA-256 `8c1a9dd38df2a696009fa101f5269577e38763dc130ed4e2c27870b8b7d99f6c`; the explicitly instrumented/intervention binary is `8fa99e61b7a53f2f08a3741e6b95aa341b1460d04e6410663b024f6a17706fbe`.

Neither is the accepted GDExtension binary. The experimental binary adds a guarded getter/setter in a temporary source copy; its exact source insertions, original/patched hashes, compiler and command are in each variant's metadata. Repository native code is unchanged. No Godot, Rapier, rendering or live body dynamics participates.

| Archive | Runs | Purpose |
|---|---:|---|
| [Common-suffix control](evidence/native-common-suffix-01/archive-manifest.json) | 16 | Four protocols × one/four workers × two repeats |
| [Instrumentation-only control](evidence/native-phase-control-02/archive-manifest.json) | 4 | Same accessor build, no phase write; exact parity with unchanged-source records |
| [Phase aligned to zero](evidence/native-phase-zero-01/archive-manifest.json) | 16 | Change only the Wave phase immediately before reactivation |
| [Phase aligned to 480](evidence/native-phase-480-01/archive-manifest.json) | 16 | Recover the original repeated-prefix trajectory from either idle history |
| [Refused first build](evidence/native-phase-control-01/archive-manifest.json) | 0 | Research method inserted inside an anonymous namespace; compilation failed before any physical observation |

The fixed world, mask, four-cell event and four protocols are specified before execution in the [protocol](continuation-experiment-protocol.md). “Tick 240” in these records is a zero-based apparatus loop index: the insertion occurs after 240 completed native ticks and before the 241st call. The final state follows 360 calls. No configurable random seed is used: accepted-main material sampling hashes coordinates, tick index and stream, while Wave's transfer phase is retained explicitly. [Native deterministic sampling](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world.cpp)

## The common-suffix control resolves the first confound

Before reactivation, all four protocols have content hash `8dcfa03aef569ee3`, identical quantities and the same body mask. Repeated clear/reinstall has executed 480 Wave rounds; retained-mask handling has executed 180 before becoming idle. Both have completed 240 native ticks.

| Idle prefix | Active suffix | Prefix Wave rounds | Final content hash |
|---|---|---:|---|
| Repeated | Repeated | 480 | `eaa93ed3047a0649` |
| Repeated | Retained | 480 | `eaa93ed3047a0649` |
| Retained | Repeated | 180 | `73f5ba67bc26a7d7` |
| Retained | Retained | 180 | `73f5ba67bc26a7d7` |

Thus the different material trajectory follows the idle prefix, even with an identical active suffix. Changing the continuing obstacle protocol alone after a common prefix does not change the observed cells or face flux during this 120-tick active interval. It does change the full physical hash, so the two continuing protocols are not interchangeable continuation states merely because their current material contents agree.

The first content difference appears immediately after the common insertion and next native tick. At the endpoint, the repeated-prefix versus retained-prefix pair differs in **535 cells**, including **61 material IDs** and 535 Water/state-a quantities. State-b and temperature are identical. Total Water is exactly **5,819,100** in every run. Water quantity L1 difference is **698**, maximum per-cell difference is **14**, and signed quantity difference is zero. The horizontal Water centre-of-mass difference is about **−0.0003320 cells** and the vertical difference about **−0.00000103 cells**. The effect is exact-state significant but small in this global spatial moment; no perceptible mechanical effect is asserted.

There are 1,323 differing retained-flux faces, with flux L1 difference 264,729 in native retained units. All runs have zero body contacts and zero ballistic parcels. Independent quantity and material census checks pass. One/four-worker and repeat parity holds within each protocol. Full per-cell and per-face differences are retained in the [lossless analysis archive](evidence/native-common-suffix-01/continuation-analysis.json.gz).

## The one-variable intervention identifies the mechanism

The accessor-only build with reset value `-1` reproduces the unchanged-source content, full physical and quiescent hashes, every recorded content/quantity/contact trajectory, final cell changes and retained face flux. The research accessors themselves therefore do not explain the result.

Setting only Wave `state.round` to zero immediately before the common insertion makes all four protocols produce content hash `b154220a85bc7e64` and identical recorded material/flux trajectories. The actual phase ends at 240 after the 120 active ticks with two substeps. Under a common active suffix, the full physical hash also agrees despite different idle histories.

Setting the phase to 480 is a stronger reconstruction control. All four arms now reproduce the original repeated-prefix material/flux trajectory and final content hash `eaa93ed3047a0649`. Their full physical hashes agree with the original arm having the same active suffix. This is not a zero-phase special case or a change that merely suppresses Water motion.

The source explanation is direct. [`advance_wave_flow`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world_wave.inc) returns before advancing the round counter when no tasks exist. Each executed substep increments the counter. The integer transfer rule uses a threshold whose low 12 bits include `3093*y + 2333*round` plus a column offset. That phase determines how retained fractional flux becomes whole Water units. A constant flux averages correctly over the full phase cycle, but a different starting phase changes a transient evolving field. This fixture launches no parcels, so a spill-selection outcome is not required to explain the observation.

The investigation therefore distinguishes a work-dependent retained phase from generic worker scheduling or a consumed random-number stream. The observation is reproducible with one worker and no rigid-body engine. It does not implicate Rapier.

The computational investigator independently reduced all 52 records, including complete retained cell/flux arrays, with 312 checks. That review confirms common-suffix attribution, accessor parity, the 535-cell/698-unit L1 difference, phase-zero alignment and phase-480 reconstruction. Native hash equality is treated as equality of the recorded digests, not as a claim to have compared an unavailable complete serialized World. [Independent computational review](../computational/cross-review.md) · [Review record](../computational/evidence/wave-phase-independent-review.json)

## Consequences and limits

Repeated mask installation is not only an execution-cost question. Removing redundant work can also change a future native phase unless the architecture explicitly defines the intended semantic clock. Conversely, advancing a phase in sleeping worlds is itself a physical-continuation change and needs qualification; it is not automatically a safe fix.

This does not mean every optimization that skips Water calculations changes phase. The frozen PERF-ENGINE-001 Wave v2 candidate preserves solve-set/task selection and round advancement while eliding certified no-op work inside selected tasks. An [independent source reconciliation](cross-review-perf-wave.md) finds no conflict with that candidate's exactness claim, and separately identifies a moving-mask coverage limitation in its frozen research harness.

The next design question is whether this phase should follow executed Wave rounds, semantic native time, a local fluid region or another declared rule. Each choice has consequences for deterministic continuation, chunk activation, active/idle transitions, persistence and interaction with actual moving boundaries. The source currently gives it a work-dependent meaning. This mission does not choose or install a successor.

The 28-cell dry clearance, four-cell insertion, fixed mask and two phase values are deliberately narrow. Changing contact eligibility, a moving mask, reactive materials, region boundaries, ballistic launches or saved continuation can expose additional state. The existing active-Water retained-mask negative control also shows that avoiding mask publication does not consistently reduce total native tick time when real Wave work dominates.

Timing values from this block are not used as optimisation estimates. Per-tick content hashes sweep stored cells outside the timers and can affect caches. The principal investigator also reported concurrent evidence publication, which can add shared CPU/I/O noise despite no concurrent Godot/native benchmark. The earlier separately coordinated performance records remain the evidence for idle-work amplification.

## Reproduction

Use the [native runner](../../../../tools/rapier_renaissance_002/hydromechanics/run_native.py) with scenario `dry_reactivation`, masks `static,static_retained,static_to_retained,retained_to_static`, warm-up 120, measured 240, workers `1,4` and two repeats. Omit `--phase-intervention` for unchanged source. Use `--phase-intervention -1`, `0` or `480` for the separately labelled accessor/intervention build. Preserve different output directories for every condition.

Run [analyze_continuation.py](../../../../tools/rapier_renaissance_002/hydromechanics/analyze_continuation.py) for exact cell/flux differences and [verify_phase_intervention.py](../../../../tools/rapier_renaissance_002/hydromechanics/verify_phase_intervention.py) for the cross-run controls. The latter expects the recorded directory names, making the tested evidence set explicit. Its assertions are causal controls, not production acceptance tests.
