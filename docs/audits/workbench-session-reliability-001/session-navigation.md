---
title: Workbench session navigation maintenance
status: Current
document-kind: audit
scope: Source-scoped ordinary session navigation, scene-change refusal and Water completion status evidence
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [../../systems/player-control-playground.md]
---

# Workbench session navigation maintenance

This is the Specialist A increment for **WORKBENCH-SESSION-RELIABILITY-001**,
against accepted main `7b991938a2b66e3d82e062873eac654eada02282`.
It remains **Draft/HOLD**. It changes ordinary application routing and status,
with no engine, dependency, native simulation, mechanical or persistence change.

## Demonstrated deficiencies and corrections

| Observation | Correction | Scope of evidence |
| --- | --- | --- |
| After a Water comparison installation, `SharedWorkbench.installed` wrote its help text before replacing it with the generic actor-placement hint. | Publish the scene's acknowledged guidance after the paint-editor and generic status refresh; retain inventory reporting. | The identical actual-native fixture fails this check on accepted main and passes on the candidate. |
| The visible Workbench Menu button bypassed `FeatureNavigation`, leaving `cybersand_feature` present after returning to the launcher. | Route Menu through the same existing navigation owner as F2. | The identical actual-native fixture observes retained metadata on accepted main and cleared metadata on the candidate. |
| The launcher stored a requested feature before calling `change_scene_to_file`, ignored its returned error and permitted another call on the departing menu. | Admit only existing routes; latch one accepted launch; restore prior metadata after a refused change; show retry guidance. | Supported error-return controls and actual duplicate ordinary launch requests. No corrupt resource or engine fault is used. |
| Multiple Menu/F2 events could enqueue repeated deferred launcher changes. | Coalesce one pending request, preserve the existing recovery cancellation and persistent-exit delegation, and report an unsuccessful scene admission. | Supported error-return controls plus real Menu/F2 sessions with exactly one subsequent launcher entry. |

The application follows the documented
[SceneTree scene-change contract](https://docs.godotengine.org/en/stable/classes/class_scenetree.html#class-scenetree-method-change-scene-to-file):
the call returns an `Error`; an accepted outgoing scene is removed before its
replacement enters. The maintenance guard covers that ordinary API interval.
It does not claim that an admitted replacement has completed its later native
World preparation. The existing Workbench acknowledgment path still owns that.

## Actual local qualification

The [machine-readable results](session-navigation-results.json) retain exact
application and fixture SHA-256 inputs, command lines, process exit codes,
original log hashes and runtime identities. All runs use the official
Godot `4.7.stable.official.5b4e0cb0f` Linux executable and the unchanged
accepted native and Rapier binaries.

| Fixture | Application | Result | Complete process outcome |
| --- | --- | --- | --- |
| `test_workbench_navigation_status.gd` | Accepted main plus the new fixture | 7 checks, 2 failures: Water help and Menu metadata | Natural exit 1; preserved negative evidence |
| Same identical fixture | Maintenance candidate | 7 checks, 0 failures | Natural exit 0 |
| `test_workbench_session_navigation.gd` | Maintenance candidate | 31 checks, 0 failures | Natural exit 0; initial development smoke |
| Unchanged `test_feature_launcher.gd` | Maintenance candidate | 43 assertions, 0 failures | Natural exit 0 |

The comparative fixture uses only pre-existing application APIs. Both arms have
the same fixture hash, engine and extensions, with isolated user directories.
It measures one ordinary Water installation and visible Menu return per arm.
Recorded Water installation times were approximately **469 ms baseline / 663 ms
candidate**, and Menu returns **125 ms / 120 ms**. These are individual shared-host
observations, not a speed or process-reliability claim.

The 31-check fixture separately covers unknown feature refusal, retry after a
supported scene-change error, restoration of both existing and absent metadata,
persistent-owner delegation, ordinary actual-native Workbench launch, repeated
clicks, scene completion guidance, refused unknown scene selection, visible Menu
and F2 return, and the pre-existing joined worker retirement. Its two normal
sessions each observe exactly one admitted Workbench and one subsequent launcher.
Its refusal controls replace only the scene-request method with an ordinary
`ERR_CANT_CREATE` return; they do not establish a real engine failure mechanism.

The comparative and unchanged-launcher runs use the existing
`ordinary_case_seconds` 1,200-second external watchdog. Every fixture retains
the existing `main_ack_seconds` 600-second acknowledgment waits. The first
31-check development smoke was run directly; the independent mission runner
owns its separately recorded controlled repetitions. No timeout is classified
as a pass.

## Ownership and integration

`FeatureLauncher` owns only its per-menu request latch and child status label.
`FeatureNavigation` owns one deferred launcher request and a value-only error
string. Its `navigation_failed` signal updates the live Workbench message;
Godot removes the connection when that Workbench is freed. No observer retains
a retired World or mechanical session. Persistent-area publication remains with
the existing persistent owner.

The independently adoptable application delta is limited to:

- `godot/scripts/feature_launcher.gd`
- `godot/scripts/feature_navigation.gd`
- The Menu routing and Water completion-status hunks in `godot/scripts/shared_workbench.gd`

The existing launcher route set and direct-launch argument precedence remain
unchanged. Unknown arbitrary destinations now receive an explicit refusal
instead of falling through to an unrelated default scene. Reverting this
increment restores the prior application behavior without runtime or save-data
migration. Root owns the concurrent worker-preference change and all other
Shared Workbench edits; this increment does not import feature programmes.

The canonical contract is the
[ordinary session navigation section](../../systems/player-control-playground.md#ordinary-session-navigation-and-completion-status).
Interface ownership and the existing native/renderer/persistence contracts are
unchanged; there is no new native API, serialized field, capacity or simulation
rule. The mission's cumulative documentation, retrieval, Windows, graphical and
portable-package checks remain separate qualification records.

## Limits

These results establish the two specific ordinary UX regressions and focused
application request handling on Linux. They do not investigate historical
application-exit faults, establish an underlying exit-success probability,
qualify physical input or Windows appearance, or constitute owner acceptance.
The principal retains Draft/HOLD and independently qualifies the cumulative
maintenance source before preparing a portable evaluator.
