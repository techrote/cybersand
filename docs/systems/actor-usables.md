---
title: Actor usables — 32-item catalogue and physical equipment
status: Current
document-kind: contract
scope: Experimental U01-U32 catalogue, physical equipment and deployed processors; retained sampled equipment compatibility, copied control and native material authority
canonical-for: [actor-usables-catalogue, actor-usable-behaviour, actor-usable-control]
last-reviewed: 2026-12-31
related-documents: [physical-actor-rigs.md, actor-rigs.md, actor-control-prototypes.md, materials-and-rule-kernels.md, ../architecture/data-ownership-and-lifetimes.md, ../reference/interfaces-and-message-contracts.md, ../reference/configuration-reference.md, ../operations/local-build-and-validation.md, ../reference/status-and-roadmap.md, ../audits/2026-10-19-act005-physical-usables.md]
---

# Actor usables — 32-item catalogue and physical equipment

## Current scope

**Current experimental source, USABLE-002 / ACT-005 / #182:** the **32 usables**
from USABLE-001 retain their identities and authored semantics: 12 material
deposition/destruction tools, 10 ballistic payloads and 10 processors. Physical
equipment uses the articulated actor session's command authority. Its aim and
power can differ from locomotion aim and effort, so firing a nozzle does not
silently retarget a thruster, rope or charged leap. The
[dated ACT-005 checkpoint](../audits/2026-10-19-act005-physical-usables.md) owns
implementation progress, actual validation and merge status.

The executable catalogue is
[`usable_catalog.gd`](../../godot/scripts/usable_catalog.gd), bounded gameplay is
owned by [`usable_runtime.gd`](../../godot/scripts/usable_runtime.gd). The physical
owner in [`physical_usable_equipment.gd`](../../godot/scripts/physical_usable_equipment.gd)
manages a real held part, joint aiming, lifecycle and recoil. The worker-owned
[`physical_usable_runtime.gd`](../../godot/scripts/physical_usable_runtime.gd)
reuses the authored effects while resolving source clearance and hits against
actual part occupancy. The simulation worker alone queries or mutates its
cellular World; policies receive copied observations.

The retained sampled actor route still uses
[`usable_session.gd`](../../godot/scripts/usable_session.gd) and its separate
epoch/sequence/lease stream. Its old axis-aligned actor hull and logical device
placement are compatibility behavior; physical equipment does not borrow those
spatial or ownership assumptions. Neither route exposes a Rapier RID or live body
reference to a producer.

## Deckwalker loadout in Shared Workbench

**Current Windows candidate.** Open **Deckwalker** with **Ctrl+Shift+D**.
Under **Loadout**, choose any of U01–U32
from the second picker and add it with **+**. The first picker lists the
heads already in the rack. **First** chooses the initial head, **−** removes
the selection and **Apply + restart** rebuilds the authored start. The
[kit](../../godot/scripts/deckwalker_kit.gd) stores up to six unique catalogue
IDs in order and a power limit of 10–100%. The first ID must agree with the
runner's authored control. An empty rack leaves the mount bare. Existing
setups without the optional Deckwalker extension retain their own controls.

| Default | Action |
|---|---|
| Pointer or right stick | Aim the physical wrist. The small coloured sight shows its actual direction. Mouse painting stays separate. |
| M or right trigger | Hold to repeat a tool, tap for one payload or release a processor for installation. |
| Slash, tap Alt or left trigger | Pulse a tool at 35% power or activate an eligible U16, U17 or U19. |
| Comma or D-pad left | Tap to change heads on the attached chassis. Finish any pending use first. |
| N / U or D-pad down / up | Drop / recover the same body within eight cells of a clear grip. |
| I or D-pad right | Operate the nearest visible valve, drain or nozzle within 14 cells, including a pumped outlet. Alternatively aim an attached, clear muzzle at Metal within 14 cells to place one native Spark beside it for three charge. |

The World owner resolves the target from the accepted pose. It tests a
short line from the host for device access. A closer occluded control
blocks selection of a farther one. A valve request changes the device's
commanded state. The gate can still wait on occupied cells during closure.
The normal native signal rules decide whether a Spark powers anything.
Use the observed target, result and receipt to distinguish these outcomes.

With Breakable running, a fresh Deckwalker start defaults to **Click paints**.
Choose **Click blasts** or **Click cuts** on the Breakable bar to use those
editor gestures. Selecting a PAINT tool or material restores **Click paints**.

The runner's mounted chassis, current charge, cooldown and installed processor
history stay with that actor when switching pilots. Head selection changes
the equipment epoch. A loose or installed chassis cannot be retooled. Step
clear as the processor settles. Support loose feed material so it reaches
the cyan ports and keep amber outlets clear. Observe stock, remaining life
and successful cycles on a placed processor. Other actors retain their own
equipment. Saving the editable start records the initial rack and power.
Restart discards spent charge, payloads, processing and loose poses.

## Industry equipment and supplies

Open **Deckwalker → Author → Equipment** for the selected runner. **Original**
clears the selected head's overrides. Select **Legacy** in Resources to use
the base charge, wear and sink rules below. Existing documents without the
optional Industry block retain those rules. A new Industry start defaults to
**Creative**. Apply rebuilds the start. Save it to keep the definitions,
initial rack, supplies and installations together. Personal presets are local
authoring copies. Play state, including recovered stock, stays in that run.

The [editor](../../godot/scripts/industry_editor.gd) and cellular owner share
[version 1 definitions](../../godot/scripts/industry_heads.gd).
`deckwalker.industry.tools` contains `version`, `mode`, `heads` and `stock`.
Each sparse head row uses a U01–U32 ID. Its name can change while its operation,
mount, history key and recipe retain their identities. A rack has one setting
per base ID. Choose a different preset to compare another tuning of that head.
Unknown fields, invalid materials, non-finite numbers and incompatible
operation settings fail validation before admission.

| Family | Examples of controls and effects |
|---|---|
| All heads | Shared battery cost, cooldown, joint aiming rate, cue flash, pitch and volume. A held tool or launcher can scale its accepted recoil. |
| U01–U12 | Reach, cell limit and operation-specific pattern. Change the fan geometry, bead width, stamp shape or excavation radius. Cutters can replace a selected material. Rust repair consumes one Metal per converted Rust in finite play. |
| U13–U22 | Speed, drop, flight time, direct actor damage and appropriate fuse, impact radius, fragment count, sensor, penetration or rebound controls. A launched payload retains its owner's settings after a switch. |
| U23–U32 | Mounted batch allowance, lifetime, processing interval and applicable sensor radius. Feed, catalyst and clear output checks remain mandatory. A separate anchored installation uses its [machine plan](../../godot/scripts/industry_machine_layout.gd). |

The 36 presets include Loam bed, Trellis pin, Bank moss, Leak stopper,
Clay recovery, Liquid trigger, Pulse witness, Signal trace and Mortar graft.
Try a Trellis Bud directly above Rich or Spent Loam with fresh Water beside
the root. Let Swell Clay settle beside Water. Wet a Lime Mortar joint and let
it dry. Connect a Moist Cell to a Signal Lamp with Synaptech before flooding
the sensor. Depositing these materials starts ordinary
[native rules](materials-and-rule-kernels.md). Support, room, timing and
neighbours determine the result. The preview shows candidate positions for
the primary action at rack power. Original stamps mark the centre and four
diagonals. Cross uses the four axial neighbours instead. Hollow Patch marks
require nearby matching material. The schematic cannot predict a trajectory's
contacts, growth or circuit response.

### Resource rules

| Mode | Account and constraints |
|---|---|
| Creative | No charge spending, ammunition cost, material cost or mounted device wear. Cooldowns, reach, valid contacts, recipe inputs and bounded work still apply. |
| Legacy | 100 shared charge, six charge per simulation second, mounted device wear, free emission. U08–U10 default to Sink. |
| Finite | Independent switches for charge, material supply and device limits. Defaults are 100 initial charge, zero passive recharge, no initial materials and 256 full cell equivalents per bin. U08–U10 default to Collect. |

The Lab reports charge and material spending separately. An unlimited output
can still cost charge. In play a filtered collector shows the actual bin even
when spending is disabled. An unfiltered intake shows Collect or Sink. Hover
the supply label for all live bins and exact Water units.

Set finite battery capacity to 1–100, starting charge to 0–capacity, recharge
to 0–30 per second and each material's starting cells to 0–hold. Hold is a
shared per-material limit of 1–8,192 cells. Leave a source of Coal or enable
recharge if tools can empty the battery. A collection tool also needs enough
charge to work. The [inventory](../../godot/scripts/industry_stock.gd) is
created once for the enrolled physical actor in the worker epoch. A new head,
pilot handoff or repeated configuration cannot refill it. The original
instance, body and last accepted equipment epoch stay bound through suspension,
including a pause with no actor rows. An empty rack still permits local
machine and supply actions.

* **Sink** destroys the eligible cells. **Collect** admits a cell only if its
  supported bin can take the entire quantity. A full or unsupported bin leaves
  that cell in the World. Use a material filter to protect nearby stock.
  The original powder family is unchanged. Select Swell Clay explicitly to
  recover dry grains. The swollen solid stays in place.
* Water uses integer native units. One full cell equals the World's reported
  maximum. Removal accounts for visible quantity plus pressure overfill.
  Emission requires a whole cell. Fractions remain available for transfer.
  All other bins count occupied material slots. Re-emission initializes
  the native state, so temperature, wetness, stored signals and motion do
  not travel with a slot. Used Rich Loam, spent Thirst Moss and grown
  Trellis stem segments cannot be harvested as fresh stock. Damp Sand,
  Dust and Gunpowder stay in place until dry. Their native wetness describes
  powder behaviour and carries no separate liquid quantity.
* With material limits enabled, only accepted deposits and replacements
  spend stock. U18–U21 reserve available whole payload slots at launch.
  Their space stays reserved in the pack. Only actual output is consumed.
  Expiry, missed contact or blocked output releases the remainder. Other
  launchers use one Metal per launch. U17 fragments share that cost.
  U19 and U22 retain the native Fire trigger. Processor recipes count
  authored input and output slots as described below. When material limits
  apply, mounted recipes wait for a whole Water slot before consuming any
  ingredient. A mounted Firewarden has a sealed pulse allowance. Turning
  off device wear can extend its service life, but those pulses still run
  out while material limits apply.

| Default key | Local action while piloting the Industry runner |
|---|---|
| R / 0 | Draw Water from a visible nozzle reservoir / return Water, up to 16 full cells per press including any fraction. A blocked outlet or full bin refuses the transfer and leaves Coal untouched. Away from a nozzle, R spends one Coal for up to 25 charge. |
| 7 / 8 | Load / unload one matching whole cell at a hopper or persistent Firewarden. Machine storage accepts its own configured material list. |
| J / K | Place the selected machine on clear support / pack the intact unit. A packed unit of the chosen kind is reused first. A fresh build spends one Metal per frame cell under material limits. |
| I / H | Operate the targeted machine / repair missing frame cells with Metal. A machine takes priority over the ordinary I interactions in reach. |

The existing equipment command accepts the additional edges `machine_place`,
`machine_recover`, `machine_use`, `machine_repair`, `machine_load`,
`machine_unload`, `refill` and `deposit`, plus an optional `machine_kind`.
Choose one operation per edge. The owner supplies the pose and decides
reachability. Copied `equipment.industry`, `stock` (including `amounts`,
`in_flight` and `water_unit`), `machines`, `wet`, `jam` and `last_receipt`
expose applied settings, quantities, proximity and outcomes. If Tool shock
is enabled, a hard contact can jam firing for up to 1.5 simulated seconds.

## Pressure District combat and encounters

The [Pressure District](../operations/pressure.md) [loadout](../../godot/scripts/pressure_combat.gd) uses six
ordinary Equipment Lab heads on Afterimage. Press **comma** to cycle, **M**
to use and **/** for the short tool pulse. These defaults follow the existing
Deckwalker bindings. The authored battery recharges two units per second.
Each bin holds 384 whole cell equivalents. The initial supplies are 108 Water,
84 Cement, 90 Metal and six Coal. Pilot changes leave the pack on the runner.

| Head | Use in the district |
|---|---|
| U18 Deluge pod | Send Water across a gap, douse a surface or hit a rig for 14 damage. |
| U21 Mortar sling | Lob heavier Cement into open spaces, with 22 damage on a rig hit. |
| U13 Knuckle driver | Spend one Metal on a short kinetic shot. At stock power the 0.23 s expiry limits travel to about 22 cells. A hit deals 36 damage and a bounded physical impulse. |
| U07 Seam laser | Cut up to five cells along a 74-cell ray. Actors and protected walls stop it and take no damage. |
| U08 Salvage auger | Collect supported solids including Synaptech and Concrete. A full bin leaves the cell intact. |
| U10 Bilge siphon | Drain nearby liquid into the corresponding bins. Water keeps its integer quantity. |

With Pressure enabled, U07 and U11 use an occluded utility beam. A selected
filter, an obstruction or the write limit can end the beam early. A replacement
stops at the first repair. The cue shows the actual trace returned by the
worker. A miss cannot spend charge or damage an actor. U18–U21 can release
native material at the incident face of an actor contact. Rig masks remain
protected. Only successful output spends the runner's reserved cargo. These
rules also apply to authored Pressure starts outside the district.

Open **Rules** to edit [encounters](../../godot/scripts/pressure_threat_panel.gd).
Place an Afterimage in Scene, choose that instance and a role, then use **Arm**
to set External Policy and its physical equipment on the draft. Removing a
role leaves the rig in the cast. The runner cannot be assigned a hostile role.
Each of up to six opponents has 1–200 health, 1–32 successful launches,
24–384 cells of arrival range and an optional requirement of up to three completed
jobs. Jobs above the available count leave the role waiting. Arrival uses
distance to the runner or the currently piloted rig. Sight lines and passage
through walls are never guaranteed. Projectiles still meet native obstacles.

* A square marks a Warden holding its ground with Water capsules.
* A ring marks a Skipper that changes range, hops and lobs Cement.
* A chevron marks a Seeker approaching in bursts with chip rounds.

The upper bar shows health and the pale line shows shots left. Red signals
aiming or firing. A grey dash means down or out of shots. **Show signals**
hides these cues and the beam. Defeated rigs remain physical and cannot
restart their policy by losing and regaining the pilot. Committed shots
continue. Their supply counts launches of a standard payload and is separate
from the runner's bins. The runner remains exposed while a flyer is piloted.

The [opponent producer](../../godot/scripts/pressure_threats.gd) uses a
three-tick decision interval and five-tick command leases. The physical
session checks generation and body ownership before reporting impacts.
Optional target proxy ranges cover unmounted vehicles without granting
equipment actions. The material worker samples up to 32 authored probe
points and six cells around the runner, publishing detached values.
Health, ammunition, aim and alert state are transient. Again rebuilds
the authored start.

## F5 and sampled compatibility controls

Open **F5**, select the actor rig as usual, then choose equipment. **Equip only**
changes the current human actor through its admitted equipment action. A physical
item can be changed only while its chassis is held; a dropped or deployed object
must be recovered first. The same chassis and existing shared equipment charge
remain in use when its selected usable changes.

- pointer position supplies equipment aim;
- left mouse is primary activation;
- right mouse is a tool precision pulse or supported early payload activation;
- **N** drops the physical held item and **U** requests nearby pickup; processor
  primary starts physical placement, while sampled processors retain right-click
  logical retrieval;
- equipment power is independent from movement effort;
- tools repeat while held; projectiles and deployments consume a press edge;
- choosing **None** returns the pointer to painting only after the owner publishes
  the unequipped selection and all pointer buttons have been released.

While equipment is selected, ordinary world painting is suppressed. Focus loss,
blocking UI, pause, reset or stale input cancels held equipment input. Already
launched projectiles and deployed devices are owner state, not held input: they
continue after release/cancellation, freeze while simulation is paused and clear
on a fresh actor/World reset. Cancelled physical input retires pending requests
and late receipts without teleporting a released body or erasing actor momentum.
Changing equipment while a trigger is held requires release before rearming.

## U01–U12: material deposition and destruction tools

| Ref / ID | Usable | Primary behaviour |
|---|---|---|
| U01 `sand_scatter` | Sand Scatter | Broad deterministic Sand fan for loose fill and slopes. |
| U02 `water_lance` | Water Lance | Narrow aimed Water line. |
| U03 `cement_extruder` | Cement Extruder | Compact Cement bead, up to five authored slots per pulse. |
| U04 `brick_stamper` | Brick Stamper | Five-position Industrial Brick stamp. |
| U05 `seed_duster` | Seed Duster | Sparse wide Seed fan; native growth remains authoritative. |
| U06 `foam_sprayer` | Foam Sprayer | Broad Foam plume; current Foam is a rising transient gas, not structural sealant. |
| U07 `line_cutter` | Line Cutter | Thin direct excavation path through editable material. |
| U08 `rotary_borer` | Rotary Borer | Small near-contact circular excavation footprint. |
| U09 `powder_vacuum` | Powder Vacuum | Selective sink for declared loose powders. |
| U10 `liquid_drain` | Liquid Drain | Selective local sink for declared liquids. |
| U11 `glass_scorer` | Glass Scorer | Thin cut restricted to supported glass IDs. |
| U12 `acid_wash` | Acid Wash | Deposits Acid into reachable empty slots; later corrosion is native material behaviour. |

The alternate action gives a single tool pulse at 35% selected power. It does not reduce
the fixed stamp/bead pattern itself. Direct edits refuse Wall/composed body
occupancy; the sampled route additionally protects its sampled actor hulls.
Physical source and target checks use individual body IDs, including detached
parts, rather than an aggregate actor rectangle. Emitted materials subsequently follow native
interaction rules; usable code does not duplicate Acid, Fire, Water or growth
chemistry.

The base vacuum and drain are explicit sinks. Industry collection is opt-in
outside finite play.

## U13–U22: ballistic payloads

Projectiles are sparse bounded records with swept cell-space contact, gravity,
lifetime and explicit state transitions. They are separate from the native
pixel-material `Rocket`.

| Ref / ID | Usable | Activation |
|---|---|---|
| U13 `impact_slug` | Impact Slug | First editable contact chips a small footprint. |
| U14 `borer_round` | Borer Round | Up to three editable penetrations, losing speed after each. |
| U15 `ricochet_pellet` | Ricochet Pellet | Up to two damped terrain bounces. |
| U16 `sticky_delay_charge` | Sticky Delay Charge | First contact sticks; 0.55 s simulation-time fuse excavates locally. Right click activates the oldest eligible owned charge early. |
| U17 `timer_airburst` | Timer Airburst | 0.45 s flight fuse splits into five bounded child chip shots. Right click bursts the oldest live owned canister early. |
| U18 `water_capsule` | Water Capsule | Contact releases Water into nearby available cells. |
| U19 `oil_igniter` | Oil Igniter | Contact deposits Oil; 0.35 s later it attempts one Fire pulse. Right click activates the oldest primed owned payload early. |
| U20 `seed_pod` | Seed Pod | Contact disperses Seed locally. |
| U21 `cement_blob` | Cement Blob | Heavy short-range Cement payload. |
| U22 `water_contact_charge` | Water Contact Charge | Contact arms the carrier; nearby Water or Brine triggers one Fire pulse. |

A swept non-owner actor contact publishes a bounded hit receipt containing tick,
owner, target, projectile and usable identity. Physical hits also identify the
target body part. Accepted physical use applies bounded recoil through the
main-thread equipment owner. An Industry runner's shot can carry authored
damage in its hit receipt. Optional game rules own health and damage application.

Fuse time is simulation time and still advances if the movement read budget is
exhausted; position remains at the last verified point. Collision sweep examines
the valid in-bounds segment before discarding an out-of-world endpoint.

Early activation of an eligible committed U16/U17/U19 payload is independent of
new-launch charge, cooldown, power and muzzle clearance. It still requires the
current held equipment identity and an active command lease, and adds no launch
recoil. A zero-power primary use is refused; processor placement rejects it
before releasing the physical chassis.

## U23–U32: fixed functional objects

**Physical placement:** primary releases the existing equipment body. After
supported low-speed settling, the owner fixes that same body at its current
pose and submits a deployment request. Only worker admission enables processing.
The copied object pose belongs to its actor, instance, equipment epoch and stable
body ID. Dropping a chassis alone does not automatically start a processor.

Physical ports follow the body's rotation and lie outside its collider. Their
local x distance is `ceil(half_extents.x + 2)` on the intake/output sides, with
local y offsets `-1` and `+1`; transformed locations round to cell coordinates.
Body occupancy and material conditions are checked under cellular ownership.
The retained sampled route instead requires an empty 5×5 workspace and uses
logical ports `(-2,-1)`, `(-2,+1)`, `(+2,-1)`, `(+2,+1)`.

| Ref / ID | Object | Recipe / response |
|---|---|---|
| U23 `stone_grinder` | Stone Grinder | Stone → Sand |
| U24 `glass_reclaimer` | Glass Reclaimer | base Glass → Sand |
| U25 `brine_splitter` | Brine Splitter | two Brine slots → Water + Salt |
| U26 `glass_kiln` | Glass Kiln | Sand → Molten Glass while Fire or Lava is nearby |
| U27 `steam_condenser` | Steam Condenser | Steam → Water while Ice is nearby |
| U28 `cement_finisher` | Cement Finisher | Cement → Concrete while Water is nearby |
| U29 `sludge_scrubber` | Sludge Scrubber | Toxic Sludge + Water → Water + Dust |
| U30 `metal_reclaimer` | Metal Reclaimer | Rust + Coal → Metal + Smoke |
| U31 `seed_incubator` | Seed Incubator | Seed + Water → Plant |
| U32 `firewarden` | Firewarden | nearby Fire → emit Water; twelve successful pulses |

Ordinary processors have 16 successful batches, a 45-second lifetime and a
0.35-second cadence; deployment costs 18 actor equipment charge. Firewarden has
12 successful pulses. Catalysts are sensed within a 7×7 square and are not
consumed. A complete batch checks every required input, catalyst, output and
owner-side work budget before consuming the recipe. Blocked output leaves inputs
untouched.

Physical **U** pickup requires the owning mount to be close enough with a clear
attachment path. It reuses the existing body and retires that deployment's active
processing authority. A bounded per-actor/per-processor history retains stock,
age, cycles and cooldown across pickup, redeployment and selection changes;
recovering a used device cannot refill it. Exhausted or expired devices remain
inert and visible until physical retirement. Remote right-click retrieval applies only to the sampled
compatibility route. Neither path refunds spent charge. Physical jam/exhaustion
readback and the released body's pose remain observable.

## Action and readback contract

### Physical actions and copied feedback

The physical version-2 `physical_wire_action` envelope carries an optional
`equipment` dictionary. The enclosing run, actor epoch, producer, issued
observation and lease remain authoritative; there is no second physical policy
mailbox with weaker freshness checks.

```gdscript
var command = CyberPhysicalActorSession.make_command(view, sequence, {
    "move": Vector2.RIGHT,
    "equipment": {
        "usable_index": view.equipment.usable_index,
        "instance_id": view.equipment.instance_id,
        "equipment_epoch": view.equipment.equipment_epoch,
        "aim": Vector2(1, -0.2), "power": 0.7,
        "trigger": true, "alternate": false, "drop": false, "attach": false
    }
}, 12)
```

Only the physical owner supplies source positions, mount/body IDs, material
effect requests and lifecycle changes. The helper fills missing equipment
identity from the copied view; raw external packets must carry it. The worker
validates the copied physical frame and request together. One pending request
per actor prevents repeated receipt consumption from applying recoil twice.
Selection/lifecycle transitions advance equipment epochs; cancellation advances
the actor control generation. Old observations cannot restore a retired state.

Copied `observation.equipment` includes identity/usable, owning part and held-body
pose, actual and requested aim, joint limits, clearance, release/pickup readiness,
charge/cooldown, pending/result/refusal state, recoil and bounded processor or
projectile readback. Exact fields and handoff timing belong to
[physical equipment interfaces](../reference/interfaces-and-message-contracts.md#physical-equipment-actions-and-results).

### Retained sampled actions

The sampled worker-facing admission seam remains:

```gdscript
submit_actor_usable_action(
    actor_id: int, epoch: int, sequence: int, observed_tick: int,
    usable_index: int, aim: Vector2, power: float,
    trigger: bool, alternate: bool,
    lease_ticks: int = 12, producer: StringName = &"policy"
) -> bool
```

`usable_index=-1` means no equipment. Aim is finite and normalized; power clamps
to 0–1. A producer must match the actor slot producer. Epoch, strictly increasing
sequence, observed tick and lease checks are independent from movement-action
sequence numbers. Press/release between two owner ticks is latched as one bounded
edge. Several rises before consumption coalesce rather than forming an action FIFO.

Published `actor_usables` contains copied values only:

- epoch/tick/suspension and producer identity;
- admitted sequences and lease remaining;
- equipped indices;
- per-actor charge, cooldown and last result;
- projectile, object, visual-effect and hit-receipt records;
- per-tick read/write/source/sink/refusal counters;
- capacities and the explicit accounting unit.

Earlier publications do not alias mutable runtime dictionaries.

## Bounded work and capacities

These are base budgets. The physical owner scales the collective counters
by the number of admitted eight-actor groups, rounded up. A Deckwalker rack
uses one mounted chassis, so it can run only one installed processor at a time.
Physical equipment receives the committed [Workbench canvas](../../godot/scripts/workbench_canvas_limits.gd)
extent, including a long side up to 8192 cells within the 8,388,608-cell
limit. Canvas size does not increase the budgets below. The sampled
compatibility route retains its 1024 × 1024 bounds.

| Limit | Current value |
|---|---:|
| Actor equipment slots | 8 |
| Committed projectiles | 64 |
| Deployed devices | 16 globally |
| Deployed devices per actor | 4 |
| Short visual effects | 64 |
| Actor-hit receipts per tick | 64 |
| Material reads per usable owner step | 2,048 |
| Material writes per usable owner step | 128 |
| Projectile trace samples | 96 |
| Legacy shared actor equipment charge | 100 |
| Legacy charge regeneration | 6 per simulation second |
| Maximum accepted usable delta | 1/15 second |

Capacity exhaustion refuses/defer work; it does not silently replace another
projectile/device or run an unbounded catch-up queue.

## Ownership, accounting and exclusions

Native C++ remains authoritative for material cells. Usable code executes only on
the serialized simulation owner and calls the same composed material query and
radius-zero material emission boundary used by other bounded owner tools. Native
workers receive no Godot objects, and policy producers receive no World,
projectile/device object or edit-footprint authority.

Recipe accounting is **authored cell slots**. It is not conservation of Water
mass, heat, momentum or chemical stoichiometry. Native ID emission initializes
the native compact state for that material; later phase/reaction behaviour remains
owned by the material engine.

CYSD1 saves do not resume committed equipment state. Actor health belongs to
the optional gameplay rules. General economy, arbitrary object transfer,
learned inference and exact thermodynamics remain outside the equipment owner.

## Validation

Focused source tests are:

```bash
godot --headless --path godot -s res://tests/test_usables.gd
godot --headless --path godot -s res://tests/test_usable_session.gd
godot --headless --path godot -s res://tests/test_actor_usables_integration.gd
godot --headless --path godot -s res://tests/test_physical_usables_runtime.gd
godot --headless --path godot -s res://tests/test_deckwalker_kit.gd
godot --headless --path godot -s res://tests/test_industry_heads.gd
godot --headless --path godot -s res://tests/test_industry_heads_living.gd
godot --headless --path godot -s res://tests/test_industry_stock.gd
godot --headless --path godot -s res://tests/test_industry_stock_lifetime.gd
godot --headless --path godot -s res://tests/test_pressure_combat.gd
godot --headless --path godot -s res://tests/test_pressure_threats.gd -- --pilot-by-instance --desk --lighting
godot --headless --path godot -s res://tests/test_pressure_encounters.gd -- --pilot-by-instance --desk --lighting
godot --headless --path godot -s res://tests/test_deckwalker_equipment_play.gd -- --map=deckwalker --pilot-by-instance --desk --lighting
```

The [build guide](../operations/local-build-and-validation.md#physical-usable-validation)
adds physical equipment, lifecycle, native effects/admission and usable-course
fixtures. The current PR must also pass the existing actor-rig regressions and repository
documentation/provenance gates before merge. The earlier pre-publication local
USABLE-001 run was source-matched to the ACT-002-era tree and is retained only as
historical development evidence; it is not exact-head acceptance for the current
reconstruction.
