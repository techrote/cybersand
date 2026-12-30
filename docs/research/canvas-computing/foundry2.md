---
title: The Logic Foundry II
status: Current
document-kind: guide
scope: Windows Workbench V2 operator card, batch programming, receipt semantics, wiring and repairs
canonical-for: [logic-foundry2]
last-reviewed: 2026-12-29
related-documents: [foundry2-journal.md, press-journal.md, accumulator-journal.md, matrix-journal.md, README.md]
---

# The Logic Foundry II

## First order

Open **Maps → The Logic Foundry II**. The Windows evaluator also has
**Open The Logic Foundry II.cmd**. Start paused at the order desk.
Press **P** once. Follow the amber selection on the MIX row, then the
two presses on the right. The first opens its Oil shutter, wets the
throat, and stains a strip of Oilcloth into Tar. The moving lights below
the presses trace the receipt back to the left. The green
FILLED row gains a bit on return. The big numeral below it follows.

The four-word order is **Tar → Bath → Bath → Tar**. Watch the second
press turn Copper Laminate into Verdigris Copper. After four returns the
amber LIMIT lights and the matrix reads **4**. The PRICE rack should
hold **46, 105, 163, 230** and HEAT **16, 37**, with its last two
rows unused. Allow about 12,000 simulation ticks, roughly 3 minutes
20 seconds at 60 ticks/s. WAIT can go dark long before the pulse gets
home. Pausing freezes the trip. **Home** shows the whole ship, wheel
zooms and middle-drag pans. **.** advances a single simulation tick.

The [first Foundry](README.md) remains a separate map. Its input
instructions use Brine. Here the **Play** brush opens on **Oil 16,
radius 2**. Zoom until you see the cross in each small square. Left-click
once at its centre to set, right-click to clear. Both work while running.
A misplaced stroke can remove a wire. Pause before rewiring, changing
several switches or using undo. Recheck brush material and radius after
loading a personal save.

## LF2-O01 · Program a different order

Try this before the first tick. Set **MIX 1** at **(170,878)** and
**LIMIT 1** at **(163,815)**. Leave the other switches alone. Press P.
The first wet limit wins. Just the copper bath should open. Expect a
single green count, numeral **1**, PRICE **46** and HEAT **16**.
You can make the first delivery Tar instead by emptying MIX 1.

| Word | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| LIMIT x at y815 | 163 | 216 | 269 | 322 | 375 | 428 | 481 | 534 |
| MIX x at y878 | 170 | 223 | 276 | 329 | 382 | 435 | 488 | 541 |
| Initial MIX | Tar | Bath | Bath | Tar | Tar | Bath | Tar | Bath |

Dry MIX requests Oil. Wet MIX requests Brine. Each green lens to the
right reports its own switch. The amber pointer on the left reports
the selected word. Clear LIMIT 4 before selecting a higher target.
All LIMIT switches dry gives an end stop at eight. RUN shows remaining
capacity, including while idle. It does not guarantee a launch.
The decision needs **Q0 = 1** from the upper ALU, a read pulse and
remaining capacity.

| Socket centre | Operation |
| --- | --- |
| AUTO (113,686) | Wet admits the **next receipt** as a request. Clear early to finish the current stroke. A pulse already past the gate stays in flight. Setting AUTO alone never starts a stopped line. |
| STEP (155,686) | Starts wet. One wet edge requests one stroke. For single stepping clear AUTO. Empty STEP for at least 240 ticks, then fill again. Allow the return and display to finish before requesting another. |
| ZERO (80,732) | With AUTO dry and the machine drained of pulses, wet once to clear the order and display. Allow 1,000 ticks. Dry for 240 before reuse. |
| PRICE ZERO (60,1306), HEAT ZERO (790,1306) | Clear these racks independently. Give each 700 ticks to clear. A program reset leaves both registers alone. |
| SWAP IF B1 (516,686) | Enable inversion of every MIX bit when the **second bit in RAM B** holds one. This switch uses a stored result. The MIX lenses still show the original instructions. |
| LOOP (68,727) | Oil receipt also drives the long program clear. With AUTO wet, a Tar word becomes the end of a repeating phrase. Disable LOOP to stop rewinding. |

**Use one outstanding command.** There is no queue. A second hand
pulse can coincide with a return or keep the throat wet. The measured
dry interval belongs to the sensor, so separate droplets do not count
as separate jobs. Isolate AUTO before editing data or changing branches.
Allow about 4,000 ticks from the last STEP or queued launch to see the
settled result. Wait for any earlier action to finish before ZERO.

## LF2-O02 · Branch on stored arithmetic

Start fresh with STEP empty, leaving AUTO wet. Set SWAP IF B1 and LOOP.
Run until the top deck reads **93 + 78 = 171** with stable lamps.
Wet **RAM B WR (128,586)** for about 400 ticks, then dry it. Its
low nibble should remain **11**, so the bit of weight two is high.
The exchange lens comes on. Give that line 400 ticks to settle.
Wet STEP. The original first two MIX bits now request **Bath, Tar**.
A returned Tar pulse rewinds the program. The next request goes back
to Bath. Dry AUTO during a stroke to leave the loop on its next
return. The racks remember earlier deliveries through the rewind.
For a single four-word run with inverted bits leave LOOP dry.

The upper deck still has [four ALU operations](circuits.md), [two
writable nibbles](memory.md), the [original operator glyphs](display.md)
and the [recovery plant](plant.md). Its two release keys are (756,445)
and (742,445). Dry them before first Play if you want to conserve the
upper stock during arithmetic edits.

| Socket | Play coordinate, low bit first |
| --- | --- |
| A, B operands | (176 + 136i,131) and (214 + 136i,131), i = 0…7 |
| INV, BIT | (72,151), (116,167). In this order 00 adds, 10 subtracts, 01 XORs, 11 XNORs |
| CLR then WR | x65 then x128, y483 for RAM A or y586 for B. Hold each at least 200 ticks, then dry for 180. A write sets bits. Clear before replacing a word |
| C8 | (1461,286). In subtraction a high C8 means A ≥ B. With zero result it means equal |

Read the upper lamps from left to right with weights 1, 2, 4, 8,
16, 32, 64, 128. On an untouched start Oil in B0 at (214,131)
makes 93 + 79 = 172. The order waits on even Q0. Recover by drying
B0, waiting for Q0 and reissuing STEP. In 14 changes on the upper
deck all sampled arithmetic and glyph outputs settled within 354
ticks. Leave margin before writing or acting on distant wires.
See the [transition measurements](accumulator-journal.md) for
transient false matches and limits of that result.

## LF2-O03 · Find a fault and repair it

- **WAIT and no count.** Follow the amber stroke to the head, check
  header level, look for flow under the head and examine the ID and
  ARRIVED leads. An empty tank, wrong liquid, blocked throat above
  the sensor, lost signal or pinned wet detector can stall the order.
  The machine waits indefinitely without a receipt. It does not time
  out and issue another dose.
- **Cut the receipt wire.** Clear AUTO and pause before the first
  stroke. Erase **(1072,1082)** at radius **0**. Run. Oil reaches
  the tray while the program remains at zero. After the throat dries,
  pause and repair with **Diode Plate 294**. Restore radius 2 and Oil,
  rearm STEP and wet it again. Only the new delivery earns credit.
  The first dose still spent stock. A cut beyond the branch to WAIT
  can leave the count stalled even though WAIT cleared.
- **Refill deliberately.** Stop requests first. Each header starts
  with 5,241 liquid cells. Its broad interior spans x1003…1099 or
  1339…1435, y982…1035. Paint the correct liquid only into empty
  space while paused. Keep clear of the three-cell neck, head and
  identity probe. Finite treatment beds eventually run out of fresh
  substrate. Restore start is the easiest complete refill.

One count means a **qualified arrival at the throat**, measured by a
remembered identity and a new wet contact. It does not certify the
amount released, a saleable tile, a clear downstream tray or a clean
mixed stream. The [press experiments](press-journal.md) distinguish
withdrawn slats, fluid cells, converted tiles and accepted pulses.
The header and catchment lenses are local level indicators. The older
Water equipment retains its one-shot links. The dose shutters perform
the repeating releases here.

## LF2-O04 · Change what gets stored and displayed

**PRICE** accepts the first four receipts. **HEAT** accepts the first
four Brine receipts. Their values are editable recipe coefficients,
not measured temperature or money. Each row's eight Seals feed the
next addition directly, modulo 256. For example, empty (186,1315)
before Play to remove weight one from the first PRICE addition.
Expect 45 then 104 instead of 46 then 105. A late edit cannot
retroactively rewrite a stored row. See [all 64 stage bits and the
operand formulas](accumulator-journal.md).

The 8 × 5 panel selects one of nine editable 40-bit patterns from
the count. The amber digit and green crucible change only when the
incoming wires change. Before Play, replace **(305,998)** with
**Diode Plate 294** at radius **0** to light the top right pixel
of frame three. Use **Odd Gate 297** to remove it. Erasing a contact
can sever other frames. See [the patch map](matrix-journal.md) for
every pixel. Frame lamps and the face may disagree briefly. Allow
500 ticks from a changed frame input.

## Save, restore and rebuild

The [one-bath save experiment](foundry2-journal.md) exercises the same two clicks and verifies the result after load.

**Ctrl+S** under a new name keeps the edited starting layout.
**Restore start** refills stock and resets native runtime state using
that layout, including painted switch positions. Return to **Maps**
for the factory-original order. Loading a start does not resume a
partially filled register, travelling pulse or liquid ledger.
The shipped spare file is an editable Workbench start.

From a matching checkout run `python tools/worlds/logic_foundry2.py`
with NumPy to regenerate the [manifest](../../../godot/data/exemplar_maps/foundry2.json)
and [Play cells](../../../godot/data/exemplar_maps/foundry2.play).
The [assembler](../../../tools/worlds/logic_foundry2.py) places stock
and artwork. It runs only during authoring. See [the order circuit](foundry2-control.md),
[the journal](foundry2-journal.md) and [retrieval records](foundry2-index.json).
To rebuild the Windows bundle from a committed checkout use
`python tools/windows/logic_foundry2_package.py DESTINATION GODOT_DIRECTORY`
with the pinned Windows Godot 4.7 files, Git LFS and a Vulkan desktop.
