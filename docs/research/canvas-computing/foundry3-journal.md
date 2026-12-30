---
title: Logic Foundry III experiment log
status: Current
document-kind: guide
scope: Native experiments on the Windows V3 CPU and production line
canonical-for: [logic-foundry3-journal]
last-reviewed: 2026-12-30
related-documents: [foundry2.md, plant3-journal.md, ram3-journal.md, alu3-journal.md]
---

# Logic Foundry III experiment log

## LF3-J01 · 30 December 2026 UTC · From a receipt to a program counter

Base fd2703ecdcabfed4a81821cdeed3deee8d3acb49 on feat/logic-foundry. Windows x64, Godot 4.7 stable 5b4e0cb0f, Rapier 0.35.2, native DLL SHA-256 2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447. Three workers, full 1856 × 1856 Play, default bridge liquids with Wave Flow. These are development observations. The time of an edge depends on physical layout.

* First assembly. Wire the four ALU pulse pairs around the north side of RAM. Keep the address stable with a pair of PC Seals on the opposite side. A press receipt selects a two-bit next address from the active column. Give the common completion wire the longest path back, so both PC inputs can finish changing before the next read.
* First dispatch reached WR at tick 1608, sent Brine at 1833, saw identity plus wet at 2066. SET0 reached the RAM boundary at 3600. R0 read back one and the ALU recomputed two. PC became one, but no second instruction issued through tick 7500. The crossed horizontal arm at (700,1536) lacked its east neighbour. Bath reached both sides of the completion XOR and cancelled itself. Extending the horizontal run through x715 before installing the crossing restored the independent copy.
* Second assembly. Observed WR at 1608, 7384 and 12804, qualified receipts at 2066, 7840 and 13260. PC passed through one during the final two-bit transition before reaching three at 16256. Settled RAM stayed [2,6,0,0] through 23000. Read decisions only at WR. A changing combinational read bus remains visible.
* Added the 4 × 40 patch contacts below the program. Three radius-two Oil edits changed PC0 to add two and use Oil target 2. The new path wrote two to R0 and three to R2, reached PC3 at 10608 and held through 14000. Both J levels and badge decoding survived the forty crossings. See the separate component journals for the register, press and ALU isolation experiments.

## LF3-J02 · 30 December 2026 UTC · Counting down

Preserved the working first wiring at a0ec175265. Needed a test that could
keep the same address for more than two strokes. Added a 14th contact to
every instruction. At y884 select either Q0 or the ALU zero flag. Fourteen
contacts cost one more ROM row and one long level wire. Reused the two
existing destination fields and the return interlock.

* The eight feedback turns originally ran straight into Synaptech. The
  east flag outputs were trapped inside those turns. Extended the outbound
  arms as eastbound 294, crossed both flags, then converted to 146 near
  the right wall. First trial opened both selected presses in their
  respective runs but returned no RAM pulses. The old vertical arms ended
  one cell short of the new horizontal diodes. Extending each 297 to the
  turn itself restored all four returning edges.
* Native trace on the selector assembly. Default WR 1608, 7388, 13132.
  Press ACK 2070, 8168, 13912. Common completion 3374, 9120, 14864.
  Final address 3 at 16908 and [2,6,0,0] still present at 20500. During
  the final write R0 briefly read 3 before clearing the low bit. A live
  read several hundred ticks after WR can disagree with the issued value.
* Countdown before cabinet decoration. WR 1608, 7352, 13096. LOAD 2
  then SUB 1 twice, with R0 always selected. At 9500 the visible result
  briefly wrapped to 15 as R0 passed through zero during the first
  subtract. WR stayed low. Oil, Oil, Brine receipts at 2388, 8132,
  13562. PC3 at 16912. All 16 data Seals still clear at 22500.
* Default Vulkan, 1600 × 900. The first decorated draft was refused
  because two derived fixture names exceeded 40 characters. Shortened
  the cabinet titles, leaving the shared validator in force. Seven
  paused preview frames then passed. Added pale socket floors and
  AUTO/STEP lenses for the operator view.

## Reproduce the integrated cases

Run from the repository root on Windows x64 with the pinned extension.
The first command deterministically rewrites just the V3 map pair. For
the native cases use a separate 1,200 second budget per case. Group
case names on one command line to run them in sequence.

```powershell
python tools/worlds/logic_foundry3.py
$godot = "C:\Godot47\Godot_v4.7-stable_win64_console.exe"
& $godot --headless --path godot -s res://tests/test_foundry3.gd -- default loop alternate
& $godot --headless --path godot -s res://tests/test_foundry3.gd -- cut open-data stop no-clock
python tools/windows/logic_foundry3_package.py C:\Foundry-III C:\Godot47
```

Use a new destination. The portable build stages the committed revision,
rebuilds all three maps, checks two additional Workbench saves against
the edited discs, then runs the default program in Vulkan. The package
records the revision, map hashes, receipts, screenshot paths and save
identities. Each UI subprocess has a 2,400 second deadline. No engine,
GDExtension, actor controller, scheduler or save format changes.

## LF3-J03 · V2.5 checkpoint and interrupted runs · 30 December 2026 UTC

**V2.5** is [1e06f1cb4f](https://github.com/techrote/cybersand/commit/1e06f1cb4f9da06264cadcd831a579d4ec832517).
The internal key and older title are foundry3 and The Logic Foundry III.
The V2.5 evaluator ZIP SHA-256 was
`4de210e6a3d9292951e6056bf2b90b2da46f1d1ad6ed1dff18e0ae357e5e2902`.
It passed 123 default Vulkan checks on TITAN RTX, plus 53 Alternate and 163
Countdown headless Workbench checks. The default ended at slot 3 with
[2,6,0,0]. The alternate native run ended with [2,0,3,0] and the
countdown with [0,0,0,0]. Each completed through actual press receipts.

The following three scripts were local test additions on that same Play
plane and runtime. Use the headless command above with each script and
no trailing user arguments. The script loop bounds are the tick budgets.
Results are from the retained Windows output, not estimates from the program.

| Script under godot/tests | Observed outcome |
|---|---|
| [test_foundry3_refill.gd](../../../godot/tests/test_foundry3_refill.gd) · three workers | At 6500 both trays were empty. The pending Brine stroke held PC0 and RAM [1,0,0,0]. Replacing only the four missing liquid rectangles gave ACK 6626, completion 7930, LOAD at 11942, Oil ACK 12720 and [1,6,0,0] at 13520 with 74 Brine and 53 Oil cells in the trays. |
| [test_foundry3_step.gd](../../../godot/tests/test_foundry3_step.gd) · two workers | Dry AUTO, two separate STEP edges with 240 dry ticks before the second. WR 3808 and 11608. PC 0 → 1 → 0, RAM [1,6,0,0] at 17800. A single diode at (242,1214) changed the first PC0 row from 228 to 229, left PC1 at 80 and showed 229 again on return. |
| [test_foundry3_product.gd](../../../godot/tests/test_foundry3_product.gd) · two workers | Seventeen socket edits. LOAD 2 into R2, ADD 3 to R3, SUB 1 from R2 and repeat at slot 1 until zero. WR 1608, 7350, 13130, 18870, 24610. Five returns from Oil, Brine, Oil, Oil, Brine. PC3 and [0,0,0,6] at 31000. The 2 × 3 result comes from two additions using the existing four slots. |

Cutting the Brine ACK at (1720,1384) held PC0 at tick 8000. Clearing
AUTO at 2700 instead left PC1, with the same R0 value of 1. HOME then
cleared PC alone and CLR cleared RAM. With STEP initially dry no WR
occurred through 4000. Opening SET0 at (1000,257) changed the third stroke
to Brine, leaving PC1 and [0,6,0,0] at 18600. All three added tests and
both grouped native test runs ended with zero errors.
