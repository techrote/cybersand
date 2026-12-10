# 006B scheduler causal map and notification audit

Status: source analysis and default-OFF experiments; no selected production
timing correction, 10 December 2026.

Exact baseline is application B `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`,
tree `907bb921f42375afae6b2b909019b5682c7a3ecc`. Source references below are
line numbers in that baseline's `godot/scripts/simulation_worker.gd`, before
the additive observer. This report confers no application performance credit.

## Actual authority and clocks

The desktop GDScript `Thread` owns the mutable native World. Native pool jobs
are synchronous children of its `simulation_tick` call; the main Godot thread
owns scene objects and Rapier. `_worker_loop` starts its deadline from
`Time.get_ticks_usec()` (4190). Native start and completion observations use
that same clock (4669–4674), as do worker deadlines and their lateness field.
An external QPC trace requires an authenticated conversion/offset before its
absolute timestamps can be joined to this clock. A raw integer from a different
clock is not interchangeable with a Godot timestamp.

The default interval remains 16,667 microseconds, the nominal target 60 Hz and
the backlog bound three intervals. A native tick uses the existing fixed
timestep; there is no simulation-time advance in the wait helper.

At each turn the owner first handles the persistent-area mailbox, checks
retirement and persistent holding, then checks the optional generic coupling
fence. It copies main-thread requests under `_mutex` (4279–4354), releases
that mutex before native work, and rechecks the running flag. The copied
values include pause intent/serial, native interval, view and execution
settings, publication identity, effects, emissions and the lab command.
Paused-Step has its own admission and execution fence; it does not borrow a
running tick merely because a wait finishes.

After actual native execution, result capture and relevant finite commands,
the owner publishes an immutable snapshot (4756–4765). A completed tick's
timestamp is not an image acknowledgement. The independent completed-image
Step contract remains in force.

## Existing wait paths

| Path | Existing behavior | Why the wait is required |
| --- | --- | --- |
| Persistent-area holding | 1,000 microsecond `OS.delay_usec`, refresh deadline and repeat | Frozen area has no authority to advance; wait for mailbox/retirement. |
| Generic optional lockstep | 100 microsecond precise polls and unchanged timeout telemetry | A consumed publication cannot authorize another native tick. |
| Prepared physical installation | 1,000 microsecond `OS.delay_usec`, refresh deadline and repeat | Main must finish live physical object staging. |
| Completed Workbench body sample | 250 microsecond precise polls, up to a 250 millisecond heartbeat or an earlier pending render deadline | The same consumed sample cannot authorize another material tick. |
| Ordinary Workbench deadline | Repeated 250 microsecond precise polls, including no-body worlds, until deadline or the ordinary owner predicate permits a wake | Native work ahead of the next deadline must remain paced; a fresh body sample can authorize the existing handoff path. |
| Non-Workbench deadline | One `OS.delay_usec` for positive remaining time | Ordinary independent desktop pacing. |

The ordinary Workbench loop (4780–4814) first advances its existing deadline
by the configured interval. A completed sample-fenced turn may rebase overdue
debt because it cannot legitimately execute another tick from the old body
sample. That is a separate policy from ordinary no-body pacing. The existing
predicate is polled, the precise helper is called with 250 microseconds, and
the monotonic clock is read again. On exit `min(deadline, now)` preserves
the original early-sample behavior. More than three intervals of lateness
increments `_worker_overruns` and resets the next deadline to the current
time. No proposed observer changes these operations.

Repeated short waits expose a single 16.667 millisecond interval to many
timer-arm/wait/resumption transitions. Source alone establishes this repeated
exposure, not that it causes the measured 44–48 Hz throughput. The observed
80 millisecond calls could still be correct high-resolution timer calls with
delayed thread resumption. No source-only conclusion distinguishes those
mechanisms.

## Ordinary predicate and complete notification producers

For `rebased_wait == false`, `_workbench_owner_work_pending` (2230–2264)
allows exactly two early-wake conditions: `_running == false`, or a valid
fresh body sample whose serial differs from `_workbench_prepared_sample`.
ACK, pause, editing, rendering-rate changes and other commands do not grant
an early ordinary native tick in a world without bodies. A notification is
only permission to reevaluate this predicate, never permission to execute.

| Mutating producer | Baseline location | Ownership and notification consequence |
| --- | --- | --- |
| `stop_worker` | 2012–2039 | Sets `_running=false` under mutex, then joins. An interruptible deadline wait must be notified before this join. |
| `workbench_mechanical_acquire` | 1787–1867 | Separately sets `_running=false`, joins the worker, and only afterward transfers/restarts custody. It needs the same pre-join notification; notifying only `stop_worker` is incomplete. |
| `set_workbench_sample` | 2342–2400 | Validates session/epoch and publishes a copied sample under mutex. Notify only after an accepted publication; rejected stale or foreign samples are not authority. |
| `_commit_controlled_liquid_candidate` | 1041 | Changes the sample on the exclusive worker while applying a new World, before that worker enters another wait. No concurrent waiting owner exists. |
| `_persistent_activate_resident` | 3318 | Changes the sample on the exclusive owner during resident activation. Same-owner change is visible before its next wait. |
| Mechanical sample clearing/release | 1853, 1979 | Runs after successful worker join; there is no background waiter to wake. |
| Worker start/start failure | 2002, 2007 | No successfully running wait exists before start or after start failure. A wake object must nevertheless survive a refused mechanical transfer and later restart safely. |

The attached `scheduler-notification-audit.json` indexes direct assignments
and common mutators of all existing predicate fields. It is a review aid,
not a claim that text scanning proves every alias or lifecycle property.

## Broader waits must remain separately audited

For a rebased completed sample, the predicate also admits changed pause,
reset/lab requests, settings revisions, paint/art epochs, profile edits,
emissions, effects, usable/source/equipment/spray commands, authoring work,
capture requests, full refresh, sample-wake/interval changes and rendering
ACK/policy progress. Completed-sample idle adds view/interest changes,
physical epochs, tracing generation/activity and prepared publication holds.
Those paths have many more notification producers than ordinary pacing.

A narrow implementation must retain their current 250 microsecond polls
unless all those producers receive audited notification coverage. A missing
notification here would convert today's prompt poll into as much as a
250 millisecond stall or swallow an important lifetime boundary.

## Unselected interruptible-deadline design

**Updated after actual Windows discrimination:** the unrestricted remaining-
deadline policy is rejected as a production choice by the load-four comparison
below. Correct signaling/resource semantics do not qualify that timing policy.
The unrestricted one-call policy remains unselected. The later short-slice
variants have an explicit default-OFF application integration for fixed-work
discrimination; their existence is not production selection.

The design under consideration introduces a small native synchronization
object independent of any World, snapshot, Godot scene or Rapier object.
The existing worker holds it through thread join. An atomic/locked monotonic
sequence records notifications, and the worker captures that sequence
**before** checking the unchanged copied-owner predicate.

If the predicate is false and the deadline is still future, a single
relative wait for the remaining interval is allowed only while the sequence
matches. Windows would use the existing high-resolution timer mechanism
together with an event; Linux would use a steady-clock condition-variable
deadline. A signal before arming, between checking and waiting, or during the
wait must either change the sequence or leave a signalled wait object. Every
return repeats the predicate and recomputes the remaining time. A stale or
spurious signal cannot advance the deadline or authorize native work.

The first candidate scope would be only the ordinary non-rebased Workbench
deadline. Existing broad idle, lockstep, pause/Step, publication and backlog
policies would retain their current code. This is a design option pending
actual timer-path and fixed-work discrimination, not a selected correction.

Required independent controls include signal-before-check,
signal-between-check-and-wait, signal-during-wait, repeated coalesced signals,
spurious/stale signal without work, stop during waiting, mechanical transfer
and refusal/restart, new-generation sample rejection, deadline expiry,
timer/event setup refusal, fallback, and resource release after join.

## Default-OFF application integration contract

`CYBERSAND_NATIVE_CADENCE_MODE` recognizes `native_inner_poll` and
`interruptible_sliced_deadline`. Missing, empty, invalid or unsupported
configuration retains `published_poll`. The desktop-only
`CyberNativeCadenceWait` object is created only for a recognized opt-in mode
and is retained through both the ordinary stop join and the independent
mechanical-acquisition join. Neither mode changes the default application.

The integration uses only the ordinary non-rebased Workbench wait. It
captures the native sequence before the exact existing copied-state
predicate, passes the absolute Godot deadline through the bridge, and
reevaluates that predicate after every return. Every actual inner slice
requests 250 microseconds; the clipped experimental helper option is not
exposed by this application integration. Existing interval advancement,
`min(deadline, now)`, three-interval overrun handling, broader waits,
paused-Step admission, native execution and publication remain unchanged.

Stop and mechanical acquisition notify after publishing `_running=false`
and releasing `_mutex`, before joining. Accepted sample publication notifies
after releasing `_mutex` when its valid nonnegative copied body serial differs
from the previous copied sample. This comparison does not read the
worker-exclusive `_workbench_prepared_sample` on Main. Rejected and duplicate
sample publication cannot grant work authority; the predicate remains the
only permission to leave the deadline wait early.

`native_cadence_wait_status()` returns copied `mode`, `requested_mode`,
`slice_usec`, `binding_available`, `instance_available`,
`deadline_wait_available` and `statistics`. Binding availability means the
desktop native class exists; the default reference mode intentionally creates
no instance. Effective event mode falls back to published polling if the
native event/timer capability is unavailable. Runtime failures inside an
already entered event wait still take its bounded retained-helper fallback
and remain visible in native counters.

The observer records native outer calls separately from original precise-poll
calls and labels the route with its experimental mode. It does not mislabel
one outer call as one 250 microsecond wait. The immutable original wait reader
continues to authenticate original B routes; a new candidate route requires
its explicitly scoped status/API/work join instead of weakening that reader.

## Actual Windows evidence rejects unrestricted remaining-deadline waits

The first source-bound hosted specimen campaign
[48559922890](https://github.com/techrote/cybersand/actions/runs/48559922890)
uses the unchanged production helper and the original 16,667 microsecond /
three-interval model, with 180 equal synthetic work ticks in each process.
It is an actual Windows API specimen, not a CyberSand physical-work pass.

On the reported four-logical-processor host, four controlled CPU load workers
produced this balanced A/B/B/A result:

| Wait policy | Actual cadence | Backlog resets | p99 start-to-start interval |
| --- | ---: | ---: | ---: |
| Original 250 microsecond polls, A1 | 56.508 Hz | 1 | 17.015 ms |
| Full remaining deadline, B1 | 14.201 Hz | 96 | 189.774 ms |
| Full remaining deadline, B2 | 13.427 Hz | 70 | 200.285 ms |
| Original 250 microsecond polls, A2 | 57.574 Hz | 1 | 47.326 ms |

Every regular recorded call used the successfully created high-resolution
timer path. These rows contain no fallback. All four processes completed the
same 180 synthetic ticks and terminal synthetic digest
`11085739549271036160`. The full-deadline B1 process recorded waits near
188–195 milliseconds even while requesting about 16.664 milliseconds; its
median wait was 93.954 milliseconds. The original polls mostly returned in
about 0.528 milliseconds, with rare 142–200 millisecond tails. The wait-duration
choice therefore changed observed behavior under saturation, contrary to the
hypothesis that fewer timer transitions necessarily improve cadence.

The specimen does not observe timer expiration or ready-to-running latency.
Scheduler-scale clustering is not kernel attribution. `GetThreadTimes`
reported zero accounted CPU for the full-deadline workers despite executed
work; that result must retain its accounting-resolution limitation and cannot
be described as literal zero CPU consumption.

Bounded 1/2/4 millisecond waits are being investigated first with the original
helper to isolate the effect of duration. The independently tested signal
primitive changes the Windows wait API and therefore requires its own actual
path witnesses before a production performance claim. No such policy is
selected by these data. Actual application evidence, fixed-work equality and
CPU controls remain required.

## Unselected native inner-slice alternative

The additive `wait_until_usec(remaining, sequence, slice_usec, clip_final_slice)`
experiment retains short operating-system timer waits while moving their
repetition into the native helper. Its default is an exact 250 microsecond
request on every inner call, including the final fraction of a deadline.
This preserves the original short-wait duration pattern for a future matched
comparison; it does not establish equivalence between `WaitForSingleObject`
and the event-aware `WaitForMultipleObjects` API. Clipping the final request
to the remaining duration is an explicitly separate mode.

The outer method holds single-waiter ownership across all inner calls. It
returns to the authoritative owner predicate on a changed notification
sequence, stale event, setup/wait failure or concurrent-wait refusal. Only a
successful timer expiry continues internally. The caller still reevaluates
the unchanged predicate and owns every decision to execute a native tick.
No new physical work, rebasing rule or catch-up policy is present here.
The original 59 telemetry fields count inner calls; an already expired outer
deadline or retained notification does not fabricate an operating-system wait.

The outer target is limited to one second from native entry. This is a target
bound, not a promise of scheduler resumption within one second. The native
absolute overload accepts only `std::chrono::steady_clock::time_point` and
returns immediately when a delayed entry finds that deadline already expired.
A future Godot bridge must accept the absolute Godot deadline and compute its
remaining duration using `Time::get_ticks_usec()` at native entry. It must not
equate the clocks' epochs or restart an old remaining-duration budget after
host-language descheduling.

The intended narrow integration remains the ordinary Workbench wait with no
completed-body-sample rebase. Notifications from stop, mechanical acquisition
before its join, and an accepted fresh body sample wake the predicate check;
they do not themselves authorize a tick. Broader idle/sample-rebased waits,
lockstep waits and physical-install waits retain their original policies.
Actual CyberSand fixed-work A/B/B/A evidence is required before selection.
If this implementation is promoted, it must move under
`godot/native_extension` before the genuine producer is run so that the
compiled-input inventory includes its source.

The separate `wait_until_poll_usec` / native absolute `wait_until_poll`
ablation calls the exact production `precise_delay_usec` helper for every
inner slice. It therefore retains that helper's thread-local timer,
`WaitForSingleObject` path and existing internal fallback. An atomic sequence
check between slices observes owner notifications, with the same blocked-wait
resumption limitation as B. The signal object's resources still exist, but
the retained-poll method does not wait on its event or condition variable.
This control is needed to distinguish reduced host-language dispatch and
predicate repetition from the event-aware helper's different wait API.

Four appended counters report retained-helper calls, total requested duration,
total elapsed duration and maximum elapsed duration without changing the
original 59 field indices. Those counters prove invocation of the retained
helper, not whether it took its timer or fallback branch; the original native
API observer remains required for that distinction. The single-waiter guard,
outer target bound, exact-slice default and explicit clipped mode are shared.
Clipped mode rounds remaining nanoseconds upward to one microsecond; the
separate original-helper bounded-duration specimen rounds down with a minimum
of one microsecond. These are distinct labeled policies, not exact same-input
comparators.

## Additive observer protocol

The recovered `fe27ca4` wait-boundary patch is retained without deleting or
renaming its fields. New metadata records the requested interval, real
native-tick presence, pause intent, body sample, sample-wake setting,
remaining deadline at entry, post-wait deadline error, total requested delay,
observed positive excess and early-return count. `delay_excess_total_usec`
means the sum of `max(0, returned-call-duration - requested-duration)`;
it is not proven recoverable idle time and does not isolate kernel expiry
from resumption. The original prior-wait join and observation-only status
remain intact.

The native path observer already exists in
`tools/admission_003/completion_002/cadence/poll_observer.hpp` and its sealed
`instrument.py` patch. Its fixed POD mapping counts actual timer creation,
arming, waits, failures, fallback and destruction. Selected QPC rows identify
the actual path; the original reader must still authenticate final mapping
state. No weaker replacement reader is required. Instrumented application,
diagnostic DLL, observer source and uninstrumented candidate identities must
be recorded separately, and same-binary observer OFF/ON controls must bound
observer effects.

## Replayed required-pacing calculation

`scheduler_wait_exposure.py` executes both the immutable strict reader and
its unchanged original reader, then supplements their authenticated original
three-window trace with a no-body deadline calculation. It accepts only the
retained trace SHA256 `14d6a1dc0e4e8c0744354fa01c5779b31e7e90dca105e004e59544f144cf1a22`.
This adds no replacement admission predicates and grants no production credit.

| Original window | Contiguous joins | Precise polls | Required pacing | Complete wait boundaries | Beyond deadline |
| --- | ---: | ---: | ---: | ---: | ---: |
| Active growth 0 | 515 | 325 | 0.396938 s | 2.560436 s | 2.163498 s |
| Settled growth 1 | 516 | 9,370 | 7.489014 s | 8.957865 s | 1.468851 s |
| Settled growth 2 | 516 | 11,688 | 7.569647 s | 8.269661 s | 0.700014 s |

Required pacing is `max(0, previous_deadline + 16667 - wait_entry)` for
each original contiguous no-body timer interval. Beyond-deadline time is
`max(0, wait_exit - max(wait_entry, previous_deadline + 16667))`. These
intervals include diagnostic overhead and descheduling; no direct kernel
expiration or wake timestamp is available. They are descriptive quantities,
not a guarantee that every microsecond beyond deadline is recoverable.

For example, settled window 1 requested 2.342500 seconds across its 9,370
short calls, while those calls spanned 8.926819 seconds. Subtracting those
numbers would label 6.584319 seconds as excess, despite 7.489014 seconds of
the complete wait boundaries being required to preserve the existing pace.
Only the deadline comparison answers the narrower lost-cadence question.

The same immutable reader also constrains the proposed dispatch/predicate
mechanism. In settled window 1, all measured owner-predicate calls total
6.446 milliseconds and the residual loop span totals 24.600 milliseconds.
Together these are only 0.347% of the 8.957865 seconds of complete waits.
Window 2 records 7.892 and 30.239 milliseconds respectively, or 0.461% of
8.269661 seconds. These are elapsed spans, not thread CPU measurements.
Dispatch inside the already measured native-delay call is not separately
observed, so this is not a complete bound on dispatch cost. It does show why
removing repeated owner-predicate checks alone cannot be credited with
recovering the recorded long tails. The supplemental script reproduces these
sums directly from the unchanged strict reader's returned intervals.
