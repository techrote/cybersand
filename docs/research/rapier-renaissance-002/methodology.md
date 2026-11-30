---
title: RAPIER-RENAISSANCE-002 experimental methodology
status: Current
document-kind: reference
scope: Evidence classes, experiment identity, causal controls and limits for applied physics research
canonical-for: [rapier-renaissance-002-methodology]
last-reviewed: 2026-11-30
related-documents: [README.md, source-identities.json]
---

# Experimental methodology

## Evidence classes

| Class | Meaning | What it does not establish |
| --- | --- | --- |
| measured-current-host | An experiment executed in this mission, with original output and exact inputs | Owner-machine performance or physical acceptance |
| historical-measurement | Retained earlier numerical evidence at its original source and runtime | Current-source measurements |
| source-inspection | A behavior or invariant traced to exact committed source | Runtime execution, timing or human feel |
| experimental-variant | A deliberately changed apparatus, representation or coupling model | Accepted production behavior |
| analytical-model | An equation, bound or simulation of a stated mathematical model | A measured property of the whole application |
| hypothesis | A proposed cause or architectural opportunity awaiting discriminating evidence | An established bottleneck or guaranteed improvement |
| owner-observation | A dated physical evaluation stated by the owner | Instrumented measurements beyond that observation |

A negative or inconclusive experiment retains its original result and limiting conditions. No failed outcome is converted into a pass by dropping the failed case, loosening a gate after observation or using a different source without identifying it.

## Common run identity

Every numerical experiment records, directly or by a sealed manifest:

- Mission, experiment and fixture IDs, research question and evidence class.
- Application source commit/tree; apparatus commit and content SHA-256; any source delta or extracted supplementary source.
- Engine/addon/native identities, compiler/toolchain and relevant build flags.
- Host OS/architecture, available logical CPUs, affinity and known container limits.
- Native and Rapier worker configuration, including whether a setting was actually observed or merely requested.
- Fixed simulation time step, coupling cadence and actual sample age when available.
- Seed, world/geometry parameters, actual admitted bodies/shapes/contacts/constraints and capacity refusals.
- Warm-up, measurement duration, repetitions, instrumentation and competing concurrent work.
- Raw counts and time samples, correctness observations, process result and failure reason.
- Interpretation, competing explanations, limitations and the next useful experiment.

Unavailable fields are explicitly null or described as unobserved; guessed values are not substituted.

## Layer boundaries

Keep native cell ticks, coupling preparation, Godot-facing conversion, PhysicsServer calls, wrapper/solver stepping, rendering and whole-application latency separate. A timer surrounding `space_step` is an inclusive wrapper/engine observation, not an independently measured solver-only cost. Subtracting unrelated timers does not prove an uninstrumented phase.

A pure C++ force model, native World fixture, physics-only Godot scene and ordinary Workbench workload answer different questions. Their results remain separately labelled even when they use the same mask or parameter values.

## Causal design

Prefer one changed factor with a correctness control. Use repeated or alternating order where scheduler noise is relevant. Report per-run distributions and actual completed work; distinguish cold admission, unsettled evolution and settled state.

Experiments may test a small informative set before extending around a discovered knee. A reduced shape count is not by itself a speedup. An improvement that changes geometry, contact behavior, amount of completed work, sample age or authority requires an explicit quality/correctness account.

Hosted timing investigations are coordinated among this mission's researchers. Other independent missions may still use the shared host; concurrent load and virtualized topology remain limitations. CPU affinity is an experimental condition, not a claim of physical-core exclusivity.

## Quality and conservation

Pair speed with an appropriate behavior observation: occupied area, body/geometry identity, material quantities, finite poses, contact/constraint error, energy or momentum under an applicable closed-system model, rest drift, sample sequencing and manual-step count.

Mechanical energy is not expected to be conserved under friction, damping, actuators, imposed boundaries, reactive materials or accepted gameplay assistance. Measure the corresponding input/output terms or label the energy comparison incomplete.

No universal jitter, latency, penetration, throughput or boat-feel threshold is invented. Existing correctness contracts stay mandatory. New quality thresholds require analytical justification, matched-control evidence or an explicit owner evaluation.

## Source isolation and durability

Production files and dependency pins remain unchanged. Extracted source is addressed by commit and checksum. Other missions' active branches and dirty working trees remain untouched. Specialist branches are owned independently and integrated only as research assets.

Research checkpoints are committed and pushed during the session. Final synthesis identifies measured findings, contradictory results, unexecuted owner checks and successor questions. Draft/HOLD research apparatus is not a production-qualified evaluator.
