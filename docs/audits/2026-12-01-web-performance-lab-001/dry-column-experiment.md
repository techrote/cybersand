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

The new lifecycle translation unit first passed a C++20 syntax check with
`-Wall -Wextra -Wpedantic -Wconversion -Wshadow`. The subsequent hosted
qualification is retained below. Keep the flag off if hashes differ, if a
useful gain is not observed, or if unacceptable regressions outweigh it. No
physical simulation law or production profile is changed by this experiment.

## First hosted candidate: correctness passes, broad promotion rejected

[Run 46556347992](https://github.com/techrote/cybersand/actions/runs/46556347992),
[job 142332287153](https://github.com/techrote/cybersand/actions/runs/46556347992/job/142332287153),
completed successfully at source
`63722e63ad8a29c1d9ac26905184cbc2caa73e6c`. It used GCC 13.3, `-O3 -DNDEBUG`,
ordinary laboratory clocks disabled, and a four-logical-CPU GitHub Ubuntu 24.04
cloud host. The candidate's only extra compiler flag was
`-DCYBERSAND_PERFORMANCE_DRY_COLUMN`. These are native-core results; no browser,
Godot, Rapier or owner-hardware performance is inferred from them.

All 72 ordinary and 72 candidate rows passed the strict receipt validator.
All 24 fixture/worker comparison groups retained identical complete physical,
state and content hashes, including repetitions. The independent lifecycle
streams matched across both executables and worker counts 1/4:

- The delayed-activation corpus had exactly 328 witnesses in each stream,
  with scenario counts 80/82/82/84. It covered first Water admission after the
  long dry interval and epoch rollover, masks, partial regions, erasure and
  second activation.
- The existing empty-derived corpus had exactly 1,416 field values in each
  stream: 177 complete eight-field checkpoints. Every field matched.

The first workflow accepted a nonempty old lifecycle stream with eight fields
and did not include that suite in its lifecycle filename hash glob. Artifact
revalidation explicitly checked all four 1,416-value streams and hashed their
executables and outputs. The original source-bound workflow and receipt are
retained unchanged; a subsequent workflow tightens those two admission checks.

The [machine-readable result](dry-column-native-results.json) retains all 24
comparisons, per-repetition distributions, pooled raw p50/p95/p99/max, cold
ticks, setup, nested Wave phases, build/input hashes and lifecycle verification.
The native artifact is `15443288689`, ZIP SHA-256
`7c11b0486d1fe547705e0902a75733c6bd7081a3a18521fb7e336cb89a72985f`.

| Fixture | Change in median tick time, 1 worker | Change in median tick time, 4 workers |
| --- | ---: | ---: |
| empty512 | -2.8% | +2.3% |
| near-empty512 | **-12.1%** | **-3.1%** |
| wave512 | +1.9% | -0.2% |
| representative1024 | +0.3% | -1.1% |
| current-mixed1024 | -0.4% | -2.1% |
| sparse512 | -1.2% | +3.4% |
| sparse1024 | -0.1% | +1.1% |
| sparse2048 | -0.5% | +2.1% |
| dense2048 | **+4.9%** | **+5.4%** |
| active-front512 | +0.8% | -0.4% |
| resting1024 | -0.1% | +2.8% |
| masked-wave512 | +0.9% | 0.0% |

Negative values mean less elapsed tick time. Each comparison divides the median
of three candidate per-run p50 values by the equivalent ordinary median. The
ordinary full campaign preceded the candidate full campaign, so small ratios
remain exposed to host drift and are descriptive. Dense2048 has only 16
measured ticks per repetition; its tail quantiles describe those observations,
not a long-run worst-case estimate. Empty/resting microsecond denominators are
especially sensitive to small absolute changes.

The targeted near-empty one-worker median moved from 0.754 ms to 0.663 ms,
while dense2048 moved from 159.039 ms to 166.851 ms. Nested column p50 moved
about -23.1% and +6.9% respectively. The experiment therefore stays default-off
and is rejected for broad promotion in this form. The smaller dry-world win
does not justify hiding the dense-world regression. Comparisons with the first
`f70455b5` campaign are not used to infer this change's effect: those runs had
different cloud-host performance.

## Independent review and bounded follow-up hypothesis

The separate browser-scheduling lane reviewed the committed no-op path. It
confirmed that masks can only produce conservative false positives, that the
head pass assigns every row's dry/solid/Oil flags and zero weight before a
consumer can read them, and that a spill-weight read requires positive mass.
The preceding chunk can carry head, but does not import positive mass into the
skipped settling pass. The review found no additional semantic defect. This
is a separate mission-agent technical review, not an external human approval.

Disassembly of the retained GCC candidate `candidate-world.o` identifies a
concrete extra cost in `wave_column_task_impl<true>`: its Water gather arm at
offset `0x14d0` extracts the quantity, executes `setne`, and performs
`or %r11b,0x78(%rsp)` for each Water cell. The ordinary object has no equivalent
stack-byte read/modify/write. Both gathers are scalar, so this evidence does
not establish lost vectorization. It suggests testing whether short-circuiting
an already-true column flag removes repeated wet-column work. That mechanism
has not yet been qualified as the cause of the measured regression or as a
successful revision. Any follow-up must retain this first negative result and
repeat the complete correctness and timing comparison with its own source pin.
