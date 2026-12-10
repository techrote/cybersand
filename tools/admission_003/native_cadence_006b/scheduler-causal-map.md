# 006B scheduler causal map and notification audit

Status: source analysis and an unselected design, 10 December 2026.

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
