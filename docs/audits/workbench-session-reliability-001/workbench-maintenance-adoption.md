---
title: Workbench maintenance overlap and adoption review
status: Current
document-kind: evidence
scope: Read-only compatibility of session maintenance with the active ergonomics and cumulative Workbench candidates
canonical-for: []
last-reviewed: 2026-12-02
---

# Workbench maintenance overlap and adoption

**Draft/HOLD.** This is a source-level adoption review, not combined application
qualification. No donor branch was imported or modified, and no message was sent
to an external programme. The [machine-readable review](workbench-maintenance-overlap.json)
records the observed heads, exact supporting blobs and second metadata read.

## Frozen candidates and actual overlap

On 2026-12-02 at 23:43 UTC, [ergonomics PR #873](https://github.com/techrote/cybersand/pull/873)
remained draft at `b874d8a306c251a7b442f966f5e1aee8906f932b` and
[cumulative PR #874](https://github.com/techrote/cybersand/pull/874) remained draft at
`14f9a907b267b761c0c6d16ab4e4fd5a8aad9e22`. Both use accepted base
`7b991938a2b66e3d82e062873eac654eada02282`. Their patches for
`feature_navigation.gd` and `shared_workbench.gd` are identical. These are the
direct production-file overlaps with this mission. Their changed-file inventories
do not include this mission's launcher, worker-preference helper or Engine Lab.

The ergonomics source adds a deliberate exit confirmation and transaction guards.
Its [FeatureNavigation](https://github.com/techrote/cybersand/blob/b874d8a306c251a7b442f966f5e1aee8906f932b/godot/scripts/feature_navigation.gd)
routes an ordinary Workbench through its existing
[workspace layout](https://github.com/techrote/cybersand/blob/b874d8a306c251a7b442f966f5e1aee8906f932b/godot/scripts/workbench_workspace_layout.gd).
The layout binds confirmation to one host and authored request serial, checks
pending authoring/native operations, and exposes a one-use exit permission.
Persistent-area exit remains delegated to its own controller first.

## Required hunk reconciliation

| Area | Required combined behaviour |
| --- | --- |
| Exit admission | Keep the donor's confirmation, pending-operation refusal and exact host/request validation. A cancelled confirmation keeps the current Workbench and its session settings. |
| Final scene change | After `consume_exit_permission()` succeeds, perform this mission's checked scene change, metadata rollback and refusal reporting **in that same deferred turn**. The donor deliberately avoids a second deferred gap in which another edit could enter. |
| Duplicate requests and retry | Coalesce an already admitted transition. On a supported scene-change error, release the pending latch, restore feature metadata and show a retry message. A consumed confirmation must require fresh admission on retry. |
| Visible launcher action | Retain the donor Workspace menu action. Keep one `navigation_failed` connection to the Workbench's existing `refuse` display, without recreating the obsolete standalone Menu button. |
| Water completion status | Retain this mission's final assignment after generic placement/paint messages. In that moved block use the donor `_select_camera_mode(2)` helper, preserving its admitted camera state. |
| Session exit cleanup | Keep Engine Lab's mounted-session FPS/physics/VSync restoration and the layout's separate window-reflow release. Hiding either panel does not retire the Workbench. |

These changes should be reconciled explicitly. Choosing either entire
`feature_navigation.gd` version would discard an independent contract. Applying
the old Water hunk unchanged would also bypass the donor's camera helper.

## Preferences and qualification handover

The donor's [interface preferences](https://github.com/techrote/cybersand/blob/b874d8a306c251a7b442f966f5e1aee8906f932b/godot/scripts/workbench_workspace_preferences.gd)
remain in `user://workbench-interface-v1.json`. This mission's worker request
remains in `user://cybersand-engine-lab-workers.json`. Keep these independent:
interface presets do not reconfigure the active native worker, and saved worker
requests apply when the launcher constructs the next Workbench session. Neither
file belongs to the authored World persistence schema. Existing Engine Lab
capture cancellation remains independent of the donor's omitted NetGraph and
new diagnostic authority.

Recommended incremental adoption is to qualify this compact maintenance source
against accepted main, then reconcile its two overlapping files in the
ergonomics integration lane. The cumulative #874 lane can consume that
reconciled result while retaining its separate persistence and creative-workflow
qualification. This ordering is an engineering recommendation, not a proven
source dependency or permission to merge.

On the combined branch, run both programmes' existing functional corpora and
the complete session matrix. Navigation tests must exercise **Stay**, successful
confirmation, a changed/pending operation refusing exit, duplicate input and a
supported scene-change error followed by explicit retry. Several current session
fixtures intentionally expect accepted-main's immediate Menu/F2 behaviour;
update their combined-branch interactions for the new confirmation without
removing their assertions or shortening watchdogs. Also repeat Water installation
help/camera checks, preference Save/Reopen, Engine Lab Hide and capture completion,
and actual exit/reopen restoration on Linux and Windows. No combined execution,
graphical acceptance or portable-package equivalence is claimed by this review.
