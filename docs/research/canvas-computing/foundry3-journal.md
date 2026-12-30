---
title: Logic Foundry III experiment log
status: Current
document-kind: research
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
