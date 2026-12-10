# 006B post-Step owner-quiescence followup

**Disposition: separate experimental, default-OFF GDS candidate.** The frozen
02ee cadence/priority candidate and its qualification remain distinct. This
followup corrects an independently reproduced owner-status window after a real
paused Step; it does not change the native cadence, Step admission, image ACK,
native physical inputs, or a graphical fixture.

## Mechanism and authority

006C's retained B/C/C/B observation reported 335 immediate gallery predicates
false across 1,028 Steps. In 324 of those rows, the consumed completed image and
current completion ticket agreed exactly while the host was paused and both
the copied paint context and completed snapshot described the ticking turn as
unpaused. The remaining 11 rows lacked that exact current ticket and are not
assigned the same cause by this report. Its failed original graphical gallery
assertion did not retain the instantaneous booleans, so that particular failure
is not retroactively identified as one of these rows.

The recovered source explains the 324 current-ticket cases. A paused Step
temporarily executes its owner turn with `local_paused=false`. The turn's
immutable snapshot and paint context correctly retain that fact. Its completed
image can then be adopted and acknowledged by Main before the next ordinary
paused status publication. The original completion ticket authorizes a further
Step from that exact completed publication without claiming that the ticking
turn was paused. The original gallery predicate immediately requires both
`host.paused` and `paint_state().paused`. No render-resource change is necessary
to reproduce this interval.

The candidate leaves `_publish_paused_step_locked`, the completed ticking
packet, and the original completion/admission tests unchanged. At the final
render-mailbox boundary, with its existing mutex still held, a separate helper
may construct a **new owner-quiescence status packet**. This occurs only after
native execution, native health/getter checks, completed-image assembly, and
the original completion decision have finished. It requires the exact current
completion identity, owner generation, control token, pause request and ACK,
paint/authoring/settings epochs, no queued or active conflicting inputs, no
replacement/lease, and an error-free current paint policy. Any changed fence
returns the original ticking packet without changing status or serials.

The successor receives a new publication serial and actual status timestamp.
It preserves every native-work value, native timestamp, render identity and
packed image, and retains the old pause ACK. Its lab metadata is deeply copied;
the predecessor is not mutated. The old completion ticket is retired, and the
ordinary paused proof admits the next Step. Paint context and render-mailbox
status change atomically before Main can acquire that mutex. The helper does
not execute a command, native tick, native getter, render exchange, physical
mailbox publication, Rapier step or pause acknowledgement.

The paint error calculation is a shared pure locked helper with the exact
previous order of conditions. This matters because the original ticking turn
copies `The canvas is changing.` while it still owns its inflight command.
The successor recomputes the **current** policy after that turn has ended; any
current Water restriction, owner refusal, changing canvas, replacement or
native failure still prevents it. It does not run the paint consumer.

## Exact sources and compiled-input custody

The production change is confined to `godot/scripts/simulation_worker.gd` in
`ebfe5938d187a5d1968a43f007b5149ee436ce88`, tree
`62fc361877f0adab7c798084dae55ff5a33d536c`. It is enabled only by
`CYBERSAND_NATIVE_STEP_QUIESCENCE=1`; the default is OFF. Native wait policy and
owner policy remain separately controlled and were `published_poll` / `normal`
throughout these comparisons.

The first actual Linux cohort used application
`011fd93ae861f56dea075a405c91184202ea966c`, tree
`9add69d2b798e2edc4d2d93ff8e0e6aa9c117604`. The additional helper-cost cohort used
`8fb73be009113ebe4e40646659a8a6b7466afee3`, tree
`627d40d3d30f7f97ca9300f0a16c9448db1336e6`. Their production GDS bytes are the
same. The second source adds only an external observer subclass and runner
selection. Neither result is relabeled as an execution of a later observer
commit.

Both used the genuine Linux 02ee native artifact from run 48586115226,
artifact 16424516814, SHA256
`f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314`.
The native compiled-source identity remains
`02ee99eb882890301af2946c4566ab8b64e587eb`. Each of the 157 input paths in the
genuine Windows producer's `candidate-provenance.json` was independently read
from both actual application commits and matched by SHA256. These are
application-source/compiled-input equivalence joins, not new native builds.

Godot was the actual 4.7-stable official Linux executable. Engine, native,
Rapier, worker, Main, SharedWorkbench, snapshot, probe and observer hashes were
recorded before and after each process. The original Main, SharedWorkbench,
snapshot class, Wave, completed-image Step, completion-admission, original
Megaflora fixture/driver and gallery predicate are byte-identical across B,
02ee and this followup. No historical golden or scientific authorization was
changed.

## Actual qualification and fixed-work result

The new controlled protocol probe passed **600 checks**. Its modeled values do
not claim native physical execution. It covers distinct successor identity,
every unchanged snapshot property, nested lab-copy independence, unchanged
pause ACK and native counters, delayed/repeated Main consumption, fresh next
Step from the ordinary paused proof, and refusal after Play, control, reset,
generation/epoch drift, stop, failure, leases, pending edits/captures, physical
inputs, and current paint-policy errors.

Seven original tests were executed without source changes with the candidate
enabled. The existing original reader independently retained their populations:

| Original case | Actual retained population |
| --- | ---: |
| Paused Step intent | 302 checks |
| Paused Step adoption | 157 checks |
| Step completion admission | 268 checks |
| Completed-image material Step | 33 checks |
| Render cadence contract | 65 checks, 8 observations |
| Render cadence worker | 43 checks; native 5, publications 4, holds 3, ACK 1 |
| Workbench Wave | 1,274 assertions; 35 native ticks |

The first same-host ABBA comparison used 64 Wall and 64 falling-Water Steps
per process, worker width1, render rate1Hz, and identical fixtures/controls.
Every arm passed the existing strict physical, native, image, publication,
Wave and CPU reader. Its ordered work/image identity was
`8c93693398d858be0eb24de09b4e5211e9562e9189b67137534523f40c7f36c8` in all four
arms. The reference is the new application with this option disabled and the
same DLL, not an execution of published B's original binary.

| Observation over each 128-Step arm | Reference A1 | Candidate B1 | Candidate B2 | Reference A2 |
| --- | ---: | ---: | ---: | ---: |
| False immediate gallery predicate | 109 | 0 | 0 | 115 |
| Unpaused consumed snapshot | 125 | 0 | 0 | 126 |
| Directly observed distinct successor proof | 0 | 124 | 127 | 0 |

The other five candidate observations had already coalesced to an ordinary
paused status. They are not counted as directly observed successor proofs.
The new additive metadata reader passed all four raw observations and rejected
134 adversarial controls. Each metadata mutation first passes the unchanged
physical/image/history reader, so rejection is attributable to the new guard.
It validates exact schemas, copied scalar types, predecessor/successor identity,
native/image coordinates, clocks, owner token and unchanged pause ACK. Copied
epoch fields are constrained by source policy; this value reader does not claim
an independent epoch oracle or process custody.

## Cost and limits

A second, separately identified ABBA comparison timed the frozen helper with
an external worker subclass. Both branches received the same entry/return
clocks and copied sidecar. It performed another 512 real Steps with the same
ordered physical/work/image identity. All 256 candidate helper calls returned
a distinct successor. The immediate gallery predicate was false for 112/112
reference observations and 0/0 candidate observations. Main directly observed
123/125 successor proofs; eight other candidate observations had coalesced to
ordinary paused statuses. These counts belong to the second cohort and are not
substituted for the first cohort's five coalescences.

| Actual helper elapsed wall time | Wall B1 | Wall B2 | Water B1 | Water B2 |
| --- | ---: | ---: | ---: | ---: |
| Median, ms | 0.530 | 0.600 | 0.606 | 0.742 |
| Mean, ms | 0.785 | 0.766 | 0.707 | 1.015 |
| p95, ms | 1.012 | 1.813 | 1.372 | 2.910 |
| Worst, ms | 12.536 | 3.000 | 2.450 | 5.129 |

Disabled helper medians were 0.002ms. These are same-owner elapsed times while
the mailbox mutex is held; they include any operating-system preemption and
are not isolated clone CPU measurements. The 12.536ms observation is retained
without kernel attribution. Final caller store/unlock lies outside the measured
helper. Added sidecar-packing mean cost was 0.013–0.025ms in reference phases and
0.016–0.023ms in candidate phases and also occurred under the mutex.

Whole-owner CPU between the original hash boundaries is separately retained.
For this cost-observed cohort, reference Wall phases consumed 590.598/598.731ms
and candidates 618.394/668.701ms; reference Water 820.054/692.021ms and
candidates 958.326/963.917ms. These windows include ordinary status work,
application pacing and the observer. They do not isolate helper CPU or support
a CPU-saving claim. The first cohort's CPU changed in both directions; its raw
values are also retained. The successful authority correction therefore has a
measured metadata-copy and held-mutex cost.

This is Linux headless qualification of the immediate copied gallery predicate,
not a completed original graphical gallery or Mature route. Hosted Windows
qualification is separate and pending at this report's creation. The unchanged
1,200-second original watchdog remains authoritative. The candidate does not
establish continuous-running cadence improvement, an exact callback/GPU ACK
latency, the cause of all 11 no-ticket rows, or a default-selection decision.
All native sanitizers belong to the separately identified unchanged 02ee
compiled inputs; no new GDS execution is attributed to an old application.

## Reproduction and retained evidence

Run `scheduler_run_quiescence_local.py` against the pinned Linux engine and
genuine 02ee DLL. Its default path executes the controlled probe, the seven
original tests and the 64+64 ABBA population. `--abba-only --helper-cost` selects
only the second observer. Both selectors record exact source and per-arm hashes.
Read raw observations with `scheduler_read_quiescence.py`, explicitly supplying
the selected mode, full application commit and frozen Step reader SHA256
`0a897ed4502d43e76bce8cfa94a9da492d04fafb45483ef6de0782c896304ace`.
The cost reader adds same-owner helper-entry/return and unchanged native/image
value joins.

Mission evidence paths are:

- `evidence/scheduler/pause-quiescence-local/`: raw four-arm values, process
  receipts, logs, original readbacks and strict quiescence readbacks.
- `evidence/scheduler/pause-quiescence-cost/`: separate raw cost cohort, all
  helper rows, CPU windows and cost summaries.
- `evidence/scheduler/quiescence-reader-controls.json`: 134 discriminating
  rejections with exact reader/control/input hashes.
- `evidence/scheduler/quiescence-native157-equivalence.json`: every genuine
  compiled-input equality for both actual application commits.
- `evidence/scheduler/pause-quiescence-source-join.json`: original fixture and
  protected interface source identities.
- `evidence/scheduler/006c-step-gallery-{0,1}.json`: recovered cross-mission
  observation and independent review, preserved as inputs.

The cross-mission interface remains owner status and publication authority.
No Main presentation path, texture update, render composition, shader, native
Cell, Water solver, backlog policy, mechanical owner or Rapier interface was
changed. 006C still owns its separately measured presentation costs; 006A still
owns shader startup; convergence 007 owns any final selection and publication.
