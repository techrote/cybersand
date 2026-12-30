---
title: Logic Foundry III circuit library
status: Current
document-kind: guide
scope: Program counter, 14-bit instruction, true and false target selection, writeback and badge contacts
canonical-for: [logic-foundry3-control]
last-reviewed: 2026-12-30
related-documents: [foundry3.md, foundry3-journal.md, alu3-journal.md, ram3-journal.md, plant3-journal.md]
---

# Logic Foundry III circuit library

## LF3-C01 · Fetch and decode a physical instruction

The [assembler](../../../tools/worlds/logic_foundry3.py) stamps a 1856 × 1856
version-2 map. It has no runtime role. The PC has two Seal Relays 298,
west SET and north RESET, at (148,246) and (212,246). The low bit is on
the left. Odd Gates 297 with empty west ports carry levels south. Diode
Plates 294 carry them east. A sealed Brine Probe 287 supplies a reference
one. At each column two Coincidence 296 or Fork 295 gates keep that one
only if both PC bits match. A Fork takes west AND NOT north.

```text
        PC[1:0] ── decode ── 0    1    2    3
                            │    │    │    │
       Oil socket × select ─┼────┼────┼────┼── row ── RAM address
                            │    │    │    │          B and S,L
                            │    │    │    │          test and EXEC
                            │    │    │    │          two next addresses
                            ▼    ▼    ▼    ▼
                         40 badge rows ──► 8 × 5
```

See [receive, bits and rom](../../../tools/worlds/foundry3_cpu.py).
For column n take t = 240 + 78n. Its one-hot output is (t,300).
A programmed contact on row y is a radius-two Oil 16 disc at (t+26,y−19),
held against an Oil Float 286 three cells lower. The AND at (t+26,y−8)
takes select from W and the stored contact from N. At (t+26,y) XOR
combines its output with the previous columns. Only one can be selected
at steady state. The little lamp beside the socket is on the switch
side, so an unselected instruction can still be read.

In source order the physical bus rows are 344, 384 for the RAM address,
444, 484, 524, 564 for B, 604, 644 for S and L, 924 for EXEC, 980, 1020,
1060, 1100 for Brine high, Oil high, Brine low, Oil low and finally 884
for the zero-test selector. Each of the four slots holds one
**14-bit instruction**. The generator tuple is
`(address, B, operation, execute, oil_pc, brine_pc, use_zero)`.
Operation 0 adds, 1 subtracts, 2 XORs, 3 loads B. These values encode S
in the low bit and L in the high bit. The [operator table](foundry3.md)
lists the corresponding switch coordinates.

## LF3-C02 · Read, modify and write

Follow [start and foldback](../../../tools/worlds/foundry3_cpu.py).
The STEP Moist Cell 224 creates an edge. The AUTO Oil Float instead
gates a returning pulse. The first widened stroke leaves (610,235).
A long chain of 297s carries it south. A qualified AND with EXEC at
(610,924) inhibits HALT. Delay Cells 222 at y934 and x626 give the
address, selected RAM output, literal and carry chain time to settle.
Another pulse widener drives WR (767,1036). Do not clock the mixed
crossing at (610,924) directly into a shutter.

* [RAM](ram3-journal.md) accepts address levels at (624,372) and
  (624,388). Word n bit i is the Seal at (816+136i,480+80n). The
  multiplexed south bus is (828+136i,783). Feed it straight down into A.
* [ALU](alu3-journal.md) returns Q at (848+136i,1119), carry at (1375,956),
  odd at (1375,992), zero at (1375,1006). A, B and Q are **live** levels.
  WR qualifies one of a pair of pulses per bit. The one/zero pair leaves
  at x880+136i and x904+136i. It travels east through two restored XOR
  crossings before meeting Synaptech 146 at x1401. The outermost track
  carries SET0. Travel around the north face to x756+136i and x780+136i,
  where the RAM stretches each pulse and applies it only to the selected word.
* Keep the same address until the last return has arrived. An observed
  first SET0 reached y352 at 3108 while RESET3 arrived at 2455. During a
  1 → 2 write the displayed bits may momentarily represent 3. A RAM
  write changes the ALU inputs immediately. No observer waits and then
  assigns a result. The next WR has to travel all the way around again.

The arithmetic write and request issue together. A missing receipt
freezes the PC even if the arithmetic was already committed. In particular,
a word is not a certified delivered-mass counter. Foundry II retains its
separate [receipt counter](accumulator-journal.md).

## LF3-C03 · Branch on the selected flag and require the actual press

Odd and zero travel south at x1378 and x1390. At y1156 the mixed crossing
gives odd XOR zero to the selector. At y1162 the selected flag is
`odd XOR (TEST_Z AND (odd XOR zero))`. A high flag opens the Brine
gate at (1414,1172). A low flag opens Oil at (1398,1188). The WR copy
enters each from W. The post-gate qualifier rejects a brief crossing
spike. The Oil leg first runs west along y1203.

Both [presses](plant3-journal.md) use level-controlled pending Seals.
The shutter can wait for a real charge. Only the matched falling stream
and a wet edge send a receipt back. The east outputs at (1351,1384)
and (1735,1384) travel left and widen onto x660 for Oil and x700 for Brine.
These sample the **still selected** four target levels. For each target
bit, the true or inverted level is gated against the corresponding
receipt. The four qualified pulses, top to bottom, are clear high,
set high, clear low and set low. At the north edge these arrive on
x212, 180, 148 and 116 respectively.

The separate completion XOR at (716,1536) starts the longest track.
It comes back at (526,156). With AUTO dry, PC still changes and the
command stops there. A forced second STEP, a forged liquid edge on the
other assay, or changing the ROM while a request is pending can violate
the one-outstanding-order assumption. There is no timeout, queue or
transaction rollback. The best editing point is a quiet stopped
machine or a fresh start. Neither a broken pipe nor an empty hopper can
advance the controller on elapsed time alone.

## LF3-C04 · Badge contacts

The [badge](../../../tools/worlds/foundry3_display.py) reuses the
[folded V2 fanout](../../../tools/worlds/foundry2_display.py).
The four one-hot PC lines descend through 40 rows. Four separate
next-address lines pass through the same rows at x526, 546, 566 and 586.
Leave the south XOR corrections intact. For PC n, pixel column c from
the left and row r from the top, edit **one cell** at

```text
x = 242 + 78*n
y = 1214 + 40*r + 4*(7-c)
n 0..3     c 0..7     r 0..4
```

Radius zero. Diode Plate 294 enables the pixel. Odd Gate 297 cancels
that column's contribution. For the top right of PC1 use **(320,1214)**.
The upper wire of a bundle drives the rightmost output. Lamp 231
centres are (692+26c,1259+40r). Amber on the left reads as a digit.
The green icon is a freely editable legend for that slot. After changing
an opcode the icon keeps its authored shape until you rewire it. In
Countdown the second slot still shows the original arrow. The data
source for frame selection is the PC. Inspect only a settled frame,
since the 40 paths and lamp afterglow have different delays.
