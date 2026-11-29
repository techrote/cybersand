---
title: Workbench 002 interaction audit and development evidence
status: Current
document-kind: audit
scope: Source-backed workflow friction, implemented interaction changes, development tests and deferred human evaluation
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [../../operations/workbench-ergonomics-evaluation.md, ../../systems/player-control-playground.md]
---

# Workbench 002 interaction audit and development evidence

## Audit basis and boundaries

The starting implementation is PR #796 application
`38771d6935d2cd8ba87c9b55582e564a60e2ca98`. Its numeric focus, guarded
nonmodal-window camera routing, shared rendered/picked pixel transform and
three-step cursor-anchor zoom are retained. They were already implemented;
this mission does not claim them as new improvements. Accepted-main
reconciliation and final source/runtime/platform identities belong to the
mission decision packet. The observations below distinguish code inspection,
scripted GUI execution and remaining physical human evaluation.

The audit examined the ordinary Workbench, paint editor, actor interaction,
configuration, Materials Lab, Art/Architecture, Strata, Engine Lab,
authoring saves and persistent-area panel. The three specialist lanes retain
the existing native worker and transaction owners. No native solver, physical
scheduler, save format or model-provider permission is changed by this lane.

## Prioritised friction ledger

| Priority | Finding and evidence | Resolution in this candidate | Practical limit |
|---|---|---|---|
| P0 | Ordinary camera/model keys and Main's pause/reset/equipment fallbacks accepted unrelated modified chords. Main excluded `LineEdit` but not `TextEdit`. Source inspection plus new pushed-key regression. | Exact modifier routing; preserve text editing; protect modal windows; retain intended Shift+Tab actor cycling and Shift precision manipulation. | Physical keyboard layout and OS shortcut interactions remain owner evaluation. |
| P0 | Discovery can become stale while a World replacement changes owner identity. A second implementation of Save or Lab actions could bypass existing gates. | One bounded action registry reuses original button callbacks. Palette execution rechecks host, World generation, request serial, modality and availability after releasing its own window. Native action owners still decide admission. | Registry invocation means dispatch, not successful native completion. The original status/receipt remains authoritative. |
| P1 | Only three discrete magnifications plus Overview; precise selection framing and returning to earlier views required reconstruction. No bookmarks. | Fit World, Fit Selection, previous view, five current-World bookmarks, optional fine zoom and pan sensitivity. Existing zoom is default. | Camera interpolation is deferred; it needs separate evidence for precise brush/actor picking during motion. |
| P1 | Tool access depended on exposing the shelf and finding its tab. Most core buttons and selectors excluded keyboard focus. | Searchable Commands, searchable shortcuts and unavailable reasons; core Workbench buttons/selectors now participate in Tab focus. | This does not claim every nested legacy Lab is comprehensively keyboard accessible. |
| P1 | Fixed shelf structure meant frequent collapse/tab transitions while painting, constructing or investigating. | Six presentations of the same controls; Creative promotes the original material/tool row; explicit saved preferences and restore. See presentation lane evidence. | Dockable arbitrary window layouts and user-defined favourite collections remain deferred. |
| P1 | Previous Netgraph observer performance failed its registered Windows budget. Graphical correctness alone was insufficient. | Independent telemetry lane redesign and prospective comparative campaign. | Original failures remain failed; this interaction audit makes no performance acceptance claim. |
| P2 | A visual grid lacked native-coordinate and selection-size context and could be mistaken for snapping. | Adaptive optional guides, coordinate/dimension labels and explicit visual-only text. Fit Selection uses active Strata selection when editing a decorative layer. | Blueprint yields the complete backdrop to active Strata. It never quantises an edit. |
| P2 | Starting-map saves and live simulation state can be confused. New blank/Restore and named Load retain their existing replacement semantics. | Existing authored-start labels and source/transaction safeguards retained; new destructive reset shortcuts were not introduced. | A document-wide dirty-state/unsaved-replacement design remains deferred because evolved state, baseline and history are distinct owners. |

## Representative workflow audit

Counts are **interaction-route counts**, not human task-time or usability
certification. A pointer click is one press/release. A chord is one invocation;
typing a query adds its character presses. Existing source routes establish
the baseline counts. Actual production GUI event execution substantiates the
specifically identified candidate routes. No human elapsed-time improvement is
inferred from fast scripted dispatch.

| Representative workflow | Baseline source route / friction | Candidate route and disposition | Evidence class |
|---|---|---|---|
| Start blank World | From Paint tab: select Tools & settings, click New blank (2 clicks, 1 tab transition). Native replacement remains asynchronous. | Same guarded replacement route retained. No duplicate new-World implementation in Commands. | Source audit; ordinary canvas replacement qualification retained. |
| Load existing composition | Select Paint & save if elsewhere, enter authored name, Load start; format-specific loaders preserve their owners. | Load start discoverable through Commands; same current name and original callback. | Source audit; successor 37-check graphical reader reopens the writer's actual saved composition in a separate process. |
| Paint and erase | Existing B/E tool keys, drag; paused versus running restrictions belong to paint controller. | Existing keys preserved; corresponding searchable tool choices; Creative keeps material/radius visible with shelf folded. | Existing paint suites plus presentation qualification. |
| Select/configure material | Main material selector or Tools & settings → Materials Lab. From Paint, Lab needs 2 clicks / 1 tab transition. | Ctrl+K, type `materials lab`, Enter opens the same Lab: 15 key presses when counting 13 query characters, zero shelf transitions and zero pointer clicks. | Actual pushed Ctrl+K, text and Enter; graphical run opened native Materials Lab. This trades keyboard input for pointer/tab travel, not fewer total actions. |
| Selection and precise construction | Select tool, draw region, manually zoom/pan to useful framing. Required gesture count varies with view. | Shift+Home frames full region with margin in one chord. Native selection and cell mapping are unchanged. | Actual input dispatch; enclosure checked against selected native rectangle. |
| Actor spawn/manipulate | Actors & sources plus existing configuration/manipulation controls; authored transactions and placement previews remain separate. | Keyboard focus reaches core controls; modifiers cannot accidentally pilot/reset actors; Configuration is searchable. | New modifier no-side-effect checks plus existing actor manipulation suites. |
| Navigate / follow actor | MMB pan, three wheel steps, explicit Free/Follow/Focus; no return view. | Home fits World; Alt+Left returns; Ctrl+Alt+1–5 stores / Alt+1–5 recalls. Manual restore selects Free and clears pending follow. | Real input tests assert exact origin/size and no later actor override. |
| Pause, resume, step | P / period and persistent buttons; text/modal/modified key ownership was incomplete. | Same operations and callbacks; modified fallback keys no longer reach them. | Source guard plus pushed modified-key native invariants. |
| Apply native tool | Tool-specific staged controls and completion receipts. | Palette opens existing owner; it never performs a second native Apply or silently approves a proposal. | Source callback/owner audit; unchanged tool suites. |
| Art / Architecture transitions | Tools & settings tab and individual windows. | Both owners discoverable by text; exposed canvas navigation beside their windows retained. | Actual graphical pan/wheel routes in both embedded windows. |
| Save, restore, reopen | Ctrl+S commits focused numeric edits, then saves authored start; Restore/Load is a separate operation. | Original Save callback shared by control and Commands. Native busy/save guards remain. Explicit interface Save and automatic startup restoration remain separate from authored World saves. | Existing save/load/partial-failure suites retained; successor development witnesses add 37-check second-process canvas reopen and 35-check preference writer / 33-check automatic startup reader. |
| Persistent-area navigation | Destination button (1 click); durable-exit/retry/recovery routes belong to persistent controller. | Workspace presentation changes share the ordinary control identities. No new travel/exit shortcut bypasses durability. | Initial launcher/reflow evidence retained; successor graphical development adds 296-check real travel/refusal with cache off and 172-check RAMCACHE/Strata boundary qualification. |
| Performance investigation | F12/Shift+F12 and Engine Lab; extensive log/profiler work outside app. | Five telemetry levels; existing Engine Lab gains explicit passive windows, markers, freeze/reset, comparison and exports. | Telemetry and observation-lab lane evidence; not interaction certification. |
| Cancel/refused operation recovery | Escape/Cancel/Stop use existing owners and may wait for an admitted native slice. | Commands Escape closes discovery only; unavailable commands explain refusal; Stop remains accessible in every layout. | Real palette Escape, nested protected modal and original native-read/gesture cancellation tests. |
| Several windows, resize, DPI | #796 fixed much of the earlier nonmodal navigation failure. | Preserved across Art, Architecture, Configuration and native Materials Lab, 1280×720 resizing and explicit 1.25 interface scale. | Actual graphical event dispatch; physical Windows/NVIDIA and preferred density remain owner tests. |

## Implementation and development checks

The [`workbench_actions.gd`](../../../godot/scripts/workbench_actions.gd)
catalogue is constructed once. It registers callbacks, current availability and
shortcut labels; it has no process callback. Its popup is created once and has
no diagnostic/native polling. Search filters the registry; mouse/keyboard
activation uses the same dispatch. Godot may coalesce `LineEdit.text_changed`
until idle, so activation explicitly synchronises the current query before
selecting its action. Closing the palette and dispatching the action are
separated by one deferred turn, then modality/source are checked again.

The [`workbench_camera_navigation.gd`](../../../godot/scripts/workbench_camera_navigation.gd)
helper stores at most 32 prior views and five bookmarks. Camera history is
coalesced across rapid zoom events and reset on World-generation change.
Bookmarks and views never enter authored saves. Navigation uses existing
`_set_view`, `focus_selected` and `CyberPixelCameraTransform`; integer view
dimensions and continuous camera origin preserve the shared render/pick
contract. No smoothing or alternate picking transform is introduced. The
default 1× pan and discrete zoom are retained; Shift+wheel requests a one-off
1.25× fine step without changing the preference. Explicit preferences separately
store pan sensitivity, fine zoom and zoom step after validation.

`shared_workbench.gd` owns mounting and event routing. Its new input callback
hook only forwards an event to Engine Lab's bounded, explicitly active passive
capture. `main.gd` changes only the ordinary Workbench fallback shortcut guard;
unrelated playable-session routes are untouched. Core `_button`/`_picker`
controls become keyboard focusable without replacing their object identity or
connected callbacks.

The new
[`test_workbench_commands.gd`](../../../godot/tests/test_workbench_commands.gd)
extends the actual Workbench input fixture. Development runs used pinned Godot
`4.7.stable.official.5b4e0cb0f` with the retained Linux native/Rapier binaries,
isolated profiles and an evolving working tree based on #796. They are
development evidence, **not final frozen-source or Windows qualification**.

| Development observation | Result and retained finding |
|---|---|
| First new headless run | Failed search-list and Materials opening checks; fast text was updated but its coalesced change signal had not refreshed the list. Test also hit a null-window follow-on after failure. |
| Second headless run | Same search race plus Escape fixture route did not reach `Window.window_input`; the retained modal caused subsequent inherited navigation failures. These are preserved negative development runs, not baseline regressions relabelled as passes. |
| Corrected headless run | 102 checks, 0 failures. Query activation synchronises current text; Escape is also handled by the focused search/list GUI route. |
| Graphical Linux development run | 102 checks, 0 failures, Mesa llvmpipe/Xvfb. Existing Materials Lab opened as a native window; Art/Architecture/Configuration remained embedded. Requested fine-zoom cursor-anchor error was 0 cells. |
| Post-review graphical development run | 107 checks, 0 failures with explicit Dummy audio. Added fine-magnification Follow preservation, rejected F/dropdown mode changes during a real actor preview, and a 32-entry camera-history bound. Subsequent multiline-focus coverage remains part of final integrated qualification. |
| Final interaction-lane graphical development run | 108 checks, 0 failures, including actual `TextEdit` focus and absence of fallback pause/camera/command leakage. Source files for this lane were then frozen for integrated qualification. |
| Native invariants during new interaction sequence | Native revision remained 3 and semantic tick remained 0; authored actor array unchanged. This proves the exercised navigation/discovery sequence made no native edit, not all possible workflows. |

The graphical development environment had no audio device and fell back to
Godot's Dummy audio driver; it does not provide audio acceptance. The final
source-bound suite uses an explicit Dummy driver. Original logs/receipts are
retained in the mission work area until final evidence packaging. The integrated
qualification population must execute this successor fixture independently on
Linux, Windows source and the freshly extracted Windows distribution.

### Successor restart and persistent-operation witnesses

The first 20-case coverage review found three specific gaps: the save/load
fixture did not execute its separate-process reopen route, preference reload
was exercised within one process, and ordinary-launcher/reflow tests did not
demonstrate actual persistent-area travel. Those earlier observations remain
valid within their original scope. The following bounded additions close these
coverage gaps without changing native source, transaction admission or ownership.
They are graphical development evidence; final platform and extracted-package
population results remain in the source-bound mission decision packet.

| Successor witness | Development result | Actual operation and custody |
|---|---|---|
| [`test_workbench_canvas_reopen.gd`](../../../godot/tests/test_workbench_canvas_reopen.gd) | 37 checks, 0 failures | A distinct reader process uses the writer's controlled profile and closed-file SHA-256, mounts the real Main/Workbench route and loads the saved 2048² authored composition. It inspects the restored material/actor state, completes the requested native tick, and proves missing/corrupt named-load refusals preserve the installed state. Separate missing-profile and wrong-hash probes refuse before Main mounts. Closed saved bytes remain unchanged. |
| [`test_workbench_preferences_restart.gd`](../../../godot/tests/test_workbench_preferences_restart.gd) | Writer 35 checks and reader 33 checks, 0 failures | The writer uses the actual Workspace Save menu. A distinct process restores the validated file automatically during Main startup, before any preference setter; the reader invokes zero setters. The paired receipt binds process IDs, the shared profile and unchanged closed-file hash, and verifies actual layout/navigation controls plus native/camera invariants. |
| [`test_persistent_areas_workbench.gd`](../../../godot/tests/test_persistent_areas_workbench.gd), write mode with cache off | 296 checks, 0 failures | Real destination-button travel exercises B/C/A transitions, native progression and edits, cancellation, protected Art/Architecture operations, invalid-destination refusal, save failure/retry, lost-acknowledgement recovery and durable exit. The isolated persistent profile and original owner routes are retained. |
| [`test_ramcache_strata_boundaries.gd`](../../../godot/tests/test_ramcache_strata_boundaries.gd), write mode with RAMCACHE | 172 checks, 0 failures | Unsupported Strata boundary operations allocate no candidate World and preserve the current native generation/revision/tick, pause state and authored manifest. The fixture then exercises the existing RAMCACHE travel/edit/save owner. |

The real preference Save route also exposed duplicate parent-menu IDs: generated
submenu and separator IDs collided with existing actions. The presentation lane
assigned unique parent submenu/separator IDs and added actual menu regression
coverage while retaining action IDs and callbacks. Its original failed restart
attempt is preserved. This is a presentation-identity correction, not a new save
or native-state implementation. Process-restart and travel counts demonstrate
the specified scripted operations, not human task-time or long-duration usability.

## Cross-review and remaining human questions

Independent review of the presentation lane checked strict preference schema,
range bounds, closed-file verification, backup retention, recovery to defaults,
native-data separation and preservation of actual control objects. It requested
exact Ctrl+F1 modifiers/text handling, general modal protection for newly added
preference APIs, and visible corrupt-preference feedback. Independent review of
the observation lane requested complete presentation configuration identity,
avoiding repeated static identity work, excluding the first partial interval,
and preventing legacy scripted benchmark overlap with passive observation.
The respective owners record corrections and their regression evidence.

Readback confirmed the presentation fixes: exact Ctrl+F1 modifiers/text focus,
a general protected-modal check for new preference actions, and a persistent
Workspace tooltip explaining rejected settings and recovery. Readback confirmed
the observation fixes: static environment cache, no per-frame worker/native
configuration queries, explicit UI-request semantics, presentation/DPI/grid/frozen
identity, origin boundary samples, skipped first partial interval and mutual
exclusion with old scripted benchmarks/traces. Input-event counts are observed
main/Engine-Lab routes, not OS-wide certification. No blocking source issue
remained in these reviewed changes; platform/extracted qualification is separate.

The telemetry specialist independently reviewed the action registry and found
its source/modal rechecks and existing-owner callback delegation sound. That
review identified two camera discontinuities: selecting Follow discarded a fine
zoom, and a refused camera-cycle/picker could retain its proposed selection.
Follow now preserves the selected magnification, and a single mode-selection
helper records the admitted mode so refusal restores the control as well as the
view. Choosing Follow from Overview therefore retains Overview magnification;
zoom to the desired view first, then enable Follow. This is an intentional
presentation choice, reversible within `set_camera`, not a native behavior change.

Human assessment remains necessary for preferred pan/zoom sensitivity,
keyboard layout, prolonged text legibility, physical mouse precision, monitor
DPI and whether the six presentations reduce real workflow interruption.
The fixture counts do not certify several-hour usability or physical TITAN RTX
latency. Interpolated navigation, arbitrary docking, automatic unsaved-document
recovery and broader controller remapping are explicitly deferred.
