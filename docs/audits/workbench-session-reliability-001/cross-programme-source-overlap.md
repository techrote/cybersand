---
title: Frozen programme source overlap for Workbench session maintenance
status: Current
document-kind: evidence
scope: Selected GDScript path comparison with eight active native, material, physics, vehicle and Web candidates
canonical-for: []
last-reviewed: 2026-12-02
---

# Frozen programme source overlap

This read-only review covers the five production paths changed by this mission:
`feature_launcher.gd`, `feature_navigation.gd`, `shared_workbench.gd`,
`workbench_engine_lab.gd`, and the new `workbench_worker_preferences.gd`, all
under `godot/scripts/`. It records **source overlap, not tested behavioural
compatibility**. No donor branch was imported, no programme source was modified,
and no external coordination message was sent.

The [machine-readable register](cross-programme-source-overlap.json) retains full
head/base identities, changed-file counts, API limitations and selected blob
checks. All eight heads remained unchanged on a second metadata read at
2026-12-02 23:53 UTC, and all eight PRs remained open drafts.

## Selected-path results

| Programme | Frozen head | Declared changed files | Overlap with the five paths |
| --- | --- | ---: | --- |
| Native performance [#815](https://github.com/techrote/cybersand/pull/815) | [dcb3d450e](https://github.com/techrote/cybersand/commit/dcb3d450e14232cea143ff8b2227b9e9f2792c05) | 81 | None in the complete PR file list |
| Workbench admission [#800](https://github.com/techrote/cybersand/pull/800) | [485cb89e7](https://github.com/techrote/cybersand/commit/485cb89e7e50bdddb7681abfc6b271ed430cfc84) | 57 | `shared_workbench.gd` |
| Production Rapier [#863](https://github.com/techrote/cybersand/pull/863) | [ec3755372](https://github.com/techrote/cybersand/commit/ec3755372b78ab6929c86492b8e2a9eeeb3cfe52) | 436 | None in the complete PR file list |
| Material Renaissance [#876](https://github.com/techrote/cybersand/pull/876) | [a569b1b7f](https://github.com/techrote/cybersand/commit/a569b1b7fc236b488ac89170da91ad2958268b1f) | 5,398 | `shared_workbench.gd`, established by exact blob comparison |
| PixelTanks [#860](https://github.com/techrote/cybersand/pull/860) | [737ac2629](https://github.com/techrote/cybersand/commit/737ac2629abcef9ede532cee4adff15fa3a1b5e5) | 373 | `feature_launcher.gd`, `shared_workbench.gd` |
| PixelFlyers [#861](https://github.com/techrote/cybersand/pull/861) | [e78ee70b0](https://github.com/techrote/cybersand/commit/e78ee70b03696f8a9e49b1afb11f7ac25b20463a) | 210 | `feature_launcher.gd`, `shared_workbench.gd` |
| Vehicle physics scout [#869](https://github.com/techrote/cybersand/pull/869) | [80901977a](https://github.com/techrote/cybersand/commit/80901977aa3e60293961b250584b05c232efc9e1) | 8 | None in the complete PR file list |
| Web compatibility scout [#875](https://github.com/techrote/cybersand/pull/875) | [ddceec395](https://github.com/techrote/cybersand/commit/ddceec3955bbb06f8c70e983e6608e1780d4a7c0) | 24 | None in the complete PR file list |

The Material PR's API file list returned only 3,000 of its 5,398 declared paths;
its returned prefix ended inside documentation evidence and contained no Godot
scripts. Reporting an empty overlap would therefore be wrong. Exact frozen-head
contents metadata for all five selected paths showed that launcher, navigation
and Engine Lab blobs equal accepted main, the new worker helper is absent, and
SharedWorkbench differs. The full Git blob identities and the absent-file
response are retained in the register. This establishes the selected overlap
without importing thousands of unrelated paths.

The PR file lists compare each branch with its own declared base. #815 and #800
use older base `2e8d81dd9510657e537e52a6e9e493e9576bf89c`; #869 and #875 are
stacked on separate vehicle and Web checkpoints. Empty overlap does not establish
that those complete branch trees equal today's accepted main on these paths.
Recompute against the actual integration base before adoption.

## Adoption boundaries and required checks

**Native performance and material programmes.** Reconcile SharedWorkbench's
small Menu/error connection and Water completion-status hunks wherever the table
shows overlap. Preserve each programme's native admission, construction and
World replacement implementation. This mission changes the worker request for
the next constructor through the existing application interface; it adds no
worker-pool replacement or native destruction mechanism. Run the session matrix,
Place/Reset/Restore and fresh-process Save/Reopen with the programme's exact
source-matched runtime. Do not carry this mission's accepted native binary into
a changed native source and call the combination qualified.

**Production Rapier and vehicles.** The empty selected-path overlap for #863
does not prove that its Main/worker observations satisfy Engine Lab's current
session identity and counter interfaces. Exercise real capture completion,
pause/replacement cancellation and F2 retirement on that application while
preserving the programme's selected mechanical authority and generation rules.
For #860/#861, explicitly reconcile launcher route admission with this mission's
`FEATURE_SCENES` validation so each donor's supported choices remain available.
Keep session metadata rollback and duplicate-request handling, then repeat the
vehicle's own creation/reconstruction checks and the ordinary Workbench corpus.
#869 describes ownership interfaces and witnesses; its eight-path scout delta
is not a completed migration or a substitute for vehicle runtime qualification.

**Web.** #875's separate base and browser capability boundary remain intact.
This mission's desktop Menu/F2 route preserves its existing Web guard. Browser
settings, reload/cancellation, workers and persistence require their own
supported execution and receipt checks; desktop natural process exit and a
Windows portable launcher provide no browser acceptance evidence.

The specific #873/#874 confirmation and camera reconciliation is documented in
[Workbench maintenance adoption](workbench-maintenance-adoption.md). Keep each
programme's existing review and qualification authority. These are recommended
integration checks, with **combined compatibility unqualified** until the
corresponding source and runtime combination actually executes. No main merge,
Ready promotion, shared runtime publication or physical-owner acceptance follows
from this source review.
