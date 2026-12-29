---
title: Logic Foundry integration log
status: Current
document-kind: evidence
scope: Reproducible experiments on the Windows Workbench candidate and failed arrangements
canonical-for: [logic-foundry-worklog]
last-reviewed: 2026-12-29
related-documents: [README.md]
---

# Logic Foundry integration log

All times UTC on 29 December 2026. Branch `feat/logic-foundry` forked from
`99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`. Entries below use local map,
authoring and test changes over that source. Windows x64, Godot 4.7 stable
`5b4e0cb0f`, native DLL SHA-256
`2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`.
Headless measurements are native ticks with Wave Flow and the bridge default liquid policy.
Graphics are Forward+ Vulkan on NVIDIA TITAN RTX. The [guide](README.md) names the replay commands.

## 22:28 · Check the donors

Stockworks already used the right four-layer container and a real signal-triggered glass floor.
Smartlab's lit ranges illustrate isolation. Atlas N30, N31 and N34 add cut, mistimed and second-pulse controls.
Workbench liquid equipment consumes one event per link. Use the native shutter for recurrent motion.
Reviewed the [Sandustry catalogue](https://wiki.hoodedhorse.com/Sandustry/Logic)
for separate switch, button and presence controls and the
[Factorio circuit cookbook](https://wiki.factorio.com/Tutorial:Circuit_network_cookbook)
for the distinction between handling an item and reading inventory.
An Ore Pickup under a full bin reports presence for many ticks. A clock running under that level
cannot give an item count. Keep production, event history and clock counts distinct.

## 22:30 · Use a forward graph

A west-only diode and a north/west XOR can reach east and south.
Leaving the west face empty gives a vertical wire. At an intersection,
compute H XOR V, route V around the north-east and H around the south-west,
then cancel each unwanted input. The mode inverter omits the lower cancellation.
This allows two operands to feed eight carry stages, each with G and P paths.
It does not make the arrival edges simultaneous. A conventional all-gate
oscillator cannot close a loop with these ports.

## 22:33 · Failed readout

First native trial with A=93, B=78. The demo inspector did not supply a state
field outside its admitted area. Used the stored state_a field from
`inspect_pressure_cell` on the diagnostic World. This is a cell observation,
independent of pressure availability. G=76, P=19 by tick 82 but Q was stuck
at zero. Found a lamp over the descending signal at rows 336 and 366.
A separate one-cell wall also isolated the reference brine from its probe.
Split the lamp and brought brine to the face. Always check the material at
the break as well as the voltage.

## 22:34 · First complete byte

One worker, diagnostic native World, 900 ticks. At 10-tick samples observed
A=93 and B=78 by 10, G=76 by 70, P=19 by 90. Q was 139 at 260 and 171 at
270. The complementary lamps read 84 by 310. Without commissioning delays
the first and second lines were high by 380 and 570. Inserted two physical
24-cell Delay lines and Seal permissives so a transient at startup cannot
consume product before the intended low bits have arrived in this layout.
A second direct level per key lets the operator disable dispatch.

## 22:36 · First graphical run

The first Workbench test failed to parse after a local code-page conversion.
Re-encoded as UTF-8. With the 1600 by 900 viewport, actual PAINT readback
at 1802 showed 96 recovered glass grains and zero of the 98 Trip Bolts left.
The upper lamps worked but the high numeral looked like a mirrored E.
Changed to one binary seven-segment face per bit and a separate high bar.
Replaced square inputs with a 13-cell radius-two disc to match the real brush.

## 22:37 · Eight-bit and physical controls

Two workers, nine 850-tick windows, successive live edits without resetting.
Observed 0+0=0, 255+1=0 with carry, 93+78=171, 0-1=255 with borrow,
200-57=143 without borrow, 170 XOR 85=255, 7 XNOR 93=165, 9-9=0
without borrow and a return to 171. Lamp masks and one-hot decode agreed.
With one worker, Q=171 by tick 300. Both startup keys low at 700, high at
800. The first cassette was spent by 800, the bolts by 900, the second
command live by 1000. At 2200 the inspected boiler and leach windows held
949 Steam and 122 Brine cells. These are sampled counts, not throughput guarantees.
