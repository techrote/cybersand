---
title: Pixelboats owner evaluation
status: Current
document-kind: guide
scope: Draft Renaissance candidate controls, physical evaluation route and acceptance boundaries
canonical-for: [pixelboats-owner-evaluation]
last-reviewed: 2026-12-01
related-documents: [../systems/pixelboats.md, ../systems/pixelboats-large-worlds.md, ../systems/pixelboats-flooding-lab.md, workbench-water-lab.md, workbench-actor-composition.md]
---

# Pixelboats Renaissance owner evaluation

**Draft/HOLD pending physical owner evaluation.** This guide describes the
PIXELBOATS-RENAISSANCE-001 integration candidate. Every downloadable candidate must
identify its exact source commit and retain its original automated qualification
receipts. Automated Linux or hosted Windows results do not establish Windows 11,
Ryzen 5 5600X, TITAN RTX, 1920×1080 playfeel acceptance.

## Launch and world selection

Extract the complete Windows ZIP into a new folder with ordinary Windows
extraction. Open **Open Pixelboats.cmd**. The launcher verifies the sealed payload,
prepares a separate runnable copy for Godot's mutable imports and opens Pixelboats
inside the ordinary shared Workbench. No development commands are required.

The cumulative Hydrodynamic Renaissance-003 source adds four expedition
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
complete Workbench controls. Mouse-wheel zoom and the follow button remain available.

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
| Cycle ballast | B |
| Shift ballast trim | Q / E |
| Propulsion impulse | F |
| Release physical payload | G |
| Recover own nearby released payload | Hold H (winch) |
| Deploy / retrieve drogue | C |
| Toggle bilge pump | V |
| Physics Lab | F9 or Boating strip |
| Pause / resume | P |
| Single physical step | Period or Physics Lab |
| Reset selected vessel | R or Boating strip |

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

The default laboratory anchor is a unilateral spring/damper tether to a world
point. Physical mode deploys a real equipment body. Drogue drag depends on its
wet native observation and relative velocity. There are two payloads; released
bodies remain in that vessel's finite physical roster until the roster is replaced
or the world is reset. The experimental H winch can recover the same released payload body within reach;
there is no creation or live refill of replacement payload bodies. The Rescue
Runner alone opts into bounded free-surface planing pressure. In the flooding
lab, valve bit 4 (internal equalization) transfers Water between isolated hull
compartments without changing external Water ownership or total vessel mass.
These features require their own source-matched receipts; prior checkpoints
do not qualify them.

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
History is limited to 900 observed
samples; exports are explicit per session.
Unavailable measurements remain unavailable. Render FPS and cellular semantic
steps per second are separate quantities.

Flooding transfers real native Water into two finite local compartments.
External removal precedes local acceptance; bilge discharge is limited by
available external capacity. Rebuilding actors while retaining a wet vessel's
world is refused until the water is accounted for. Restore world start explicitly
resets both inventories. This is not a damage percentage or trapped-air model.

Ordinary Workbench Save records an authored start. The native CYPS6 checkpoint
additionally preserves Wave state, actuator phase and internal compartment cells.
Live voyages currently require **Wave Flow**. Current and Inertial Water remain
playable but do not support this live-voyage format.
**Save voyage** pauses both owners and writes the live cellular state, compartment
water, current physical transforms and velocities, ballast, trim, equipment and
camera into a checksummed `.cyboat` file. **Open voyage** stages a replacement and
opens it paused. Held manoeuvre controls restart neutral. Deployed tethers and
detached payloads reconstruct from their saved configuration and body poses.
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
