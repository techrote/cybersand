---
title: PIXELBOATS-001 implementation and qualification record
status: Historical
document-kind: audit
scope: Dated candidate checkpoints, original failures, source/runtime identity and pending owner acceptance
last-reviewed: 2026-11-30
related-documents: [../../systems/pixelboats.md, ../../systems/rigid-body-hydromechanics.md, ../../operations/pixelboats-evaluation.md]
---

# PIXELBOATS-001 implementation and qualification record

**Draft/HOLD. No main merge or physical owner acceptance.** Parent programme
[#806](https://github.com/techrote/cybersand/issues/806), integration branch
`integration/pixelboats-001-hydromechanical`. Mission began at 10:57:59 UTC on
30 November 2026 with one principal and exactly three sustained implementation
lanes. This record is evidence; the linked subsystem contracts own current use.

## Accepted starting point and excluded work

Fresh accepted main was `2e8d81dd9510657e537e52a6e9e493e9576bf89c` (PR #799).
PERF-ENGINE-001 #804 at `2331662877247ef53dc6fcbfef1b39641def14eb` contains
separately owned optimization research; its reported cold-start improvements
are not integrated or generalized here. Workbench-admission #800 at
`485cb89e7e50bdddb7681abfc6b271ed430cfc84` is also unmerged. Neither branch,
ObjectShard M4, nor the parallel Web mission supplies candidate source.

The supplied Wavy Boats video could not be retrieved in this environment.
No playback review is claimed; design follows the explicit programme brief.

## Early functional checkpoint

The actual ordinary Workbench hosts a compound Rapier motorboat, discoverable
through Pilot/Place and a prepared `--pixelboats` inlet. Controls, real forces,
camera, reset, live painting, named sea/feel profiles and authored Save/reopen
share the existing gameplay infrastructure. The hull is solid displacement
geometry. Its cockpit markings do not establish an interior water compartment.

The native candidate adds opt-in generic distributed lift, wet-surface drag,
quadratic entry resistance and bounded retained-flux wake feedback. Actual
Wave Flow impulses produce waves and signed currents without material emission.
Comparisons retain Current and Inertial Water; the periodic driver is explicitly
unavailable under those laws. No production default is promoted.

## Development evidence and limitations

Local native builds use Godot 4.7 `4.7.stable.official.5b4e0cb0f`, pinned
godot-cpp `101ae38034304346a46ea9ea84ae156d3e860496`, SCons 4.10.1 and accepted
Linux Rapier SHA-256
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
The host compiler is GCC 14.2.0/binutils 2.44, outside the release pin.
**All local native results are diagnostic, not a release qualification.**

Native-third library SHA-256:
`1f970638adc33fcb8cd15d4d288d908d20ef6bb1f1f9b45f2c16b903c3d521dc`.
The [frozen build input ledger](development-native-inputs.json) records the
uncommitted source bytes actually compiled. The earlier water-adapter witness
used native-second SHA-256
`6df41ea4f5ce693536f347ba9266b4a61681b2ed07b72c2b09504b8b093319f3`.

| Development witness | Observed result | Scope |
|---|---|---|
| Worker mailbox | 23 checks, 0 failures | Copied request, bounded capacity, generation, acknowledgement and pause |
| Native adapter Water forcing | 269 checks, 0 failures | Real native actuator and wake, exact material accounting |
| Real Rapier hydromechanics | 119 checks, 0 failures | Flotation, mass, throttle, entry, inversion and native waves |
| Evaluator custody helper | 18 tests pass | Partial/forged evidence, diagnostics, source/runtime and ZIP refusal |
| Native Wave suite | 38 cases pass | Existing plus bounded real forcing |

The attached development logs preserve process output, including numerical
motion observations. A 120° overturned hull evolved freely and settled inverted
near 186°; no self-righting controller is implemented. Flat, bow-down and loaded
entries at roughly 134–137 cells/second resurfaced. Extreme flat entry activated
the explicitly reported numerical impulse cap for two steps. These cell-unit
witnesses do not establish realistic SI calibration or enjoyable owner feel.

Early actual-host headless runs found and corrected real propulsor wetness
roundoff above one, JSON numeric-type round-trip mismatch, and lazy-panel cleanup
leaks. Subsequent false witnesses were corrected to use acknowledged pause and
the actual cleared-actuator cancellation contract. Original failed development
runs remain retained outside the final passing campaign; they are not rewritten
as passes. Impact spray exposed a semantic-throughput dip for further profiling.

## Source-bound qualification and evaluator custody

The mission workflow builds both native candidates from one committed source,
checks native and adapter regressions, runs graphical Linux and Windows through
the actual Main/Workbench host, seals the evaluator with a complete file ledger,
and executes it after fresh extraction in an independent Windows job. Run,
attempt, source tree, native bytes and original logs remain bound together.
The owner launcher verifies the entire payload and rejects source tampering.

Early repository checks: historical M11 consistency passes. All new document
links and corpus routes validate. The first documentation run correctly reported
six expected-fact references into an absent companion workspace. Materializing
the five exact files from the documentation workflow's pinned companion commit
`6a58311982941b75f46e22109a0829e5acb83c7e` resolves that environment omission; the
complete documentation gate then passes. Original failures remain retained. The
repository gate additionally correctly refuses stale published runtimes after
native edits. No old runtime manifest is relabelled. Lexical retrieval finds
33 of 35 canonical routes in its top results; the two new Pixelboats questions
rank 1 and 2. Retrieval is development evidence, not answer correctness.

At this early checkpoint, hosted execution and extracted Windows evaluation
are **pending**. No Windows package, target-hardware performance or physical
owner acceptance is asserted. Later dated entries below will name the exact
tested checkpoint and original run artifacts.

## Remaining work at the early checkpoint

Continue actual inlet wave tuning, ballast and angular response, hard-entry and
spray performance, graphical inspection, adverse ownership/reset cases and
source-matched Windows delivery. Flooding, drainage, physical slosh and trapped
air remain deferred pending a qualified hollow moving-boundary substrate.
