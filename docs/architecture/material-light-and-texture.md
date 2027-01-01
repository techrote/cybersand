---
title: Material light, texture and display sizing
status: Current
document-kind: contract
scope: The opt-in Vulkan pass that gives materials relief, texture and local light, how scenery planes align with Play, and how the Display panel sizes the view and the window
canonical-for: [material-relief-pass, material-shading-table, workbench-lighting-panel, workbench-display-panel, whole-pixel-cells, strata-plane-alignment, world-view-draw-order]
last-reviewed: 2026-12-29
related-documents: [depth-and-air.md, lamps-and-surfaces.md, ../operations/full-material-pass.md, ../systems/materials-and-rule-kernels.md]
---

# Material light, texture and display sizing

## What does the lighting pass do, and is it on by default?

An ordinary project start uses Compatibility with this off. **Display… → Lighting…** in the
Workbench, or the Lighting command, turns it on. Evaluator Workbench launchers start on Vulkan with
`--lighting`, and a separate plain-renderer launcher opens Compatibility. Without a Vulkan driver
Godot may switch to Direct3D 12 or to the plain picture; the Workbench then names what is running in a notice
that stays until dismissed. The Vulkan gate,
`tools/material_render/gate.py`, is a required check and runs in `material-lighting-vulkan.yml`. It needs the
Mobile or Forward+ renderer; on Compatibility the panel says so and nothing changes.
Turning it off removes its node and its textures.

The Vulkan gate also exercises the [large Workbench publisher](../systems/material-appearance-and-rendering.md#which-material-publisher-does-workbench-select)
with both publication overrides unset. The test reads back the current
and previous images on a paused Tower XL. Normal lighting performs no
such readback.

It adds one compute pass and one full-view drawable over the finished World picture,
under actors and labels. It reads the live material, look and scenery textures on
the GPU. Nothing is read back, no World is written, and no save stores it. Settings
are kept in `user://workbench/lighting.json`. A map may suggest its own values.

| Slider | Effect |
| --- | --- |
| Relief | Grooves, seams and rounded edges from the drawn surface |
| Lamp light | Fire, lava, neon and lit lamps light what is near, with direction |
| Shadows | Solid cells block it; glass and leaves pass some in their own colour |
| Daylight | Lower it for night |
| Water mirror | Calm liquid shows the lit picture above it. Machines draw their own reflection |
| Foliage | Light through leaves, slow gusts, dew |
| Texture | Each material's own surface, wear, stains and contact shadow |
| Machine lamps | Headlamps, engine glow and charge light carried by the machines |
| Light at cursor | A light that follows the mouse, for editing |

Glowing surfaces, light in the air, the marking of solid ground and darkness are in
[Depth, light and air](depth-and-air.md). Long lamps, highlights, wetness, reflections and
the pilot's torch are in [Lamps and surfaces](lamps-and-surfaces.md).

## Where does each material's response come from?

One table, `tools/material_render/shading.py`, has a row for every material and
generates `godot/scripts/material_shading.gd`. `--check` fails if a material is
missing or the file is stale. The first part says how it answers light. The second
says what it is made of: a pattern (bark, leaves, blades, cells, veins, scales,
coral, brushed or cast metal, strata, weave, concrete, wood grain, crystal), its
size, depth, contrast, weathering and wear. An authored look keeps the surface its
author chose.

Silhouettes never move: a cell is shaded, not displaced. Moving sand, flame and gas
get no relief pattern.

## In what order is the World view drawn?

Back to front: World and rear planes, material glow, the lighting pass, then actor
overlays and their labels. `main.gd::order_world_layers()` is the only owner of that
order and `WORLD_FOREGROUND` names the overlays. `world_layer_fault()` names the first
layer out of place, or returns nothing.

The lighting pass reads the picture back and shades each pixel with the material of
the cell there. A machine drawn before it was shaded as the wall behind it, so wall
seams crossed its hull and it looked see-through. Machines, labels and markers are
therefore never shaded by this pass. Machines take lamp colour in their own shader, from the
light arriving at their cell and never from the picture behind them; see
[machine art](machine-art-and-light.md). A boat's proven Water composition is part of the
actor overlay, so it blends over water that is already lit.

`godot/tests/test_world_layer_order.gd` asserts the order.
`tools/material_render/order.py` checks the pixels of a tank, a boat, a body and a
craft with lighting off, on and off, and requires the former order to fail.

The older showcase scenes add their own finish, or grade, above the lighting and below
the actors. Grey Area 51's grade is an opaque concrete skin, so it hides most lighting on
walls. It is off while a physics-driven machine is present. These scenes are reached from
the feature menu (F2). They cannot be installed over a Workbench map: a call from inside
the Workbench is refused. The default player there is drawn by the palette, and the
lighting pass leaves its pixels alone. `tools/material_render/scenes.py` walks from a lit
map to the graded scene and back with real keys and clicks, and checks the pixels.

## How do scenery planes stay aligned with Play?

Play is drawn on a camera snapped to whole screen pixels. Every rear plane uses the
same camera, and its parallax offset is rounded to a whole framebuffer pixel. So a
plane slides as one rigid sheet and its cells keep their widths. Dressing at depth
zero lies exactly on the Play grid. The pass lights back walls on their own grid.

Before this, rear planes floored the camera to whole cells. Dressing then jumped up
to one cell against Play and the light tore along it.
`tools/material_render/layers.py` measures it: the lit dressing tore on up to 7.8% of
pixels in one step before and at most 0.03% after.

Near dressing with a parallax of its own does not lie on the Play grid. Its relief is
read from its own shifted position and laid over Play's. Before 26 December 2026 the pass
read both at Play's position, so signs and pipes in front showed twice while the view moved.
Where such a sign or pipe is cut off by Play inside one cell, up to half a cell of it can be
lit as the wall behind.

## How big is a cell on screen?

By default the view follows the canvas. A cell takes a whole number of screen pixels
and the view shows as many cells as fit, so nothing is stretched and there is at most
one cell of unused edge. The wheel steps the cell size. A resize keeps the cell size
and the centre. A request to show an area (a Course stage, a bookmark, an older save)
picks the largest whole-pixel cell that still shows all of it. Below one pixel a cell,
one pixel stands for a whole number of cells.

`main.gd` holds the size in `view_cell_pixels`; zero means the earlier fitted view,
which the Display panel still offers. Scripted harnesses keep the fitted view unless
they call `display.start()`, because their comparisons pin exact view sizes.

## What does the Display panel control?

**Display…**, or Alt+Enter for the fullscreen toggle. Settings are kept in
`user://workbench/display.json`.

| Setting | Meaning |
| --- | --- |
| Window | Window, borderless fullscreen or exclusive fullscreen |
| Monitor, size | Where, and how large in a window |
| Resolution | In fullscreen, the resolution drawn and then scaled to the monitor. The monitor's own mode is not changed |
| Picture fills the monitor | Toolbars step aside in fullscreen; push the pointer against the top edge to bring them back |
| Cells | Whole pixels, or a fixed view stretched to fit |
| Actor edges | 2x, 4x or 8x multisampling for turned vehicles and overlays. Vulkan only |

## What does it cost?

TITAN RTX, driver 581.80, Forward+, vsync off, Deep Kernel, 1600 by 900, warmed.
The GPU viewport timer does not include the compute pass, so whole frame times are
the honest figure.

| View in cells | Pass | Median ms | 99th percentile ms | Worst ms | Video memory MB |
| --- | --- | --- | --- | --- | --- |
| 480 x 270 | off | 3.20 | 10.73 | 15.47 | 135 |
| 480 x 270 | all on | 3.65 | 11.96 | 14.25 | 163 |
| 480 x 270 | all on, 4x edges | 3.57 | 11.20 | 14.79 | 186 |
| 800 x 450 | all on, 4x edges | 3.96 | 11.62 | 15.96 | 210 |
| 1536 x 864 | off | 3.09 | 10.55 | 13.21 | 146 |
| 1536 x 864 | all on, 4x edges | 6.95 | 12.59 | 17.82 | 273 |

The first start after installation compiles shaders: 28 seconds once on Mobile, about
7 seconds after that. The pass switches itself off beyond 2.1 million visible cells or
on a canvas longer than 2048 cells.

## What is not covered?

- The GTX 1650 Super machine was not available, so there is no figure for it.
- At less than one pixel a cell Play shows one cell in each group and does not
  average them, so thin wires can vanish in Overview.
- The reference renderer DOOM2oo3 was used as a visual reference only.
- A replacement of the palette shader and raw Vulkan were not attempted.

## Design choices

- **Whole-pixel cells are the default.** The alternative is the fitted view, kept as
  a setting. A given window now shows a different amount of world than before.
- **Texture lives in the opt-in pass, not in the palette.** Every renderer keeps the
  look it had. The cost is that Compatibility does not get the new surfaces.
- **HDR 2D is requested only where there is no RenderingDevice.** On Vulkan it had
  converted part of the picture twice. Colours there now match Compatibility to about
  one step in 255.
