---
title: Salva Flow in ordinary Workbench
status: Current
document-kind: guide
scope: Draft/HOLD experimental particle-liquid authoring, native terrain and shared mechanics; physical owner acceptance remains separate
canonical-for: [workbench-salva-owner-controls]
last-reviewed: 2026-12-04
related-documents: [../architecture/workbench-salva.md, workbench-water-lab.md, ../systems/player-control-playground.md, ../qualification/salva-workbench/capability-register.md]
---

# Salva Flow in ordinary Workbench

This candidate adds experimental particle Water to the existing Workbench. It
uses the same native World, terrain tools, mechanical bodies, camera and
Play/Pause/Step controls. The old standalone Salva workshop is a research
fixture, not the owner application. Source
`ac49070bac4c02c45a7fec1de75b2a88e0338f51` passes the hosted Linux/Windows
application gates and independent extracted Windows launcher/application review.
The disposition is **ACCEPTABLE WITH EXPLICIT LIMITATIONS**, still **Draft/HOLD
pending explicit physical owner acceptance**. The [capability register](../qualification/salva-workbench/capability-register.md)
and [final campaign custody record](../qualification/salva-workbench/final-campaign.json)
bind those results to the immutable evaluator and preserve remaining failures.
This later guide update does not replace or alter the qualified archive.

## Start and select liquid ownership

Open **Open CyberSand Workbench.cmd** in the portable evaluator. In Workbench,
open **Water Lab…**, then **Solvers & scenes**. **Water brush ownership** offers
**Native cellular Water** and **Salva Flow · experimental**. Native remains the
ordinary default. Selecting Salva preserves existing native Water and its
selected native solver. It changes where subsequent Water authoring is owned.

The optional **Open Workbench - Salva Flow.cmd** selects that capability in the
same Workbench application. The evaluator sets `RAYON_NUM_THREADS=1` only if no
value was already supplied. This is its measured portable profile; project
defaults and the separate native and dedicated Rapier pools are unchanged.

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
placements are refused and reported, including positions already occupied by
the separately owned transferred population. Partially admitted gestures report their
actual admitted count. Initial X/Y velocity applies only to newly authored
liquid; it does not add an ongoing drive force.

**Pour at Workbench position** uses the ordinary placement X/Y fields in the
Workbench toolbar. The X/Y fields beside it in the Salva tab are initial
velocity, not the placement coordinates.

Select **Hard wall**, **Stone**, **Wood**, **Sand** or another ordinary native
material to use the existing native authoring path. Native terrain remains
editable while fluid is present. With Water selected, Eraser or right-drag
removes particles. Select a terrain material before right-dragging to remove
terrain, including a retaining dam wall. Native collider commitment governs
when a changed boundary participates in the next mechanical step.

Use **Hard wall / Reinforced Concrete · 58** for retaining reservoirs. Mobile
native Sand and Stone can coexist with particle Water, but reciprocal
particle/grain coupling is not
implemented; their presence does not make them Salva collision boundaries.

Use at least eight cells of retaining terrain and prefer nine or more for
pools at the selected radius. The measured dam/wheel recipes use eight-to-ten
cell boundaries; the open/closed UI reservoirs use nine-cell walls. One-cell
walls, large or unbounded drops into open reservoirs, and high-speed
moving-body impacts are not qualified.
This is a measured recipe envelope, not a universal collision guarantee.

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
| Hybrid Waterworks · experimental | Release explicitly accounted native Water through the fixed particle outlet above the wheel; return downstream particles to native capacity through the controls described below. |

These are actual authored native terrains, not hidden hard-coded fluid walls.
Painting or erasing their hard surfaces changes the shared collision geometry.
Reload the chosen environment for a matched initial state. **Restore start** reconstructs
the native authored start; particle state is not part of the accepted native
save schema.

Open reservoirs can eject droplets over their rim during energetic impact.
The original zero-viscosity open-basin failure is retained as adverse evidence.
The selected Water preset adds the backend's actual XSPH viscosity effect at
coefficient 0.1; this is not an SI viscosity calibration. Both open and visibly
roofed native reservoirs have distinct test invocations. Each requires every
particle to remain inside its authored bounds before the ordinary running
eraser removes its native floor. Preserve the exact preset and geometry when
comparing the corresponding receipts.

## Mechanics, camera and presentation

Use the ordinary model picker and **Place at X/Y** or **Place body** tools.
Mechanical bodies and particles share the owned Rapier space. The pinned
waterwheel uses the same Workbench actor catalogue and pose/presentation path
as other bodies. Fluid-owned forces come from the selected Salva runtime; the
wheel has no invisible motor. Quantitative flotation, viscosity and hydraulic
claims require separate measured fixtures.

The ordinary **Play / Pause [P]** and **Step [.]** controls own advancement.
There is no particle timer. The readback distinguishes completed mechanical
intervals, their actual physical time and the solver segments within them.
The selected experimental interval uses four shared-space segments whose
durations sum to the original 1/60 second; the native semantic tick still
advances once. A graphical frame is not a solver step. Pan with the middle
button and zoom with the existing wheel or toolbar.
Particle presentation uses the same aspect-fit viewport and floored camera
origin as native materials.

The default pixel-surface mode batches opaque rounded pixel splats into one
MultiMesh. Overlapping splats form continuous pixelated liquid areas. **Inspect
individual particles** switches to separated diagnostic squares. No scene node
is created per particle. Presentation quantization does not change solver
positions. The native 32,768-rectangle limit is unchanged.

Use the existing **F3** details to compare FPS, native computation, mechanical
work, terrain collider updates and the Salva population/time line. **Shift+F3**
shows or hides those diagnostics. Particle elapsed time is retained when an
ordinary body edit reconstructs the shared owner; the solver segment counter
is explicitly scoped to the current mechanical owner. Observation and splat
upload costs are the last completed measurements, not repeated work charged
to every unchanged frame.

## Experimental fixed-region Hybrid Waterworks

Loading this environment explicitly selects mass8 FreeMass Water and disables
Wave and Ballistic overlays for that World. It authors 3,840 source cells in
the upper-left native reservoir, a fixed particle outlet above the wheel, a
downstream pickup region and a 3,840-cell native return destination. It does
not automatically convert painted liquid or continuously cycle quantity.

**Transfer 1**, **Transfer 4** and **Transfer 8** request finite native-to-particle
transactions. Each accepted radius-four particle represents 13,056 native
quantity units, derived from nominal volume `3.2 × radius²` and 255 units per
full native cell. Source quantity is reserved and debited before particle
admission; refused admission is refunded through the transaction authority.
An inlet occupied by either particle population refuses the whole transferred
batch. Let existing liquid leave the outlet, or clear external liquid and
acknowledge its retirement with **Step**, before requesting another batch.
The panel reports the last particle refusal separately from the native refund
receipt. Inspect its phase and quantity ledger until the refund is complete;
occupied native refund capacity can retain quantity in escrow.
The outlet is an explicit spatial transfer with zero initial velocity. It does
not preserve native momentum or imply an invisible physical pipe.

Let the same Workbench play so particles can strike the ordinary pinned wheel
and reach the downstream pickup region. **Return downstream 1 / 4 / 8** selects
only transferred particles currently in that region. Native capacity is
checked before retirement is requested. A subsequent completed mechanical
step acknowledges actual deletion before native quantity is credited. The
native World continues to simulate between these commands.

The transferred population is capped at 64 particles and shown in a second
bounded batch with the same camera and Water appearance. External brush
liquid keeps its separate authoring limit and is not eligible for native
reabsorption. The ledger displays native debits and credits, particle-owned
quantity, escrow, pending retirement, balance and the most recent native
receipt. This establishes exact supported quantity accounting and nominal
volume consistency; physical mass, momentum, energy, chemistry and temperature
equivalence remain unqualified.

**Return all transferred Water** is an explicit recovery action: it requests
return of the whole bounded transferred population to the authored native
destination, wherever those particles currently lie. While paused, use
**Step** to acknowledge retirement. If destination occupancy prevents a
complete deposit, quantity remains in escrow. Clear appropriate native cells
in the return region and use **Retry native deposit**. Do not interpret a
queued request as a completed transfer; inspect the phase and exact ledger.

## Clearing, saving and returning to native Water

**Clear particle liquid** requests retirement of externally authored Water.
Transferred Water must use its conservative return controls. Deletion is deferred:
while paused, press **Step** to receive a completed retirement acknowledgement.
The old population remains owned until that step completes. Saving and
retained body reconstruction must respect unfinished retirement.

Ordinary authored-start Save refuses while particle liquid or a pending
particle-environment installation is owned. The message explains that the
native save format cannot capture that state. It does not produce a native
file that appears to preserve particles. Native saving is unchanged when
particle ownership is empty. Reset, new World and explicit replacement retire
the previous external-authoring generation. Hybrid Water also blocks these
replacements until transferred quantity and unfinished transactions are
settled; reset cannot silently discard native quantity in another owner.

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
a headless run is explicitly marked non-graphical while exercising the same
bounded native menus and routed controls. Neither establishes physical
Windows/NVIDIA owner acceptance. Preserve failed receipts and bind successful
receipts to the precise source/runtime identities being evaluated.

The independent portable review executes both exact no-argument launchers from a
fresh path containing spaces and an unrelated working directory. It verifies
ordinary and Salva-selected readiness in the extracted `res://main.tscn`, then
naturally joins each process after a child-scoped window close. Graphical UI,
dam/wheel and live Hybrid cases also pass in that extracted payload; all 1,827
immutable files still verify afterward. See the capability register for the
archive byte count, SHA-256, exact runtime identities and retained receipts.

Hosted graphical measurements use software renderers, including ANGLE/D3D11
with Microsoft Basic Render Driver on Windows. The sustained 512-particle
30-second physical-time case fails its existing wall deadline on both hosted
platforms, despite its intact visible population. Those failures remain in the
record. Headless throughput and shorter graphical passes do not promise an
interactive frame rate on the owner's machine; compare actual mechanical
elapsed time as well as FPS during physical evaluation.
