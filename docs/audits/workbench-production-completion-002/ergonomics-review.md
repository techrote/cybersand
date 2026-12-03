# Ergonomics review

Authority: WORKBENCH-PRODUCTION-COMPLETION-002 source review and executed
headless regression, recorded 2026-12-02. Historical graphical results keep their
original identities. The final cumulative graphical/package disposition is in
[`cumulative-qualification.json`](cumulative-qualification.json).

The independent [#873](https://github.com/techrote/cybersand/pull/873) ergonomics
projection remains intact and separate from NetGraph. This mission found and
corrected one ordinary interaction defect: navigation preferences changed through
Commands were not reflected by the Workspace menu when it next opened. The
underlying camera values were correct; the displayed checkmarks were stale.

## Actual command inventory and ownership

The selected source registers **54 distinct commands**, confirmed by the original
Linux/Windows graphical command receipts and the new native Workbench witness.
The dictionary's repeated registration of `workspace.controls` replaces the same
entry rather than adding another command. The 59-command diagnostic donor is not
the inventory of this independent projection.

| Group | Count | Registered scope |
| --- | ---: | --- |
| Camera | 22 | Fit World, Fit Selection, previous view, one-shot actor Focus, Free, Follow, fine/discrete zoom; four pan sensitivities; store/recall five bookmarks |
| Simulation | 2 | Existing Play/Pause and Step |
| Authored World | 2 | Save start and Load start |
| Existing tools and Stop | 10 | Art, Architecture, Materials, Strata, Water, Engine, Batch, actor configuration, generator, and Stop/Cancel |
| Workspace | 10 | Six presentation presets, control shelf, explicit save, defaults, Blueprint |
| Paint | 8 | Brush, Eraser, Line, Rectangle, Outline, Select, Fill, Paste |

Source owners are
[`workbench_actions.gd`](../../../godot/scripts/workbench_actions.gd),
[`workbench_camera_navigation.gd`](../../../godot/scripts/workbench_camera_navigation.gd)
and [`workbench_workspace_layout.gd`](../../../godot/scripts/workbench_workspace_layout.gd).
Five diagnostic commands from the original combined donor remain absent. There
is no new NetGraph owner, scheduled observer, or diagnostic-mode menu in this
ordinary candidate. The pre-existing Engine Lab remains available.

The palette invokes existing callbacks after releasing its exclusive window and
rechecks host/World/request identity and owner guards. A fast Enter refreshes the
current query before activation. LineEdit/TextEdit own their text-input chords;
protected modals and active gestures retain their existing admission boundaries.

Free, Follow and Overview remain the camera ownership modes. Fit World selects
Overview; manually recalled views select Free. Focus is a one-shot action, not
another camera mode. The history is bounded at 32 views. Five current-World
bookmarks are session-local and cleared on World replacement. Blueprint remains
visual reference only and does not enable snapping or change native-cell picking.

## Corrected Commands-to-menu interaction

Specialist corrective commit `81c8430b279a3775482fef13cd66826eba2a97af`
connects the Workspace PopupMenu's `about_to_popup` signal to the existing
`_sync_preference_menu` method. Reading shared state when the menu opens keeps its
checkmarks truthful without adding periodic work, changing camera settings or
forcing a preference save. No `main.gd`, native ownership, session transition or
permission interface changes are part of this correction.

The existing Commands fixture gained 32 assertions through real production
viewport routes. It opens Ctrl+K, types a query, presses Enter, then clicks the
actual Workspace button. Four successive commands enable fine zoom, choose 2×
pan, restore discrete zoom and restore 1× pan. It observes actual navigation
values and each menu checkmark without calling another setter or Save to repair
them. The original 107 assertions remain in place, including unchanged native
cells/ticks/actors, cursor anchoring, modal protection, cancellation, stale-source
refusal and bounded camera history.

| Matched local arm | Engine and scope | Assertions | Failures | Native/navigation result |
| --- | --- | ---: | ---: | --- |
| Unchanged production layout plus new witness | Pinned Godot `4.7.stable.official.5b4e0cb0f`; Linux headless native Workbench | 139 | 6 | Commands applied; menu retained old fine/pan checkmarks |
| Corrected production layout, same witness | Same pinned engine and retained native/Rapier runtimes | 139 | 0 | All four menu observations matched shared state |

Both arms completed naturally. They reported 54 commands, exact fine-zoom cursor
anchor error of zero cells, native revision 3 and tick 0 with no actor change.
Exact executed layout/test hashes, runtime identities, process log hashes and
observed checkmarks are in
[`evidence/menu-command-state-witness.json`](evidence/menu-command-state-witness.json).
The corrected executed file hashes equal the committed corrective source. These
are actual headless GUI-route/native tests, not displayed application or physical
keyboard/mouse certification. Fifteen existing Python maintenance verifier tests
also passed; they verify receipt logic rather than graphical behavior.

## Preferences, workspaces and practical recovery

The six presets remain Classic, Creative, Engineering, Architecture, Play and
Diagnostics. They choose presentation and access to shared controls; selecting
one grants neither external-disclosure authority nor construction permission.
Advanced tools remain accessible. The `netgraph_mode` preference is retained for
schema compatibility but is dormant in the diagnostic-free projection.

The version-1 preference file is bounded to 8 KiB and validates all keys, types
and ranges before adoption. The supported text scales are 100%, 115%, 130% and
150%; visual-grid spacing is 8, 16, 32, 64 or 128 cells. Pan sensitivity remains
bounded from 0.25× to 3× and the zoom step from 1.1× to 2×. Explicit save uses
verified staging/replacement followed by an application-level reload. Reading a
corrupt, unsupported or oversized file preserves it and permits session defaults.

The original restart population saved a complete nondefault Architecture
configuration in one process and restored it in a distinct process before any
reader-side preference setter. The closed preference file was 346 bytes, SHA-256
`1d7658ba8353d1b6778700d8daceafffa86095470f393c3e8c7779288090fc45`.
The same population preserved native authored state, revision/tick, generation
and camera state. This evidence establishes automatic restart behavior for its
recorded source, not just an in-memory round trip.

Practical owner route for this correction: use Ctrl+K to choose fine zoom or a pan
sensitivity, open Workspace → Navigation and inspect the corresponding choice;
then choose Workspace → Save interface preferences and reopen the application.
Restore default interface changes the session; saving explicitly keeps that
choice for subsequent sessions. Camera bookmarks remain current-World session
conveniences rather than persistent authored data.

## Recovered graphical qualification

All four original source/platform artifacts were independently downloaded and
authenticated during this mission. Every recorded payload hash (78 per archive)
and all 21 recorded case-log hashes were rechecked. Exact IDs, archives,
qualification receipts, source/tree/runtime identity and per-case counts are in
[`evidence/ergonomics-intake.json`](evidence/ergonomics-intake.json).

| Original candidate | Source | Linux | Windows | Qualification run |
| --- | --- | --- | --- | --- |
| Independent #873 | `b874d8a306c251a7b442f966f5e1aee8906f932b` | 21 graphical cases passed | 21 graphical cases passed | [46973997921](https://github.com/techrote/cybersand/actions/runs/46973997921) |
| Original cumulative #874 | `14f9a907b267b761c0c6d16ab4e4fd5a8aad9e22` | 21 graphical cases passed | 21 graphical cases passed | [46975307060](https://github.com/techrote/cybersand/actions/runs/46975307060) |

The fixed population covers numeric focus; input/camera; exact native-pixel
camera targeting; Commands; professional workspace; preference seed/reopen;
liquid edges; workspace layout; authored canvas save/load and fresh reopen;
deferred paint; actor interaction/manipulation; Strata documents; Art/Architecture;
persistent launcher, reflow and travel refusal; RAMCACHE boundaries; and failure
containment. The native-pixel camera case alone executes 1,728 checks. The
original Commands case executes 107; the added menu witness strengthens that
case to 139 without removing any original assertion.

Original Windows captures of the normal, Creative and 960-pixel Architecture
layouts were inspected during intake. They are historical application output.
The final-source gallery must be obtained from the final cumulative campaign;
these images are not relabeled as successor screenshots.

## Admission and owner limits

**Independent original ergonomics: READY FOR OWNER REVIEW** on the actual #873
Linux/Windows graphical evidence. Its admission remains independent of NetGraph.
The narrow menu correction is separately consumable and has a reproduced
headless before/after witness; fresh final-source graphical results are tracked
by the cumulative register.

Physical Windows 11 acceptance remains outstanding for the owner's 1920×1080
display, display scaling, actual keyboard/mouse focus, readable contrast and
text scales. Hosted screenshots and viewport event injection do not establish
human usability or physical display latency. NetGraph and Blueprint performance
claims remain in the separate diagnostic disposition. Adjacent session-reliability
changes are coordinated by the principal and are not duplicated here.

The adjacent [session-reliability source at `728ead06`](https://github.com/techrote/cybersand/tree/728ead0665a0cb89726603875ed67f4e1c38f2ef)
was reviewed against accepted main. Its worker-preference, advanced-rate and
Engine Lab capture/session owners are separate maintenance increments. Its
navigation change starts from main's immediate exit route, while #873 adds
`request_launcher_exit`, a one-shot confirmation permission and a deferred
host/request recheck. A future reconciliation must preserve those guards and the
already-deferred exit's lack of a second gap. Replacing `feature_navigation.gd`
wholesale with the main-based donor would remove them. The cumulative projection
also replaces the old Menu button with its Workspace route, so that donor button
hunk is not directly applicable. If the new Engine Lab cancellation owner is
adopted, the shared Stop/Cancel route should explicitly delegate to it. No such
adoption or combined session qualification is claimed by this review.
