---
title: Pixelboats owner evaluation
status: Current
document-kind: guide
scope: Draft Renaissance candidate controls, physical evaluation route and acceptance boundaries
canonical-for: [pixelboats-owner-evaluation]
last-reviewed: 2026-12-06
related-documents: [../systems/pixelboats.md, ../systems/pixelboats-large-worlds.md, ../systems/pixelboats-flooding-lab.md, ../systems/pixelboats-water-adapters.md, workbench-water-lab.md, workbench-actor-composition.md]
---

# Pixelboats Renaissance owner evaluation

**Draft/HOLD pending physical owner evaluation.** This guide describes the
PIXELBOATS-MARITIME-RENAISSANCE-004 integration candidate above #940. Every downloadable candidate must
identify its exact source commit and retain its original automated qualification
receipts. Automated Linux or hosted Windows results do not establish Windows 11,
Ryzen 5 5600X, TITAN RTX, 1920×1080 playfeel acceptance.

## Launch and world selection

Extract the complete Windows ZIP into a new folder with ordinary Windows
extraction. Open **Open Pixelboats.cmd**. The launcher verifies the sealed payload,
prepares a separate runnable copy for Godot's mutable imports and opens Pixelboats
inside the ordinary shared Workbench. No development commands are required.
The package's **READ-ME.md** contains this guide. **Open Shared Workbench.cmd**
opens the general authoring workspace through the same verified launcher.

The cumulative Maritime Renaissance candidate retains four expedition
entries for newly sealed evaluators, each starting the ordinary Workbench at
1024 high × 8192 wide with the associated physical vessel. These are fresh
authored starts, not teleports or an assertion of completed route qualification.

| Direct entry | Initial vessel |
|---|---|
| Open Rocky Archipelago.cmd | Coastal Rescue Runner |
| Open Coastal Trench.cmd | Harbour Tug |
| Open Reef Passage.cmd | Shallow Survey Launch |
| Open Water Cargo Route.cmd | Floating Engineering Platform |

Each direct entry uses its own source- and expedition-keyed user-data folder.
Existing saves and the ordinary Open Pixelboats entry remain separate.
Existing recovered session data takes precedence over an authored start.
The new entries are also available through the in-app feature launcher.
Press P after native world admission; no automatic pilot is installed.

Start with the compact Mechanical Basin and Workboat. **World / vessel** exposes
seven canvas presets, including **1024 high × 8192 wide** as a normal selection.
Selecting the principal canvas also selects Long Coast. Compact laboratories do
not initialise the principal world. Press **P** after installation to play.
Boating starts open a compact piloting view; **Authoring tools** restores the
complete Workbench controls. **Water Lab… is always available directly on the boating strip**, including in compact pilot view. Mouse-wheel zoom and the follow button remain available.

### Ocean performance characterisation

Open **Water Lab… → Solvers & scenes** to stage a Water law and native pool size.
Use **Wave tuning → Rounds** to compare one round per tick against two, and
**Transport & spray** to compare ballistic/spray settings. Use the native
readback and both render FPS and completed simulation Hz on the boating strip;
no faster setting is guaranteed. Apply solver / tuning uses the ordinary
retained-world preparation, can reset face momentum/controller state and may
refuse a conversion (including if a vessel owns Water). A refusal does not
silently discard compartments or restart the voyage. Save before experimenting.

**World / vessel… → Water law** selects the law for a new world. **Restart same
scene with selected law…** explicitly confirms a fresh authored experiment at
the current scene, canvas dimensions and primary vessel. It discards live
voyage progress and edits only after confirmation; it is not a live solver swap.

The supported presets, expressed height × width, are 512×512, legacy 512×768,
512×2048, 1024×1024, 1024×2048, 1024×4096 and 1024×8192. General canvas authoring
accepts aligned sides 512–8192 with at most 8,388,608 cells. The selection panel
states approximate workload and storage implications; these are estimates, not
measured owner-hardware performance.

## Controls

| Action | Binding |
|---|---|
| Forward / reverse thrust | W / S or Up / Down |
| Reverse while holding Pump | Ctrl + Down |
| Anticlockwise / clockwise pitch torque | A / D or Left / Right |
| Pump: increase vessel weight while held | Ctrl |
| Unweight: reduce vessel weight while held | Space |
| Brace: bounded rotational damping | Shift |
| Deploy / retrieve anchor | X |
| Cycle solid laboratory ballast | B |
| Shift ballast trim | Q / E |
| Propulsion impulse | F |
| Release physical payload | G |
| Recover own nearby released payload | Hold H (winch) |
| Attach nearest reachable vessel/object, or release current tow | T |
| Reel in / pay out tow cable | Hold Z / Y |
| Deploy / retrieve drogue | C |
| Toggle bilge pump | V |
| Physics Lab | F9 or Boating strip |
| Pause / resume | P |
| Single physical step | Period or Physics Lab |
| Reset selected vessel | R or Boating strip |
| Inspect next / previous actor | Tab / Shift+Tab |

Pump and Unweight together request the configured neutral effective weight (1× by default).
Pump and Unweight settings are absolute targets; the Lab's neutral-gravity setting
persists when held controls are released. These controls do not change inertial
mass or cellular gravity. Ballast and internal Water change mass,
centre of mass and inertia. All rotation is planar pitch. Bilge is separate
from Ctrl Pump.

**Ctrl+S retains Workbench Save start and sends neutral boat input. Use Ctrl+Down
for reverse thrust with Pump.** Ctrl+Z, Ctrl+Y and Ctrl+O also retain their
Workbench shortcut meanings. This preserves the existing authoring controls;
Ctrl+W and Ctrl+Down remain ordinary forward/reverse Pump combinations. Release
all held controls after a focus or ownership change to rearm the pilot.

In a multi-vessel world, **Authoring tools → Instance** chooses the actor inspected
by F9; Tab and Shift+Tab also cycle that selection. Inspection preserves the
current pilot. To repair a casualty while keeping the tug's helm, select the
casualty, open **F9 → Flooding**, apply its controls, then close the Lab with its
window close button. **Pilot / follow boat** and the Lab's **Pilot and close**
button deliberately transfer the pilot to the selected vessel. Select the tug
again before inspecting its own tow line. Release held keys after each change.

The default laboratory anchor is a unilateral spring/damper tether to a world
point. Physical mode deploys a real equipment body. Drogue drag depends on its
wet native observation and relative velocity. There are two payloads; released
bodies remain in that vessel's finite physical roster until the roster is replaced
or the world is reset. The H winch can recover the same released payload body within reach;
there is no creation or live refill of replacement payload bodies. New maritime
expeditions explicitly select hull-dependent maritime hydrodynamics; existing
starts and voyages preserve their selected force model. In the flooding
lab, valve bit 4 (internal equalization) transfers Water between isolated hull
compartments without changing external Water ownership or total vessel mass.
These features require their own source-matched receipts; prior checkpoints
do not qualify them.

**F9 → Vessel → Finite propeller power** enables the bounded shaft-power model;
set **Shaft rating / native power**, then **Apply vessel parameters**. Maritime
starts already carry a rating. The rating limits the propeller's work using its
actual Water-relative motion and wetness, while A/D pitch torque remains a
separate actuator. It is a power limit, not a fuel gauge. Existing voyages retain
their configured force law. **Measurements** exposes wetness, available shaft
power and the power-limited thrust fraction for comparisons.

## Recommended maritime operations

For an immediate equipment session, use **World / vessel**, select the desired
expedition and a compact 512-high canvas, then **Create selected world**. The
four direct Windows entries retain the complete 1024-high × 8192-wide voyages.
All obstacles, casualty vessels and cargo use the same editable native World.
The operation hint gives the actual casualty or salvage position in cell units.

| Expedition | Equipment and practical route |
|---|---|
| Cargo Route | Approach the unpowered barge slowly. T casts a cable to a reachable fitting; the Lab's **Tow and salvage** page selects a particular target. Take up slack with Z, then tow gently. Two submerged cargo bodies can also be retrieved and delivered to the receiving cradle. |
| Rocky Archipelago | Find the breached Survey Launch. Its internal Water comes from the surrounding sea after Play. Establish a tow, inspect tension, and move it toward sheltered water. Select the casualty to inspect its damaged compartment and operate its bilge; a still-open submerged breach can refill it. |
| Reef Passage | The damaged Skiff rests over a real shallow shelf. Pumping, load reduction and a tow act together. Excessive pull can break the line or pitch the tug; grounding does not complete a rescue automatically. |
| Coastal Trench | The starting Tug carries solid loading chosen to make Water ballast useful. Open **F9 → Flooding** and meter Water into its tanks. Set a target vertical position or choose **Hold current depth**. Explore the flooded works and cast to an original cargo body. **Emergency empty and ascend** requests real tank discharge. |

The tow line connects actual local fittings and transmits equal-and-opposite
forces and moments. It is slack until stretched; force limits and breakaway
remain active. The HUD shows state, load and length. Release Z/Y to stop the
winch. Switching selection, pausing or reopening releases held winch input;
it does not silently detach a saved cable. A cable does not teleport or respawn
the target. Foreign cargo remains in its original physical roster while towed;
H can secure only your own released payloads back into their original cradles.

For the submerged Cargo Route barrels, approach with the **bow** nearest the
load, select that original body under **Tow and salvage**, and attach when it
is within casting range. Winch it clear of the seabed, carry it above the
receiving cradle's side wall, then release the cable and let it settle. A load
held directly beneath the stern can obstruct the propeller's actual Water
contact. The propulsion warning and Lab wetness reading distinguish that
condition from reaching the configured shaft-power limit. Pay out and reposition
the vessel when the load blocks the propeller.

**F9 → Flooding** separates solid ballast from Water tanks. Target fill is a
fraction from 0 to 1; -1 leaves manual valves and bilge in control. Tank trim
changes the fore/aft allocation. The tank rate limits actual transfer per
semantic second. The two compartments are also the ballast tanks, so damage
and intentional filling consume the same finite capacity. A submerged breach
bypasses the valve. Closing a damaged seal in the Lab represents an explicit
repair intervention; impacts can damage it again while impact damage is enabled.

Target vertical position uses the World's downward-positive y coordinate;
it is not metres below the instantaneous wave surface. The depth controller
changes Water loading only. Check the measured position, tank quantity, ballast
and buoyancy while descending. A blocked outlet, damage, grounded hull or
insufficient reserve buoyancy can prevent ascent. Ordinary bilge and emergency
emptying retain Water if the external solver cannot accept it.

**Level trim with tank pump** redistributes existing Water between the two
tanks from measured pitch and pitch rate. It shares the finite pump capacity
with depth control. New Coastal Trench starts position their solid ballast
from the hull's displacement geometry and enable this trim control. You can
disable it to operate the tank trim manually. Empty tanks, an open equalizer
or damage can leave it without enough authority to hold attitude.

Sustained underwater navigation remains experimental. The Tug and Survey each
pass the same finite-basin navigation, ascent and emergency-emptying criteria.
A separate ordinary Workbench witness completes descent, underwater travel,
ascent and emergency recovery in the compact authored Coastal Trench while
retaining its original cargo and exact Water inventory. These results apply to
the tested loading and route; they do not establish a complete underwater
crossing of the 8192-wide expedition. Keep a recoverable voyage save before an
extended dive. Unedited Lab fields retain their exact live values even when a
control displays fewer decimal places.

An original vessel enables the additional machinery through **Enable Water
ballast and damage controls**. Simply opening or applying unchanged Lab values
preserves its original configuration. New maritime starts already enable the
extended machinery. Every accepted change remains bounded by the real vessel's
mass, geometry and native ownership limits.

## Physical evaluation route

| Test | Procedure and expected distinction |
|---|---|
| A — Core feel | Settle the Workboat in calm Water. Thrust, reverse, pitch and coast. Assess acceleration, contact response, camera and crispness. |
| B — Weight controls | Hold Ctrl and Space separately and together. Observe immersion and acceleration; attempt Unweight emergence followed by Pump re-entry. |
| C — Constraints | Deploy at rest and while moving. Apply thrust, Kick, Pump and Unweight; inspect load and controlled breakage in the Lab. |
| D — Ballast and trim | Cycle B, then Q/E. Compare draft, equilibrium pitch and acceleration with actual mass instrumentation. |
| E — Equipment | Brace during rotation, Kick with its cooldown, release both payloads, deploy/retrieve the drogue and reverse through tether slack. |
| F — Flooding | Open one valve, then both. Observe owned cellular quantity, mass and asymmetric COM. Close valves and run bilge recovery. |
| G — Rough water | Select Wave Lab or a rough Long Coast region. Combine weight controls, thrust, constraints and ballast without hiding difficult combinations. |
| H — Long Coast | Select 1024×8192 and traverse to the distant harbour. Watch region transitions, route progress, throughput and stalls. |
| I — Authoring | Paint Water and terrain, including near the far edge. Pilot through the altered environment. |
| J — Persistence | Save a live voyage after painting, flooding, changing trim and releasing equipment. Close the application, reopen the `.cyboat` file, then Play. Compare Water, hull mass, payload count, anchor/drogue state and navigation progress. |
| K — Physics Lab | Apply bounded parameters, step, run presets, inspect measurements and export a session CSV. Verify correspondence with actual motion. |

Long Coast uses ten landmarks, a continuous surface journey, varied depths,
constructed passages and existing Workbench apparatus. The route strip records
landmark proximity without regenerating a full-world image. Alternative vessel
profiles change mass, hull scale, thrust, torque and ballast capacity.

## Lab and ownership semantics

Physics Lab parameters are validated before acceptance and take effect at the
next physical step. The same runtime handles normal play and experiment schedules.
Normal, half and quarter speed request 60, 30 and 15 physical callbacks per
wall-clock second; each physical integration step remains 1/60 simulation second.
The Lab exposes neutral weight, Pump, Unweight, hull angular damping and anchor
attachment offsets independently. Wave strength, period and current are available
under **World / vessel → Sea conditions**. Actual throughput can be lower under load.
During an experiment the recorder samples each completed physical step,
independently of the slower panel refresh. History retains the latest 900
samples; exports are explicit per session. Alongside motion, loads, buoyancy,
shaft work and tank state, the CSV retains the accepted native tick and the
external, internally owned and combined Water quantities. Run the same preset
on a fresh world when comparing hulls or loading; resetting equipment alone
does not restore the surrounding Water or a damaged vessel.
Unavailable measurements remain unavailable. Render FPS and cellular semantic
steps per second are separate quantities.
The lift and resistance plots describe the selected main hull. Attached payload,
anchor and drogue bodies have their own actual Water forces, and another vessel
or cargo body can add contact load. Compare those loads before interpreting a
difference between propeller thrust and the hull-only resistance reading.

Flooding transfers real native Water into two finite local compartments.
External removal precedes local acceptance; bilge discharge is limited by
available external capacity. Rebuilding actors while retaining a wet vessel's
world is refused until the water is accounted for. Restore world start explicitly
resets both inventories. Impact damage is a persistent opening at a completed
physical contact. It does not fracture the collision hull or simulate compressed
trapped air. Internal cell relaxation approximates a free surface; it does not
resolve liquid slosh velocity or exact fluid momentum.

Ordinary Workbench Save records an authored start. The native CYPS6 checkpoint
additionally preserves Wave state, actuator phase and internal compartment cells.
Live voyages support **Wave Flow** and explicitly selected maritime
**PressureFlow** and **PF bulk** profiles through separate versioned formats.
Current and Inertial remain playable comparisons without application voyages.
**PF bulk (experimental)** is a separate comparison in **World / vessel**. It
transports coherent Water columns and falling bodies of Water using pressure
heads and a retained downward carrier. It supports the same conservative vessel
tanks and physical hydrodynamic consumer; it does not use the Wave travelling
driver. Select it before creating a fresh authored world. Its pressure-voyage-v1
envelope preserves real host masks alongside its strict CYPS8 native identity;
ordinary PF uses CYPS4. They cannot silently change into Wave or each other.
**Save voyage** pauses both owners and writes the live cellular state, compartment
water, current physical transforms and velocities, ballast, trim, equipment and
camera into a checksummed `.cyboat` file. **Open voyage** stages a replacement and
opens it paused. Held manoeuvre controls restart neutral. Deployed tethers and
detached payloads reconstruct from their saved configuration and body poses.
The voyage chooser starts in **Documents** when that folder exists, otherwise
in the application's persistent user-data folder. It remembers your chosen
directory for the current session and preserves custom filenames. Keep voyages
in a persistent folder: the portable launcher removes its temporary application
copy after a clean exit. Reopen a retained `.cyboat` through the Boating strip's
**Open voyage**.
Experiment CSV exports use the persistent user-data folder automatically; the
Lab reports the full exported path.
Version 2 also retains damage, tank settings and cross-vessel tow endpoints.
Known original Wave version-1 voyages migrate explicitly without changing their
native World bytes, body state or compartment cells. Unknown versions and
inconsistent loading are refused before owner replacement. Reopened voyages
start paused, with held controls neutral.
Rapier solver warm-start caches are rebuilt, so bit-identical future rigid-body
trajectories are not promised. The complete fresh-process receipt remains a
required release gate; a native codec test alone does not establish this workflow.

## Import a historical Pixelboats authored start

In **Authoring tools → Paint Editor**, enter the old authored-start name and
choose **Import Pixelboats v1 start**. This accepts the exact published PR #814
boat definition, validates the current five-body geometry and capacity, and
selects an unused `<name>-renaissance` name. Inspect the result, then choose
**Save start**. The original file remains unchanged. Ordinary Load keeps its
strict identity checks. This action imports authored starting conditions;
live voyage capsules and unknown definition hashes are refused.

## Automated qualification scope

The complete source matrix requires an actual end-to-end Long Coast journey
through the ordinary native/Rapier owners, driven by normal keyboard input in
headless execution. A separate mandatory graphical test pilots the principal
world, captures ten rendered landmark views, checks native material against the
presented image, continues simulation with the camera far from the vessel and
verifies teardown. This separates a long mechanical journey from hosted software
rendering. It does not qualify a complete graphical journey on the owner's GPU.

The sealed Windows package can be built only after the complete Windows source
matrix passes. Independent extraction reruns the application, controls, mechanics,
graphical principal-world and separate-process voyage tests plus every inherited
Workbench regression. It skips only the repeated all-canvas native campaign and
full physical coast journey on identical sealed source/runtime bytes; those
remain mandatory before packaging. Reports label these scopes explicitly and
retain the upstream full qualification identity.

## Evidence, diagnostics and acceptance

Retain the exact package commit, qualification JSON, original process logs and
extraction receipt. Owner logs are under the launcher's reported local application
data path, in a commit-specific CyberSand-Pixelboats directory. The launcher reports
verification or dependency failures before opening the application.

For a defect, record world dimensions, environment, vessel, Lab values, held
controls, whether the app was paused, reproduction steps and the relevant log.
Include a short screen recording for mechanical feel, camera or rendering issues.
Do not interpret headless throughput as a measurement of the TITAN RTX renderer.

The integration PR stays Draft/HOLD. No automatic mainline merge is authorized.
Material failures in traversal, conservation, persistence, lifecycle or packaging
block acceptance even when smaller unit tests pass.
