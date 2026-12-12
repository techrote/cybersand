# Matched original Water callback and draw observation

**Held diagnostic apparatus. Draft/HOLD.** The original Windows Water timeout
recurred in [the five-case replay](FRESH-WINDOWS-RESIDUALS.md): native and physical
ticks remained zero while each publication/frame took about 0.56 seconds. This
apparatus separates original callbacks and draw intervals without changing the
product, original population or deadlines.

## Complete original and observed arms

The [driver](../../../../tools/cumulative_recovery/observe_water.py) runs both arms
sequentially in the same Windows job. Both discover the original registry case
and retain its graphical selectors, 1,200-second process limit, 60-second inner
draw gate, 280 actual paused draws, 2,056 real history publications and all
movement/edit/restore/multipart checks. Both execute the original import under
its original 1,200-second allowance and use fresh profiles. A failed original
case still reaches the observed arm.

A fixture factory returns the original `FocusHost` unchanged for the original
arm. The [inherited observed fixture](../../../../godot/tests/probe_cumulative_water_recovery.gd)
returns a host subclass timing exact `super` calls to ready, process, physics and
physical-body-publication methods. The original inherited fixture supplies every
input, await, predicate and workload. No product Main, shader, renderer default
or material catalogue changes. The driver checks relevant product paths against
the preserved predecessor before execution.

Both arms explicitly use the same external [process observer](PROCESS-OBSERVATION.md),
which records OS-bound descendant CPU counters and working sets. In-process
callback clocks exist only in the observed arm. Neither observer replaces an
original outcome.

## Clock meaning and limits

`callback_wall_usec` records count, total and maximum inclusive wall duration.
Body publication can occur inside another timed callback; categories overlap and
must not be summed as disjoint CPU work. Window statistics retain the interval
since the preceding report, with start/end clocks and stage-transition labels.

`frame_interval_wall_usec` records pre-draw to post-draw, post-draw to next
pre-draw and complete pre-draw to next pre-draw spans at the observer's signal
positions. Unmatched callbacks are explicit. These wall spans include intervening
work and waiting; they do not measure GPU execution, a GPU fence, scanout or
physical presentation. Original fixture frame checks still determine its result.

One row is printed at most once per ten seconds in a stable stage, plus stage
transitions, readiness and exit, with a hard 256-row bound. Aggregates have fixed
size. Native counters come from one existing immutable snapshot per report.
There are no new native commands, captures, steps, waits, retries or acceptance
predicates. Godot and external sampler clocks have different origins; host clock
stamps aid correlation but never control deadlines. Fixed arm order, caches,
host contention and observer overhead may affect timing. A faster second arm
alone does not establish a correction.

## Custody and retained failure

The [workflow](../../../../.github/workflows/cumulative-recovery-water-observation.yml)
uses an explicit recovery-branch request path. It is held until helper publication
permits a new source checkpoint. The driver checks clean exact source, official
engine and independently pinned materialized native/Rapier bytes, then repeats
source/runtime checks after each arm. Original logs and failures survive timeout;
missing observations are explicit and cannot turn a failed case into a pass.
No full-regression, scientific or physical owner acceptance is claimed.

## Local apparatus control

At exact local commit `360231d7c38dd2d863545e11093204f15d55ef3c`, a separate
headless blank-Workbench smoke mounted the actual selected native runtime,
retained a healthy owner, observed original process and physics callbacks and
exited naturally with all four smoke checks passing in 12.681594 seconds.
The [readback](local-water-observer-smoke.json) binds engine, probe, smoke-script
and raw-log hashes and the three emitted clock rows. Frame interval aggregates
are empty because this was headless. This validates the actual host subclass
and callback dispatch only; it is not graphical or original Water qualification.
