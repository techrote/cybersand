---
title: Workbench session reliability
status: Current
document-kind: guide
scope: Ordinary launcher transitions, session settings, pending Engine Lab operations and maintenance qualification
canonical-for: [workbench-session-reliability, workbench-session-settings]
last-reviewed: 2026-12-04
related-documents: [physical-actor-programme.md, pubpres-integration-evaluation.md, ../architecture/data-ownership-and-lifetimes.md, ../systems/player-control-playground.md]
---

# Workbench session reliability

**Maintenance candidate; Draft/HOLD.** This mission starts from accepted main
`7b991938a2b66e3d82e062873eac654eada02282`. It changes ordinary application
controls and qualification. Native simulation, material identities, eight-byte
cell storage, persistence formats, selected physics dependencies and renderer
defaults retain their existing owners. No mainline merge, runtime publication
or physical owner acceptance is implied.

## Settings belong to an explicit owner

| Setting or state | Owner and transition |
|---|---|
| Saved native worker request | Explicit preference at `user://cybersand-engine-lab-workers.json`. The launcher reads it before a new Workbench constructs its worker. Saving does not modify the active worker. |
| Engine Lab rate and VSync experiments | Current Workbench session. Hiding the panel retains live controls; ending the session restores the values observed when it was mounted. |
| Material selection, brush, actors and authored start | Existing Workbench document. Save/Reopen reconstructs the supported authored start, without complete evolved physical state. |
| Camera during retained settings/actor changes | Existing `SharedWorkbench.apply(..., preserve=true)` retains the camera. Fresh World preparation keeps its established new-World camera behaviour. |
| Feature selection | SceneTree launcher metadata. An admitted return closes the session; a refused route retains the valid current selection. |
| Pending Engine Lab measurement | The panel and the session being measured. Completion belongs to that one request and cannot extend to a replacement World or newer measurement. |

The worker preference keeps its existing JSON shape. The shared reader accepts
finite whole numbers 0–32, where zero means automatic, and reads at most 4 KiB.
Invalid profiles retain the current request. Values 17–32 remain visible in the
existing Advanced range. Existing advanced rate values also select that range
before the controls receive their initial values. Opening the panel reports
current settings without silently clipping their display or applying new rates.

Saving uses the existing verified sibling-file transaction. A reported success
means that transaction committed; a refusal keeps the previous saved preference.
The next session may be opened through F2/Menu and the launcher or through a new
application process. No live pool resize or power-loss durability is claimed.

## Ordinary transitions and pending operations

Menu and F2 use the same navigation service. Successful return clears the
departed feature selection; repeated activation during the transition does not
schedule another destination. The launcher reports unknown or refused routes
and retains the preceding selection if admission fails. Persistent-area return
requirements remain owned by their existing controller.

Water comparison installation retains its scene-specific completion help after
panel refresh, rather than replacing it with generic flyer guidance.

Engine Lab owns one bounded measurement request. Stop, Cancel, ordinary Pause,
World replacement or session exit retire it through application callbacks.
A previous trace's timer cannot finish a newer trace, and measurements cannot
combine different Worlds or controlled actors. Hide keeps the Workbench session
and its live settings active.

The latest Engine Lab action result stays visible beside the live counters.
Saving, refusal and baseline-restoration messages are not erased by the periodic
counter refresh. The next operation reporting an outcome replaces that single result; there is
no accumulated status history. A pending measurement still owns its recording
status until completion or cancellation.

## Qualification and admission

Focused tests augment existing launcher, Engine Lab, worker-preference,
replacement, generated-preview and Save/Reopen coverage. The dedicated runner
records exact source/runtime identities, original process logs, normal exit,
complete functional footers and fixed repetitions. Missing or contradictory
evidence is not a pass. Repeated sessions do not establish an absolute
reliability rate or physical desktop acceptance.

## Hosted cohort admission

The parent-budget follow-on uses the existing scheduling allowances and canonical
hosted-job limit. A separate read-only step records the actual current-attempt job
start and API clock, binds source and runner identity, and retains the original
API response. The session runner consumes that observation through
`--parent-budget`; starting the runner later cannot restart the job allowance.

Before identity/import or a fixture, admission requires its complete registered
watchdog plus applicable readback, cleanup and final evidence reserve. A refusal
retains earlier outcomes and records every unstarted phase as incomplete. A failed
clock capture uses a reporting-only path that launches no Godot process. Local
execution uses the existing local policy envelope.

The canonical hosted limit remains 180 minutes. Individual fixture watchdogs and
scientific measurement windows are unchanged. Its exact-source Linux and Windows
apparatus qualification passed 79 unit tests per platform, the reporting-only CLI
control and live current-attempt clock replay. A complete application cohort under
this guard remains pending; earlier 90-minute campaigns are not relabelled.
The [qualification receipt](../audits/workbench-session-reliability-001/B-review/parent-budget-qualification.json)
retains the successful source and the original provider-policy setup failure.
The 4 December backlog-admission correction additionally retains the original
parent receipt and API response inside each campaign and its portable package.
The independent reader verifies those exact bytes, complete job identity,
source/run/attempt, API clock, canonical parent and policy. It recomputes every
identity/import/fixture allowance, requires recorded process time to consume the
remaining parent and verifies the final metadata reserve. The largest original
case still reserves all 5,380 seconds; no child watchdog changes. A local envelope
cannot stand in for a hosted observation. These controls close the earlier
reader's arithmetic-evidence gap; they do not relabel predecessor campaigns as
new-source execution. Package and delivery stage budgets remain separate.
See the [budget proposal](../audits/workbench-session-reliability-001/B-review/parent-budget-proposal.md)
and [shared execution policy](ci-execution-and-performance.md).

The dated mission evidence and PR own actual Linux, Windows and portable-package
outcomes. A delivered evaluator must have its actual archive, extracted files
and shipped launcher independently checked. Windows 11/TITAN RTX appearance
and interaction acceptance remain with the owner.
