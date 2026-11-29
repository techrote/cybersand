---
title: Workbench ergonomics and netgraph owner evaluation
status: Current
document-kind: runbook
scope: Implemented WB-ERGONOMICS-NETGRAPH-001 candidate controls, five-minute Windows route and source-labelled visual evidence; physical acceptance remains pending
canonical-for: [workbench-ergonomics-owner-evaluation]
last-reviewed: 2026-11-29
related-documents: [../systems/player-control-playground.md, ../systems/strata-workbench.md, pubpres-mainline-convergence.md, ../reference/retrieval-questions-workbench-ergonomics.json]
---

# Workbench ergonomics and compact netgraph

This evaluator implements the ordinary Workbench requirements in
[#791](https://github.com/techrote/cybersand/issues/791) and
[#792](https://github.com/techrote/cybersand/issues/792), on accepted main
`ac17b84c269614e161a387eca255b3d8d199de12` after the PUBPRES and Strata
integrations. [PR #796](https://github.com/techrote/cybersand/pull/796) remains
**Draft/HOLD pending the owner's physical evaluation**. The control grouping is
provisional. **Netgraph and Blueprint backdrop both start OFF** and are optional
session display preferences.

## Open the portable Windows evaluator

Extract the complete `CyberSand-WB-Ergonomics-Windows-<source12>.zip` before
opening a launcher. No compilation or assembly of older evaluator packages is
needed. The package carries the normal integrated Workbench and its existing
authoring tools.

| Launcher | Starting point |
| --- | --- |
| `Open Workbench.cmd` | Ordinary Workbench for painting, placement and tool windows |
| `Open Water 512.cmd` | A representative material-simulation workload |
| `Open Actor Workshop.cmd` | A representative workload with several physical actors |
| `Open Persistent Areas.cmd` | Existing persistent-area mode, with its own durable exit rules |
| `Verify Evaluator.cmd` | Verify the extracted package against its manifest |

`WB-ERGONOMICS-EVALUATOR.json` records the delivered source and runtime identity;
its `.sha256` accompanies it. `source/` contains the source-matched project and
`dependencies/` its offline tools. Existing persistent user data belongs under
`userdata/`. A launch creates bounded startup diagnostics under
`diagnostics/<UTC>-<id>/`: `launch.json`, `import.log` and `workbench.log`.
Ordinary, Water 512 and Actor Workshop also write `owner-ready.json`; Persistent
Areas retains its existing readiness message in `workbench.log`. These bounded
startup records do not enable a per-frame recorder.

The archive's source qualification receipt is
`qualification/source-windows.json`. Independent extraction/execution evidence
is delivered separately with the CI artifacts. These receipts and the final
artifact SHA determine the actual tested package; screenshots below do not
substitute for source-matched Windows execution.

## Five-minute owner route

| Time | Try this | Expected result |
| --- | --- | --- |
| 0:00–1:00 | Open `Open Actor Workshop.cmd`. Click **Controls**, resize the window, then restore with **Controls** or **Ctrl+F1**. | The control shelf collapses; Play/Pause, Step, camera, Stop/Cancel, Netgraph, Workspace and status stay available. Resizing does not deliberately recenter the camera. |
| 1:00–2:00 | In **Actors & sources**, click an X or Y numeric field once and type a replacement. Click it again to position the caret. Use Tab to move to another field; try an invalid value and correct it. | Initial numeric focus selects the value. Later clicks and drags use ordinary caret/selection behavior. Tab stays in the focused UI. Numeric validation remains owned by the existing control. |
| 2:00–3:00 | Open Configuration, then Art or Architecture from **Tools & settings**. Middle-drag and wheel over visible canvas beside the window. Repeat over the window itself. Try **Free camera**, **Focus** and **Follow selected**. | Exposed canvas accepts deliberate navigation. Window content, chrome and modal dialogs protect underlying content. Wheel zoom uses the cursor; toolbar −/+ uses the view centre. Focus is explicit; selecting an actor alone leaves a Free camera in place. |
| 3:00–4:00 | Enable **Netgraph [F12]**. Run, pause and single-step. Use **Shift+F12** for details, then return to the compact view. Open Water 512 separately if time allows. | ENG/FRAME and NAT/TICK describe different clocks. NAT falls to zero while paused; a step produces a native increment even if render cadence hardly changes. Publication age grows when material bytes do not advance. |
| 4:00–5:00 | Enable **Workspace → Blueprint backdrop**, compare at two zooms, then turn it off. Press **F2**, inspect the warning, and choose **Stay** or Escape. | The grid is subtle and optional; fine materials and actors remain legible. F2 opens a deliberate exit confirmation. It does not discard the scene on one key press. |

For the normal editing regression, paint a small addition, give the authored
start a unique name, choose **Save start [Ctrl+S]**, and reopen it with
**Load start**. Save start records the existing authored start domain; it does
not capture the evolved running simulation. Check Materials Lab in the same
way as the other nonmodal tools. A protected disclosure or Flatten confirmation
must retain keyboard and pointer ownership until it is dismissed.

## New and refined controls

| Control | Behavior |
| --- | --- |
| **Controls** / **Ctrl+F1** | Collapse or restore the upper control shelf. The restore button remains keyboard-focusable and visible. Modal dialogs keep their input. |
| **Paint & save** | Cursor, material, radius, paint operations, authored name, Save/Load and Flatten controls. |
| **Actors & sources** | Pilot/model/instance selection, position, source controls, response settings and actor Configuration. |
| **Tools & settings** | Art, Architecture, Materials, Strata, generators, Labs, Restore/New, Details and Blueprint. The shelf scrolls when needed in a compact window. |
| **Middle drag on exposed canvas** | Pan without taking a native edit transaction. A nonmodal tool window may remain open. Covered content and modal disclosures block navigation. |
| **Wheel on exposed canvas** | Zoom around the cursor's world point, subject to finite-world bounds. Reaching a zoom limit is a no-op. |
| **− / +** | Zoom around the current view centre. Manual navigation selects Free camera. |
| **Free camera** | Stop following while preserving the view. Actor selection alone does not recenter it. |
| **Focus** | Deliberately centre the selected actor using the accepted presentation owner. |
| **Follow selected** / **Overview** | Explicit continuous actor following / whole-world view. |
| **Stop / Cancel** | Cancel the current gesture and request Stop through existing active tool owners. An already admitted native slice finishes safely; this does not promise rollback. |
| **Netgraph [F12]** | Toggle the compact observer. It remains available when controls are collapsed. Text fields and protected modals retain their keys. |
| **Shift+F12** | Toggle expanded diagnostic rows and enable the observer. The same option is under Workspace. |
| **Workspace → Blueprint backdrop** | Enable the optional world grid. A duplicate checkbox lives in Tools & settings. |
| **Workspace → Feature launcher… / F2** | Request guarded exit. **Stay** starts focused. **Return without saving** is the explicit destructive choice. |

F2 refuses an ordinary exit while native or authoring work is pending, then
rechecks that state and the current scene after confirmation. Unsaved authored
work is not automatically saved. Persistent areas retain their separate durable
exit owner. The old visible **Menu [F2]** button is removed.

Numeric entry applies to ordinary and secondary Workbench SpinBoxes, including
fields created when a tool opens. Non-numeric names, prompts and identifiers keep
their normal text-editing behavior. Focus loss cancels active canvas gestures;
opening a nonmodal tool does not grant permission to paint or move actors through
its controls. Camera-only movement does not acquire native edit ownership.

### Window reflow correction

Ordinary and persistent Workbench controls now retain their size when a window
becomes smaller; rows wrap and the bounded shelf scrolls. The earlier application
shrunk its 1920 × 1080 canvas into a 1280 × 720 window, making an 11-pixel netgraph
font approximately 7 pixels tall. The first layout fixture had explicitly
disabled that scaling, so its passing logical-size captures did not qualify the
shipped compact-window behavior.

The Workbench now owns that presentation setting for its lifetime and the test
uses the actual production path. It preserves the existing UI/DPI factor and
restores the previous canvas size on scene exit. Overlapping replacement
Workbench scenes retain reflow until the last owner exits; newer external
presentation settings take precedence. Other features keep their prior scaling.
This choice keeps ordinary controls and dense diagnostics readable while
allowing the same existing tabs and scrolling to handle smaller windows.

Fresh source-bound Linux captures at application
`fa6a4749dd542230af41a40552386dcd88fa0466` use ordinary Main startup with no
fixture scaling override. The combined capture passes 93 assertions, including
1280/960 reflow, guarded modals/exit, both overlapping-owner exit orders and
external-policy precedence. The actual feature-launcher regression passes
106 assertions through native paint, erase, progression and confirmed exit.
The separate real persistent-profile startup, compact resize and durable-exit
check passes 11 assertions without changing its lifecycle implementation.
These are local graphical results; the final delivered source has separate
Windows qualification.

The [new actual-startup baseline provenance](../images/wb-ergonomics/before-production-provenance.json)
records a fresh **7/7** capture on unchanged accepted main `ac17b84c`, using the
same external observer and native fixture without changing its scale policy.
Before and after both request the same 1280 × 720 window, camera and materials:

![Accepted main at an actual 1280 pixel window, retaining its original shrunken UI](../images/wb-ergonomics/before-production-ac17b84c-1280-linux.png)

![Corrected production Workbench at 1280 pixels with ordinary readable controls](../images/wb-ergonomics/reflow-fa6a4749-1280-linux.png)

The corresponding 960 × 640 comparison is retained as
[actual-startup before](../images/wb-ergonomics/before-production-ac17b84c-compact-linux.png)
and [production reflow after](../images/wb-ergonomics/reflow-fa6a4749-compact-linux.png).
These captures read the viewport framebuffer. Accepted main keeps a 1920 × 1080
logical canvas, so its 960 × 640 window yields a 960 × 540 framebuffer with
outer window letterboxing excluded; the reflow candidate yields 960 × 640.
The provenance records both requested window size and actual PNG dimensions.
Readable expanded controls consume more pixels than a shrunken interface;
the persistent collapse control provides deliberate additional canvas space.

![Production 1280 pixel Workbench window with full-size compact netgraph](../images/wb-ergonomics/reflow-fa6a4749-netgraph-1280-linux.png)

[Production 960-pixel window with collapsed controls, optional grid and netgraph](../images/wb-ergonomics/reflow-fa6a4749-blueprint-netgraph-960-linux.png)
and the [reflow capture provenance](../images/wb-ergonomics/reflow-provenance.json)
retain the corresponding evidence. Both optional displays still start OFF.

## Read the dense netgraph

The [netgraph contract](../systems/workbench-netgraph.md) owns exact observation
sources, reset behavior and supported metrics.

The compact display occupies 314 × 79 logical pixels when space permits, with
three small rolling graphs. Expanded diagnostics occupy 314 × 144 pixels. It
ignores pointer and keyboard input. Samples are bounded to 96 history entries
and the visible diagnostic rows refresh at 5 Hz; there is no unbounded retention,
network analytics or per-frame disk logging.

| Label | Meaning and limits |
| --- | --- |
| **ENG** | Engine-reported FPS. This is not measured physical display cadence or monitor scanout. |
| **FRAME** | Main process callback wall interval, mean / peak over the recent window. The blue F ms history highlights spikes. |
| **NAT / TICK** | Completed native semantic steps per wall second / latest observed native tick wall duration. These are separate from engine FPS. |
| **RUN / PAUSE / BLOCK** | Observed running, paused or explicitly blocked state. A slow rate alone does not invent a blocked reason. |
| **PUB / AGE** | Native material-publication sequence advances per second / age of the published material bytes. These are not GPU completion or display-presentation counts. |
| **A / B** | Observed actor and physical body counts. One actor can have multiple bodies. |
| **CPU xchg / copy / up** | Existing observed CPU exchange, copy and upload-call timings. An upload-call duration is not a GPU fence or measured GPU time. |
| **HOLD / PATCH / COAL / REJECT / UPAGE** | Available cached gate-hold, pending-patch, coalescing, rejection and upload-age observations. Their scopes remain those of the accepted publishers. |
| **GODOT** | Godot-reported static allocation bytes in MiB. This is not total process RSS or native heap usage. |
| **RSS / NATIVE / GPU --** | Unavailable through a reliable existing nonblocking observation interface. They are visibly unavailable rather than fabricated. |
| **collect / draw** | Instrumented observer CPU regions. These exclude GPU composition, driver/system overhead and the rest of the frame. |

A paused scene may keep rendering while NAT and PUB are zero and AGE rises.
Heavy simulation can lower native throughput without changing a capped render
rate. A render-limited scene can show the reverse. Use the matched OFF/ON campaign
in the qualification delivery for overhead conclusions; casual FPS comparisons
or the internal collect/draw numbers alone cannot establish total cost.

## Optional blueprint and source-labelled screenshots

Blueprint is a session-only preference, **OFF by default**. It uses the accepted
[Strata Empty-cell presentation seam](../systems/strata-workbench.md#presentation-and-input-policy)
to put restrained, world-anchored grid lines behind empty pixels. It does not
create native decorative Worlds or alter materials, collision, occupancy,
history, authored save fields or physical simulation. Authored Strata scenery
takes precedence while enabled; the preference resumes when returning to the
ordinary canvas. Turning Blueprint off restores the current material palette.

These are actual Linux X11 framebuffers from stock Godot 4.7, safe rendering,
OpenGL compatibility and Mesa llvmpipe. The fixture is a paused 512 × 512 native
World with sand, water, thin structural slots and three physical actors. Both
normal/compact comparisons use camera origin (16, 160) and view 480 × 270.
This original gallery used an explicitly unscaled fixture on both sources. It
establishes the logical control grouping and canvas geometry. The subsequent
[window reflow correction](#window-reflow-correction) removes the fixture
override and qualifies actual production resizing separately.

| Original unscaled fixture geometry | Accepted main | Integrated candidate | Canvas height gained |
| --- | ---: | ---: | ---: |
| 1440 × 900, controls expanded | 645 px | 675 px | 30 px |
| 960 × 640, controls expanded | 299 px | 415 px | 116 px |
| 1440 × 900, controls collapsed | No collapse control | 791 px | 146 px over the original expanded view |

Baseline source is `ac17b84c269614e161a387eca255b3d8d199de12`; candidate application
source is local integration commit `543a5f8ae904a4b9de829a2110871791015c8938`.
The [screenshot provenance](../images/wb-ergonomics/screenshot-provenance.json)
records source trees, runtime and relevant application-file digests, capture
apparatus and each image hash. The final Windows evaluator has its own published
source SHA and separately captured Windows evidence. These Linux examples are
not a claim that its eventual source was executed here.

### Compact window before and after

Accepted main, 960 × 640:

![Accepted-main compact Workbench before toolbar grouping](../images/wb-ergonomics/before-ac17b84c-compact-linux.png)

Integrated candidate, 960 × 640, both optional displays off:

![Integrated compact Workbench with grouped controls](../images/wb-ergonomics/after-543a5f8a-compact-linux.png)

### Compact netgraph and optional grid together

The collapsed restore strip, three physical actors, thin struts and water remain
visible. This composition capture ran under shared software-rendering load;
the displayed FPS values are not benchmark results.

![Collapsed compact Workbench with optional blueprint and compact netgraph](../images/wb-ergonomics/after-543a5f8a-blueprint-netgraph-compact-window-linux.png)

[Normal before](../images/wb-ergonomics/before-ac17b84c-normal-linux.png),
[normal after](../images/wb-ergonomics/after-543a5f8a-normal-linux.png),
[default netgraph](../images/wb-ergonomics/after-543a5f8a-netgraph-linux.png),
[expanded netgraph](../images/wb-ergonomics/after-543a5f8a-netgraph-expanded-linux.png),
[collapsed controls](../images/wb-ergonomics/after-543a5f8a-collapsed-linux.png),
[tools group](../images/wb-ergonomics/after-543a5f8a-tools-linux.png), and blueprint
at [zoom 0](../images/wb-ergonomics/after-543a5f8a-blueprint-zoom0-linux.png),
[zoom 1](../images/wb-ergonomics/after-543a5f8a-blueprint-zoom1-linux.png) and
[zoom 2](../images/wb-ergonomics/after-543a5f8a-blueprint-zoom2-linux.png)
are retained individually.

## Qualification scope and owner feedback

The integrated Linux capture passed 77 assertions through real viewport event
dispatch and actual native/Rapier owners. It covers collapse/restore, compact
resizing, guarded launcher confirmation and rechecks, modal blocking, grid/LUT
ownership, default-OFF preferences, netgraph toggle synchronization and combined
grid/overlay composition. The unchanged-main baseline passed its six fixture
and framebuffer checks. This layout capture complements the separate input,
camera, telemetry, save/load and platform suites; it does not replace them.

The independent visual review found the strip usable at 960 × 640, controls
grouped without clipped quick actions, and the optional grid sufficiently subtle
to preserve the fixture's thin materials and actor labels. Default netgraph
stays inside the canvas at both tested window sizes. Its deliberately small
monospace font and the provisional grouping still require physical owner review.

Keep **Draft/HOLD** after automated qualification. Physical Windows input feel,
monitor cadence, target GPU behavior, preferred toolbar density and readability
at the owner's DPI/scale require that evaluation. Record the package source SHA,
window size/DPI, scenario, controls used, whether an optional display was on, and
what felt wrong. Process/native-memory and GPU metrics remain unavailable unless
a later narrow, reliable observation interface is accepted. Art/Architecture
request and approval lifecycles, native algorithms and publication ownership are
outside this ergonomics change.

The underlying contract is the
[Workbench controls section](../systems/player-control-playground.md#workspace-controls-candidate--wb-ergonomics-netgraph-001).
The reusable capture is
[`capture_workbench_ergonomics.gd`](../../godot/tools/capture_workbench_ergonomics.gd),
which extends the same
[`test_workbench_workspace_layout.gd`](../../godot/tests/test_workbench_workspace_layout.gd)
fixture used for baseline and candidate screenshots. Pass
`-- --wb-evidence=<directory>` to capture images and a JSON receipt;
`--wb-before` selects the baseline-only path.
