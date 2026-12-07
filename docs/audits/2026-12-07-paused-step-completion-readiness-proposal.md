---
title: Paused Step completion readiness proposal
status: Planned
document-kind: audit
scope: Isolated H-based source proposal; no engine execution, throughput or admission claim
canonical-for: []
last-reviewed: 2026-12-07
related-documents: [2026-12-07-paused-native-step-intent-admission.md, ../architecture/simulation-tick-and-threading.md, ../architecture/data-ownership-and-lifetimes.md, ../reference/interfaces-and-message-contracts.md]
---

# Paused Step completion readiness — source proposal

This isolated proposal is based on H
`3e2bb44d1126416c924052986275f8d754dd8c3d`, tree
`847d73b0c06cf0b56aa7966c1a366b77502e03ee`, on
`codex/admission-003-step-completion-admission-proposal` at
`C:/cybersand-admission-003/step-completion-admission-proposal`.
The integration branch, runtime selection and original fixtures remain untouched.
The local Git checkpoint records an unexecuted proposal, not qualification.

## Retained observations and the precise boundary

H focused run `47767859682` ended with six passed jobs, one failed original
Mature job and one legitimate conditional-observer skip. Mature job
`146459270970` reached its original case deadline at 1,200.001 seconds. Its last
retained damage-response frontier was tick 33,378 with 3,815 drawn frames,
healthy worker status and no pending Step. Its 109 progress rows lack a final
scientific receipt or actual per-Step duration array. The original evidence is
sealed at `C:/cybersand-admission-003/evidence/ci/final-H-focused-47767859682/`,
seal SHA-256 `582d9018823659f4a6eeab4cbeebeaec3971413d5144eb5d95feb9f2a7fcc539`.
This source proposal does not establish the cause of that failure.

The earlier actual-native 31-check witness submitted three eligible requests,
but waited for `ready()` and consumed the latest snapshot before **every** Step.
It requested no fresh pause: all three captured pause request/ACK 1. Recorded
completion/start publication serials 159→160 and 161→162 include intervening
idle publications. The exact diagnostic is `native-diagnostic-trial4.gd`, SHA-256
`4ad25361d551772968b1b425c69e464f70e709b05a9f1608e967da83b1131af4`, in
the separately sealed atomic-intent packet. It does not prove consecutive
completion-based admission in the unchanged Mature loop.

On a healthy explicit Step, the ordinary worker makes `local_paused=false`,
executes the existing native tick, and publishes that value. Its completed
snapshot therefore has `paused=false` and omits `paused_step_cell_only`; the
paint context is also unpaused for that ticking turn. The prior pause ACK is
retained, and advances only on a non-ticking paused turn. Original Mature
`literal_step` waits for completion/tick agreement, without an explicit idle
publication wait. These are source facts; they do not attribute hosted cost.

## Proposed bounded contract

A separate `paused_step_completion_ready` ticket is minted only at the healthy
immutable publication of an already admitted, fenced and executed private Step.
Legacy/fallback Steps do not newly mint it in this minimal proposal. The owner
computes cell-only proof for this explicit completion; ordinary unpaused growth
does not perform that added computation. The computation contains no native
tick or Rapier execution. The existing publication mutex is reused.

The one copied ticket binds publication serial, generation, completed tick,
completed Step serial, unchanged pause request/ACK, lab-control revision,
paint/authoring/settings epochs and native World revision. New admission must
match that ticket against the worker's current published snapshot and copied
paint context. It also passes all existing slot, running/paused/frame-pause,
reset/control, edit/capture/result, lease, source/equipment/spray and physical
fences, and requires a strictly newer Step serial. Deferral mutates nothing.

Shared Workbench can capture this copied ticket when the completed turn's
paint context is unpaused, provided Main holds that exact completion publication.
Acceptance consumes the ticket through the ordinary lab publisher, preserving
the same one-slot intent. The completion-origin pause/edit/settings epochs are
captured after that publisher's own epoch change and revalidated by the exclusive
owner before claim. Changed epochs cancel the exact intent; they grant no retry.

Control/reset, Stop, failure, Play/new pause, a newer publication and changed
epochs retire or invalidate the ticket. A copied old ticket or cancelled token
cannot resurrect it. The ordinary paused-publication proof remains available
through its existing path. Unknown or legacy states retain the ordinary dispatch
route. The ticket changes neither `snapshot.paused` nor the non-ticking ACK rule.
It is distinct from completed/cancelled disposition and from rendering completion.

There is no new native work, tick credit, queue, clock/backlog change, capacity,
law, effect, renderer, original fixture, tolerance or watchdog change. Main's
complete immutable consumer and its reentrancy/duplicate guards are unchanged.

## Unexecuted regression and execution boundary

`test_workbench_step_completion_admission.gd` reuses the existing controlled
ClockWorld/Host fixture. Its candidate chain consumes completed ticking packets
and submits the next request with **zero intervening idle publications**. It
checks the exact completion ticket, unchanged ACK and paused fields, no duplicate
dispatch and full ordinary consumption. The same first case on unchanged H
with `--baseline-control` expects the original physics-dispatch deferral.

Negative cases include stale publication/gen/tick/serial, rejected copies and
replay, cancelled/failed/refused completion, missing cell-only proof, invalid
publication identity, unpaused/new-pause/old-ACK state, reset/control, changed
paint/authoring/settings/World revisions, stopped owner, physical/lease/edit
fences and late owner changes after admission. These are controlled source
fixtures; ClockWorld values are not native execution or performance evidence.

Only source review and `git diff --check` have been performed at this proposal
checkpoint. No Godot parser, engine, native case, Mature, graphical or compiler
process has run. Adversarial regression execution and independent frozen-code
review are required before integration or engine qualification. Canonical
docs/M11/repository/retrieval checks remain joined-checkpoint work after approval.

The eventual actual-native witness must wait for initial eligibility once,
then directly observe each completed ticking publication and assert that the
next accepted request captured its `completion_publication`. It must record
snapshot/worker publication serials and reject idle-path substitution, rather
than wait for `ready()` between requests. It may not clear copied input fences,
issue new pause requests, stop/restart the owner or retry a refused request to
manufacture the result. Original native/lifetime and long Mature gates remain
separate and retain their exact workloads and bounds.

| Canonical home | Proposed integration mapping |
|---|---|
| Threading and ownership | One copied terminal ticket, existing mutex, exclusive owner claim and immutable healthy publication. |
| Interfaces | Additive private completion metadata; no native C ABI, general queue or replay contract. |
| Testing and validation | Add no-idle controlled/native witnesses; preserve original fixtures and all F/G/H failures. |
| Configuration, capacity, roadmap, ADR and user controls | No knob/default/capacity/scientific policy or acceptance change; retain Draft/HOLD. |
| Canonical routes and retrieval | Parent owns joined documentation and registration after source review. |
