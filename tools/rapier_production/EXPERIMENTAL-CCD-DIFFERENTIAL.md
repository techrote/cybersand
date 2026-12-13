# Independent tightened CCD differential

The tightened translated-convex CCD experiment fixes the frozen 32-body fast
thin-wall positive in both adapters, but changes the same fixed-wall trajectory
when the body CCD flag is disabled. The frozen negative classification therefore
changes **CONTROL_INVALID → CONTROL_MISSED**. That result remains visible; it is
not a successful negative control or complete CCD closure.

The adopted production backend remains the separately qualified **8ff** build.
This report describes an **EXPERIMENTAL_NOT_ADOPTED** runtime and must not be
attached to production evaluator bytes as though it were their behavior.

## Exact comparison

Both arms execute the unchanged catalogue/context and application source
`e0bf7a333fd1eb1183a17a9f54d8eb4c1d5aeedc`, Godot
`4.7.stable.official.5b4e0cb0f` SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`, and native
`e8592177725abb9b0bb12e720599062dbce29ee2927e5f25d3be1e8ed2ab09fc`.

| Arm | Build source | Runtime SHA-256 |
| --- | --- | --- |
| Production correction baseline | `98a07013f5d90cfe115669290ad273c1511df9b6` | `902f32a576defb153ef659783a69825dc1e3fc7a1d2cdd4f71ac015bd6e48baf` |
| Tightened isolated experiment | `c079bee0dadf9486a180008f822a1a8a03b9ec05` | `57648bcb62f82b307cccb185867a0d072c868edf756771d87ca29349f9846d55` |

The experimental adapter independently checks source roots, immutable baseline,
all patch/artifact/compiler/engine identities, and reconstructed core bytes.
The normal production admission path remains unchanged. The earlier `b7ad...`
experiment is a separate retained artifact and is not this candidate.

Independent custody and motion readers admit **168/168 matched comparisons** and
recompute 48,896 motion checks across the two arms. They retain the complete
catalogue dispositions:

| Arm / adapter | PASS | DEGRADED | FAIL | CONTROL_DETECTED | CONTROL_INVALID | CONTROL_MISSED |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Baseline direct | 56 | 2 | 1 | 15 | 2 | 0 |
| Experiment direct | 57 | 2 | 0 | 15 | 1 | 1 |
| Baseline owned | 53 | 6 | 1 | 30 | 2 | 0 |
| Experiment owned | 54 | 6 | 0 | 30 | 1 | 1 |

These local campaigns ran as correctness work on a shared host. Their retained
DEGRADED outcomes and timings are not comparative performance evidence. The
separate hosted production campaign and the backend owner's bounded contact-cost
study retain their own sources and measurements.

## Why the flag-off classification changes

The frozen specimen uses 32 radius-one circles, a fixed wall centered at x=128
with thickness one, start x=16, vx=12,000 pixels/s, seed 1701 and 30 steps at
1/60 second. The permitted maximum center is x=126.75; geometric tangency is
x=126.5. No speed, shape, timestep or oracle threshold was changed.

The selected core already sweeps sufficiently fast non-bullet bodies against
fixed targets; enabling body CCD additionally affects dynamic-target coverage.
The experimental refinement follows that existing accepted-hit path without a
new body-flag guard. Thus flag-off does not disable this fixed-target path.
The frozen control's expected missing-contact, tunneling and velocity-arrest
failures were absent on the baseline too; only excessive penetration failed.

The supplemental observer retains full numeric states for 12 runs: flagged,
flag-off and missing-barrier specimens, each adapter and each backend. Every one
of **360 completed frames** exactly matches its original frozen state and trace
digests. There is no extra physical step or rewritten fixture. In both runtimes,
flagged and unflagged physical rows are identical throughout all 30 steps after
excluding the explicitly different CCD-mode field.

| Flag-off first body | Baseline x / vx / contacts | Experiment x / vx / contacts |
| --- | --- | --- |
| Step 1 | 127.0000076 / 12,000 / 0 | 126.5 / 12,000 / 0 |
| Step 2 | 128.0230560 / 0 / 1 | 126.5 / 0 / 2 |
| Step 3 | 127.6357422 / 0 / 1 | 126.5 / 0 / 1 |
| Step 4 | 127.3469086 / 0 / 1 | 126.5 / 0 / 1 |

Both adapters produce these values. Every body's maximum center changes from
128.023056 to 126.5; mode remains zero at admission and subsequent observations.
This is a real newly corrected trajectory on an already CCD-covered fixed-target
path. It is not merely a reader reclassification of unchanged motion. The
invalid experimental design of that particular negative does not justify
silently replacing its frozen CONTROL_MISSED result.

## Retention and limits

Raw campaigns are `production902-matched-{direct,owned}-v1` and
`tightened-ccd-{direct,owned}-v1`. Their matched audit is
`tightened-ccd-matched-historical-audit-v1.json`. Full numeric observations are
under `tightened-ccd-full-trajectories-v3`, with each request, observer, capture
and original campaign hash recorded. Two earlier observer-development attempts
had a path-admission error and an integer-formatting error; both are retained
and excluded from the 12 successful observations. Original frozen executions
and verdicts were not changed.

`trace_frozen_cases.py` and `trace_frozen_case.gd` reproduce the supplemental
capture from a retained or reconstructed original stage. They require every
captured frame's numeric serialization and chained digest to equal its frozen
sample, then preserve physical failure counts independently of capture success.
Completed reconstructible stages were retired only after that equality proof;
original archives, runtime manifests and raw receipts remain.

This does not qualify arbitrary rotational CCD, target-only angular motion,
target torque, fixed/dynamic transitions, both-bullet or transverse encounters.
The backend owner's broader matrix retains unresolved cases, and experimental
contact-cost findings are separate from correctness. No new default, production
runtime publication, physical owner acceptance or merge follows from this report.
