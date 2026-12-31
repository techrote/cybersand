---
title: Deckwalker III Pressure District
status: Current
document-kind: guide
scope: Shared Workbench infiltration, Pressure authoring and private Windows evaluation
canonical-for: [deckwalker-pressure]
last-reviewed: 2026-12-31
related-documents: [pressure-journal.md, deckwalker.md, industry.md, ../systems/actor-usables.md, ../systems/workbench-liquid-equipment.md, ../systems/workbench-actor-composition.md]
---

# Pressure District

The sleepers have lost their transit feed. Your entry point is the central crane deck. Restore three systems in any order, then get the runner into the sealed east hub. Opening the header will change the way back.

## Launch

Extract the whole folder to a writable location on Windows x64. Open **01 Pressure District.cmd**. Wait for the live Structures indicator and press **P**. Open **Log** to review bearings. Use **Nearest** on the flight strip to single out a bearing. Paired cyan lights mark ladder mouths. The drop lips beside them take you down. At Arrival the crane deck connects to both wings. Look up for flyer lanes and the cold stores, down for the pump floor and the transit line.

**02 Workbench** opens the editor. **03 Equipment Lab**, **04 Industry** and **05 Original Annex** retain the earlier starts. Keep **Profile** for your local saves, presets and play log. Each launcher uses Vulkan at 1440 × 900.

### Infiltration

| Station | What works |
|---|---|
| Cold Berths · upper west | Get close to hopper #1 and press **8** to take its single component. The insulated pocket one floor down holds more Synaptech. Use the Salvage auger to collect it through the casing. |
| Cinder Mill · east | Use **I** at switch #2, west of the line. Glass passes through the reclaimer to the finisher. Look for Concrete production. Alternatively, take Concrete from the eastern supply hopper #13 and press **7** at receiver #6. |
| Ballast Wells · lower west | Start the pump with **I** by the east rim, use the Bilge siphon or cut the glass service blank from below. Watch where the Water goes. The job measures the fall in wet probes. |
| Upper relays | The runner or an active flyer can enter each contact. Look for coils in the upper alcoves. Both contacts together bypass Cinder Mill. Each opens a separate shortcut. |
| Transit · lower east | When the bulkhead and header open, the gallery loses its pin. Watch the spill, clear the sill and bring the runner through to the far end. Survive the extraction turn. A dangerous fall must resolve first. You can keep exploring after extraction. |

The Warden guards a berth with Water. The Skipper jumps and lobs Cement. A Seeker can give chase after the first job. Watch for red warning marks. Their ammunition is finite. Terrain, distance and other bodies can get in the way. There is no required kill count or countdown.

### On foot

| Defaults | Action |
|---|---|
| A / D, Space, W / S | Run, jump and climb. Release Space for a shorter jump. Hold toward a ledge and up to mantle. Down + Space drops through a lip. |
| Shift, C, backslash | Roll or slide, brake or glide, switch Arcade and Physical. Original remains in Deckwalker. |
| G while aiming | Grip a loose shard or dropped item. Walk to push or pull, raise light loads with W and brace with Shift. Release G to let go. |
| Mouse, click or M, right click or slash | Aim, use, alternate. Live mission clicks operate the rack. Pause for paint. Free roam retains editor clicks and keyboard use. |
| Rack or comma, N / U | Select a head or cycle. Drop or recover the same mount. |
| I, 7 / 8, R / 0 | Operate a nearby device, supply or take a cell, draw or return Water at the nozzle. Away from it R uses Coal for charge. |
| J / K / H | Place the selected machine on clear support, pack or repair. |
| Backtick | Transfer near the rope rig. Aim at solid scenery and hold Space to cast, X to reel. Release Space to let go. Return close to the runner to transfer back. |

The **Deluge pod** throws Water, the **Mortar sling** lobs Cement and the short **Knuckle driver** spends Metal to shove a rig. The **Seam laser** cuts up to five cells along a 74-cell ray. Actors stop it without taking damage. The **Salvage auger** collects solids and the **Bilge siphon** recovers liquid. The finite pack starts with 108 Water, 84 Cement, 90 Metal and six Coal. Charge recovers at two units per second. A full bin can prevent recovery. Check the strip for stock and refusal.

### Flight

**View** beside the flight counts changes the camera. **Pilot** changes who gets your controls.

* Choose **Watch** for a pad before handing a flight to **Hold** or **Move**. The view stays with that hull while you control Runner. Selecting a pad for orders is independent. Check **Pilot #** before steering or firing. **Follow pilot** tracks each handoff.
* **Flight overview** shows the large chart without the briefing. The square is Runner, triangles are craft, white marks the pilot and blue marks the watched actor. A line and cross mark an order. Amber warns of obstruction or low health, red of a refusal or disabled hull. The faint strokes mark authored lifts and lips. Check the actual terrain for damage. **Log** closes the chart.
* **Fit district** clears the chart and fits the live map. Pick a Watch or Follow pilot to return to flight scale. Free camera, manual zoom and ordinary Workbench camera choices release a pin. Losing the watched hull also releases it.

Select a pad and press **Pilot** to fly its physical hull. **W** lifts, **A/D** turn, **C** levels and **Ctrl** brakes on the small district craft. Midge has **Q/E** Acid and Lava dispensers. Kestrel has side jets and **S** drops Powder. Watch the pilot hint. **Runner** or backtick returns control. The runner stays behind with the same inventory and can still drown or take a hit.

The upper service deck has a **Helix** hauler with 96 Sand. W/S control thrust, A/D rotate and Q/E trim. Use **V** to dispense and **C** to collect. Its cargo and mass stay with the airframe. The Midge and Kestrel dispensers keep the original model rules, independent of the runner's finite materials.

**Lift** holds locally. **Move** takes a point within 192 cells of that flyer. Right click or Escape cancels selection. **Follow** shadows the runner. **Home** aims for the original pad. **Land** sets down here. For a loaded Helix, pick a point in open air. It brakes under a low roof and can try one nearby opening above or below a wall. A blocked destination stays marked. Aim closer on the clear side, use legs around a corner or take direct control. Home uses the same local guidance and can also stall.

The default is three deployed flyers, up to two autopilots and one direct pilot. A third flyer can fly manually. Return with both autopilots occupied and that flyer coasts under gravity, occupying a slot until it settles. Land somewhere safe. Two Midge pads replenish without limit. Needle has three hulls, Kestrel and Helix two each, including the current hull. Normal landings preserve stock. A disabled craft needs ground contact and 60 stable recovery turns after settling. A missing rig needs a restart.

### Recovery and editing

Avoid prolonged immersion, hot materials, sludge, Acid and hard landings. Each job restores health. The runner also recovers one point after nine seconds without damage. At zero health play pauses. **Again** reinstalls the authored district, health, inventory, machinery and roster. A checkpoint restores health only. There is no saved timeline of debris or material flow. **P** returns to paused editing. **Test copy** runs a disposable guest so the editor keeps its start.

## Authoring

In Shared Workbench select Pressure District under Maps or start with your own map. Set up the runner in Deckwalker and enable Industry in Equipment Lab. Use **Rules**, Find → Pressure, or **Ctrl+Shift+Q**. The shortcut opens the prerequisite panel first if needed. Set spawn positions and place additional actors in Scene. Change runner, handling banks, bindings, health, impact threshold or recovery under **Runner + health**. Edit equipment, persistent processors, stock rules and device locations under **Gear + plant**. Apply changes before leaving each panel. In Pressure, Ledge assist also brakes sideways on the first ladder contact at running speed in Arcade and Physical. Original and earlier starts retain their normal response.

1. **Mission** controls free exploration, journal, environmental hazards and healing independently. Choose Creative for unrestricted rack resources or Finite for collected material and charge. Legacy preserves catalogue behaviour. These options do not change the separate pad stocks. Disable encounters and set health to zero for a peaceful sandbox.
2. Enter rectangles in world cells as X, Y, width and height. Jobs to open accepts 1–3. Cache checks a real unload from the assigned hopper within its rectangle. Set hopper to 0 to disable it. Optional collection checks newly stored material anywhere, by material ID (146 for Synaptech). Mill checks a fresh production receipt in its rectangle. The district isolates finisher #5. An optional reserve hopper accepts a supply operation instead. Use 0 to unlink it.
3. Basin needs at least 4 × 4 cells. The owner samples sixteen positions. From the highest observed Water count, require a drop of 1–16 (default eight) and that many formerly wet positions now clear to Air. Debris, rigid masks and a dry start give no credit. This measures coverage. The Water bin and closed pump separately track native integer quantity.
4. West and East accept the runner or directly piloted or automatically guided flyers. Parked, coasting, disabled or lost hulls cannot score. Watching any craft grants no credit. Choose one optional bypass. Left and Right open on their respective contacts. Gate and Spill open after the job requirement. Use distinct zero-based valve indices in Workbench liquid equipment, or −1 to unlink. Both linked outputs must confirm open with no waiting cells on the accepted turn. Exit needs the actual runner, clear of a fatal landing. Avoid placing a required link behind its own lock.
5. **Flyers** enrols up to eight placed, eligible craft. Leave a clear pad and at least nine cells overhead. Airborne accepts 1–8 and Autopilots 0 through the flight limit. Stock accepts 1–99, or 0 for replenishable Midge. The runner keeps the initial pilot lease. Orders, damage and spent hulls are transient.
6. **Encounters** assigns up to six other Afterimage actors. Choose a role and **Arm** its physical loadout and External Policy. Set health (1–200), successful shots (1–32), arrival range (24–384 cells) and prerequisite jobs (0–3). Show signals controls combat markers. Removing the role leaves the rig in Scene. Disable encounters to suspend all roles without editing their bindings.
7. Use **Apply + restart**, **Save start**, then **Test copy**. Done discards unapplied changes. Setup stores the optional version 1 Pressure block, machine plan, starts, valves, structures and editable layers. It excludes encounter progress, live flight leases, fluid motion, spent stock and damage. Removing Pressure leaves the underlying cast and plant. Old documents with no block keep the previous controls.

The green bath west of Arrival starts with 935 Acid cells. Its Chemical Glass inspection pane spans x655–680 and y560–564. The concrete return below can still corrode through a breach. The Enamel Steel tray catches a local spill while separate supports anchor the rim, tray and lower walking level. Breaking additional supports can defeat containment. The loose cable drum near Arrival is intentional. Use **Maps → Pressure District** for this revised stock start. Saved copies keep their own cells and supports, including the earlier liner if saved from that version. Camera pins and order markers are session state.

In Structures, inspect the attached header gallery and its join across the lip of valve 1. Its removal frees that one deck. The crane gallery has a separate pin. Foreground ladder and drop faces define traversal independently of hard support regions. Use the same pattern to tie a local collapse to an editable mechanism. Course can still use ordinary work orders alongside Pressure.

## Qualification

From source use pinned Godot 4.7 and matching LFS libraries with `--path godot --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1440x900 -- --map=pressure --desk --pilot-by-instance --lighting`. The Windows focused matrix is `tools/deckwalker/test.ps1 -Engine <console-executable>`. To stage a private build from committed HEAD use `python tools/deckwalker/package.py <new-directory> <pinned-engine-directory> --pressure`. Add `--evidence <directory>` for source-bound captures and signoff.

The [engineering journal](pressure-journal.md) distinguishes computer-use play from fixture variations. The [actor contract](../systems/workbench-actor-composition.md), [equipment](../systems/actor-usables.md), [liquid devices](../systems/workbench-liquid-equipment.md), [Industry](industry.md) and [Deckwalker](deckwalker.md) retain their own limits. No full simulation rewind, autonomous route planner, measured campaign duration or Ready-only qualification is implied.
