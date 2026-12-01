---
title: Evaluate the PixelFlyers atmosphere laboratory
status: Current
document-kind: guide
scope: Draft-HOLD standalone atmospheric specimens, diagnostics, source controls and cloud-host evidence; no physical flight evaluation
canonical-for: [pixelflyers-atmosphere-evaluation]
last-reviewed: 2026-12-01
related-documents: [../systems/atmosphere-lab.md, ../research/atmosphere-lab/mission.md, ../research/atmosphere-lab/clouds.md]
---

# Evaluate the PixelFlyers atmosphere laboratory

ATMOSPHERE-LAB-001 is a **Draft/HOLD** laboratory for wind, cloud scalars and
atmospheric particulates. It presents thirteen reproducible specimens, a movable
air probe, source injection and a fast camera route. The displayed landscape is
schematic terrain; the laboratory does not run native cellular matter, Rapier or
aircraft forces. The [system contract](../systems/atmosphere-lab.md) defines the
handoff to PixelFlyers and the [mission record](../research/atmosphere-lab/mission.md)
records executed qualification separately from these operating instructions.

Controls below come from the [evaluator](../../godot/scripts/atmosphere_lab/evaluator.gd),
[diagnostic view](../../godot/scripts/atmosphere_lab/atmosphere_view.gd) and
[specimen catalogue](../../godot/scripts/atmosphere_lab/specimens.gd). A graphical
cloud-host session supplies environmental evidence. It does not supply owner
physical Windows display acceptance or flight-feel evaluation.

## Open the portable Windows evaluator

Extract the complete evaluator ZIP into one folder, then double-click
**Open Atmosphere Lab.cmd**. The launcher verifies the shipped source manifest
and payload hashes before starting its packaged official Godot 4.7 runtime.
Verification failure refuses startup with a message. No Python installation or
repository checkout is required.

For verification without starting Godot, open a command prompt in that folder:

```bat
"Open Atmosphere Lab.cmd" -VerifyOnly
```

The launcher resolves its files relative to its own location. `-Editor` opens
the shipped laboratory scene in the packaged editor; `-Smoke`,
`-HeadlessSmoke`, `-EditorSmoke` and `-ProbeExit` are automated qualification
modes, not physical acceptance records. See the
[packaging source](../../tools/atmosphere_lab/package.py) for the bundle contract.

## Launch a standalone source checkout

Use the repository-pinned official Godot
`4.7.stable.official.5b4e0cb0f`. The [runtime helper](../../tools/atmosphere_lab/runtime.py)
restores the existing repository pin, verifies its archive and supplies matching
notices. From the repository root on Linux:

```bash
python3 tools/atmosphere_lab/runtime.py --platform linux --output /tmp/atmosphere-runtime
python3 tools/atmosphere_lab/stage.py /tmp/atmosphere-project
/tmp/atmosphere-runtime/Godot_v4.7-stable_linux.x86_64 --path /tmp/atmosphere-project --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3
```

Choose fresh output directories for each staged run. The
[stager](../../tools/atmosphere_lab/stage.py) copies the atmosphere scripts, tests
and scene into a standalone Godot project, with hashes in `source-manifest.json`.
This avoids the ordinary project's native extension and autoload requirements.
It uses a 1440 × 900 viewport, GL Compatibility and a 30 Hz semantic clock.
The evaluator initially runs **Forest-fire plume**.

Automated captures render at a fixed 1440 × 900 base viewport, then scale that
image into the actual OS window. A smaller hosted desktop therefore retains the
required capture dimensions. Receipts record both frame and OS-window sizes.

The interactive command needs a graphical display. Headless execution is for
automated fixtures; it cannot establish a rendered specimen. On a cloud host,
an available virtual display and software graphics stack can provide the
graphical surface, with the adapter and display recorded in capture receipts.

## Specimen catalogue

Select a scene in the left column, or press **Tab** for the next one. Selection
creates a fresh instance at tick zero, with focus `(1024, 600)` and probe
`(1024, 500)`. It resets zoom, timing samples, prior injections and traversal.
The existing run/pause state and transport-mode selection are retained.

| Scene | Stable ID | What to inspect |
| --- | --- | --- |
| Calm day | `calm_day` | Weak prevailing flow and coherent small variation; a reference for drift and dissipation. |
| Gust front | `gust_front` | A finite moving gust with a spatial envelope; a replacement front is authored every 450 ticks. |
| Thermal field | `thermal_field` | A rising column beside a descending region; compare positive and negative vertical-flow readings. |
| Ridge & lee | `ridge_flow` | Prescribed ridge lift, lee flow and a valley corridor; neither primitive samples native terrain. |
| Cloud bank | `cloud_bank` | Three overlapping wet volumes form a cloud bank; observe drift, mixing, condensation and evaporation. |
| Storm cell | `storm_cell` | A finite cold/wet volume, coherent rotation, a downdraft and precipitation-like scalar conversion. |
| Forest-fire plume | `forest_fire` | Five heated smoke emitters, an authored thermal and canopy disturbance, with finite vapour/heat pulses. |
| Dust basin | `dust_basin` | Four dust emitters carried through a coherent eddy; inspect spreading and settling. |
| Vapour-trail sky | `vapour_trails` | A moving neutral source deposits vapour and clean heat; the source icon has no aircraft physics. |
| Vortex street | `vortex_street` | Five alternating vortices transport thin tracer smoke. |
| Thermal streets | `thermal_streets` | Four rising columns and humidity pulses develop a cloud deck. |
| Ash cloud | `ash_cloud` | A heated ash vent and rising column; inspect advection, spreading, decay and settling. |
| Alien atmosphere | `alien_field` | Counter-rotating cells, a broad cloud layer, mist injections and clean heat. |

Sources can finish before the scene is reset. For example, forest-fire smoke
emitters have finite 1,800-tick lifetimes. An expired emitter or dispersed trail
is expected; use **Reset** to recreate the authored start.

## Controls and air probe

| Control | Action |
| --- | --- |
| **Pause / Run**, **Space** | Toggle advancement of the semantic clock. |
| **Step**, **Right arrow** | Pause and advance one 1/30-second tick; clouds update every third tick. |
| **Reset**, **R** | Reload the current specimen at tick zero using the selected transport mode. |
| **Tab** | Load the next specimen. |
| Left-click in the sky | Move the air probe to the clicked world position. |
| **Shift** + left-click | Inject the selected source at the clicked world position. |
| **At probe** | Inject the selected source at the current probe. |
| Middle-button drag | Pan the active focus and stop automatic traversal. |
| Mouse wheel | Zoom from 0.5× to 2.5×; zoom does not enlarge simulation residency. |
| **Vectors**, **V** | Toggle analytical wind arrows. |
| **Lattice**, **T** | Toggle retained cloud-grid lines and the inner query-support outline. |
| **Sources** | Toggle source markers. |
| **Transport: cached / analytic** | Recreate the current specimen in the other cloud/puff transport mode. |
| **Traverse 2048/s** | Start or stop the neutral camera route; this does not change run/pause state. |

Coordinates and distances are game cells. Positive world y points down; the
**Upward flow** metric is positive upward. The wind card reports horizontal
and downward-positive vertical velocity in cells per second. The probe's short
wind arrow is a direction indicator with a capped display length.

The metrics show air-density and humidity proxies, live puffs and their
cap, semantic tick/time, and sightline transmission. Humidity is a clipped 0–1
proxy, not meteorological relative humidity. The clock is simulation time:
a slow graphical host can take longer than a wall-clock second to execute thirty
ticks.

**Sightline** evaluates a 256-cell horizontal segment centered on the probe,
extending 128 cells to either side. It combines bounded cloud quadrature with the analytical puff-kernel
integral. A lower percentage means stronger proxy attenuation; it is not a
calibrated visibility range, collision check, navigation guarantee or aircraft
silhouette simulation. Long cloud rays can miss narrow details at the fixed
sample count. Local air density and sightline attenuation have different meanings.

## Diagnostic modes

| Mode or overlay | Reading |
| --- | --- |
| **Natural** | Cloud-density texture, translucent puff markers and precipitation strokes over schematic terrain. |
| **Vertical flow** | Warm cells indicate upward flow; cool cells indicate downward flow. |
| **Optical density** | Blue-to-amber bins show increasing cloud extinction from the bounded air query. Natural cloud shading is replaced by this diagnostic; puffs are violet. The sightline metric includes both clouds and puffs. |
| **Heat proxies** | Field shading combines authored wind metadata and transported cloud-temperature proxies. Clean exhaust becomes visible through heat arcs on its puffs. |
| **Vectors** | Direct analytical wind samples, with rising arrows warm and descending arrows cool. Arrows beneath schematic ground are omitted. |
| **Lattice** | The full retained scalar grid and its smaller inner query-support outline, separating the interpolation halo from the continuously blended dynamic-query region. |
| **Sources** | Authored/dynamic wind descriptors and registered plume emitters, plus the neutral trail-source marker in its specimen. |

Cloud images refresh every three semantic ticks or after an explicit view
refresh. Puff snapshots refresh with advancement. One-shot vapour and spray
deposits have no persistent named emitter marker. These colors are diagnostics
of the corresponding proxies; the heat mode is not a conserved temperature map,
and clean exhaust has zero smoke extinction.

## Add an atmospheric source

Choose **Smoke**, **Dust**, **Vapour**, **Thermal**, **Exhaust**, **Clean heat**,
**Spray** or **Ash**. Shift-click a location or use **At probe**. The status line
reports the admission result and a reason when the request is refused.

Manual thermal injection creates a finite 600-tick lifting primitive. Vapour and
spray inject one bounded scalar dose. The particulate choices create finite
bursts of eighteen puffs; clean heat uses `clean_exhaust`. Admission of a source
request does not guarantee every later particle is retained: lifetime, capacity
and residency rules still apply.

Injection while paused uses the current tick. Repeated clicking can exhaust the
64-attempt per-tick budget; advancing one tick starts the next budget. An
off-window scalar source or puff burst can also be refused. Zooming to a distant
location does not reserve unlimited state for an injection.

For copied material-owner events, use the separate
[source bridge example](../systems/atmosphere-lab.md#sources-and-admission).
Its finite contract translates fire, evaporation, spray, dry disturbance, engine
emissions and canopy shedding into these smaller components. The bridge does not
discover native material activity automatically.

## Compare direct and cached transport

The aircraft-facing query remains analytical in both modes. The switch changes
only the velocity used to advect cloud scalars and puffs. Cached transport
interpolates a bounded 64-cell velocity lattice, refreshed every third tick and
when focus coverage changes. Direct transport evaluates analytical velocity for
each transport query.

For a matched comparison, pause, select a specimen and leave traversal off.
Choose a probe and diagnostic mode, then step to a recorded tick. Record the mode,
probe, source actions, appearance and timing. Press **Transport: cached / analytic**
to recreate the authored start in the other mode, then repeat the same ticks,
focus route and source actions. The switch clears dynamic state and timing
samples; it is not a live conversion of the previous cloud or puff state.
**Reset** and scene selection retain the selected transport mode; a new evaluator
session starts with cached transport.

The UI's **update p95** comes from up to 300 completed `world.advance()` calls.
It excludes rendering, most UI/diagnostic queries and the caller's source-driving
work. It is neither frame time nor a hardware-independent acceptance threshold.
Use the [qualification receipts](../research/atmosphere-lab/mission.md) for
source-bound performance evidence and cache approximation measurements. A visual
difference can reflect deliberate transport approximation; equal seed does not
require the two representations to produce equal states.

## Traverse the large world

Select **Traverse 2048/s** and run the scene. The focus moves at 2,048 cells per
semantic second along a back-and-forth route from x = 512 to x = 7,680 in the
8,192-cell-wide configured world, at y = 600. The probe follows fifty cells above
the focus. Pause freezes the route; middle drag stops it. This is a camera stress
case, not an aircraft speed or flight-control test.

Enable **Lattice** and inspect the transition between retained scalar state and
procedural background. Watch puff counts, source-admission messages, cache size
and update timing while crossing many grid boundaries. Wind remains analytical at
every queried position, including locations without active cloud state.
Returning to an old location is not a dynamic-weather save/load test.

| Representation | Default residency | Outside behavior |
| --- | --- | --- |
| Cloud scalar grid | 32 × 20 sites at 32-cell spacing: 1,024 × 640 world cells | Overlap is retained; entering cells regenerate seeded background. Evicted dynamic content is discarded and counted. |
| Cloud query envelope | 896 × 512 world cells, following continuous focus, with an edge blend and retained interpolation halo | Queries blend to procedural background before a retained-state boundary enters their interpolation footprint. |
| Particulate pool | 1,024 puffs, up to 32 live emitters; active extent 2,048 × 1,536 cells | Puffs whose finite support leaves the window retire. Distant emitter output is discarded without catch-up. |
| Transport cache | 247 vectors at the default configuration | Queries outside coverage fall back to analytical wind. |
| Analytical wind | At most 32 authored and 32 finite dynamic primitives | Evaluation has no active-tile boundary; primitive support and lifetime remain bounded. |

Hard configuration caps are 2,048 scalar sites, 2,048 puffs, 64 emitters and
4,096 cache samples. Default cloud double buffers contain 20,480 packed bytes;
that payload excludes Dictionaries, snapshots, renderer resources and the Godot
process. The laboratory does not retain dynamic cloud history across the world.
A fast focus change can discard a trail or regenerate a cloud bank even when the
continuous query boundary remains smooth.

## Produce qualification and graphical evidence

From the repository root, run the staged semantic fixtures with the exact
runtime and a fresh evidence directory:

```bash
python3 tools/atmosphere_lab/qualify.py --godot /tmp/atmosphere-runtime/Godot_v4.7-stable_linux.x86_64 --output /tmp/atmosphere-qualification --long-ticks 18000
```

The [qualification harness](../../tools/atmosphere_lab/qualify.py) retains the
staged project, engine/source hashes, per-suite logs, results and final receipt.
`--suite test_clouds` selects one fixture for a focused regression; that result
is not an all-suite qualification. Long-run ticks measure semantic duration,
not physical play time. Read detailed results as well as the completion receipt,
including failures and source-dirty status.

For graphical specimens on a Linux cloud host with `xvfb-run` and a working
OpenGL software stack:

```bash
xvfb-run -a python3 tools/atmosphere_lab/capture.py --godot /tmp/atmosphere-runtime/Godot_v4.7-stable_linux.x86_64 --output /tmp/atmosphere-captures --ticks 240
```

An existing display can run the same command without `xvfb-run`. The
[capture harness](../../tools/atmosphere_lab/capture.py) requests a real Godot
framebuffer. The default campaign requests thirteen Natural views plus
vertical-flow, optical-density and heat-proxy specimens, each after 240 ticks.
It retains PNGs, per-image JSON/logs, results and an HTML gallery.
`--specimen cloud_bank` requests that Natural view alone. Inspect the gallery for
readable controls, visible structure and renderer defects; file/receipt checks
alone do not establish visual usefulness.

Compare receipts after checking source hashes, configuration, engine, platform,
selected cases and completed ticks. Seeded replay applies to the same runtime
and ordered inputs; cross-platform floating-point bit identity is not promised.
A failed composed update stops advancement and quarantines the instance; reload
a valid specimen to recover. No rollback of every component is claimed.

Physical Windows flight feel, aircraft force interpretation, native material
integration, vegetation response and production game design remain with their
respective owners. Cloud-host field tests, rendering and performance receipts
are the evidence this evaluator can provide.
