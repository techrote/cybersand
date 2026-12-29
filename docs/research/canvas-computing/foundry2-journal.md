---
title: The Logic Foundry II shift journal
status: Current
document-kind: guide
scope: Return signals, native order control and evidence for the separate editable V2 installation
canonical-for: [logic-foundry2-journal]
last-reviewed: 2026-12-29
related-documents: [README.md, press-journal.md, accumulator-journal.md, matrix-journal.md]
---

# The Logic Foundry II shift journal

## LF2-J01 · 2026-12-29 UTC, return wire

The starting point was [V1](README.md) at
`715a66ae7849b21e7b304df7b7c9f1ba2ebefca1`. Keep its cells, launch
path and Brine instructions. V2 has a new map key `foundry2`. This
series uses the V1 Windows x64 DLL, SHA-256
`2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`,
Godot 4.7 stable 5b4e0cb0f, Wave Flow and the default bridge policy.
Times below identify experiments. All tick numbers are simulation time.

**23:19–23:22.** Diodes and the two-input gates route east or south.
[Synaptech 146](../../../native/src/material_renaissance_exotic.inc#L308)
propagates excitation around a corner in the opposite direction. Excitation
4, then refractory 12, are lifecycle counts. To measure the actual pulse,
[drive the southeast end](../../../godot/tests/test_foundry2_return.gd)
from Tick 299 for 380 ticks, remove the input and keep watching 1,520
ticks. The 640 × 256 bench goes 140 cells north and 512 west, ending
in a southbound Odd Gate line. No early returns. Relative to removal,
seven rising edges at 240, 300, 356, 416, 472, 532, 588 on one worker
and 253, 313, 369, 429, 485, 545, 601 after shifting nine cells and
using two workers. All seven highs lasted eight ticks. Position and
worker count changed together. Do not infer a scheduler effect.
Use a single travelling event. A maintained source can excite this
material again.

**23:22–23:28.** The [press bench](press-journal.md) rejected the raw
identity probe as a counter. A fragmented stream can produce fourteen
edges. The first assembled order also never launched. The Brine
reference baffle at (115,836) put a wall between stock and the probe.
Stopped at tick 2,500, moved the wall and used a narrow common helper
for sealed references. Two workers then ran the order, presses and return
through 12,800 ticks. Oil, Brine, Brine, Oil, then silence. That prototype
delayed every read by 22 Delay Cells. The next build spends fourteen on
cold STEP alone, plus eight shared by STEP and repeat. This keeps
the longer cold ALU margin without paying it on every receipt.

**23:29–23:32.** Routed two independent pulse lines under the presses.
A southbound pickup on each feeds the common line. Directly touching
the excitable lines would also send Oil receipts toward the Brine
account. The [PRICE and HEAT registers](accumulator-journal.md) were
added below them, with separate clear sockets. The first Workbench
import refused a fixture name longer than 40 characters. Shortened the
authored name. The actual Oil brush changed the upper B0 operand live
and changed Q0, then erasure reversed it. Restore start replays current
edits. Maps opens the pristine fixture.

## LF2-J02 · Integrated controls and first negatives

**23:33–23:38.** Full Play, two workers. With the first panel, observed
the following edges in [test_foundry2](../../../godot/tests/test_foundry2.gd).

| Signal | Native rising ticks |
| --- | --- |
| Oil command / arrival | 933, 8589 / 1112, 8768 |
| Brine command / arrival | 3245, 5921 / 3426, 6102 |
| HEAT / PRICE | 4450, 7126 / 2466, 5142, 7818, 10122 |
| Return at (50,715) | 2729, 5405, 8081, 10385 |

By tick 11,000 the [matrix](matrix-journal.md) showed four and the
permit was low. At 12,500 all four bytes still held 46, 105, 163, 230.
The Brine-only register held 16, 37. Oil in MIX 1 and LIMIT 1 instead
produced one Brine stroke at 941 and one return at 3101. Cutting a
Diode at (1072,1082) left WAIT high with Oil in the tray and no credit.
Restoring 294 and re-wetting STEP at 3050 produced a fresh return at 5777.
The panel still read zero at 6000. Moved the settled assertion to 6650
instead of mistaking 223 ticks for a display budget.

The first 1600 × 900 Vulkan inspection found an obscured header and two
lit stop/run lamps. Isolating the amber pickup alone failed. A second
capture at tick 652 showed the same error. The RUN lamp itself occupied
the vertical lead at x598. Shortened it to leave the lead clear.
Added individual MIX and LIMIT lamps, moved the title and changed the
starting view to the order deck. The presentation checks now inspect
both control strips and the opposed lamps.
