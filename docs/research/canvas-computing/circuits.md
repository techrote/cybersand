---
title: Logic Foundry circuit library
status: Current
document-kind: guide
scope: Layered layout, crossing, ripple arithmetic, binary displays and sequenced dispensing
canonical-for: [logic-foundry-circuits]
last-reviewed: 2026-12-29
related-documents: [materials.md, memory.md, display.md, plant.md]
---

# Logic Foundry circuit library

Coordinates are Play cells in a 1536 × 896 Workbench start. X grows east,
Y south. [The generator](../../../tools/worlds/logic_foundry.py) draws
materials once. The executable circuit is the resulting 24-bit placement
plane with a 16-bit identity and an 8-bit finish per cell. No saved
charge, processor script, opcode callback or injected state is required.
Use [the stock table](materials.md) for port rules. The calculator,
decoder and memory use the same logic as the factory.

## LF-C01 · Radius-two switches

Use [pad](../../../tools/worlds/foundry_logic.py#L40) with probe origin
(x,y). Put a sealed 9 × 9 housing at (x−4,y−7). Its 13-cell socket
is the integer disc of radius two about (x,y−3). Fill with Brine 24,
or empty it. The probe row at y is five cells wide. Exit from the **middle**
of the row. The centre's immediate north neighbour is the bottom tip of
the disc. A corner pickup will miss it. South one Odd Gate copies a
level. Route east from the central probe for a horizontal bus.

**Workbench operation** · Pause, choose Paint on Play, Brine 24 and Brush
radius 2. Zoom until the pointer coordinate matches. Use the left button
to set and the right button to erase. Restore the entire disc if a sliver
remains. Inspect the probe or adjacent lamp after resuming. Shift-wheel
permits finer zoom. Switch to **radius 0** for single-cell cuts, program
patches and repairs. See [the real gesture test](../../../godot/tests/test_foundry_controls.gd).

## LF-C02 · The five-by-five crossing

[Three XORs](../../../tools/worlds/foundry_logic.py#L25) transmit two
independent settled levels. Stamp east diodes and south Odd Gates first.
D = 294, X = 297, dot = empty. Extend each arm through the centre of
its face. Leave west ports of descending copies clear.

```text
      V
      v
    ..XDD
    ..X.X
H > DDXDX > H
    X.X..
    XDX..
      v
      V
```

The middle X emits H XOR V. At the east X, V from the north bypass
cancels V, leaving H. At the south X, H from the west bypass cancels H,
leaving V. This also provides fan-out anywhere a straight side branch
has clearance. The result of changing just the east X to D is a
programmable parity tap. Omitting the southwest bypass yields the
conditional vertical inversion used at row 154. Keep crossings at
least five cells apart and lamps away from all neighbouring nets.
This arrangement does **not** promise glitch-free edges. The
[glyph tests](art-journal.md) show an unwanted flash in one placement
that disappeared after translation. Never feed an unqualified crossing
directly into a consumable trigger.

## LF-C03 · Half adder, full adder and ripple

Use [byte_slice](../../../tools/worlds/foundry_logic.py#L59) at origin
x = 160 + 136i for i = 0…7. The table uses local x and global y.
The height is shared across all stages, with no return wire.

| Location | Materials and purpose |
|---|---|
| (16,131), (54,131) | Wet pads for A and B. B travels down through the row 154 conditional inversion to become B′ |
| (54,192), (88,192) | Cross A and B′. Consume A and the second copy of B′ in 296 to form G = A AND B′ |
| (54,211) | 297 forms P = A XOR B′. G and P together are the half adder |
| (6,246) | 295 blocks incoming carry when the bitwise mode bus is high |
| (38,246), (54,246) | Branch the admitted carry south and cross the first P copy |
| (72,246), (88,246) | 296 forms C AND P. 297 combines this with G. These terms cannot both be true in a settled slice, so XOR implements OR here |
| (54,272) | 297 forms P XOR C. Q descends from here through row 390. The first four taps enter both memory words |

| A | B′ | P | G | Q,Cout for Cin 0 | Q,Cout for Cin 1 |
|---|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 0,0 | 1,0 |
| 0 | 1 | 1 | 0 | 1,0 | 0,1 |
| 1 | 0 | 1 | 0 | 1,0 | 0,1 |
| 1 | 1 | 0 | 1 | 0,1 | 1,1 |

The west operand buses stop at two **separate** pads. INV at (72,151)
drives the B inversion row and C0 via x=134. BIT at (116,167) drives row
170. In arithmetic modes C8 indicates overflow of the unsigned sum or
no borrow for subtraction. For XOR and XNOR the raw G of one stage can
still light its small C lamp, but the next Fork blocks that carry.
The [console](display.md) masks the final C8 accordingly. Compare using
SUB. A ≥ B is C8 high. Equality additionally requires every Q bit low.

Use `arithmetic(m, a=7, b=9, width=4)` on a fresh version-2 Map for a
standalone nibble. The returned east column terminates the three trunks.
The complete integrated generator expects eight slices. Move the
console and update the load taps if resizing the facility.

## LF-C04 · Reading the binary faces

Green bars connect directly to Q. A filled bank means one. Each seven-segment
binary face has two right filaments on a permanent local reference, four
outer segments on NOT Q and a dark centre. At x=88,y=313 within a slice
a Fork reads the result from above and a sealed Brine reference from the left.
The active right edge starts at x=108. The top and bottom bars stop at x=104.
Do not bridge that gap with Signal Lamp. A mistaken bridge lets both faces glow
as a zero. A damaged reference can make even a zero appear to be a one.
The [bus witness](../../../godot/tests/test_foundry.gd) samples native state
on the bar, zero and common right segments. The [display guide](display.md)
covers the operator ROM and its editable 100 links.

## LF-C05 · Dispatch and timing

[The loom](../../../tools/worlds/logic_foundry.py#L14) branches Q0 at
(214,414) and Q1 at (350,426). It preserves the vertical memory bus.
The two insulated command legs bend at x=764 and x=750. Each direct
Brine key also excites 24 Delay Cells beginning on row 450. The first
pulse sets a Seal. Its AND with the present key enables a second AND
against live data at y=479. Each initial delay is a commissioning guard
for tested layouts. The Seal stays set after the key dries. Use Restore
for a new timed run. With keys already primed, **disable both** before
changing live arithmetic if unwanted transients would matter.

| Observable | Witness or experiment |
|---|---|
| (756,445), (742,445) | Erase to isolate glass or salt respectively. Rewet after settling |
| (405,414) | Erase a 294. The byte remains 171 but the glass and bolt releases fail. Rebuild with 294 before resuming |
| (779,498), (779,698) | Dispatch ports. Arrival starts a process, it does not guarantee completion |
| (1166,416), (1469,675) | Q7 gate with stored Steam. Q=3 still boils but the return signal remains low |
| (1167,428) | Tick Relay fed by Q7. The moving pilot is a row of powered louvres. Cutting the pilot alone cannot stop the process |

The [counter program](memory.md) is a programmable sequence of transition
bits. Its default 2 and 5 patches admit steps 2,3,4. A delay and held
copy meet at (744,776) before the [Oil shutter](../../../tools/worlds/logic_foundry.py#L67).
This measures command width. It does not weigh the dose. Clear both patches
by replacing the two diodes at (338,770) and (497,770) with Odd Gates to
suppress the oil release while preserving the count. Use the separate
[plant guide](plant.md) to follow physical products, living inputs,
one-shot links and the pipe ledger.

## LF-C06 · Debugging in order

1. Read the material and finish on Play. A rear-plane mark cannot source a signal.
2. Check both faces of the first failed gate. A vertical Odd Gate is not a wire if W is live.
3. Let the byte settle before issuing a store. Nine different trials used 850 ticks per window. This is a tested allowance, not a global timing guarantee.
4. Read the raw source and lamp separately. A dark port can leave a bright pixel behind.
5. Check the next physical port for room, identity, direction and stock. A worked shutter may try to close into occupied space. Confirm a slat changed.
6. For a clean comparison, reload the saved start before the first release. Neither consumed solids nor triggered liquid links rewind on a falling edge.
