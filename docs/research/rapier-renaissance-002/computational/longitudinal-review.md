---
title: RR002 longitudinal application apparatus independent review
status: Current
document-kind: reference
canonical-for: [rr002-computational-longitudinal-review]
scope: Static observer review and subsequent guard verification; risks are not demonstrated product defects
related-documents: [cross-review.md, callback-review.md, ../application-protocol.md]
last-reviewed: 2026-11-30
---

# Longitudinal application apparatus review

The computational investigator reviewed the principal's extended application
apparatus at 16:32–16:35 UTC, before its proposed long campaign. Root checkout
HEAD was `706264c2f9490d3c4f41cdb1c43b37e86ce0d872`; the reviewed working files
had SHA-256 values:

| File | SHA-256 |
|---|---|
| `tools/rapier_renaissance_002/application_probe.gd` | `8b743d36f47a9cea701d82b902c4fac765ef733251e497baeb6e95ea173f9979` |
| `tools/rapier_renaissance_002/run_application.py` | `5aeeb7946259676bb81bc03d48f9ab1b1e88215acd1ca00f579c15d61cf88cb0` |

These identities describe the files actually inspected; later fixes should be
recorded separately. No root source was edited by this reviewer. The concerns
below are **instrument robustness and claim-scope risks**, not evidence that an
earlier successful run encountered stale state or that the product is defective.

## Counting and trace sampling

`completed_observations` increments on every physical completion before the
`trace_stride` early return. The code requires consecutive physical step ordinals,
forces the terminal sample even when it misses the regular stride, and computes
whole-window throughput from actual completions rather than retained rows. These
are appropriate controls. Response-age aggregation also occurs before trace
sampling, so it can cover every observed completed step when association holds.

The Python field `completion_interval_usec`, however, subtracts adjacent retained
row timestamps. At a stride greater than one it becomes a **sample-to-sample
interval**, usually spanning several steps. Its p95 is not a distribution of
individual step jitter. Retain each step-ordinal delta and label the interval;
dividing elapsed time by that delta gives a per-step average over a block, which
still cannot recover individual tails. Finite-body checks in the observer occur
on retained rows; their guarantee must remain explicitly sampled.

## Response and publication association

The observer matches `last_application.snapshot` to the observed native snapshot
serial and requires the live bridge epoch to match. It counts matched and
unmatched batches separately, and includes ages only from matched batches. But
`body_actions` and `refusals` in the all-step aggregate increment even for an
unmatched retained application. A stale `last_application` can therefore count
as a new body action. Split those totals by association or count only explicitly
matched actions, and make unmatched batches visible to the campaign oracle.

The append-only step journal serializes a row inside completion observation.
Post-step publication later appends publication timing fields to the same row
dictionary retained in the final result. The already serialized journal entry
does not acquire those fields. A recovery journal should state its
pre-publication scope, defer final row serialization, or append a separate
publication event carrying the same cycle/step identity. It must not be described
as byte-equivalent to the richer final trace.

## Public Reset, Pause and Step

The reset adoption wait correctly requires a fresh physical epoch, no pending
apply, no busy editor, ready terrain, a paused native snapshot and equality of
snapshot/live owner epoch. The lifecycle Step wait also requires the exact newly
requested Workbench step serial and a newer snapshot serial, then checks one
native tick and one actual manual Rapier step. Add an unchanged-epoch fence to
that Step receipt: the before snapshot, after snapshot and live owner must belong
to the same epoch. A serial alone is weaker across repeated reset ownership.

`world_receipt` and `terrain_receipt` fetch a native snapshot, then call a helper
that fetches another snapshot for nested native metadata. Derive each receipt
from one immutable snapshot to avoid mixing publication identities. Paused
steady-state observations may already be stable, but an explicit single-object
receipt is stronger than relying on that timing.

The selected-actor call currently records a failed `select_instance` check but
continues to Reset. Stop the procedure on failed selection. The known accepted
impacts recipe has exactly four one-body barrels with IDs 1–4, which supports
the fixture's array indexing; explicitly checking that mapping would improve
future fixture changes. The source retains peers' rotation, linear velocity and
angular velocity as well as position during the retained-cell actor reset:
[accepted `_change_actor` and retained motion](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/shared_workbench.gd).
The reviewed oracle asserts peer **positions** only. Recorded full states allow
stronger checks, but a position-only pass must not be called complete preserved
motion. Water quantity equality is recorded rather than asserted; interpretation
should preserve that distinction.

Cycle count and per-cycle durations are clamped. Record both requested and
applied values, or reject values outside documented bounds, so a request above
the maximum cannot appear completely executed at the silently clamped value.

## External process residency monitor

`/proc/<pid>/status` provides whole-process resident memory, high-water resident
memory, virtual size and thread residency. The monitor correctly does not call
these CPU utilization. Its polling can miss brief thread peaks during candidate
adoption; the maximum sampled thread count is a lower bound on the actual peak.
VmHWM provides a different historical memory counter, not thread history.

On Windows the reviewed implementation yields no samples while still writing a
Linux method header. Mark the facility unavailable explicitly or provide a
separately verified Windows counter. Parent monotonic elapsed time begins around
`Popen`; Godot's internal elapsed clock has a different origin. Correlation with
reset/adoption phases needs an explicit alignment marker and uncertainty, rather
than treating their numbers as the same clock.

The monitor stops at process exit. Exit cannot establish that internal old owners
retired promptly, because all process threads disappear eventually. Persistent
resource-growth claims require within-process phase receipts, an appropriate
quiescence interval and repeated owner cycles. Whole-process CPU accounting
still includes startup, warm-up and teardown and excludes the Python monitor's
own CPU; the monitor can nevertheless perturb timing. Retain its enabled mode
as part of experiment identity.

The existing bounded timeout, explicit worker-join check, strict Godot error-log
scan and required-procedure completion checks are appropriate guards against
false-success outputs. They should remain enabled for the long campaign.

## Subsequent source verification

At approximately 17:23 UTC the reviewer re-read the root files while its long
campaign was running, without executing another runtime or editing root source.
Root checkout HEAD was `1f6485f57ca8100413c63bf1999de1c625ff6572`; inspected
file identities were:

| File | SHA-256 |
|---|---|
| `tools/rapier_renaissance_002/application_probe.gd` | `47adb29467cfb109576969402508a1fa2a3f6788d02746ce151a52a5084c277c` |
| `tools/rapier_renaissance_002/run_application.py` | `d3d8d1a628a41089a926b9fce3f04cb987313e78f3b09ec7dfd42078e1b34888` |

The inspected source now counts body actions and refusals only for associated
batches, retains unassociated counts separately, uses the same immutable
snapshot for each world/terrain receipt, and fences the Step acknowledgement by
both the original and current physical epoch. Failed actor selection stops the
reset procedure. The reset oracle checks peers' rotations and velocities as well
as positions. The journal header explicitly declares its earlier observation
scope. Python labels retained-sample spans separately and only emits an
individual-completion interval distribution at stride one. The process-monitor
header explicitly records platform availability. These are confirmed source
changes addressing the corresponding review concerns; they do not independently
certify the outcome of the still-running long campaign.

The original interpretation limits continue to apply. Finite-state checks in
the long initial window are sampled, ordinal sample age is not wall-clock
feedback latency, and external memory/thread samples cannot reveal every brief
peak. Parent and Godot elapsed clocks have different origins. Requested cycle
parameters remain available in the raw configuration while the procedure applies
bounded values; out-of-range requests must not be reported as fully executed.
Water quantity equality is recorded, not asserted by the reset procedure.
Those distinctions should remain explicit when the final evidence is reduced.
