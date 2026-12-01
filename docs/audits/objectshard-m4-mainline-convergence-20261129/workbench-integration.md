---
title: ObjectShard accepted-main Workbench integration review
status: Historical record
document-kind: audit
scope: Explicit Godot conflict resolution, independently found integration defects and preserved local diagnostic execution
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [README.md, native-review.md, ../../operations/objectshard-mainline-convergence.md]
---

# Workbench integration and local diagnostic evidence

This review records specialist B's source work and local execution during the
29 November convergence. The intake was accepted main
`ac17b84c269614e161a387eca255b3d8d199de12` and preserved M4 #754
`ccdfbfbe2ba12da2cdb6487efbf74bb3df303b0b`. Both required integration handovers
were read before resolving conflicts. All results below are exploratory actual
execution of the combined working source. They do not replace final committed
application qualification, hosted graphics, source-matched Windows packaging or
physical owner evaluation.

## Source authority and conflict decisions

| Surface | Preserved authority and explicit adaptation |
| --- | --- |
| `main.gd` | Accepted PUBPRES owns physical actor presentation, publication policies, current/previous material histories and camera submission. M4 owns native-acknowledged structural intervals and coherent material upload admission. The merge retains both rather than selecting one file wholesale. |
| `simulation_worker.gd` | The ordinary worker remains the sole native World writer. The accepted owner wait also wakes for bounded M4 control, action, attachment and inventory requests. Wakeup alone grants no native tick. |
| Final structural interval | M4's exact final ordinary sample survives until its one native tick. PUBPRES coupling-only responses remain available outside the active structural owner. They cannot consume an M4 tick permit or replace its final sample. |
| Actor receipt | Ordinary actor logical steps and actual Rapier segment counts are distinct. A completed M4 interval captures one real actor receipt after the final native pose acknowledgment. Runtime counters must exactly explain actual Main bridge steps; a partial next interval may retain the last complete immutable actor pose. |
| Material publication | M4's post-poll retry passes through the accepted deadline/step policy. Actual upload still requires matching structural native state and installed geometry before acknowledgment. No early physics packet receives a material identity. |
| `shared_workbench.gd` | Accepted physical-owner picking and fractional physical-pixel camera semantics remain. M4's ordinary eraser, continuous pointer admission, visible-owner shielding and cancellation are retained. Cursor transforms use the submitted camera and the current event-local screen transform. |
| `material_palette.gdshader` | Accepted physical-pixel sampling remains authoritative. The structural variant adds only its captured material texture origin and existing conditional structural projection. |
| Strata controller | Independent review found that direct layered document Load bypassed the visible Open Strata guard. `_host_admits_strata` now refuses an enabled structural owner at every controller entry. No native owner or material inventory is replaced on refusal. |

The accepted Workshop test subclass now forwards the optional completed-M4
capture argument; all original ordinary actor assertions remain. Camera and
preview test oracles derive expected cells from the real shader's screen-pixel
uniforms. They do not use the production brush-footprint or pointer helper as
their result oracle. Added fractional pan/zoom cases cover the old separately
floored-camera defect. Scene replacement releases the pending interval's stored
immutable source packet as it retires the structural runtime.

## Confirmed early-publication equipment defect and repair

Running the original M4 equipment test with the complete accepted PUBPRES
selector set exposed a real compatibility defect. The native owner launched the
requested Timer Airburst and published its genuine receipt. The early physics
mailbox intentionally omitted `physical_usables`; M4 therefore never retired
Main's first pending equipment token. A later alternate edge could not create a
new request. The failed run completed 50 checks with one failure; its raw log
`test_object_shard_m4_equipment_completion-selected-diagnostic.log` and the
`equipment-early-mailbox-probe.log` diagnostic are preserved outside the source
repository and hashed in [the custody record](workbench-local-custody.json).
The probe observed an empty early equipment field, the matching
launched ordinary receipt and Main `accepted_uses == 0` with its old token still
pending. The probe's source is retained with the evidence.

The repair is scoped to M4 in `apply_latest_rigid_body_results`. After acquiring
the actual interval lease and applying the early GCR response, Main also passes
the latest immutable ordinary equipment feedback to the existing equipment
validator when World generation and rigid-body epoch match and the snapshot is
healthy. This happens before actor controls advance. No ordinary material
snapshot supplies physical poses. The existing complete request identity check,
pending-token retirement and increasing readback-tick check remain unchanged.

The strengthened original regression additionally requires Main to retire the
exact first request once before another edge. Its corrected selected-profile
replay, `test_object_shard_m4_equipment_completion-selected-fixed.log`, passes
**96 checks**, including genuine delayed delivery, later-interval request
cutoff, Pause cancellation, actual Rocketjumper surface-ray effects and quantity
accounting. Specialists A and C independently inspected the same-World/epoch
guard and the unchanged per-request validator; neither found a duplicate recoil
or pose/material-authority path.

## Local execution and preserved failures

The local engine is official Godot `4.7.stable.official.5b4e0cb0f`; Rapier is the
exact pinned Linux dependency. The native GDExtension is a real merged-source
build, but uses local GCC 14.2/ld 2.44 rather than the final pinned hosted
toolchain. Its bytes, the engine, Rapier, all raw logs, selected controls and the
final equipment replay's source-input hashes are in
[the custody record](workbench-local-custody.json). Routine raw logs and probe
scripts remain in the recorded external workspace location. These exploratory runs have no
claimed final application SHA. Later hosted execution must bind the final source.

| Actual headless execution | Result and limit |
| --- | --- |
| Original M4 actor clock, accepted selectors | 96 checks, zero failures; real segmented Rapier intervals and one logical actor clock. |
| Original M4 completed final sample, accepted selectors | 104 checks, zero failures; exact pinned sample and single due native tick. |
| Original M4 live input, accepted selectors | 105 checks, zero failures; real GUI signal dispatch, collapse editing, sleeping edits, mass/COM/inertia, resize and replacement. |
| Original M4 equipment, corrected accepted selectors | 96 checks, zero failures; early-mailbox compatibility repair described above. |
| Accepted running Actor Workshop, accepted selectors | 18 adversarial controls passed; all observed actor members remained under completed physical-owner authority. Headless CPU presentation, no graphical claim. |
| M4 camera lifecycle, ordinary direct profile | 224 checks, zero failures; fractional camera, Held inspection, late layout and replacement. No framebuffer or shader compilation qualification. |
| Native attached-World reset fixture after setup correction | 77 checks, zero failures; actual reset preserves rejected state, retires successful old ownership and rejects stale witnesses. |
| Accepted PUBPRES native probe | 222 checks, zero failures; real native diagnostic publication/reset paths. |

The earlier direct-profile actor clock, final sample, equipment and live-input
replays are also retained. They are not substituted for the selected-profile
campaign. Three additional negative observations remain authentic evidence:

- The first headless live-input run failed its actual-admission wait after
  replacement: the default physical Window was 64×64 while its logical canvas
  was 1920×1080. A physical pixel then covered many World cells; requested cell
  `(164,457)` addressed `(156,458)`, where the native edit correctly found no
  eligible material. The fixture now selects a representative 1920×1080
  headless viewport. It still sends genuine production GUI events and does not
  claim a renderer. The failed run completed 87 checks with its original failure
  and diagnostic state retained.
- The first standalone Workshop run failed its shipped-policy precondition
  because a direct script invocation omitted evaluator selectors. It performed
  zero adversarial controls. The separate accepted-selector replay passed; the
  initial result remains failed.
- The first newly added native reset fixture failed three of 76 checks because
  it attempted structural attachment at native tick zero. Attachment correctly
  requires a real completed tick. Specialist A added one actual native tick,
  preserving every old-world and stale-identity assertion; the 77-check replay
  passed. No production workaround was used.

Initial editor/check-only logs encountered unmaterialized runtime LFS pointers.
They are retained as setup diagnostics and are not native or graphical passes.
The requested local graphical replay was also attempted. Installed Xorg, its
dummy driver and Mesa were available, but Xorg could not create a listening
socket. An independent scratch `AF_UNIX` socket-construction probe returned
`EPERM` before bind. No Godot graphical process started and no framebuffer was
produced. The [setup refusal and original server-log custody](workbench-graphics-setup.json)
remain blocked evidence; hosted graphical execution is required.
No failed or censored run is relabelled successful. Local wall times and raw
stage counters here are diagnostic observations, not matched performance or
TITAN RTX predictions. The independent compound scenarios and final hosted
platform/package qualifications have their own source-bound records.
