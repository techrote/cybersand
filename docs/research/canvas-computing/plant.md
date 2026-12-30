---
title: The Logic Foundry production lines and installable machinery
status: Current
document-kind: guide
scope: Plant ports, active material reactions, service controls, finite stock, liquid equipment and boundaries of actor processors and actuators
canonical-for: [logic-foundry-production]
last-reviewed: 2026-12-29
related-documents: [plant-journal.md, ../../systems/workbench-liquid-equipment.md, ../../systems/actor-usables.md, ../../architecture/mechanical-consumer-adapters.md]
---

# Follow one batch through Recovery

Open **The Logic Foundry** in Workbench. Use Overview while running the entire machine. Pause and zoom in to edit the Play layer. The lower-right bay has three input bits from the arithmetic mill. Pipes and legends on Scripted and Effects identify service runs. The actual sensors, metal, glass, filters, water and vapour all occupy Play.

The [plant builder](../../../tools/worlds/foundry_plant.py) places a 720 × 384 gallery at **(780,458)**. Coordinates on this page are global canvas cells unless marked local. To copy an arrangement into the builder, subtract 780 from x and 458 from y. The two main lines, greenhouse, and Q7 control are recoverable at `7e526015bd6e8cf2abb11d003ce22d869e2ac9ae` over integrated `99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`. The [plant journal](plant-journal.md) gives the actual runtime, positive and negative controls, and limits. No native kernel changed for this installation.

## LF-P01 · Dispatch and one-shot decisions

Use a fresh start per trial, set the operands before running and select ADD. Q0 is the least significant result bit. Other bits may change without affecting these three inputs. The table gives expected functions after signals have settled. Physical keys on the separate test bench exercise the process without the delay of the main sender.

| Example result | Q7 Q1 Q0 | Effect on a fresh installation |
|---|---|---|
| 0 | 0 0 0 | Gravity sorts stock. Neither command spends the glass or releases Water. |
| 1 | 0 0 1 | Start hot recovery. With a valid brine key and ore stock, the glass pulse ultimately admits coolant and produces Steam. |
| 2 | 0 1 0 | Wash Salt, fire the wet seam and open the cistern. Wet moss starts the drain and charges the pipe. |
| 3 | 0 1 1 | Both material trains run. A low Q7 blocks the return nozzle command. |
| 129 | 1 0 1 | Steam can arm the nozzle but the pipe has no initial supply. |
| 171, the default 93 + 78 | 1 1 1 | With Steam present and return water in the pipe, the upper nozzle waters the moss bed. |

These are **level inputs to machinery with memory**. A falling signal cannot put filings back in a Trip Bolt. A fired liquid link stays done. Restore Start reconstitutes the initial materials and clears transient machinery. After first release a stopped sender can coexist with a cycling shutter powered by a product resting on a detector. The separate counter in Memory records commands. A Glass Counter by itself reports presence only.

**Oil extension after the first checkpoint.** The composite also takes the [counter program](memory.md) from (720,770). In `tools/worlds/logic_foundry.py::oil_doser` a direct and a delayed copy meet at (744,776). The qualified command works a shutter at (829,776) alongside a 35 × 17 Oil 16 charge. Oil Float 286 at (852,811) senses nearby Oil in the catch pan. A lit lamp means local presence, not a measured full volume. The standalone plant fixture excludes this separately authored circuit.

`tools/worlds/logic_foundry.py::loom` connects the two west ports. `reflux_control` puts a Coincidence Gate at (1469,675) after the steam latch. The bench in `godot/tests/foundry_plant.gd:33–126` substitutes two Brine keys for the sender and retains the gallery's original Diode Plate at that final location. The standalone hot case therefore measures the unmasked steam path. Its nozzle result must not be attributed to an integrated Q7-low case.

## LF-P02 · Two stocks must agree

1. Q0 leaves the cable at (779,498). Coincidence Gate 296 at (800,498) requires the Brine Probe 287 directly above. The sealed key contains Brine 24 at (791,481), 20 × 16. Replace that interior with fresh Water 3 before Play for the negative control.
2. A horizontal Diode Plate rail activates a row of 96 Drop Glass 300 at (819,499). Each becomes one Cullet 213. The sloping chute receives real falling product. Sand 2 competes for space at the one-cell Cullet Chute 273 on y = 548. Jammed grains can remain upstream.
3. Glass Counter 290 at (867,618) looks **straight up**. A Diode Plate 294 line goes east to Coincidence Gate 296 at (1045,618). The top input comes from Ore Pickup 291 at (1025,598), a second hopper and Filings Grate 274 on y = 540. Odd Gate 297 copies the vertical level when its west port is empty.
4. Both levels activate 98 Trip Bolts 253 starting at (1075,619). Each starts a 12-lifecycle-step release that an adjacent Inhibitor can cancel and yields one tagged Alloy Filings 235 cell. A second grate at y = 659 sorts the new batch. Ore Pickup at (1124,703) supplies the coolant shutter. Clearing one pickup or interrupting its rail changes the downstream machine.

**Try a cut.** With the plant paused before release, use **radius 0** to erase just (919,618). Glass still reaches its sensor and the independent ore hopper still feeds stock through its grate. The bolt rail stays idle. Replace that one cell with a Diode Plate 294 to repair it. A near cut next to a Moore-neighbour actuator can be bridged diagonally, so this service point lies in the middle of a directional wire.

Rebuild from `foundry_plant.py:22–64`. Native truth and provenance are in `native/src/world_compound_kernels.inc:15–26,65–75,116–143` and `native/src/world_expansion_kernels.inc:1058–1066`. The challenged screens pass only the named material from immediately above into a vacant cell immediately below when the lifecycle step is due. Stacking two filter rows blocks that vacancy. This extends the Stockworks matched-head example in `tools/worlds/stockworks.py::release` and its three independent sorters.

## LF-P03 · Real reflux and a vapour-driven shutter

The tank carries 105 × 34 initially full Water cells. The first shutter head at (1301,703) has a 39-cell vertical curtain. A sustained ore level toggles this head repeatedly. Water reaching the 29-cell Hearthstone 204 floor at (1308,792) is heated through a sealed Lava 8 jacket. Hearthstone gains heat in steps of eight near a source and can boil touching Water at or above the 60-unit action threshold. A particular adjacent contact is chosen per update. Boiling has no fixed countdown.

Steam Bell 289 at (1322,675) sees only Steam 22 directly below. Its live level works a second shutter at (1339,676) between the hot side and cooling tower. The 44 slats stop above a fixed partition, leaving a low opening for returning liquid. Steam at a cool Condenser Fin 323 returns its **carried** Water, with zero carried quantity yielding Empty. Dew increases by 64 up to 255 and falls by six on slow steps. Steam alone can also expire. A hot adjacent source interferes with condensation. Do not infer perfect conservation around the boiler from a wet fin.

A Seal Relay 298 at (1467,675) records a Bell contact. The Q7 line joins it two cells east. Read (1499,675) for their conjunction. A nearby Signal Lamp 231 triggers the liquid nozzle link. This means Q7 can permit a previously observed vapour event. It does not have to arrive on the same tick as the first vapour.

Shutter Cell 228 starts with b = 1, hung. A compatible Moore-neighbour signal or a newly moving adjacent head in the opposite state toggles b and starts a 30-lifecycle-step cooldown. A maintained signal retriggers when eligible. A bare closed head can regrow 48 Shutter Slats 229 through empty cells. Each individually painted slat starts at b = 48, so an authored stack can extend farther until its first retraction. Unsupported slats retract. Liquid occupying the gap can delay a closing stroke. Read slat presence through the opening to verify motion. A lamp can stay bright during several transitions.

Rebuild from `foundry_plant.py:66–88`. See `native/include/cybersand/material.hpp:908–911`, `native/src/world_expansion_kernels.inc:109–120,575–610,1197–1227`, `native/src/world_base_kernels.inc:27–56` and `native/include/cybersand/material_expansion.hpp:10–29`. Compare the dry control and second signal in `tools/reaction_atlas/grid_expand.py` N34. Smartlab's `tools/worlds/smartlab.py:51–66` shows related stock and installations. Its service art does not establish motor ownership.

## LF-P04 · Salt assay and permanent joint

Q1 enters at (779,698). A 40-slat curtain at (885,698) admits fresh Water from an 86 × 34 charge. The Salt Screen 272 at y = 704 passes Salt 23 and retains Sand. Dissolution forms Brine 24. A floor probe at (905,798) detects nearby Brine and feeds a Seal at (1023,798). The signal exits at (1499,811). The row of 128 Flood Patches 301 at (1060,812) needs **both** a signal and touching Water to set into Glazed Lining 210. A dry row stays unreacted even if the bus is high.

Cut (825,698) with **radius 0** before starting. Salt still passes the screen. The shutter stays closed and the fresh charge cannot make Brine in the pan. Restore that one Diode Plate to reconnect. An empty cistern and a dry assay are different faults. Follow the probe lamp first, then check valve V1. See `foundry_plant.py:90–111` and `native/src/world_compound_kernels.inc:71,119,127`.

## LF-P05 · A living interlock and a finite water loop

The [equipment owner](../../../godot/scripts/workbench_liquid_equipment.gd) applies a bounded command set between simulation ticks. The installation in `foundry_plant.py:113–135` uses three separate links. The link rectangle must contain a Signal Lamp with a ≥ 48 in each of five samples six ticks apart. Other supported conditions are `wet` (at least three-quarters Water **occupancy**) and `dry` (none). A stable threshold causes **one** action. Lamp afterglow can qualify even after a shorter signal. Dropping Q7 or drying a root is not a stop command after qualification.

| Watched area, each 8 × 3 | What fires | Installation |
|---|---|---|
| (1021,795), brine assay | `valve 0` | V1 in Workbench, 16 × 4 Reinforced Concrete 58 at (1182,537), beneath 4,128 full Water cells |
| (1209,591), wet root | `drain` | 18 × 4 intake at (1227,587), up to two cells per tick, pumped to a pipe with 1,800 cells of capacity |
| (1471,676), Q7 and steam memory | `nozzle` | (1415,507), 90 degrees, speed 2, rate 2, zero starting supply |

The tapped Dock Moss 246 at (1208,590) needs Red Brick or Industrial Brick below and Water next to it. Wetness b rises by 64 toward 255 on slow steps and drops by 32 on loss of supply. Root Tap 292 reads only the live moss on its left at b ≥ 128. A bare water contact is insufficient. Cut the moss before the valve opens to keep that lamp dark. See `native/src/world_expansion_kernels.inc:788–844` and `native/src/world_compound_kernels.inc:124`.

In **Liquid equipment**, V operates the selected valve, G toggles the drain and H toggles the nozzle. The statuses distinguish armed links, an open drain and actual nozzle emissions. Manual commands remain available after the links fire. **Stop all** closes the devices. Unfired links still observe their sensors, so remove their cause if the plant must remain stopped. A restored world reinstalls the authored geometry and supply. It discards current valve state, stock, fired flags and ledgers.

The pump returns only drained Water. A full pipe prevents excess Water removal. The nozzle spends the pipe's native quantity. A dry muzzle in a ballistic World can launch parcels. Without ballistic support the owner places whole Water cells at rest. A flooded muzzle may top up a partial cell or raise the free surface. The [journal](plant-journal.md) distinguishes these observations. For this particular closed return circuit compare `drained_water` with `injected_water + pipe.stock`. Counting visible blue cells gives the wrong unit.

The shared schema permits up to eight non-overlapping valves of at most 64 cells each, one drain of at most 96 cells at 1–32 cells/tick, one nozzle at 1–8 emissions/tick and up to eight links of area at most 64 cells each. Pipe capacity is 1–20,000 full cells. A closing valve can displace a whole cell or book a partial quantity as trim. Read the full [liquid equipment contract](../../systems/workbench-liquid-equipment.md) and `workbench_liquid_equipment.gd:139–192,405–441,467–502,524–602,660–682`. `godot/scripts/workbench_setup.gd:421–494` defines the liquid-lab bottom valve and reservoir-lab multi-tank donors. Those presets may request different Water families.

## LF-P06 · What can be installed, painted or deployed?

**Source-confirmed boundaries.** The Foundry uses paintable stocks and a Setup-v2 equipment block. It does not create an actor chassis or a Rapier motor. The [actor usable catalogue](../../systems/actor-usables.md) separates U01–12 tools, U13–22 payloads and U23–32 deployable objects. The hand-held U10 drain has a separate owner from the saved drain.

| Object | Recipe or condition |
|---|---|
| U23 Stone Grinder | Stone → Sand |
| U24 Glass Reclaimer | Glass → Sand |
| U25 Brine Splitter | Two Brine → Water and Salt |
| U26 Glass Kiln | Sand → Molten Glass with nearby Fire or Lava |
| U27 Steam Condenser | Steam → Water with nearby Ice |
| U28 Cement Finisher | Cement → Concrete with nearby Water |
| U29 Sludge Scrubber | Toxic Sludge and Water → Water and Dust |
| U30 Metal Reclaimer | Rust and Coal → Metal and Smoke |
| U31 Seed Incubator | Seed and Water → Plant |
| U32 Firewarden | Nearby Fire permits one Water output |

The first nine allow up to 16 successful cycles, 0.35-second cooldown and 45-second lifetime. Firewarden has 12 cycles, 0.30 seconds and the same lifetime. A physical drop normally requires support, speed ≤ 3 and angular speed ≤ 0.45 for eight samples. After 360 deployment ticks it can time out. The worker also checks the published body identity, age, capacity, bounds and free ports. The two input ports sit at body-local x = −ceil(half-width + 2), y = ±1, the outputs at positive x. Rotate by the actual pose, translate and round. Catalyst radius is three. A blocked output or missing catalyst waits. Picking up and redeploying cannot silently refill recorded stock.

Check `godot/scripts/usable_catalog.gd:36–69`, `physical_usable_equipment.gd:10–13,311–332`, `physical_usable_runtime.gd:231–338` and `usable_runtime.gd:17,553–608`. The sampled compatibility route has its own spatial contract. No general persistent installable recipe or native material-to-motor binding was found in the reviewed setup and consumer paths.

The [mechanical adapters](../../architecture/mechanical-consumer-adapters.md) plan explicit owner commands. `godot/scripts/mechanical_finite_actuator.gd:62–80,135–212` supports rotary position, velocity, **direct torque**, brake and free, a restricted fixed pivot and a free-pair spring or tension-only tether. The finite impulse is bounded by torque or force and power. `mechanical_consumer_specimen.gd:367–380` uses drive and brake controls for a pair and a boom. This adds direct torque to the seed's list of planner modes. A painted powered louvre affects lighting. It does not issue any of these commands.
