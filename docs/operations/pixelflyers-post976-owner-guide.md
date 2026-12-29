---
title: PixelFlyers post-976 owner operation and assessment
status: Current
document-kind: guide
scope: Recovered integrated aircraft, Flight and Wind Lab controls, bounded environments and source-specific evaluation limits
canonical-for: [pixelflyers-post976-owner-operation]
last-reviewed: 2026-12-16
related-documents: [../research/pixelflyers/post976-recovery-intake.md, cumulative-vehicle-integration-010c.md, workbench-water-lab.md]
---

# PixelFlyers post-976 owner operation

## Shared maps and overlays — 20 December 2026

For a mixed map use [ordinary placement](../architecture/workbench-interoperability.md#mixed-inlet-checkpoint--windows-20-december-2026).
Boating and Flight views share the control shelf. Expand Controls to return
to editing. In Flight & Wind Lab → Flight & atmosphere, change Sky, Clouds &
plumes or Wind field independently. Turning off the visuals preserves physics.
The sky starts on for dedicated flight environments and off for a generic map.


**Pelican save compatibility.** The integrated Pelican uses maritime-v2.
Keep the earlier evaluator alongside any experimental setups containing its older
Pelican. The new evaluator refuses those setups with a definition-change message.
See the [Windows comparison](pixelflyers-post976-atmospheric-recovery-001/README.md#integrated-pelican-check-on-15-december-2026).

**Experimental / Draft / HOLD.** This recovery adds the historical atmospheric
aircraft system to current admitted CyberSand. It is part of the same material
Workbench and physical actor system. Arcadelander and the simpler admitted
flyers remain available; ordinary STRATA use retains its existing default.

## Open a flight

Open **PixelFlyers** in the feature launcher, or open **Flight & Wind Lab** from
the ordinary Workbench's persistent quick actions. The **Commands** search also
contains Flight & Wind Lab. The explicit PixelFlyers entry opens the compact
AEROLAB with Wisp, paused. It does not replace the default aircraft of another
entry point.

In the Lab's **Flight deck**, choose an aircraft, environment and canvas, then
press **Create selected flight world**. This replaces the current World; save
any wanted material snapshot first. **Replace selected aircraft** retains the
environment and installs a fresh aircraft. Close the Lab or choose **Return to
flight**, then press **P** to run. Release held controls after changing windows,
replacing an aircraft or stopping an experiment before pressing them again.

For a first Wisp trial, use short **W** taps and small **A/D** inputs, with **P**
available to pause and inspect. **Flight & atmosphere → Assistance → Hover →
Apply assistance** provides a separately identified assisted comparison; it uses
bounded forces and shares the available propulsion budget. Most fixed-wing
catalogue entries begin with an authored forward launch speed. This initial
condition is not a continuing speed override or proof of a runway takeoff.

**Flight view** collapses the ordinary control shelf and prevents hidden paint
tools from consuming canvas clicks. **Water Lab**, **Flight & Wind Lab**,
**Stop / Cancel**, camera controls and **Controls** remain accessible. Choose
**Workbench view** or restore **Controls** to edit the material World.

## A compact assessment route

The original seventeen authored environments are retained. Start with these
smaller selections; larger historical expeditions are optional and have their
own retained failures.

| Experience | Environment and canvas (width by height) | Initial aircraft | What to inspect |
| --- | --- | --- | --- |
| Calm handling and material work | AEROLAB, 1024 by 1024 | Wisp | Thrust, steering, pause/step, payload tray, material removal and replacement. |
| Wind corridor | CANYON DESCENT, 2048 by 1024 | Kestrel | Relative airflow, controlled descent, ridge clearance and collision response. |
| Unpowered soaring | THERMAL FRONTIER, 4096 by 1024 | Zephyr | The explicit sailplane air launch, propulsion-off glide, authored rising and sinking air. |
| Cargo route | INDUSTRIAL AIRLIFT, 2048 by 1024 | Atlas-Air | Loaded response, release, actual native material deposition and changed mass. |
| Coast and Water | ARCHIPELAGO, 2048 by 1024 | Pelican | Water interaction and wind while the ordinary Water controls remain reachable. |

These are playable assessment selections, not a statement that every route,
landing or destination delivery has passed a current-source witness. AEROLAB
contains finite Water, fire and material apparatus; it is not a giant-ocean
flight performance fixture.

## Controls and instrumentation

| Input | Aircraft action |
| --- | --- |
| W / Up | Thrust, subject to the selected propulsion model and available authority. |
| S / Down | Reverse thrust where the aircraft supports it. |
| A / D | Bounded steering torque. |
| Ctrl | Pump: increased effective loading while held. |
| Space | Unweight while held; Pump plus Unweight restores neutral loading. |
| Shift | Brace. |
| F | Boost. |
| R | Airbrake during flight. The visible Reset selected button remains separate. |
| T | Variable surfaces / flaps. |
| Q / E | Aerodynamic trim. |
| B | Cycle actual ballast. |
| G | Drop a physical ballast body when the rack and capacity permit it. |
| V / C | Dispense / collect supported native material. |
| P | Pause / resume. |
| Middle drag / wheel | Pan / zoom through the ordinary camera controls. |

The heads-up instruments report the selected aircraft's observed speed, vertical
motion and atmospheric response. Altitude is measured above the canvas bottom;
it is not live terrain clearance. **Telemetry** exposes mass, inertia, thrust,
lift, drag, relative airflow, wind and measured processing times. **Experiments**
can record copied observations and export JSON. Reconstructed aircraft end a
recording segment instead of presenting two owners as one continuous flight.

## Weather, structure and payload

Use **Flight & atmosphere** to select force model, assistance, propulsion-off
glide, airbrake, flaps, ballast and trim. Weather is staged: choose a preset,
press **Stage field preset**, adjust density/wind/turbulence, then **Apply staged
atmosphere**. Applying a change waits for the existing acknowledged material and
mechanical boundary. A paused world freezes the shared atmosphere.

The calm reference is available explicitly. Compare it with headwind, tailwind,
vertical wind and gust presets at the same aircraft and configuration. Wind and
local disturbances affect aircraft-relative airflow and physical forces. These
are bounded planar gameplay models. Authored ridge/valley/thermal fields are
approximations; they do not introduce a second global native gas solver. Local
clouds and exhaust visualization are bounded atmospheric proxies. The authored
smoke, dust, steam, powders and Water remain native material identities.

The **Material laboratory** offers wing removal, connection cuts, cargo breach,
structural restoration and explicit progressive impact/environment damage
switches. Damage updates surviving geometry, mass properties and aerodynamic
authority. Impact damage is a bounded game-scale failure model. Removed material
may await a safe transfer; a refused transfer must remain in its owner rather
than disappear. Replace a damaged aircraft to begin an independent fresh trial.

When flying over thin streams, the sky now appears through the gaps in
partially filled Water. The ordinary view uses the same coverage pattern
as the world. Quarter-sample views also fade the last partly filled quarter.
These display choices leave Water quantities and drainage unchanged.
See the [low-flow measurements](../audits/2026-12-16-water-low-flow.md).

## Save, reopen and retire

**Save current flight** records the current material identity snapshot and the
aircraft's geometry, cargo, atmosphere and motion. **Reopen named flight** replaces
the active World and starts paused. Names accept up to 48 letters, numbers,
underscores and hyphens. Saving the same name replaces that named snapshot.

World fractional liquid quantities reset to material defaults on this snapshot
route; flow, pressure, heat and reaction timers restart, and airborne World
parcels are not saved. It is not a complete deterministic replay. Aircraft held
controls do not reopen as latched input. Ordinary **Save start** keeps its existing
authored-start meaning; use the Lab's explicit snapshot controls for this route.

Use ordinary actor removal/replacement or return to the feature launcher to
retire a flight. The existing main-thread mechanical owner and native worker
retain authority. Native gas/liquid architecture, backend versions, material
identities, eight-byte Cell and the 32,768 rectangle limit remain unchanged by
the UI recovery.

## Qualification boundary

Seven canvas sizes obey the current maximum of 8,388,608 cells. The historical
8192 by 2048 proposal is excluded because it exceeds that current admission
limit. No limit is raised merely to make an old test pass.

Historical source qualification is recorded separately in the
[recovery intake](../research/pixelflyers/post976-recovery-intake.md). New source
compilation, original assertions, actual ordinary inputs, images, continuous
gameplay and Windows package custody must be identified by their own candidate
commit and runtime bytes. Hosted graphical results do not establish owner
hardware frame rate, handling preference or physical Windows acceptance.
