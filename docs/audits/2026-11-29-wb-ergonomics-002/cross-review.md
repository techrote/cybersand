# Independent presentation and instrumentation cross-review

Review date: 29 November 2026. Specialist C reviewed Specialist B's telemetry
implementation and its subsequent corrections; Specialist A separately reviewed
C's workspace/settings implementation. The principal owns the final integrated
source freeze, current-source CI and disposition.

## Substantive cross-review findings

| Finding | Correction verified in source | Disposition |
| --- | --- | --- |
| A frozen Laboratory snapshot followed by selecting Micro changed geometry but retained old text, clipping the frozen disclosure out of view. The legacy details toggle had the same risk. | Both mode paths rebuild text/geometry from the retained display data, preserving the frozen timestamp; freezing Micro explicitly captures history for later expansion. | Fixed; successor regression exercises frozen Laboratory → Micro → Expanded and retained sample identity. |
| Netgraph report export returned success immediately after closing a writer, with no write-status or closed-byte verification. | Export now flushes, checks the writer, closes, reopens and compares exact emitted text; failures return an error. Nested diagnostics are deep copies. | Fixed; avoids false success on partial writes. |
| New preference APIs reused the exit owner's helper that intentionally excluded its own launcher confirmation. | New preference operations use the full protected-modal check. Only the existing exit owner's internal confirmation recheck retains its exception. | Fixed; real graphical test includes direct preset, apply and Save refusal while launcher confirmation owns input. |
| Ctrl+F1 accepted an extra Shift modifier and could act during ordinary text focus. | Exact modifier and LineEdit/TextEdit guards preserve text editing. | Fixed; graphical keyboard routing checks both cases. |
| Invalid startup settings were recoverable but their refusal was not discoverable. | Workspace shows an exclamation marker and tooltip explaining the refused file and recovery route; the original file is retained. | Fixed; no forced dialog or silent settings rewrite. |

The reviewed observer retains bounded histories (96 sampled entries and 512
callback intervals), separate 5 Hz observation/2 Hz presentation/1 Hz percentile
ceilings, independently cached text/graph data, explicit unavailable values and
source-generation retirement. Its callback statistics are not physical display
measurements. Frozen presentation does not stop observation. Retained session
markers/snapshots remain individually stamped when live observation is Off.
Nothing in these readers requests native authoring or publication ownership.

These code and interaction findings do not certify the registered observer
performance budget. The original Windows failure remains. The first local
Compact development smoke also retained a source-continuity failure when other
integrated Godot source changed during execution; its numerical regions are
provisional and cannot qualify an immutable candidate.

## Workspace and visual qualification

Local integrated development execution `c-workspace-3` completed **179/179**
actual graphical assertions without script/lifecycle errors. It uses the
existing production Main/Workbench startup, a paused native 512² fixture with
sand, water, thin structures and three physical actors, the stock pinned Godot
4.7 executable, safe render threading, X11 and Mesa llvmpipe. These are software
rendered development observations, not Windows/NVIDIA evidence or a frozen
whole-application qualification.

The test dispatches a real Workspace click and keyboard preset selection,
checks same-object controls across all six presets, saves and rereads settings,
rejects malformed/foreign-schema values, covers protected dialogs and text
focus, and checks unchanged native generation/revision/tick and authored data.
It exercises requested 1920×1080, 1280×720 and 960×640 windows at 100%, 130% and
150% interface text size, retaining available restore controls and useful canvas.
The root Window DPI factor and native camera remain unchanged.

The first local development run is retained as five failures caused by JSON's
float decoding of integer setting values. Validation now checks legal integral
values before canonical normalization, then verifies the closed file. The
second run's workspace/settings checks passed; a duplicated laboratory-pointer
test failed and was removed in favour of the principal's dedicated production
Engine Lab test. Neither earlier failed run is presented as a full pass.

Visual review of the exact final local images found the following:

- Creative leaves the original tool/material/brush row directly available while
  restoring substantial canvas height; status and Stop remain readable.
- The 960-wide Architecture quick strip now fits on one row after moving the
  F12 hint into the Netgraph tooltip. The earlier capture wrapped Commands.
- Native coordinate references and the restrained grid remain distinguishable
  from thin material structures. The guide does not indicate or apply snapping.
- Laboratory typography is intentionally dense and readable in these source
  framebuffers. Physical monitor/DPI readability and the owner's preferred
  density remain acceptance questions. The displayed timing values in these
  screenshots are incidental shared-host observations, not benchmarks.

### Exact image custody

The filenames below belong to the retained local `c-workspace-3` evidence
folder. The corresponding final-source Windows/Linux graphical populations
produce new images, and the packager retains their separate names. These local
hashes never substitute for those new-source receipts.

| Image | SHA-256 |
| --- | --- |
| `workspace-professional-creative.png` | `35ab38e974720e41fa173f03fb62046e6bf343b1aed0682d403e48957b8a652b` |
| `workspace-professional-architecture-960.png` | `409af9b540420a738ce61955417ed3cbd5aaebcc136e1604fc9cde33af238d94` |
| `workspace-professional-architecture-1280.png` | `19a025cadd6131356217940eda935f18d53b22273d03226c4a4e59760036db10` |
| `workspace-professional-architecture-1920.png` | `46b9ccf15cdd1030a16a16da3d9352c95d535b6b9573372eb592eab60bb844a6` |
| `workspace-professional-diagnostics.png` | `af0b8bee4a8dfe3c27793a71c2f17832c6330dc7d5c6d8d6cdb710542a0596e3` |

## Distribution review

The existing exact-source staging, pinned Godot/native/runtime identities,
offline Python/Git/C++ tools and postexecution immutable payload verification
are preserved. Two explicit presentation launchers were added: Diagnostics and
Blueprint Inspection. The independent extraction population now executes seven
shipped commands, including verification and the existing ordinary, Water,
Actor Workshop and persistent routes. New readiness checks reject a launcher
that did not select its declared preset and observation state.

The local Python evidence/packaging boundary population passes 18 tests. Actual
fresh download/extraction/execution on Windows remains a separate CI gate; no
Linux or mocked process result stands in for it. Qualification includes the
new commands, professional workspace, mode, passive capture and production Lab
cases plus accepted-main liquid-edge regression and all predecessor cases.

## Bounded deferrals and disposition

Arbitrary floating/docked panel rearrangement and saved secondary-window
rectangles are deferred to preserve the accepted Lab ownership/DPI policy.
Richer ruler tools and snapping previews are deferred; current guides are
explicitly visual only. Secondary Labs retain their accepted physical-size
policy while ordinary controls and Netgraph have independent text scaling.

**C engineering recommendation: proceed to immutable integrated qualification.**
No unresolved blocker remains in the scoped C implementation review. Keep
**Draft/HOLD** through final-source performance, platform/distribution gates and
physical owner acceptance. This recommendation grants no merge, Ready state,
new default or exemption from the registered observer budget.
