# Application session assessment

This assessment concerns the ordinary Workbench candidate based on accepted main
`7b991938a2b66e3d82e062873eac654eada02282`. Actual executed revisions belong to their
qualification receipts. Engine and dependency code are unchanged.

## Existing owners retained

| State | Authority and completion | Maintenance decision |
|---|---|---|
| Destination | FeatureLauncher and SceneTree metadata; accepted scene change | Check admission, prevent duplicate submission, restore metadata on refusal. |
| Return to launcher | FeatureNavigation; supported scene change | Menu and F2 share the service. Persistent-area exit keeps its existing controller. |
| World and mechanics | Existing host, simulation worker and physical actor session; preparation acknowledgement | No new World owner, pool or stepping authority. |
| Authored start and selection | SharedWorkbench.applied and document helpers; Save/Reopen or acknowledged replacement | Preserve formats; restore admitted selector display after refusal. |
| Camera | Existing host and view helpers | Retained changes preserve the current view; fresh construction keeps existing semantics. |
| Worker request | Saved preference, consumed by launcher before construction | Shared bounded validation; verified Save; no active-pool resize on Save. |
| Engine Lab settings | Observed session entry baseline | Restore FPS, physics and VSync on session exit; Hide retains the experiment. |
| Engine Lab measurement | One request serial and Timer child | Finish once or cancel on action, Pause, relevant owner change or exit. |
| Generated preview | Dialog attempt serial and accepted proposal | Cancel unfinished generation; retain the validated proposal across confirmation. |
| Paint and construction | Existing controllers and request tokens | Keep existing completion receipts, cancellation and save fences. |

Source entry points: [launcher](../../../godot/scripts/feature_launcher.gd),
[navigation](../../../godot/scripts/feature_navigation.gd),
[Workbench](../../../godot/scripts/shared_workbench.gd),
[worker preference](../../../godot/scripts/workbench_worker_preferences.gd),
[Engine Lab](../../../godot/scripts/workbench_engine_lab.gd),
[generator](../../../godot/scripts/workbench_generator_dialog.gd), and
[paint editor](../../../godot/scripts/workbench_paint_editor_controller.gd).

## Replacement and refused operations

`SharedWorkbench.apply` rejects busy transactions and validates the requested
setup. Retained changes preserve paint history and the observed view. Generated
provenance and bytes are checked before existing native preparation. Reset,
Restore, settings and loaded starts keep that path; admission is not completion.
The maintenance work introduces no second replacement state machine.

UI state must not claim a refused operation. Navigation restores prior metadata
and permits retry. Instance selection restores the admitted display during a
pending Reset/Restore, then accepts the same choice after acknowledgement. The
unchanged two-arm [regression](instance-selection-follow-on.md) demonstrates this.

Save keeps `_save_block_reason` and rechecks after polling drawing work. Pending
replacement, stepping, flattening and native edits remain fenced. An authored
start remains distinct from complete evolved physics state.

## Settings and pending work

The worker preference keeps its path and JSON shape. One reader accepts finite
whole numbers 0–32, bounds file size and retains the current request on invalid
input. The existing verified sibling-file transaction retains prior bytes on
Save refusal. Desktop success uses the existing transaction bridge; Web and
reduced projects without it require separate qualification.

Engine Lab chooses Advanced ranges before displaying observed values, including
17–32 workers and rates above 240. Restoring an advanced entry baseline restores
the display range too. Hide retains live settings; session exit restores
temporary FPS, physics and VSync. No new rate preference is persisted.

The periodic counter refresh originally erased ordinary Save and refusal
messages. A separate live-counter Label now leaves one latest action result
visible. The unchanged 117-assertion fixture failed four checks on the original
code and passes after this correction; [original comparison receipts](feedback-local.json)
retain both processes and the separately completed preference write/read phases.

An old timeout could finish a newer trace after Stop/restart. One Timer child,
request identity and retirement helper now constrain completion to its active
request. Existing host APIs remain; incompatible experiments are refused and a
relevant owner change cancels measurement.

The generator already uses `_attempt_serial` to reject obsolete completion.
AcceptDialog can hide before `confirmed`, so a ready proposal intentionally
survives that visibility change. Unfinished generation is cancelled. Paint and
construction retain their tokens and callbacks. An Art image-send source
observation lacks graphical reproduction; no speculative Art patch is included.

## Interpretation and adoption

Focused cases exercise actual controls/native admission and supported service
tests. Save/Reopen shares only its explicit case profile. The reducer requires
fixed repetitions, original footers, natural exit and unchanged inputs. Single
shared-host timing samples do not establish speedups; working set alone does not
establish live-resource growth. Full admission gates remain required.

Use the [compatibility register](cross-programme-source-overlap.md) and
[Workbench maintenance notes](workbench-maintenance-adoption.md) when adapting
the independent increments. Newer Workspace branches own an authored-work
confirmation gate: final navigation must occur in that admitted turn without
another deferral. No feature programme was imported. Combined runtime and
physical owner acceptance remain separate qualification steps.
