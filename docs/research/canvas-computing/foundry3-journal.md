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
