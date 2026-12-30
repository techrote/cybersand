---
title: Receipt driven material control
status: Current
document-kind: guide
scope: Controller coordinates, command timing, conditional reads, delivery feedback and repair boundaries
canonical-for: [logic-foundry2-control]
last-reviewed: 2026-12-29
related-documents: [foundry2.md, foundry2-journal.md, materials.md, memory.md]
---

# Receipt driven material control

## LF2-C01 · The path of an order

These are addresses in the **1536 × 1664 Play plane**. Positive x
points right. Positive y points down. The [assembler](../../../tools/worlds/logic_foundry2.py#L133)
places every gate. No runtime reads the recipe to run the machine.
See the [operating card](foundry2.md) for button centres.

```text
      ACK ─► AUTO ─┐       Q0              LIMIT test
      STEP ────────⊕─► wait ─► AND ─► read ─► AND ─┬─► Tar  ─► Oil head
                                                  └─► Bath ─► Brine head
      ACK ─► short ─┐                                       │
     ZERO ─► long ──⊕─► eight stored stages ─► 9-frame ROM  │
      Oil ─► LOOP ──┘            │                         flow
                                 └─► MIX ─► XOR ─► choice   │
                         B1 AND SWAP ───────┘               │
        PRICE ◄─┬───── common ◄─────── Oil arrival  ◄─ ID AND wet edge
          ACK ◄─┘         └─────────── Bath arrival ◄─ ID AND wet edge
                                            └──► HEAT
```

Here **⊕** is a real Odd Gate, not a queue. Two coincident highs
cancel. Keep STEP separate from AUTO feedback. Keep long resets apart
from short counts. LOOP has its own delayed path from the Oil sensor.
A separate manual release or an externally introduced stream at the
assay can itself cause a receipt. No software pairs requests with IDs.

## LF2-C02 · Assemble an eight-word controller

Use [reader](../../../tools/worlds/foundry2_control.py#L33).
For stage i = 0…7, put u = 112 + 53i and t = u + 32. A short clock
edge travelling east at y755 splits south at u. From stage two onward
the gate (u,788) also requires the previous stage. Its west signal
comes from the previous Seal. Delay 222 at u+5 postpones commitment,
so a single edge cannot ripple through the entire prefix.

A second tap at u+11 inhibits that delayed copy if the command is
still present. A [coincidence test](../../../tools/worlds/foundry_memory.py#L15)
at u+19 accepts the *long* command as a north reset. Seal 298 at
(u+24,788) then stores the stage. Its east neighbour chain feeds
the next stage and its vertical copy at x=t drives the decoder.
Read the stored prefix from the left. Four completions give **11110000**.
Reading the same bits with the left bit at weight one gives mask 15.

| Node | Operation |
| --- | --- |
| (t+19,824), (t+19,836) | Completed AND wet LIMIT inhibits the eastward permission. The final stage always closes (575,836) |
| (t+8,864) | Previous stage AND NOT this stage. The first uses the sealed Brine reference beside (116,864) |
| (t+26,887), (t+26,901) | Selected AND wet MIX, then XOR onto the recipe wire. Only one addressed term should be high |
| (398,639) → (516,700) → (579,901) | RAM B bit 1 AND SWAP, XOR with the recipe. High selects Brine at the **output** of this last gate |
| (214,715), (620,836) | STEP or a permitted return must meet Q0, then the limit permission |
| (634,843) | A short request sets a Seal, then the two delayed cells on its north path reset it |
| (644,915), (688,901) | Complementary Oil and Brine gates. Recheck pulse width before driving (649,925) or (693,911) |
| (920,938), (1256,938) | Stroke enters a physical shutter assembly. See the [press wiring](press-journal.md) |

[Gate orientations](../../../native/src/world_compound_kernels.inc#L116)
matter. Diode 294 reads W. Coincidence 296, Fork 295 and Odd 297 read
W and N. The stored state in 298 holds after removing W unless N wins.
A vertical run of 297 copies N only with W silent. The
[three-XOR crossing](../../../tools/worlds/foundry_logic.py#L21)
decodes each axis from the mixed term and the opposite copy.
It can glitch while an input changes. Read (586,836) for permission
and (580,901) for final fluid. At (580,836) the axes are still mixed.
A lamp cannot be inserted inline as a wire. Place it alongside the
lead, leaving it clear of opposing outputs and their diagonals.

## LF2-C03 · Return and branch

The [feedback wiring](../../../tools/worlds/foundry2_control.py#L141)
sets one WAIT Seal per head, at (1120,1194) or (1456,1194). The local
arrival clears it from above through two Delay Cells. The two receipts
leave on y1082 at x1117 and x1453. Each enters its own strip of
[Synaptech 146](../../../native/src/material_renaissance_exotic.inc#L308).
Turn the strips west on y1256 and y1264. Southbound Odd Gates isolate
their end taps at x705 and x718 from the merged line at y1276.
The common line goes up x36 and east along y696 before it enters
(94,697). Separate pickups feed (39,1316) for PRICE and (769,1316)
for HEAT. The [registered byte recipes](accumulator-journal.md)
provide an arithmetic history independent of the resettable order.

The [conditional return](../../../tools/worlds/foundry2_control.py#L173)
is an extra path from **Oil only**. It comes up x49, turns east to x54, then passes
ten Delay Cells at x56…65 along y737. LOOP enables (68,737). The
pulse joins the manual ZERO input at (80,737). The three-Delay
stretch drives (91,744) and then (94,755). This rewinds the pointer
while retaining the ledger rows. Test with the two-word phrase in
[the operating card](foundry2.md). Treat other combinations of limit,
word position, simultaneous edits and feedback as experimental.

**Failure boundaries.** Both ledgers stop after four writes and
require a separate clear. No multi-address random access, arbitrary
jump, general CPU fetch cycle, guaranteed receiver-ready interlock
or automatic source of replacement substrate is implied. Cutting
an upstream sensor should stall. Cutting a fan-out *after* one
pickup can instead cause different parts of the machine to disagree.
A held detector can remain in its dry-recovery period long after
the visible stream thins. Check the bare gate before trusting a
glowing lamp.
