---
title: Native decoder, glyph ROM and signal displays
status: Current
document-kind: guide
scope: Operator and author reference for the Logic Foundry console and its separate static lighting
canonical-for: [logic-foundry-display]
last-reviewed: 2026-12-29
related-documents: [art-journal.md, ../../systems/strata-workbench.md, ../../systems/material-appearance-and-rendering.md]
---

# Native decoder, glyph ROM and signal displays

Find **GLYPH ROM** at the right end of the arithmetic mill. The upper
pair of lamps shows the arriving INV and BIT levels. The four lenses below
show the decoded operation, the 5 × 5 panel draws its symbol, and the large
amber lens reports arithmetic carry or unsigned comparison. Pause and zoom
in to see the patch points. Use **Play** as the active Strata plane.

The reference is for the Foundry delta against
`99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`. [Native test and
observations](art-journal.md) cover the decoder, carry mask and editable
glyphs in a crop. The table describes **settled levels**. The panel can
flash old or intermediate values as a change crosses the mill.

## LF-D01 · Two inputs, four outputs

In [foundry_display.py](../../../tools/worlds/foundry_display.py#L21),
feed three eastbound lines through x = 1261 at y = 154 (INV), 170 (BIT)
and 246 (raw carry). Diode Plate 294 copies the west line. Odd Gate 297
with an empty west port copies a signal from above. The
[XOR crossing](../../../tools/worlds/foundry_logic.py#L23) lets INV
pass south across BIT. Two sealed Brine 24 charges drive Brine Probe 287
and Fork Relay 295 to generate the complemented BIT for arithmetic.
At y = 183 each column combines BIT or its complement from the west with
INV from above. Coincidence Gate 296 selects INV high and Fork Relay
selects INV low. Exactly one column should be high after settling.

| INV BIT | Operation | Gate at y = 183 | Lens centre y = 226 | Glyph | C8 lens |
|---|---|---|---|---|---|
| 00 | ADD | x = 1327 | x = 1361 | + | Addition carry |
| 10 | SUB | x = 1311 | x = 1396 | − | A ≥ B, unsigned |
| 01 | XOR | x = 1295 | x = 1431 | × | Forced dark |
| 11 | XNOR | x = 1279 | x = 1466 | = | Forced dark |

At (1448,246) a Fork Relay masks the raw carry with BIT from the north.
[C8](../../../tools/worlds/foundry_display.py#L55) at (1461,286) is a
display of that gated carry. The subtraction circuit computes A + inverted
B + 1. A final carry means no borrow. It does not diagnose signed overflow.
The decoder alone cannot sense a broken operand or a severed arithmetic
line. In particular two low or disconnected mode lines select ADD as long
as its sealed brine charge still reaches the probe.

## LF-D02 · Patch a glyph on the 5 × 5 panel

The [matrix](../../../tools/worlds/foundry_display.py#L75) is a physical
four-word, 25-bit read-only memory. Its contents are editable wiring. No
clock scans the rows. Each mode has a horizontal bus in every row. A
column has a separate vertical lead for each pixel. At each intersection
the central Odd Gate combines horizontal H with descending V. Two cells
lower, another Odd Gate normally cancels H, restoring V. Pulling the
side diode removes the cancellation, leaving H XOR V. With just one active
bus this lights the selected pixel when the link is absent.

For zero-based column c and row r in 0…4, edit exactly one cell at
**x = 1344 + 19c**, **y = base + 27r**. Count right and down from the
northwest corner. The base rows are 270 for ADD, 265 for SUB, 260 for XOR
and 255 for XNOR. Empty means on for this mode. A Diode Plate means off.
The 100 sites all accept the same edit.

1. Pause. Select ADD. Set brush radius to 0 and erase the Diode Plate
   at (1344,270). Leave the Odd Gate immediately east intact.
2. Run until the top-left pixel lights alongside the usual plus. The five
   row masks should be 5, 4, 31, 4, 4, with the west pixel in bit 0.
3. Pause. Paint Diode Plate 294 back into that single cell. Run through
   the lamp fade. The first row returns to 4. Save a new authored start to
   retain a custom pattern.

To author a complete word in source, edit `GLYPHS` in
`tools/worlds/foundry_display.py` or pass another four-pattern tuple to
`display(m, glyphs)`. The source bus order is XNOR, XOR, SUB, ADD. Each
pattern has five strings of five characters. Use `#` for a missing diode
and `.` for a fitted one. Rebuild the map after changing the source.

## LF-D03 · Light versus logic

The native [signal predicate](../../../native/include/cybersand/material_expansion.hpp#L14)
counts gate levels at state A ≥ 240. A
[Signal Lamp 231](../../../native/src/world_expansion_kernels.inc#L1242)
is a receiver. A live adjacent input or remembered Memory Mesh can feed it,
and illumination can spread diagonally to another lamp. In the local kernel
a qualifying neighbouring lamp must exceed the current level by more than
8 to initiate a transfer. A live source can charge a lens to 100. A
brighter adjacent cell can postpone decay. Contiguous lenses, including
diagonal contacts, can therefore smear one bit into another.

Each pixel uses an isolated 15 × 6 lamp cluster. Read the last gate at
(1345 + 19c, 271 + 27r), then compare the lens three cells below.
The [fixture](../../../godot/tests/foundry_display.gd) reads lens A ≥ 48,
the same observational threshold used by
[lit equipment links](../../../godot/scripts/workbench_liquid_equipment.gd#L431).
This threshold is independent of Vulkan exposure and of the one-time
equipment action. With a low gate and a bright lamp, let the tail decay
before searching for a short. With a persistent false high, inspect both
diagonals, the cancellation diode and the brine references.

## LF-D04 · What sits behind the console

[foundry_art.py](../../../tools/worlds/foundry_art.py#L197) keeps labels on
Scripted, support steel and ducts on Effects, and the orbital view on
Background. Parallax is zero so the legends stay aligned while panning.
The kept-wall region preserves the cabinet through cuts to Play. Use
Strata Theatre to hide a plane or isolate the live wiring. The rear planes
do not operate the panel. See [Workbench Strata ownership](../../systems/strata-workbench.md).

The [v2 writer](../../../tools/exemplar_maps/art.py#L363) records optional
light fixtures using the same shape as [lit variants](../../../tools/exemplar_maps/variants.py#L11).
One key and eight directional spots are below the
[20-fixture limit](../../../godot/scripts/light_fixtures.gd#L15). The
Workbench lighting pass controls shadows, haze and bloom. Compatibility
retains the light list but omits this lighting pass. The miniature in the
[map picker](../../../godot/scripts/workbench_playbook_art.gd#L127) is a
static illustration.
