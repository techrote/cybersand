---
title: Logic Foundry III arithmetic and pulse writeback
status: Current
document-kind: guide
scope: External four-bit ALU, branch flags, qualified dual rails and native observations
canonical-for: [logic-foundry-iii-alu]
last-reviewed: 2026-12-30
related-documents: [circuits.md, materials.md, ram3-journal.md]
---

# Four-bit mill and writeback

The [mill](../../../tools/worlds/foundry3_alu.py#L201) continually combines a RAM
word A with the selected instruction's immediate B. The green Q windows show
the live answer. The four amber stores on the selected [RAM](ram3-journal.md)
row show the last word written there. They can legitimately disagree. If R0
starts at zero, ADD 1 produces one. After the write comes back to R0, ADD 1
now sees one at A. Q becomes two before the program counter changes. Watch
the write lamps to catch which answer actually left the mill.

## LF-V3-A01 · Reuse the mill

Use `alu(m,x,y)` on a version-2 Map. Reserve a clear 608 × 320 rectangle
and a cell of clearance around all edges except connected ports. The stamp
places nonempty Play and Scripted cells. The latter are labels and framing.
No simulation state is supplied. Foundry III places the origin at (768,800).

Coordinates below are local. Bit indices i go from 0 on the left to 3 on
the right. Use Diode Plate 294 to drive east. For a southbound connection
use Odd Gate 297 with an empty west port. Connect inputs immediately outside
the box. Outputs are the last cells **inside** the box.

| Port | Local cell | Use |
|---|---|---|
| A[i] | (60 + 136i, −1) | Held RAM word from north |
| B[i] | (−1, 16 + 8i) | Held immediate from west |
| S, L | (−1,64), (−1,80) | Held opcode, low bit first |
| WR | (−1,236) | Write command from west after data settle |
| C | (607,156) | Addition carry or unsigned A ≥ B in subtraction |
| Q0 | (607,192) | Odd result |
| Z | (607,206) | All four result bits zero |
| Q[i] | (80 + 136i, 319) | Live, unqualified result |
| SET[i] | (112 + 136i, 319) | Eight-tick pulse for a one |
| RESET[i] | (136 + 136i, 319) | Eight-tick pulse for a zero |

Read the mode legend **S then L**. Thus the stencil 10 means integer
opcode one. All results wrap to four bits. Z tests the wrapped answer,
including on carry. Oddness is Q0, independent of the number of lit bits.

| S L | Opcode | Operation | Example | C Q0 Z |
|---|---|---|---|---|
| 0 0 | 0 | ADD | 15 + 1 = 0 | 1 0 1 |
| 1 0 | 1 | SUB | 4 − 7 = 13 | 0 1 0 |
| 1 0 | 1 | SUB | 9 − 9 = 0 | 1 0 1 |
| 0 1 | 2 | XOR | 5 XOR 12 = 9 | 0 1 0 |
| 1 1 | 3 | LDB | A = 9, B = 6 gives 6 | 0 0 0 |

## LF-V3-A02 · Decode, add, compare

The [decoder](../../../tools/worlds/foundry3_alu.py#L23) computes SUB
as S AND NOT L at (20,88) and LOAD as S AND L at (29,96).
The [slices](../../../tools/worlds/foundry3_alu.py#L48) use one full adder
per bit. Set j = 136i. A Fork Relay 295 at (j+68,108) suppresses A in
LOAD. A partial [crossing](circuits.md#lf-c02--the-five-by-five-crossing)
at (j+80,88) XORs B with SUB. SUB also starts the carry. L suppresses
every incoming carry at (j+50,156), then the outgoing flag at (545,156).
Consequently XOR and LDB reuse the arithmetic gates.

```text
A' = A AND NOT LOAD      B' = B XOR SUB
P  = A' XOR B'           G  = A' AND B'
K  = Cin AND NOT L       Q  = P XOR K
Cout = G XOR (P AND K)
```

The two carry terms cannot both be true for settled data. The Coincidence
Gate 296 at (j+95,156) forms P AND K. The Odd Gate at (j+110,156) adds G.
Removing that Odd Gate breaks the carry chain at the selected bit. The
zero rail starts at a sealed Brine Probe 287 at (12,206). A Fork Relay
at (j+95,206) inhibits it for each set bit. See the [native truth
table](../../../native/src/world_compound_kernels.inc#L128).

## LF-V3-A03 · Pulse formation and isolation

The [write window](../../../tools/worlds/foundry3_alu.py#L92) forks the
incoming command. A direct copy enables row 258 until a delayed copy
through two Delay Cells 222 sets Seal Relay 298 at (30,244). This clips a
long hold. An inverted copy resets that Seal on release. A bare [Delay
Cell](../../../native/src/world_expansion_kernels.inc#L1083) can fire
again under a maintained level once its recovery completes.

Qualify each branch **after** the data crossings. At each [write
head](../../../tools/worlds/foundry3_alu.py#L112) with x coordinate h,
tap the command 17 cells to the west. Delay one copy at (h−13,271).
Coincide it with the continuing command at (h−8,280). The last gate
at (h,280) is AND with Q for SET, AND NOT Q for RESET. Only the selected
leg starts its terminal Delay Cell. Sample that cell while state A is
1…4. A larger value is still waiting.

Connect each terminal to an isolated Synaptech 146 wire, either directly
as in the fixture or through a southbound copy and eastbound diode turns as in [Foundry
III](../../../tools/worlds/foundry3_cpu.py#L151). [Synaptech
excitation](../../../native/src/material_renaissance_exotic.inc#L308)
is positive state A. Its [pickup](../../../native/src/material_renaissance_exotic.inc#L25)
includes diagonals. Keep the eight wires separated, including around
turns. In the assembled mill the [strobe](../../../tools/worlds/foundry3_cpu.py#L92)
also gates the selected Q0 or zero flag ahead of the press lines. A later change in Q
does not constitute another press request.

**Timing rule for a new layout.** Let inputs settle, hold them through
the write and keep the RAM address stable until the **last** rail has
arrived and been accepted. The fixture used 440 ticks after editing A,
B or the mode and 72 ticks of WR high followed by at least 268 low.
It also accepted a 260-tick hold followed by 180 low. The return path
and the RAM in a composed map add their own delays. A qualified pulse
on each bit does not make the four-bit transfer atomic.

## LF-V3-A04 · 30 December 2026 work log, UTC

**00:03, geometry.** Moving A to column 60 reserved column 80 for raw Q,
left of every return wire in the first slice. This let the parity branch
drop directly below the mill. Keep the large Q lamp within columns
j+81…j+106. Expanding it across j+112 would replace the SET wire in
Play. The framing and weight stencils can be changed independently on
Scripted.

**00:04, native fixture.** The [bench](../../../tools/worlds/foundry3_alu.py#L221)
adds sealed [radius-two pads](circuits.md#lf-c01--radius-two-switches)
and 32-cell tails to the same stamp. For the unshifted bench origin
(64,64), paint Brine 24 or erase at (124+136i,47) for A. The four B
centres are (48,77), (24,85), (48,93), (24,101). S, L and WR are
(48,125), (24,141), (48,297). The bench file contains Play rectangles,
not a saved Workbench start. The first run passed 24 result and flag
comparisons and 12 commands in 15,840 ticks. Further label refinements
left the bench Play hash unchanged.

**00:06–00:09, expanded native trial.** The [readback
loop](../../../godot/tests/foundry3_alu.gd#L55) checked all eight
terminals and all eight tail tips after every tick. Both placements
passed, 78,644 ticks in total including the repeated core cases.
All 156 settled result and flag comparisons passed. All 16 accepted
commands produced exactly one eight-tick pulse on one rail per bit,
repeated at the corresponding tail. Opposite rails stayed silent.
The raw Q samples stayed correct during writes. No terminal fired
during the 128 [staggered input changes](../../../godot/tests/foundry3_alu.gd#L108)
with WR dry. This samples transitions and placements, without proving
every operand pair or arrival order.

| Origin, workers | First live ticks by rail for 3 + 6, WR held 260 | Same pulses at the 32-cell tips |
|---|---|---|
| (64,64), one | SET0 146, RESET1 151, RESET2 156, SET3 157 | 194, 197, 208, 207 |
| (93,77), two | SET0 139, RESET1 147, RESET2 152, SET3 154 | 189, 195, 199, 197 |

Ticks start at one after painting the WR pad. Position and worker count
changed together. In both runs RESET2 started before SET3 at the
terminals but arrived after it at the tips. Across all accepted commands,
first live ticks ranged from
139 to 160 at the terminals and 188 to 208 at the tips. Do not use
the first arriving bit as a clock for the whole word.

**Cut, reject, repeat.** The [controls](../../../godot/tests/foundry3_alu.gd#L95)
removed one Odd Gate at local (60,66). With A=1 and B=14 in ADD, Q
dropped from 15 to 14. Restoring 297 returned 15. An eight-tick WR
attempt generated no terminal or tail events in either layout.
Two 72-tick commands then wrote 15 twice without changing data.
An eight-tick pulse is suitable for the **output** rails. It is too
short to request a fresh write at this bench input.

## LF-V3-A05 · Reproduce the native check

Windows x64, Python 3.13.16, Godot 4.7.stable.official.5b4e0cb0f,
768 × 448 whole World with Wave Flow and the default liquid policy.
One then two workers. No process timeout. Source checkpoint
`fd2703ecdcabfed4a81821cdeed3deee8d3acb49` plus the local mill and test.
From the source root use a disposable profile and a prepared Godot project.

```powershell
python tools/worlds/foundry3_alu.py
$env:APPDATA = Join-Path $PWD 'build/alu3'
$env:LOCALAPPDATA = $env:APPDATA
& 'C:\Godot_v4.7-stable_win64_console.exe' --headless --path godot --script res://tests/foundry3_alu.gd -- --transitions
```

Omit `--transitions` for the short suite. Successful exit reports
`ALU failures 0`. The check uses native cell readback. Vulkan monitor
brightness, the long return wires and the assembled CPU require
[the separate desktop test](../../../godot/tests/test_workbench_foundry3.gd).

| Expanded trial input | SHA-256 |
|---|---|
| Windows native DLL | `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447` |
| Mill generator | `4f00ed6edca2988eecbb85521e99bcd965626fa9ddaf1f112b64a531ffa34abd` |
| Test | `b60d493b24d34f6b8139de0799915ca90076cbed4ecef6c2e1c21073ab872fb6` |
| Local build/alu3/cells.json | `c48ce712e083805087d1602b2fd01a7e5d7003b85368c9285c0202878a6c205a` |
