# Web and desktop Workbench interface review

Historical, bounded read-only source review of
[#875](https://github.com/techrote/cybersand/pull/875) at exact head
`ddceec3955bbb06f8c70e983e6608e1780d4a7c0`. The adjacent source identity is in
[source-custody.json](source-custody.json). No Web source was adopted and no
browser runtime or combined browser/desktop qualification was executed by this
review. The reviewed source is not described as the latest future Web head.

## Application and camera ownership

The reviewed Web head does not contain the independent ergonomics files
`workbench_camera_navigation.gd`, `workbench_actions.gd`,
`workbench_workspace_layout.gd` or `workbench_workspace_preferences.gd`.
Its [shared_workbench.gd](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/shared_workbench.gd)
adds browser import/download actions, browser runtime labels, a smaller default
new-World size and material-presentation controls to the older shared interface.
Replacing either branch's whole file would discard the other branch's work.

The narrow reconciliation points are `setup`, `save_setup`,
`download_browser_start`, `import_browser_start` and `_browser_start_selected`.
Imported data still passes existing supported format readers and ordinary native
admission. Import does not silently overwrite a named saved start. Future
reconciliation must retain current camera mode ownership, exact native-cell
selection, modal/focus guards and the versioned preference schema while adding
browser-specific transport deliberately.

## Keyboard focus, windows and native targeting

The [Web platform adapter](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/web_platform.gd)
tracks observed presses in `_observe_window_input`. `_on_window_focus_exited`
consults actual DOM canvas focus before releasing keys/buttons; an embedded
Godot popup's focus transfer must not be treated as real browser blur. On real
blur it drains buffered input, lets the existing owner cancel gestures/leases,
then emits releases for still-held observed inputs.

The [window policy](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/workbench_lab_window_policy.gd)
forces the browser embedding policy. Art's `_on_browser_window_input` routes F2
through the shared navigation owner. New command-palette and workspace popups
therefore need browser focus/resize/text-scale qualification after reconciliation;
desktop viewport tests alone do not establish those interactions.

The [browser shell](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/tools/web/browser_shell.mjs)
keeps DOM-panel keyboard events out of gameplay and offers explicit canvas focus
return. Its pixel-filter preference changes CSS resampling without changing
viewport dimensions or pointer coordinates. That preference is separate from
native-cell camera transforms and does not justify changing placement or enabling
snapping.

## Storage and external-service distinctions

`web_platform.flush_user_storage` requests IDBFS synchronization and has no
completion callback. The Workbench's browser save status says synchronization
was requested and offers a portable download. It does not acknowledge durable
publication. The separate
[web_persistent_storage.gd](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/web_persistent_storage.gd)
profile store has its own exclusive owner, bounded files, compare-and-swap
publication and `flush` awaiting an acknowledged IndexedDB transaction. Eviction
protection remains a separate browser capability.

Desktop verified replacement, saved interface preferences and geometry notebooks
cannot be relabeled as browser durability merely by adding a sync request. The
reviewed Web head has no current Workbench preference or geometry-notebook module;
their eventual browser storage/transport behavior remains an integration gate.
[web_file_transfer.gd](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/web_file_transfer.gd)
binds a file chooser to its live UI owner, cancels on owner destruction and uses
bounded staging. Temporary chooser/export bytes are separated from persistent
profile synchronization.

[art_provider._send](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/art_provider.gd)
and [capabilities.summary](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/art_provider_capabilities.gd)
explicitly refuse model services on Web. The browser UI also declines provider-key
operation. Offline direct geometry and native Architecture remain distinct from
external requests. Future creative integration must preserve that capability
boundary and fresh native preview/approval.

## Creative recovery and stage controls

The Web head's
[art_collaboration_session.gd](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/art_collaboration_session.gd)
is an earlier session implementation without this candidate's separate
`proposal_context`, notebook or finite-plan sequence machinery. Its added
`_publish_preview_progress` updates a small status surface at most twice per
second. Any later adoption must project that small mechanism into the current
session's lifetime and source/receipt owners, preserving recovery and avoiding
whole-file replacement.

The Web
[architecture_stage_panel.gd](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/batch_lab/architecture_stage_panel.gd)
adds browser branches in `_choose_file`, `_browser_file_selected`, `_apply_file`
and `save_modules`. It retains separate stage approval. Those transport branches
would need reconciliation with the current recipes, continuation suggestions and
recovery controls; a downloaded library is not construction permission.

## Execution and presentation boundaries

The Web
[paint controller](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/workbench_paint_editor_controller.gd)
separates `_start_planner`, `_consume_plan` and `_admit_plan` so an inline
preparation still reaches admission on a later ordinary callback and honors
cancellation. Its `busy`, `installed`, `cancel` and teardown paths include that
inline owner. Future merges must preserve the desktop planner and existing
source fences alongside the browser branch.

[simulation_worker.advance_synchronous](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/simulation_worker.gd)
admits at most one owner turn per callback, with paused commands and World
replacement handshakes on the existing native owner. The Web
[main.gd](https://github.com/techrote/cybersand/blob/ddceec3955bbb06f8c70e983e6608e1780d4a7c0/godot/scripts/main.gd)
services this in `_physics_process` and separately exposes browser catch-up and
material-presentation quality controls. Those scheduling/renderer changes belong
to their Web programme, not the current ordinary Workbench union.

Web diagnostic snapshots label process intervals, wall intervals and completed
phase costs separately. They are not a substitute for NetGraph's registered
observer-cost, native-throughput or frame-interval requirements. This review
adds no native observations, new fingerprint, state copy or diagnostic observer
to the ordinary candidate.
