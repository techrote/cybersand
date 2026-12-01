---
title: Dry Wave column no-op elimination experiment
status: Current
document-kind: evidence
scope: Default-off native experiment; promotion requires equal-work correctness and timing receipts
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [native-lane.md, ../../operations/web-performance-lab.md]
---

# Dry column experiment

The first source-bound native campaign at `f70455b50cf54e7caaa85b82b343cb11b9b4b26c`
showed that near-empty512, containing Sand and walls with zero Water, still spent
about 90% of its one-worker tick in Wave. Column work accounted for 59% of that
Wave time. Generic material writes wake Wave caches because later Water motion
depends on current terrain. This experiment retains those wake and state
transitions and targets only arithmetic that is a no-op on a dry task column.

## Candidate and invariant

`CYBERSAND_PERFORMANCE_DRY_COLUMN` is an explicit, default-off compile flag in
`World::wave_column_task_impl`, in `native/src/world_wave.inc`. During the
existing column gather, a local boolean observes whether any selected cell
contributes positive Water mass. Clean-Empty certificates contribute zero;
excluded cells and solid/Oil cells contribute negative sentinel values. A body
mask can replace gathered positive mass with a negative sentinel, so the
boolean can conservatively retain the ordinary path when it is unnecessary;
it cannot certify a positive-mass column as dry.

| Pass | Why its omitted work is a no-op when every gathered mass is nonpositive |
| --- | --- |
| Vertical settling | The carry starts at zero. Empty cells only update local destination bookkeeping. Negative cells only clear that bookkeeping. No positive quantity can move or be retained. |
| Spill support classification | It writes zero scratch weight for empty/solid rows and records no falling units. The following mandatory head pass writes those same zero weights before any consumer reads them. |
| Wet-stack depth classification | The mandatory head pass assigns empty or solid/Oil flags to every nonpositive row. No row has the wet bit, so the depth pass only advances its index. |

The head pass remains mandatory: it reconstructs derived flags and preserves
Oil-lid versus rigid-ceiling behavior, including continuation from a neighboring
chunk. Scatter, dry/clean marks, retained flux, smoothing snapshots, flux/apply
passes, quiet/woken state, solver rounds, body impulses and task dispatch remain
unchanged. The candidate adds no persistent cache or allocation. The ordinary
build does not include its boolean or branches.

A whole-Wave early return for zero Water was rejected as a design: Wave's
physical identity includes retained flux, derived head/meta, quiet/woken,
dry/clean state and the round counter. Those fields can affect later admission.
The candidate's unit of proof is one already gathered column in one pass.

## Required evidence

The full registered twelve-fixture corpus compares identical compiler settings,
instrumentation mode, worker requests, warmup and measured ticks with the flag
off and on. Every physical/state/content tuple must match before any timing
ratio is considered. Dense2048 remains a regression control: its wet columns
retain the ordinary arithmetic but pay for the added observation.

The independent
[`web_performance_dry_column_lifecycle.cpp`](../../../tools/bench/web_performance_dry_column_lifecycle.cpp)
executes four 300-tick scenarios. Their first Water admission follows 260 dry
ticks and the initial update-epoch rollover. The scenarios cover one/three
Wave substeps, smoothing, spill, Oil lids, a moving/cleared body mask, partial
simulation regions, erasure of previously wet cells and a second activation.
They retain 328 complete witnesses, including immediately after commands and
after semantic ticks. Compare every witness across ordinary/candidate builds
and one/four workers, ignoring only the explicitly recorded worker request.

The existing `native/tests/test_wave_empty_derived.cpp` provides an additional
independent lifecycle corpus: authored reopen, negative-coordinate seams,
paused retained flux, moving masks, taller-than-cache column groups and
unmasked/masked applicability. Its complete checkpoint stream must likewise
match between the candidate and ordinary build at one/four workers.

The new lifecycle translation unit passed a C++20 syntax check with
`-Wall -Wextra -Wpedantic -Wconversion -Wshadow`. This is not yet a dynamic
correctness or performance result. Hosted paired compilation and execution
must qualify the candidate. Keep the flag off if hashes differ, if a useful
gain is not observed, or if unacceptable regressions outweigh it. No physical
simulation law or production profile is changed by this experiment.
