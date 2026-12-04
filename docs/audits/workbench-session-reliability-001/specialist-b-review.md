---
title: Engine Lab session maintenance review
status: Current
document-kind: evidence
scope: Workbench measurement requests and current-session global settings; local Linux qualification only
canonical-for: []
last-reviewed: 2026-12-02
---

# Engine Lab session maintenance

## Demonstrated application defects

At accepted main `7b991938a2b66e3d82e062873eac654eada02282`, a pose trace
started a ten-second SceneTree timer. **Stop trace** cleared the active flag but
left that timer pending. Starting another trace set the same flag again, allowing
the first timer to complete the second request early. The ordinary-operation
comparison starts a trace, stops and restarts after three seconds, then observes
the second trace eight seconds later. Both retained baseline executions had
already completed it; both candidate executions still retained it. These are
deterministic application controls, not a statistical shutdown campaign.

The ordinary benchmark also retained its starting counters without identifying
the World, actor session or selection. Reset, replacement or pause could therefore
produce a combined rate for different activity. Scripted input was stopped only
at the delayed completion. The changed implementation cancels those interrupted
requests and explicitly reports cancellation.

Engine Lab labelled FPS, VSync and physics callback cadence as current-session
experiments, but its global changes survived F2. A subsequent Workbench then
adopted the old experiment as its new baseline. The existing Wave evaluation
already demonstrates the supported save-entry/restore-on-exit pattern. The Lab
now restores only its three observed entry values when the mounted session exits.
Hide/reopen retains changes within that session. Unmounted helper instances do
not own or restore globals.

## Corrective implementation

- One scene-owned, one-shot Timer belongs to each capture request. Its copied
  request number rejects obsolete completion delivery after Stop or Cancel.
- Capture identity uses copied host, native generation, request serial, actor
  session and pilot identifiers. The optional per-frame check exists only while
  the capture is active and owns no native World or physical body.
- **Cancel capture** releases scripted input and retained sample state. A
  cancelled pose trace closes its existing observer path and stores an explicit
  cancellation event in the partial output. Ordinary benchmark cancellation
  publishes no completed rate.
- Completed benchmark filenames include the monotonic start time, avoiding
  overwriting two same-second captures of the same mode.
- Scene exit restores entry FPS/physics values directly and VSync through the
  existing render dispatch helper, without using a retiring host.

No simulation, engine, dependency, persistence or worker configuration source
changes belong to this increment. Shared worker-preference consistency is a
separate principal-owned increment.

## Local execution

The machine-readable [execution record](specialist-b-results.json) retains exact
runtime hashes, local-delta file hashes, process outcomes and complete terminal
receipts. The engine is official Godot `4.7.stable.official.5b4e0cb0f` with the
accepted native and Rapier Linux libraries. Every listed candidate process
completed naturally with exit zero and no script/engine error.

| Fixture | Latest local checks | Scope |
| --- | ---: | --- |
| `test_workbench_engine_lab_sessions.gd` | 40 | Production Window, actual Timer delivery, copied host observations, cancellation and request ownership |
| `test_workbench_engine_lab_session_native.gd` | 16 | Two actual native Workbench sessions, ordinary open/Hide/Play/Pause, F2 and entry-setting restoration |
| Existing `test_workbench_engine_lab.gd` | 94 | Existing real-native controls and headless window contracts |
| Existing `test_workbench_pose_trace.gd` | 24 | Existing actual native World, Kestrel and Main overlay trace |

The native session fixture recorded first admission, return and second admission
durations. They are single-host observations, not before/after speedup evidence.
Graphical VSync change/readback and Windows execution remain separate gates.

The documentation checker found six absent companion-workspace expected-fact
paths, recorded verbatim in the JSON. It found no new link or anchor issue. This
environment limitation does not waive the cumulative documentation gate.

## Reproduce the ordinary Stop/restart comparison

Run `godot/tests/engine_lab_session_restart_probe.gd` through the pinned engine
and current project. With no override it uses the current Engine Lab. For the
baseline, place the exact accepted-main `workbench_engine_lab.gd` in an isolated
project test path and set `CYBERSAND_ENGINE_LAB_COMPARE_SCRIPT` to that resource
path. The receipt prints the actual script SHA-256 and elapsed times. An early
completion returns exit one. Keep baseline and candidate outputs separate.

The fast focused suite additionally exercises obsolete timeout delivery through
ordinary Timer signals. It verifies refusal of a duplicate request, retention
of another caller's existing trace on admission refusal, and cleanup on normal
scene exit. It supplements the existing larger regression corpus.

## Adoption and limits

The production change is confined to `workbench_engine_lab.gd`; its focused
fixtures and canonical ownership/control paragraphs can be adopted together.
Root must reconcile its worker-preference edits in the separate topology block
and rerun the combined fixtures on the final integration source. Physics, native
performance, vehicle and material branches can consume this application patch
without importing their feature implementations. Browser routes retain their
existing capability boundary.

The timer defect is corrected and locally qualified. Global-setting scope and
ordinary capture cancellation are locally qualified. Final Windows, graphical,
cumulative-head and portable-package qualification are pending this lane's
handover. No historical engine fault resolution, mainline admission or physical
owner acceptance is claimed. Disposition remains **Draft/HOLD**.
