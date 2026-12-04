---
title: Salva Flow in ordinary Workbench
status: Current
document-kind: guide
scope: Draft/HOLD experimental particle-liquid authoring, native terrain and shared mechanics; physical owner acceptance remains separate
canonical-for: [workbench-salva-owner-controls]
last-reviewed: 2026-12-04
related-documents: [../architecture/workbench-salva.md, workbench-water-lab.md, ../systems/player-control-playground.md]
---

# Salva Flow in ordinary Workbench

This candidate adds experimental particle Water to the existing Workbench. It
uses the same native World, terrain tools, mechanical bodies, camera and
Play/Pause/Step controls. The old standalone Salva workshop is a research
fixture, not the owner application. The candidate remains Draft/HOLD; use the
source-matched qualification record to determine which platform gates passed.

## Start and select liquid ownership

Open **Open CyberSand Workbench.cmd** in the portable evaluator. In Workbench,
open **Water Lab…**, then **Solvers & scenes**. **Water brush ownership** offers
**Native cellular Water** and **Salva Flow · experimental**. Native remains the
ordinary default. Selecting Salva preserves existing native Water and its
selected native solver. It changes where subsequent Water authoring is owned.

The adjacent **Particle controls** button opens the **Salva Flow** tab. It
contains environment selection, particle clearing, inspection rendering,
initial jet velocity, particle capacity and actual-owner readback. Selecting
Salva may need a retained mechanical-owner reconstruction; wait for its
acknowledgement before painting.

## Draw liquid and terrain

Use the existing material picker and PAINT tools. With **Water** selected,
Brush, Line, Rectangle and Outline author particle Water. Brush works while
playing; pause for the precise shape tools. Radius is the existing Workbench
brush radius. The selected backend uses a fixed physical particle radius,
shown in the Salva readback, so a one-cell gesture still admits one physical
particle where there is enough room.

Each Water gesture creates externally authored liquid. It never also creates
native Water and never debits a native reservoir. Occupied or over-capacity
placements are refused and reported. Partially admitted gestures report their
actual admitted count. Initial X/Y velocity applies only to newly authored
liquid; it does not add an ongoing drive force.

Select **Hard wall**, **Stone**, **Wood**, **Sand** or another ordinary native
material to use the existing native authoring path. Native terrain remains
editable while fluid is present. With Water selected, Eraser or right-drag
removes particles. Select a terrain material before right-dragging to remove
terrain, including a retaining dam wall. Native collider commitment governs
when a changed boundary participates in the next mechanical step.

Particle Fill, clipboard conversion and particle Undo are not implemented.
Native clipboard commands containing Water are refused while Salva owns Water
authoring. Existing native terrain history remains native; no particle change
is silently recorded as a reversible native-cell transaction.

## Editable environments

The Salva Flow tab's **Load / reset environment** button uses ordinary
Workbench setup installation. It replaces the authored World and begins
paused. Native terrain is committed before external particle seeds are added.

| Environment | What to try |
| --- | --- |
| Editable liquid sandbox | Paint particle Water, draw native obstacles and use ordinary Place body to add a passive barrel. |
| Retained dam and spillway | Observe the reservoir retained by the native barrier near X 170. Select Hard wall and erase the barrier to release it. |
| Waterwheel works | Release the finite upstream reservoir through its native retaining wall near X 166. The paddle is an ordinary passive Workbench mechanical actor with a fixed pin and no drive force. |

These are actual authored native terrains, not hidden hard-coded fluid walls.
Painting or erasing them changes the shared collision geometry. Reload the
chosen environment for a matched initial state. **Restore start** reconstructs
the native authored start; particle state is not part of the accepted native
save schema.

## Mechanics, camera and presentation

Use the ordinary model picker and **Place at X/Y** or **Place body** tools.
Mechanical bodies and particles share the owned Rapier space. The pinned
waterwheel uses the same Workbench actor catalogue and pose/presentation path
as other bodies. Fluid-owned forces come from the selected Salva runtime; the
wheel has no invisible motor. Quantitative flotation, viscosity and hydraulic
claims require separate measured fixtures.

The ordinary **Play / Pause [P]** and **Step [.]** controls own advancement.
There is no particle timer. The readback reports completed mechanical steps
and the physical time actually advanced. A graphical frame is not a solver
step. Pan with the middle button and zoom with the existing wheel or toolbar.
Particle presentation uses the same aspect-fit viewport and floored camera
origin as native materials.

The default pixel-surface mode batches opaque rounded pixel splats into one
MultiMesh. Overlapping splats form continuous pixelated liquid areas. **Inspect
individual particles** switches to separated diagnostic squares. No scene node
is created per particle. Presentation quantization does not change solver
positions. The native 32,768-rectangle limit is unchanged.

## Clearing, saving and returning to native Water

**Clear particle liquid** requests backend retirement. Deletion is deferred:
while paused, press **Step** to receive a completed retirement acknowledgement.
The old population remains owned until that step completes. Saving and
retained body reconstruction must respect unfinished retirement.

Ordinary authored-start Save refuses while particle liquid or a pending
particle-environment installation is owned. The message explains that the
native save format cannot capture that state. It does not produce a native
file that appears to preserve particles. Native saving is unchanged when
particle ownership is empty. Reset, new World and explicit replacement retire
the previous generation.

After clearing and acknowledging retirement, select **Native cellular Water**
to return the familiar Water tools to the selected native law. Existing
FreeMass, PressureFlow and Wave controls remain available. Salva Flow is not a
claim of qualified live Hybrid Flow: simultaneous native and particle Water
has distinct ownership, and conservative exchange has its own admission gates.

## Qualification scope

`godot/tests/test_workbench_salva_ui.gd` runs the ordinary launcher, routed
controls, native-backed authoring, actual particle advancement, terrain edits,
camera changes, body placement, save refusal, deferred clearing and native
return. A graphical run additionally reads and saves the submitted framebuffer;
a headless run is explicitly marked non-graphical and uses menu signals where
the dummy display cannot open a tall popup. Neither establishes physical
Windows/NVIDIA owner acceptance. Preserve failed receipts and bind successful
receipts to the precise source/runtime identities being evaluated.
