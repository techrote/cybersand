---
title: Signal materials and machine interfaces
status: Current
document-kind: reference
scope: Native ports, time units, state and compatibility on the Foundry source
canonical-for: [logic-foundry-materials]
last-reviewed: 2026-12-29
related-documents: [circuits.md, memory.md, display.md, plant.md]
---

# Signal materials and machine interfaces

**LF-S00 · How to read a signal.** Source at `99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`,
unchanged in this increment. All IDs come from the [native catalogue](../../../native/include/cybersand/material.hpp#L441).
Read the [receiver predicate](../../../native/include/cybersand/material_expansion.hpp#L14)
before joining two families. The native cell fields below are a = state_a and b = state_b.
A neighbour is any of eight cells unless a face is named. N means directly above,
W directly left, S directly below. A north-west diagonal does not drive a W port.
Legacy receivers may have narrower predicates. Source-backed entries describe an
individual stock rule. Measurements refer to [physical test pockets](../../../godot/tests/test_foundry_cells.gd)
and the [timing journal](memory-journal.md).

The [scheduler](../../../native/src/world_rule_prelude.inc#L26) staggers ordinary
lifecycle work every two world ticks, thermal/contact chemistry every four and
slow lifecycle every eight. A pulse duration in service steps is different from a wire delay.
A signal can propagate across many eastbound cells while a vertical line is still settling.
Read the final port. Do not synchronize by counting wire cells.

## LF-S01 · Level receivers and clocks

[Compound rules, lines 116–143](../../../native/src/world_compound_kernels.inc#L116).
All 286–299 are sources when a ≥ 240. Apart from Tick, these rules write
255 for high and zero for low. The fall is recomputed on local updates.
An adjacent Inhibitor Cell can clear even a stored Seal. Remove the inhibitor
before testing the next command. All six gates use the neighbours' live signal
predicate, so a real Spark also qualifies. Neither lighting nor a paint finish qualifies.

| ID | Stock | Port and output | Reproduction or failure mode |
|---|---|---|---|
| 294 | Diode Plate | Copies W. Ignores N and east | An empty cell in a chain stops it. Use this for horizontal isolation |
| 295 | Fork Relay | W AND NOT N | W must be powered to invert N. Low W always wins |
| 296 | Coincidence Gate | W AND N | Both must be live together. Separated arrivals cannot be accumulated |
| 297 | Odd Gate | W XOR N | Two highs cancel. Use with W blank for a down wire. An incidental west branch changes its meaning |
| 298 | Seal Relay | (W OR prior high) AND NOT N | W can disappear. N clears even against W. Drop W before releasing N to stay clear. Witnessed retained for 360 ticks in the pocket |
| 299 | Tick Relay | Low W clears. Held W starts at 255, ticks through 254,253,252, then 24 down to 0 | Only the four high states drive a neighbour. In the test, edges 2,60,118,176,234, width 8 ticks, same cadence on re-enable. The main counter uses slower 222 |

### LF-S02 · Material levels

[Sensor tests in source](../../../native/src/world_compound_kernels.inc#L118)
use the [contact helpers](../../../native/src/world_expansion_kernels.inc#L16).
Except for Root Tap's explicit condition these are presence tests, with no arrival counter.
For an arrival record connect a Seal immediately east. Move the material away to test
whether the upstream level falls while the recorder remains high.

| ID | Stock | Positive / negative control |
|---|---|---|
| 286 | Oil Float | Adjacent Oil 16. Water does not qualify. See the program assay at (852,811) |
| 287 | Brine Probe | Adjacent Brine 24. Fresh Water is the Stockworks control |
| 288 | Frost Stat | Ice or Packed Snow. A cold cell of another material alone cannot trigger it |
| 289 | Steam Bell | Steam immediately S. Leave a bare pocket below the bell before any fins |
| 290 | Glass Counter | Cullet 213 immediately N. Side contact or a glass wall gives no count |
| 291 | Ore Pickup | Alloy Filings 235 immediately N. Sand on the same pan does not qualify |
| 292 | Root Tap | Dock Moss 246 W with b ≥ 128. Water beside the probe alone fails |
| 293 | Flue Stat | Nearby Smoke and workshop heat. Smoke alone fails. Heat includes hot stock, Hearthstone with a ≥ 60, or a burning combustible |

## LF-S03 · Stored history and refractory pulses

| ID | Stock | Actual signal and rearm |
|---|---|---|
| 146 | Synaptech | Positive a. Starts at 4, then b=12 recovery. Can excite diagonally and circulate. Inhibition suppresses the active cell. Keep isolated from parallel paths |
| 147 | Pulse Cell | b ≥ 23. Begins each event at b=24, decrements cooldown, uses one of 24 charges even with no receiver. At zero, consumes Nano Feed into Nano Waste to recharge |
| 148 | Inhibitor Cell | Passive neighbour with no positive output. Each family decides what to suppress or erase. It cannot be a drop-in NOT gate |
| 165 | Memory Mesh | a=4..1 drives a pulse. Sticky b bit 128 prevents replay and keeps adjacent lamps lit. Inhibitor erases locally. Useful for event history, unsuitable for repeated data storage |
| 222 | Delay Cell | Signal starts at a=18. Only 4..1 is live. Then b=40 recovery. Held input repeats. Witnessed first edge 31, interval 118 and width 8 ticks |
| 223 | Pair Cell | Reads west and east triplets, remembers sides in two b nibbles, can share arrival history with peers. Fires 4..1 then counts 60 down through 5. Accepted a 30-tick gap and rejected 170 in the pocket |
| 224 | Moist Cell | Any adjacent liquid, including Oil. One 4-step event per armed contact. Needs absence for 24 slow updates |
| 225 | Thermo Cell | Same rearm for heat, burning stock or a charged Hearthstone |
| 226 | Load Cell | Powder in the upper triplet or a body mask vertically within 24 cells. Glass directly below extends downward body sensing to 160. Same rearm |
| 237 | Latch Relay | Dry pulse in left triplet arms b=1. Later Water **or Brine** gives one pulse and leaves b=2. Dry it and rearm. This is a wet trip, distinct from Seal |
| 249 | Lantern Cap | Pulse for active Dock Moss or Trellis Bud immediately below. Lose contact to rearm |
| 250 | Spark Fuse | Left triplet signal gives one pulse. Spent b persists. Removing the input alone cannot rearm |
| 251 | Float Switch | Adjacent Water or Brine keeps a=4 and b=255 until contact ends. It uses a pulse-range code as a maintained level |
| 252 | Smoke Eye | Smoke in the upper triplet gives one pulse. Lose it to clear the spent mark |

Sources for [excitation and recharge](../../../native/src/material_renaissance_exotic.inc#L308),
[recording](../../../native/src/material_renaissance002_living.inc#L26),
[legacy switches](../../../native/src/world_expansion_kernels.inc#L1026),
[Delay and Pair](../../../native/src/world_expansion_kernels.inc#L1083) and
[arrival detectors](../../../native/src/world_expansion_kernels.inc#L1133).
One Mesh fixture observed a=0, b=128 with the neighbouring lamp still at 100.
A directly connected diode was already dark. An apparent high in the artwork
can therefore be a correct historical reading and an incorrect logic reading.

## LF-S04 · Outputs and finite supplies

[Smart outputs](../../../native/src/world_expansion_kernels.inc#L1171),
[Trip Bolt](../../../native/src/world_expansion_kernels.inc#L1058),
[compound outputs](../../../native/src/world_compound_kernels.inc#L126)
and [thermal and optical rules](../../../native/src/world_expansion_kernels.inc#L109)
have independent contracts.

| ID | Stock | Drive, time, side effect and reset |
|---|---|---|
| 227 | Glow Plug | Live neighbour uses one of 12 ignitions, cooldown b=30. At zero accepts unlit Oil or Coal. Keep away from unintended fuel |
| 228–229 | Shutter Cell and Slat | Closed head begins b=1. Signal or a newly toggled neighbouring head of opposite state toggles it and loads a=30. A held level can cycle. A bare head regrows up to 48 slats through empty cells below. Each prepainted slat starts b=48, allowing longer initial stacks. Unsupported slats retract. Blocked cells can prevent closure |
| 230 | Auger Head | Signal or active neighbouring head starts finite descent. 24 dig charges, Nano Waste on cuts 1, 5, 9, 13, 17 and 21 from full charge. Impassable stock or expenditure leaves Metal |
| 231 | Signal Lamp | Signal or recorded Mesh drives toward 100. Moore neighbours can propagate light with one-unit loss. Unsupported brightness decays one per lifecycle step, with holds near brighter peers. A diode cannot read the lamp. Liquid links can sample a ≥ 48 |
| 232 | Charge Bank | Starts 192. Non-Spark, non-Metal commands or fresh neighbouring discharge can charge adjacent uncharged Metal. Sending costs 48, cooldown 60. Recharge consumes Spark or sufficiently charged Metal at a loss |
| 253 | Trip Bolt | Signal arms a 12-step release. Inhibitor can cancel before conversion. Produces one tagged filing, replacement required |
| 300 | Drop Glass | One signal converts this cell into one Cullet grain. Restore stock before replay |
| 301 | Flood Patch | Water contact plus a signal hardens permanently to Glazed Lining. Brine alone is insufficient |
| 317 | Cable Core | Spark or charged Metal charges it. Other cores propagate with loss 8. A gate alone cannot power it. Wet energized cores become filings |
| 323 | Condenser Fin | Nearby Steam without workshop heat returns its carried Water, or Empty with no carried water. Thermal response is not a logic output |
| 325 | Powered Louvre | Signal drives opening toward 255 in increments up to 24. Adjacent louvres pass drive at loss 2. Closes by up to 8 per service step. Changes light occlusion, not matter passage |
| 327–328 | Sentry Plate / tripped | Hot material, Acid or a nearby tripped plate can convert it permanently. The tripped state drives while a is nonzero |

See [core power](../../../native/src/world_expansion_kernels.inc#L214).
Spark is always live. Metal and Conductive Granules require nonzero b.
Cathodes, optics and other metallic finishes do not acquire the Metal rule by
appearance. See [the plant](plant.md) for narrow glass, salt and metal chutes.

## LF-S05 · Sorting apertures and conversions

The [transfer helper](../../../native/src/world_compound_kernels.inc#L15)
moves a matching grain to the **empty opposite port** on a lifecycle update.
Unchanged materials keep their state and tag. A refused transfer restores
the input. Leave one clear destination immediately beyond the aperture.
Two conversions work directly below the aperture, with no opposite port.
See the [individual rules](../../../native/src/world_compound_kernels.inc#L65).

| ID | Stock | Intake, exit and failure mode |
|---|---|---|
| 270 | Smoke Baffle | Smoke below to Smoke above. Side contact is insufficient |
| 271 | Steam Trap | Converts Steam below in place to its carried Water, or Empty at zero. No free north port required |
| 272 | Salt Screen | Salt above to Salt below. Holds Sand |
| 273 | Cullet Chute | Cullet above to Cullet below. Holds intact Glass |
| 274 | Filings Grate | Alloy Filings above to Alloy Filings below. Holds Sand |
| 275 | Oil Wick | Oil below to Oil above. Requires a free cell above |
| 276 | Ember Screen | Fire below to fresh Smoke above. A blocked north port stops it |
| 277 | Soot Bed | Consumes Smoke below. Increments a by 64 on each of the first three, converts to Coal on the fourth from a fresh bed |

For actual station wiring see [circuits](circuits.md) and [the decoder](display.md).
