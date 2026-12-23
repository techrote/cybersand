---
title: Visual overhaul, city and annexes
status: Current
document-kind: guide
scope: The Overhang city relay, the rig trials and annexes, the improved authoring tools and how an artist uses them, evidence, design choices and open items on branch claude/cybersand-visual-overhaul
canonical-for: [visual-overhaul, overhang-city, five-tricks, updraft-annex, salvage-yard-annex, finished-picture-preview, clearance-view, suspended-city-joins]
last-reviewed: 2026-12-23
related-documents: [../architecture/machine-art-and-light.md, ../reference/machine-roster-status.md, full-material-pass.md, ../systems/workbench-liquid-equipment.md]
---

# Visual overhaul, city and annexes

Source: branch `claude/cybersand-visual-overhaul`, rooted at `1dc4846f47`. No rig handling,
collider or native source changed.

## What is Overhang and how is it played?

A city hung between two pylons over a drowned turbine hall, 1280 by 1984 cells. Open
**Map · Overhang** from Commands. The Course hands over control as you go.

1. **Gyrocrate** rolls down from the crown: terraces, market street, one hop, the flywheel hall, two long runs, a shaft to the dock.
2. **Rescue** runs the canal. An eye in the power house roof sees the hull and fires a circuit.
3. The circuit lights a lamp. The lamp starts a real pump, and more lamps come on along the road.
4. **Scout** waits while the haul road drains. The flood door lifts when its sill is dry; the rest of the water surges through. The drained water fills the header tank, and the full tank opens the freight gate.
5. **Wisp** leaves the hangar, climbs the windy side and lands on the home pad, which lights the crown sign.

Falls land on lower decks and rejoin the route. The market and the works each have two ways through.

## Is the water really moved?

Yes. The pump is the existing [liquid equipment](../systems/workbench-liquid-equipment.md): its
drain removes booked Water and its nozzle puts the same quantity in the tank. Doors are its
valves. Four links tie them to World state: lamp lit, sill dry, gauge line wet. With the power
house left alone, the road stays flooded and both doors stay shut. **Restore start** after a full
run left no cell different and every device closed.

## Which other maps came with it?

| Map | For |
| --- | --- |
| Five Tricks | Loose Cannon jumps a bus, Trials Rat crosses logs and planks, Afterimage takes ledges, Vector Rush lands on a pad, Barrel Rocket rights itself and lands |
| Updraft | Every flyer: ten PixelFlyers, eight fleet craft, four 4LY drones, fifteen rotor and jet rigs. Three hoops out and home |
| Salvage Yard | Every ground machine. A flat road with a bounce shelf, hook beam and chimney overhead, then a slope with drops, a sand bank and a jump |

Blackwater Nine has new scenery behind its canal. Its Play cells are byte-identical.
Per-machine results are in the [roster status](../reference/machine-roster-status.md).

## What can an artist do now that was hard before?

| Task | Before | Now |
| --- | --- | --- |
| Place a stamp or dab | Tints by material number, and nothing at all for stamps over 4096 cells. Click, look, Undo | While paused, brush, line and Paste on Play show the finished, lit picture before the click |
| Tell a doorway from a painted one | Drive at it | **Clearance** in Commands: green is room for the whole selected machine, amber is too tight. Scenery never counts |
| Pick a material for a wall or sky | Rebuild a map and look | `tools/exemplar_maps/swatch.py` photographs every material and look on one plane under real light |
| Build decks, doors and dips | Draw each by hand | Seven joins in the Material kit: hung deck, deck end, bulkhead, hop step, haul slope, flooded dip, flood door header |
| Make the World work a pump or door | Press a key | `links` in the equipment block |

To use the preview: pause, choose Paint, pick a brush or a kit stamp, and move the pointer. The
switch is under **Transparent paste**. It covers Play only. Other layers keep their tints.

Clearance checks size at the authored upright pose. It does not know slopes, jumps or doors that move.

## What did building the city teach about the machines?

- Scout climbs 28 in 100. A one-cell stair at 37 in 100 stalled it on dry road.
- Gyrocrate takes an 8-cell step on a wound hop with a long level run. Two steps close together stop it.
- A carried tool aims at the mouse. On a machine that rolls over, that props it up and it stops dead. Gyrocrate, Gyrocube and Monowheel are handed over with the existing "no tool" loadout.

## Which design choices were made?

| Choice | Instead of | Why | To reverse |
| --- | --- | --- | --- |
| Machines take lamp colour | Always the same colour | They looked pasted on | Machine art reads no light if `lamps` is off in the shader |
| The far sky takes 32% of a lamp's glow | Full | Signs lit up the sky like a wall | One factor in `material_relief.gdshader` |
| Machine names show only while paused | Always | They covered the art | **Lighting → Names in play** |
| Rolling machines carry no tool in maps | The default tool | It stopped them dead | Actor settings, or `ROLLERS` in `workbench_exemplar_maps.gd` |
| Device outlines hide in play when links work them | Always shown | No debug colours in play | Condition in the equipment panel |

## What was checked?

Windows, TITAN RTX, 2026-12-23, real key presses; the scripts never move a body.

| Check | Result |
| --- | --- |
| Overhang end to end | 9 of 9 course steps, about 160 seconds. Untouched control stays shut. Reset leaves 0 cells different |
| Five Tricks | 5 of 5 |
| Machine pixels, lighting on and off | 0 wrong solid pixels for tank, boat, body, craft; former order fails |
| Warhead Viaduct to Grey Area 51 and back, grade active | Pass, 0 wrong pixels |
| Preview against placed result | 0.00% of changed pixels differ, both renderers; Undo restores |
| Frame time, lit, old and new build | Viaduct, two runs each: median 16.68 and 16.67 ms, 99th percentile 19.6 and 19.6 against 18.5 and 19.8. Blackwater, one run each: 22.0 against 20.7. No measurable cost at 60 Hz; other test runs shared the PC |
| `test_visual_overhaul`, `test_object_appearance`, `test_workbench_clearance` | Pass |

## What is unfinished or slow?

- Boats: handling is left to the owner. Rescue stalls bow-down on a long straight, so the power house sits 560 cells from the dock.
- The scripted Gyrocrate run was stopped once by input that did not register after a pause. It did not repeat with the pointer held steady.
- True preview and Clearance work on Play while paused, not on rear layers.
- Not run: DevRig GTX 1650 Super, the hosted CI matrix, a person's own playtest.
