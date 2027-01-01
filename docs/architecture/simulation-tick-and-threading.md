---
title: Simulation tick and threading
document-kind: contract
canonical-for: [simulation-step-order-and-threading]
status: Current
scope: Desktop, Web and native stage ordering, fixed quanta, failure behavior and permitted thread access
keywords: [fixed tick, desktop worker, Web synchronous, Rapier order, character order, tick failure, backlog]
related-documents: [data-ownership-and-lifetimes.md, determinism-and-boundary-transfers.md, rigid-body-and-cellular-coupling.md, ../operations/web-threading.md]
last-reviewed: 2026-12-11
---

# Simulation tick and threading

The optional [zero-source vapour proof](../systems/material-appearance-and-rendering.md)
is main-thread presentation work over an accepted copied image and its immutable
upload. It schedules no native or Rapier work, changes no simulation deadline,
backlog, Step credit or publication acknowledgement, and introduces no worker
access to Godot resources. It may omit only an exactly zero history pass under
the rendering contract; all unknown cases retain the ordinary presentation path.
## Parallel portfolio convergence — 2026-12-06, Draft/HOLD

The [material configuration boundary](../operations/parallel-portfolio-convergence-001.md#controls-and-native-ownership) is a value-only, generation-fenced mailbox on the existing exclusive native owner, serviced between turns including paused turns. Main reads copies. Authoring/replacement/lease custody fences admission; bounded terminal receipts survive until acknowledged. Existing snapshot retirement and failure rules remain.


## PLAY native worker observation and reference measurements

**Accepted PLAY-AUTO-002 / PR #285:** merge `1a7f9dd5` has tree
`f1506058cfbb5214ee48470703943969a239d9b7`, identical to reviewed head
`3c97b177`. Final [Godot](https://github.com/techrote/cybersand/actions/runs/40654018776),
[Native](https://github.com/techrote/cybersand/actions/runs/40654018701),
[Documentation/provenance](https://github.com/techrote/cybersand/actions/runs/40654018783)
and [distinct artifact review](https://github.com/techrote/cybersand/pull/285#pullrequestreview-5688319979)
passed. The copied
native statistics adapter exposes `TickStats::worker_threads_observed`.
It reports the maximum distinct task-claiming participants in a single phase
of a completed tick, not their sum across phases. Current `SerialInPlace` leaves
the counter at zero/unmeasured; phased execution that runs inline can report one.
A value above one proves that multiple
pool workers took tasks. It does not measure overlapping execution, worker CPU
time or utilization. Native pool workers still call no Godot APIs.

The [2026-11-03 liquid reassessment](../audits/2026-11-03-lcb-reassessment.md)
separates configured workers from actual jobs/participants for all four families.
Large Brine IN boundary tests explicitly require four claimants; Water IN tests
require more than one. Neither proves four simultaneous participants in every
ordinary scene. Existing active PLAY HUD samples at4Hz carry completed-tick
generation, timing and phase/job data; comparison needs collection/export, not
a replacement execution path. Complete native `World::tick` cost excludes the
owner's preceding body-mask/usable preparation, main-thread Rapier step and
rendered frame pacing. Measure those host stages and snapshot age separately;
overlapping timelines cannot be summed into a claimed gameplay frame rate.

`CyberNativeCellWorld.get_worker_threads()` reads configured capacity.
Successful persistent-pool construction creates the requested pool or throws
and joins the started prefix, but no separate exported created-thread census
exists. Requested policy, resolved count, configured getter and actual
task participation must therefore be reported separately.

The [reference campaign](../../tools/play/run_auto_campaign.py) reuses
[CyberWorkerBenchmark](../../godot/scripts/worker_benchmark.gd), with a fresh
process/World per row, fixed Sand/Water work at 480 and 960 cells per side,
1/2/4/6/Auto, five cyclically balanced repeats, 60 warm-up and 120 measured
ticks. It retains raw native timing/participant/phase arrays, level hashes,
process logs, machine conditions and slower-than-serial observations.
Each row keeps its 180-second bound; import keeps 240 seconds. These are
native reference measurements; the independently paced gameplay owner's
publication latency, rendered frame pacing and human feel remain separate
#270 gates; #266 is closed. The [source audit](../audits/2026-10-27-play-auto002-worker-matrix-candidate.md)
owns publication identities, failures and actual platform results.

The exact-source [Windows/Linux publication](https://github.com/techrote/cybersand/actions/runs/40651352334)
at `d7e35aa3` passed 993 focused assertions plus 50 fresh measurement
processes per OS. Both hosts observed up to four actual task-claiming workers
and preserved the same per-size terminal level hashes. The
[raw retained reports](../audits/2026-10-27-play-auto002-worker-matrix-candidate.md#actual-windowslinux-publication-and-repeated-results--2026-10-28)
include every repeat and the cases where Auto was slower than explicit four
despite equal configured capacity. This accepts instrumentation and the bounded
reference campaign; gameplay/release qualification remains separately required.

The [current PLAY acceptance boundary](../systems/player-control-playground.md#current-play-acceptance-boundary--2026-10-30)
records accepted #302 evidence for real outstanding phase jobs and production
shutdown ordering. The owner accepts it as satisfying the mandatory native-busy
lifecycle requirement. Optional #304 framebuffer experimentation adds no blocking
architecture or lifecycle dependency. This decision preserves the existing
asynchronous owner, phased pool and main-thread Rapier; it does not claim
general race freedom or human responsiveness.

## Who advances simulation on each platform?

**Current:** desktop has a dedicated Godot pacing Thread. Web advances native
cells synchronously from the main-thread `_physics_process`. Native World's
persistent pool is a separate layer: it parallelizes eligible cellular jobs
inside either owner's tick, without calling Godot APIs. Compatibility Web
forces one cellular worker. Native Auto selects 2 to 24 workers from the
reported processors and cores, threaded Web 2 to 6; the
[worker policy](../reference/configuration-reference.md#adapter-worker-policy)
has the table. That capacity is fixed when a World is constructed. How many
workers a dispatch uses is decided each time, as described
[below](#who-runs-a-dispatch). See [Web profiles](../operations/web-threading.md).

## Current desktop worker loop

Source: [CyberSimulationWorker `_worker_loop`](../../godot/scripts/simulation_worker.gd).

1. Latch frame state, copied body samples, reset and drained emissions under
   the mutex; apply selected window and Water options on the exclusive owner
   (`CyberSimulationWorker.apply_world_execution_settings`). While a
   fixed-interest MicroScenario is active, its `apply_interest()` alone writes
   the window flag and region. The camera window is not written first, because
   every selected-core change discards the derived pressure cache
   ([#201 region-flip record](../audits/2026-11-04-lcb201-region-flip.md)).
2. Reset if requested. Prepare body coupling, including overlap response when
   unpaused. Apply material emissions even while paused.
3. If unpaused, advance the sampled character by `1/60` second, then call the
   selected world's `simulation_tick`.
4. On success publish copied character/cellular results and eligible render updates.
   On failure publish stopped status with the previous valid payload; see below.
5. Advance the wall-clock deadline by `TICK_INTERVAL_USEC = 16667`. When lateness
   exceeds `MAX_BACKLOG_TICKS = 3` intervals, increment the overrun counter and
   ordinarily reset the deadline to now. A running Workbench canvas at
   16,667 µs with no body sample serial or rigid states retains at most three
   intervals of debt for lateness up to 200 ms after a successful native tick.
   Pause, reset, failure, other rates and longer stalls retain no overrun debt.
   Each subsequent turn samples input normally. No World tick is skipped or
   granted by this rule. An overrun counts a threshold crossing even if debt
   was retained. See the [paired Windows measurements](../operations/megaflora/performance-001/mature-response-reliability.md).

The main thread renders the newest immutable snapshot while this work runs.
Separately, its physics callback applies the newest unapplied cellular response,
steps Rapier once, batch-reads transforms/flushes queries and sends copied body
state to the worker. Body and cellular timelines may lag by multiple samples;
serial checks prevent duplicate application. See
[main `_physics_process`](../../godot/scripts/main.gd) and
[Rapier `step`](../../godot/scripts/rapier_physics_bridge.gd).

**Current source, qualification pending (2026-12-07):** a paused pending native
Step without a physical actor session may adopt an already completed immutable
publication in Main's existing physics callback, before later process-frame
waiters inspect it. Copied generation, starting tick and exact request serial
must agree with both publication and worker state. The early and ordinary
`_process` paths share the complete snapshot consumer and failure reconciliation;
duplicate, stale and reentrant consumption is refused. This adds no native or
Rapier step, physical credit, rendered-frame acknowledgement or growth-clock
change. The [bounded implementation record](../audits/2026-12-07-paused-native-step-early-adoption.md)
separates component proof from the still-required original Mature and graphical
admission populations.

The bounded paused native Step path may also submit copied intent immediately
from the existing Workbench action. It uses the same single lab slot and requires
a published pause acknowledgement, exact generation/tick/new request serial,
cell-only owner proof and idle edit/control/lease fences. A deferred attempt
changes no slot or revision and retains ordinary physics dispatch. The exclusive
worker validates before controls and claims again before its existing native
tick; no mutex is held across native execution. Before-claim supersession cancels
that intent, while later controls remain next-turn work. The reservation survives
execution until healthy immutable publication; cancellation grants no completion
and never retries automatically. Stop retires any residual reservation after
join. The [intent admission record](../audits/2026-12-07-paused-native-step-intent-admission.md)
separates controlled and actual-native component checks from still-required
joined-source Mature, graphical, portable and hosted qualification.

A healthy private Step completion may retain one copied readiness ticket for the
next admission without an intervening idle publication. The ticking snapshot
keeps `paused=false`; the existing pause ACK still advances only on a non-ticking
paused turn. The ticket binds that exact publication, generation, completed
tick/serial and current pause/control/edit/settings epochs. Acceptance consumes
it and owner claim checks those epochs again. Failure, replacement, supersession
or a changed pause fence cannot reuse it. Ordinary paused proof and legacy
fallback remain. The [completion-readiness record](../audits/2026-12-07-paused-step-completion-readiness-proposal.md)
separates synthetic protocol checks and a controlled actual-native chain from
natural Mature throughput and final admission.

**Opt-in prototype, default off (2026-11-06):** with `set_lockstep_coupling(true)` the
ordinary coupling path ticks only after a body publication newer than its
previous tick's. It does not wait on the wall-clock deadline. Holds poll every
100 µs and count a timeout once a hold exceeds 250 ms, but stale input is still
refused. The [COUPLING-LOCKSTEP-001 fixture](../../godot/tests/test_coupling_lockstep.gd)
pairs it with a main-side frame hold. Since the owner's opt-in decision
(2026-11-06), `main.gd` does the same when launched with `--lockstep-coupling`
on desktop: an ordinary physics frame is skipped (no Rapier step, no new
publication) until the newest snapshot consumed main's last publication, and a
hold over 500 ms of consecutive physics frames runs one counted stale step;
a frame that skipped the decision (pause, reset) restarts the bound. Where
the worker reports its
fence inactive (`lockstep_fence_active` false: labs, MicroScenarios, prepared
liquid), main does not hold and counts an unfenced step. The default launch
keeps the asynchronous pacing above. See
[coupled desktop determinism](determinism-and-boundary-transfers.md#coupled-desktop-determinism--2026-11-06).

**007 experimental Water successor:** the existing
`lab_context.workbench_pause_ack_serial` is published for Water as well as
Workbench snapshots. Frame Pause requests already use that monotonic counter
across owner modes. Its existing owner writers remain unchanged, including the
generic requirement for a paused turn with no native tick; no Step ticket or
ticking snapshot is reclassified. `SharedWorkbench.toggle_pause()` submits
frame state synchronously before a caller can read the new request serial.
The [source review and actual application scope](../operations/performance-purge-007.md#workbench-to-water-feel-successor)
preserve the earlier missing-field failures and exact predicates.

### Short worker poll waits

The desktop owner's sample-idle, sample-aware pacing and optional lockstep holds
use `CyberNativeCellWorld.precise_delay_usec` for their existing 250/100 µs polls.
The helper owns no World, snapshot or Rapier state. Predicates, mutex boundaries,
deadlines, one-tick-per-sample fencing and coupling-only turns are unchanged.
Ordinary timer-paced sleeps and the separate prepared-installation waits retain
their existing policy.

On Windows, one thread-local RAII object owns a high-resolution waitable timer;
it closes the handle when that thread exits. A creation failure is remembered for
that thread, and arming/wait failures fall back to `std::this_thread::sleep_for`.
Other platforms use that portable sleep directly. Nonpositive requests return
immediately; positive requests are capped at one second before duration
conversion. No process-wide timer-resolution or power-throttling policy changes.

The [production helper](../../godot/native_extension/worker_poll_wait.hpp) is also
compiled by `make worker-poll-test`, including 2,000 worker lifetimes and actual
handle-count checks on Windows. Linux's `worker-poll-failure-test` supplies a
test-only Win32 boundary for deterministic overflow, API-failure, reuse and
concurrent-thread ownership checks. These tests do not establish graphical
cadence or physical Windows acceptance; source-matched application/lifecycle
qualification remains separate.

## Physical actor scheduling

**Current ACT-004/ACT-005 desktop:** live bodies, joints and
[`CyberPhysicalActorSession`](../../godot/scripts/physical_actor_session.gd)
stay on the main thread. The owner installs a complete physical assembly with a
new epoch for the selected reset. The sandbox can create it while reset is
pending; scenario installation waits for acknowledgement. Before its first step,
the host requires the matching reset acknowledgement and actor epoch,
the current hard-terrain revision and an empty collider-installation queue.
An early Play request cannot release this initial terrain fence. Subsequent
terrain changes keep the desktop's existing bounded asynchronous installation.
The worker binds retained geometry to its physical epoch, refreshes full/reset
publications and invalidates the cache when replacing a scenario. Equal revision
numbers in different worlds do not authorize reuse of the previous geometry.
The physics callback admits permitted input, applies matching cellular feedback,
advances bounded actor actuation, manually steps Rapier, reads the resulting
parts and publishes their copied states with drained usable requests. Equipment
poses, muzzle directions, generations and body states enter the worker together
through `set_physical_usable_state`; the worker never obtains a Rapier object. Demo
decisions run every six physical ticks from copied actor views collected before
any demo output is submitted.

The internal [4LY flight profile](../systems/physical-free-flight.md) reuses this
main-thread owner and requires a 1/60-second actuation step. Its pure controller
produces bounded force/torque from own velocity/attitude before the shared Rapier
step. The rig owns a constant-force/torque channel for that one integration;
`Session.complete_step` calls `Rig.complete_step` to clear the channel after
Rapier advances. Cancellation clears unconsumed force immediately. Copied
post-step motion and completed-step history remain distinct from a prepared
actuator request/receipt. A session containing 4LY binds preparation/completion
to the bridge's actual manual-step counter: duplicate preparation or no-step
completion is refused, and unexpected physical steps produce a sticky session
fault requiring replacement. Cancellation after physics preserves the original
completed receipt even if producer ownership changes before accounting.
The initial 4LY demo emits neutral conformance requests at the existing six-tick
decision cadence. Invalid cadence, cancellation or expiry removes actuation
authority, rather than clamping a different step into the flight contract.
No new cellular worker, body solver or independent world clock is introduced.

The desktop worker prepares the native body mask before consuming copied usable
effects under exclusive cellular ownership. ACT-005 validates the captured
physical source against the current equipment identity, lease and native body
mask, charges source/part-mask queries against the usable work budget, and applies
tools, projectile sweeps or fixed processor work before the material tick. It then
advances materials when unpaused and publishes usable readback, request receipts
and body responses with the actor epoch. Matching accepted, consumed receipts
authorize bounded recoil on the main thread at most once; admission alone does
not spend equipment charge or apply recoil.
Reset, suspension, cancellation and lease expiry revoke pending control. The
session cancellation signal also retires worker effect generations, including
requests already copied out of its queue but not yet admitted. For physical
usables, the mutex serializes cancellation with material consumption, and
extracted work remains in the admission capacity until resolved. Cancellation
leaves already committed projectiles and deployed physical devices in the current
world; reset/replacement retires that world-owned state. An old epoch cannot
actuate new bodies. Desktop still has independently paced physical and cellular
timelines, so this is not a claim of lockstep cells/body integration.

**Current physical Thunderbowl v2:**
[`CyberPhysicalActorArena.step`](../../godot/scripts/physical_actor_arena.gd)
owns one native world and an isolated Rapier space synchronously at 60 Hz:

1. Prepare the occupancy mask from the current actual part poses.
2. Admit policy packets and advance the common actor session without integrating
   bodies yet; source/muzzle positions still correspond to that mask.
3. Consume bounded effects and physical usable requests against those copied
   poses, complete one native material tick and apply its cellular responses.
4. Synchronize hard terrain, step Rapier, and publish the next actor observation.

Its schedule identifier is
`synchronous-mask-actuation-effects-material-feedback-terrain-rapier/v1`.
The ACT-005 usable course uses the same synchronous schedule and isolated owners.
Its material targets and processor Feed/Jam/Clear actions are explicit bounded
fixture authoring; they do not grant actor controllers an additional world-write
path. The lab completes all pending bounded terrain chunks before its Rapier step;
this makes no desktop frame-time claim. Local material patches disclose both
their sample tick and preceding body-mask pose tick. Native failure stops the
environment and publishes the failure disposition without another physics step.
This separate manoeuvre/usable lab does not change sampled Thunderbowl v1's
schedule, rewards or observation privileges, and does not migrate Web control.

<a id="current-web-owner"></a>

## Current Web owner: body, player and cellular update order

The [Renaissance III draft](../operations/web-renaissance-iii.md) starts the
shared feature launcher. [Main](../../godot/scripts/main.gd) calls
`advance_synchronous_paced` from its physics callback for ordinary scenes.
The [worker](../../godot/scripts/simulation_worker.gd) retains the shared
command, pause and publication sequence. No background GDScript thread
survives the callback on Web. With a mechanical lease, only the Workbench
mechanical coordinator can advance the World. A held replacement cannot
resume ordinary stepping. Rapier stays on Main. Compatibility runs ObjectShard
strain inline while Threaded uses Beside. Both publish at the original
owner boundary.

### Retained demo order

Source: [web_demo_controller `_physics_process`](../../godot/scripts/web_demo_controller.gd).

1. Return when unavailable, the menu is open or focus is lost. Set the current
   simulation window and allow armed painting before the pause guard.
2. Return if paused. If Rapier is active, also return while hard-terrain packets
   remain pending; this gates both solvers and the character.
3. Apply preceding cellular results, step Rapier, pack body state and prepare
   the native body mask. Without Rapier, prepare an empty mask.
4. Complete one native cellular tick. On success advance the sampled character
   by `1/60` second. On failure pause, open the menu and report the error.

Web's callback waits for all native jobs. `_process` consumes terrain work and
publishes display data at a separate cadence; a slow cellular tick can still
block rendering. **Deferred:** fully asynchronous Web ownership.

Desktop advances the character **before** cells; Web advances it **after**
cells. Desktop does not share Web's continuous pending-terrain gate; its new
articulated owners have the one-time installation fence described above. These schedules are
not an equivalence guarantee; a common production order remains undecided.

## Current native scheduler

Source: [World `begin_tick`, `tick_phased`, `finish_tick`, `tick`](../../native/src/world.cpp).

1. Increment tick and compact update epoch; clear potentially nonzero cell epochs
   at wrap. A conservative chunk certificate skips only chunks already proven
   to contain zero epochs; the stored result is the same literal all-zero reset.
   Reset change observations and apply phased interest transitions in the same
   metadata pass, then apply queued external explosions in enqueue
   order before gathering active work. Event-written cells carry this epoch
   and begin ordinary material rules on the following tick.
2. Gather eligible cores. For each of four phases, starting at `tick_index % 4`,
   prepare write-domain storage and job-local results before dispatch.
3. Execute same-phase exclusive jobs, using the persistent pool only when the
   configured job threshold is met. Wait for completion, then merge local
   effects in deterministic core order before the next phase.
4. Finalize activity/sleep only for fully eligible blocks (retaining excluded
   activity), then statistics. Mark completed tick identity only on success. Render publication is an explicit
   caller operation after serialized mutation, outside `World::tick`; failed Worlds
   reject publication.

Geometry and write restrictions are defined in
[chunk/tile model](chunk-tile-and-buffer-model.md); scan/random/merge semantics
and hash limits belong in [determinism](determinism-and-boundary-transfers.md).
`SerialInPlace` is executable. `Buffered` throws as unimplemented.

### Who runs a dispatch?

Source: [PersistentWorkerPool](../../native/src/persistent_worker_pool.hpp).

N configured workers never mean more than N busy threads. In a short dispatch
the calling thread is the first worker and starts at once. In one expected to
last longer than `stand_aside_ns` it sleeps, and a pool thread takes its place.

1. The caller writes down the tasks, the context and a team size. The team is
   never larger than the tasks, the configured workers, the host's logical
   processors or the dispatch's own `most`. Two workers always share a dispatch
   of several tasks. Each further one is called only if every worker would still
   get a useful share, estimated from what the same function cost before. A
   sleeping worker must be worth more than one that is still awake.
2. It opens the dispatch and calls seats in order. The first seats are always
   used first, so the remaining threads of a large pool stay asleep.
3. A called thread joins by one atomic step while the dispatch is open. Joining
   is the only way to borrow the context.
4. When no task is left the caller closes the dispatch and waits only for
   threads that joined. A thread that wakes later finds it closed and goes back
   to sleep; it may join a newer dispatch, never an old one.
5. A worker watches for the next pass for a short bounded time, then sleeps. A
   thread that was not called does not watch.

A dispatch may ask for its team by `trial` instead, as the Wave solve does. Its
tasks wait for one another, so time spent in them says nothing about what one
more worker is worth. `TeamTrial` compares the wall time of whole dispatches: now
and then it runs pairs, one with the current team and one with a team a quarter
larger or smaller, in the order ABBA BAAB. It starts from eight workers, or half
of a larger capacity. A trial ends after 6 to 32 pairs, as soon as they agree
well enough; an unclear one changes nothing, and a team that loses its first two
pairs by more than a tenth is dropped at once. More workers must save 3%, fewer
may cost 1%. It never tries a single worker where two are allowed. After two refusals it rests, for 32 dispatches at first and up to 1,024,
and it starts afresh when the load changes by half. Tasks are claimed in index
order in every case.

Who runs a task never affects results: tasks write disjoint storage and merges
run in task order on the caller. `participating_workers()` counts the distinct
threads, the caller included, that ran at least one task.

### Experimental actual-task completion barrier

The PUBPRES recovery candidate adds an explicit default-off execution policy,
`WorldConfig::pubpres_task_completion_barrier`. Its
[private production pool](../../native/src/persistent_worker_pool.hpp) once kept
an all-worker completion path as control, in which every awakened worker
borrowed the dispatch context and the caller waited even for workers that
claimed no task. The default described above replaced that control on
31 December 2026; status readback keeps its old setting name `all_workers` and
adds `dispatch: called_workers`. The experiment is unchanged: N pool threads, a
sleeping caller, and a worker that acquires a real task and its current
context together under the existing mutex. It releases the lock while that
task runs, then decrements the actual unfinished-task count only after the
callback and its destructors have returned. The caller reacquires the same
mutex after all actual tasks finish before retiring or reusing context.

A late idle thread cannot retain an old dispatch context. Task decomposition,
region ownership, random keys, deterministic merges, required physical work,
worker capacity and physical hash/save formats remain unchanged. Participant
masks count actual task workers. Owner-only completed dispatch/task counters
report whether a treatment executed; they supply no physical completion credit.
Prepared/replacement Worlds inherit the immutable policy, while their counters
start at zero. One-worker Worlds do not create a pool and report no pool work.

The pool admits only 1..256 workers, matching its fixed participant mask, and
requires a non-null callback for nonempty dispatches. An overlapping or reentrant
dispatch is explicitly refused before any borrowed context or counters change;
it does not wait for the active task. Empty dispatches remain storage-free and
receive no completion credit. World mutation, diagnostics and destruction still
require the external owner's serialized access. The admission guard does not
make concurrent World access or concurrent object destruction valid.

The [prospective registration](../../tools/pubpres_recovery/task_completion_registration.json)
requires exact native semantic parity, production-class adversarial lifetime
tests, scoped sanitizers, independent review and matched physical progression
experiments. Component execution is not a performance selection or gameplay
qualification. See the [implementation checkpoint](../audits/2026-11-25-pubpres-playability-recovery/task-completion.md)
for exact scope and remaining gates.

## What happens when a tick fails or overloads?

**Current, chosen for issue #1:** a thrown tick latches `World::has_failed()`.
There is no transactional rollback. Tick/epoch, accepted explosion edits, dirty
metadata, chunk preparation and even earlier completed phases may already have
changed. `tick_index()` identifies the attempted tick; `completed_tick_index()`
advances only after successful execution and activity finalization. No partial
`TickStats` is returned as success. See [ADR-010](../decisions/ADR-010-failed-tick-quarantine.md).

Failure clears the in-progress guard after any dispatched phase has drained.
Further ticks, gameplay writes, reservations and snapshot publication are rejected.
Serialized reads remain diagnostic access to partial state, not a valid save or
playable continuation. The last successful immutable lease remains usable.

Accepted explosions apply in enqueue order at tick entry. A completed batch drains;
if application itself throws, the retained batch may include applied or partial
events. Neither batch is ever automatically replayed: the world cannot be retried.
An explicit `clear()` discards cells, activity, pending events, masks and tick
identity, retains construction options/latest requested region, and permits fresh
setup. Destruction/reconstruction is the other native recovery path. No allocation
failure, capacity change or camera move implicitly recovers a world.

**Current desktop:** the exclusive GDScript owner checks native false, latches
failure and publishes a fresh status wrapper around its previous valid publication.
It withholds partial character, cell, terrain and body results, rejects new
emissions and clears pending prototype emissions. The pacing thread stays alive
to receive reset; main-thread Rapier stops when the failure status is observed.
This is asynchronous notification, not rollback of Rapier or character work that
preceded the fault. The fallback's void successful tick path is unchanged.

**Current Web:** the synchronous owner pauses, opens the menu, reports restart/load
recovery, and suppresses painting, ticks, terrain/render publication and further
Rapier stepping while failed. Closing the menu or toggling pause cannot retry.
Rapier's preceding step is not rolled back. Reset/restart or a validated saved-level
replacement creates fresh activity and clears the fault; invalid import preserves it.

The adapter returns `false` with first-error telemetry, zeroes unsuccessful tick
statistics, exposes attempted/completed identity separately, and does not count
rejected repeat calls as new failures. Its reset prepares a candidate before swap.
Godot level export rejects failed state; CYSD1 replacement is level recovery, not
exact replay. Region/configuration requests cannot wake or advance a failed
World. Native region requests may be latched; the Waterwall adapter's stricter
failed-setting admission is described below.

**Rejected for this fix:** rollback, automatic retry, resuming partial state and
silent event replay. **Planned separately:** state-preserving live capacity growth
and complete replay. [Dated regression evidence](../audits/2026-09-08-issue-1-failed-ticks.md)
separates source tests, Windows owners and browser coverage.

Eligible native transport runs each tick; fixed staggered secondary lanes,
sleeping and interest rejection reduce work. Phased rejection retains activity;
newly included blocks wake once without catch-up. SerialInPlace ignores the
region. Transition, capacity and failed-world semantics are in [interest-region behavior](../systems/world-storage-and-interest-region.md).
No general strict/gameplay switch, fidelity hysteresis or command-pressure
policy exists. **Approved:** future adaptation must preserve explicit ownership,
local collision and conservation, and report its policy.
[ADR-008](../decisions/ADR-008-bounded-approximate-fidelity.md) records that intent.
Actual platform execution evidence is in the
[validation ledger](../reference/validation-evidence.md).

### Waterwall exceptions between ticks

**Waterwall branch follow-up (Draft/HOLD):** native exceptions can also arise
between ticks while a Godot binding edits cells, prepares body occupancy or
copies an observation. `CyberNativeCellWorld` contains standard and unknown
exceptions at these public boundaries, quarantines the World and records the
first operation/error once. Later getters and rejected edits cannot overwrite
that cause or increment its count. Ordinary validated refusals remain refusals;
they do not quarantine a healthy World. Candidate construction refusal preserves
the old World, while an unexpected error after installation quarantines the new
World. Successful explicit replacement clears the previous fault.

The desktop owner checks native health before constructing a publication and
again after copying its render, collider and status payloads. An observation
that discovers a fault cannot publish a partially assembled healthy snapshot.
It retains the last valid payload, pauses actors and withholds body results.
Body-occupancy failures additionally record the current stage, body/proxy ID,
source cell and target cell. This context is fixed-size owner state; no strings,
logging or Godot calls are added to native pool workers or successful cell loops.
This is provisional containment and diagnosis, not proof that the reported
underwater surface-crest trigger has been identified.

The Godot adapter refuses region, cadence, adhesion and spray setting changes
while failed; a fresh explicit setup owns the new configuration. Extreme adapter
brush centres and unrepresentable parcel coordinates refuse before arithmetic;
region endpoints saturate before finite canvas clipping, preserving off-canvas
viewport semantics.


## Desktop development workbench on #394

The [publication/progression evaluation](../operations/pubpres-integration-evaluation.md) describes the optional early immutable mailbox and the same strict terrain and sample fences used in the combined comparison.

The main-thread Rapier owner takes its completion acknowledgement and body wrench from the same immutable worker publication in the physics callback. Render can retain its previous publication independently. Owner epoch, sample and result serial checks still guard delivery. The physics callback confirms the current native hard-surface revision and drains the bounded Rapier collider queue before stepping against edited terrain. This check advances even while the renderer holds a frame. The desktop simulation owner drives the native World, whose persistent pool handles eligible phased material jobs. The workbench also dispatches independent chunk columns for vertical head preparation in every PressureFlow variant when the pool has enough work. Columns have disjoint output storage, task-local counters and private row-dirty records, which the owner OR-merges after the join. Row interpolation and wake decisions then run as (chunk row, activity-block row) sub-bands. Each sub-band owns its heads, wake bits and block activation flags. Physics wake events and counts are replayed in serial order, and certificate invalidation is applied by the owner as coalesced runs. Gas topology remains serial. While the workbench lock-step is active, the worker wakes on the next body sample in 250 µs polls instead of sleeping out a free-running 60 Hz interval. That interval's phase drift had produced exact 30 Hz plateaus. It still advances one tick per sample. See the [2026-11-06 tick-cost evidence](../audits/2026-11-06-workbench-pf-tick-cost.md). Under the lock-step, Rapier also steps only against the current hard-surface revision. The worker therefore publishes every changed hard-surface packet; other modes keep the 250 ms throttle. A blocked physics callback installs it with a 4 ms/128-chunk budget ([whole-engine benchmark](../audits/2026-11-06-whole-engine-bench.md)). The default outside the workbench retains its existing execution policy.

The [dated workbench measurements](../audits/2026-11-04-workbench-boundary-and-pacing.md) separate render cadence, completed physics ticks, fixed-work native throughput and process CPU usage.

The workbench reference pressure-column callback captures failures into a fixed value rather than retaining `std::exception_ptr`. It records a standard exception category and at most a [192-byte diagnostic](../reference/configuration-reference.md#workbench-pressure-column-scratch), with explicit truncation. After the unchanged dispatch barrier drains, the owner reconstructs the standard exception; `World::tick()` then applies the existing failed-world quarantine. Unknown/custom exception types normalize as described in the [ABI repair and qualification](../audits/2026-11-04-workbench394-ready-validation.md). No worker calls Godot, and the successful pressure algorithm/counters and material ownership remain unchanged.
