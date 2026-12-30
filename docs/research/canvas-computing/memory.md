---
title: The Logic Foundry memory, pulse register and counter
status: Current
document-kind: guide
scope: Controls, reproducible stock circuits and limits of the two word stores and eight-event counter
canonical-for: [logic-foundry-memory]
last-reviewed: 2026-12-29
related-documents: [memory-journal.md, display.md]
---

# Memory, manual stepping and count encoding

The **02 / MEMORY** rack uses only editable Play cells. The upper two
rows store the low four result bits. The third row counts short commands.
The four green windows in **CMD TAPE** show the progress of hand commands.
A command is a native signal. A Workbench Step advances one world tick.

These are the integrated canvas coordinates, with x increasing east and y
south. The [native experiments](memory-journal.md) cover the same rack
in a smaller fixture against `99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`
plus the Foundry authoring delta on Windows.

## LF-M01 · Controls and one-shot inputs

Pause, zoom in, select Play, use radius 2 and paint Brine 24 on the
socket centre. Erase that same disc to release it. Resume after edits.
The timing instructions below use simulation ticks. At 60 ticks per
second, 300 ticks take five seconds. Leave the rack inside the running
simulation area.

| Pad | Centre | Effect |
|---|---|---|
| A CLR, WR | (65,483), (128,483) | Clear word A or set its selected bits |
| B CLR, WR | (65,586), (128,586) | Same operations on word B |
| ZERO | (65,695) | Send a long clear command to the counter |
| STEP | (117,695) | Admit one short command |
| AUTO | (168,695) | Enable the clock while arithmetic result bit Q0 is high |

CLR, WR and AUTO use the centred pickup on a [sealed socket](../../../tools/worlds/foundry_logic.py#L40).
The bottom Brine cell sits above Brine Probe 287. The outermost probes
in the row of five have no contact with that circular plug. A wire exiting
through one of them can stay dark.

ZERO and STEP replace those probes with a single [Moist Cell 224](../../../tools/worlds/foundry_memory.py#L57)
at the middle and solid cheeks. A fresh liquid arrival gives one pulse.
Holding liquid there does not repeat it. After removing it, allow 240 dry
ticks before reusing that socket. The [native cooldown](../../../native/src/world_expansion_kernels.inc#L1133)
runs for 24 slow lifecycle updates once dry. The [lane scheduler](../../../native/src/world_rule_prelude.inc#L32)
assigns each cell an independent phase, with ordinary lifecycle updates
every two ticks and slow updates every eight.

## LF-M02 · Two addressable four-bit words

A or B is a direct row address. Both rows are readable at once. After the
mill settles, wet CLR on the desired row for 200 ticks, erase it and wait
180 ticks. Then use WR with the same timing. Leave the arithmetic inputs
unchanged until WR is dry and the rack settles. Read the four adjacent
lamps in order **1, 2, 4, 8** from left to right. Both words start at zero.

**WR sets bits.** Writing 5 then 10 without clearing yields 15. Clearing
first replaces the word. Do not hold CLR and WR together. The buses arrive
independently, and a held write continues sampling. Save start preserves
the circuit and its painted input materials. Restore Start rebuilds the
native state, including the empty words.

For bit i, the [word builder](../../../tools/worlds/foundry_memory.py#L25)
takes the vertical result at x = 214 + 136i. It branches east by 29 cells
for a private data copy. CLR and WR run east on rows 491 and 505 in A.
Add 103 to each y for B. [Three-XOR crossings](../../../tools/worlds/foundry_logic.py#L25)
preserve the two settled values. A word operation follows these paths.

```text
CLR ── delayed level test ────────────────────────────┐
                                                     ▼ reset
WR  ── delayed level test ──► AND ────────────────► SEAL ──► lamp
                               ▲
                               D
```

The Coincidence Gate 296 is at (243 + 136i,536), the Seal Relay 298
at (262 + 136i,536). Again add 103 for B. A high west input sets the Seal.
A high north input clears it even with a high west input. Otherwise
the [Seal retains its own state](../../../native/src/world_compound_kernels.inc#L134).
Native readback checks `state_a >= 240` on the Seal itself. The signal lamp
is a separate, fading indicator.

## LF-M03 · Write qualification and interference

A changing data bit can briefly appear on a crossed write wire. An isolated
short transient should end before it becomes a command. The
[qualification cell group](../../../tools/worlds/foundry_memory.py#L15)
accepts a vertical input at (0,0). Use Odd Gate 297 down x = 0 through
y = 10, diode runs at x = 1…4 on y = 6 and 10, Delay Cell 222 at (5,6),
Odd Gates down to (5,9), and Coincidence Gate 296 at (5,10). The output is
live only if the delayed pulse and direct level overlap.

Delay initially stores 18, emits for states 4 through 1 and rests for 40
lifecycle steps. See the [Delay kernel](../../../native/src/world_expansion_kernels.inc#L1083)
and [signal predicate](../../../native/include/cybersand/material_expansion.hpp#L14).
Its 14-step wait is about 28 ticks. One held stimulus repeats every 118
ticks in the observed rack. A nearby signal, even diagonal, can excite a
Delay. Keep unrelated conductors outside the surrounding eight cells.
This tests the level twice. It does not prove the input stayed continuously
high between the samples. Allow crossings to settle before writing.

## LF-M04 · Pulse width, automatic clock and reset

The [clock and command trunk](../../../tools/worlds/foundry_memory.py#L64)
combine Q0 from above with AUTO from the west at (214,699). Their AND
drives a Delay Cell at (220,699). Its cooldown leaves room between commands
for all eight count stages to settle. Under a held high input the observed
clock is high for 8 of 118 ticks. A Delay already counting down can still
finish after its feed disappears. A direct permission branches at
(216,699) and meets that pulse from the west at Coincidence Gate
(225,705). If Q0 or AUTO has fallen by then the pulse cannot advance the
counter. This rejects the short false Q0 on a cold 93 + 79 start. The
gate tests two instants, so dry AUTO before changing a running byte. In the default mill 93 + 78 = 171, so Q0 enables it.

Erase AUTO and allow 300 ticks to drain the line before manual work.
Wet ZERO to reset, or STEP to count once. For either pad a 100-tick
contact followed by at least 240 dry ticks leaves ample margin in the
bench. Keep the controls separate. The merge points are XORs, so
overlapping commands can cancel or shorten one another.

ZERO sets a Seal at (78,716). Three adjacent Delay Cells at x = 71…73,
y = 704 send its delayed reset. The resulting long command uses the
same eastbound line as a short STEP. Each stage separately tests for
a long command and clears itself. Automatic pulses measure a sustained
permission from Q0. They do not count individual grains or batches.

## LF-M05 · Saturating eight-stage counter and binary encoder

For zero-based stage i take u = 251 + 53i. Tap the clock at (u,716).
At y = 749 the first stage passes this tap. All later stages AND it
with the previous Seal. A Delay Cell at u + 5 postpones the set until
the short command is gone. Fork Relay 295 at u + 11 blocks that
delayed set if the clock is still high. A separate delayed level test
at u + 19 feeds the north port of the Seal at u + 24. Rising short
commands therefore shift in ones, advancing by one position until all
eight are high. ZERO uses the long path to clear every stage.

Each tap at u + 32 descends to rows 776, 791, 806 and 821. From top to
bottom, XOR every first, second, fourth or eighth stored stage, using
one-based stage numbers. For five commands the first five stages are
high, giving parities 1,0,1,0. Read binary weights **1, 2, 4, 8**
at x = 684. A newly lit stage can briefly produce other binary values
as these paths settle. The lamp faces also retain light after a falling
edge. Inspect the actual wires for timing and the windows for history.

To test a break, reset and stop AUTO. Erase only the diode at
(400,716) with radius zero. Enable AUTO with Q0 high. The chain now
fills three places. Repaint Diode Plate 294 there and let it run.
The remaining stages fill to eight. The count saturates until cleared.

## LF-M06 · Four-tap serial command tape

The [command tape](../../../tools/worlds/foundry_memory.py#L131) branches
from (117,716) before the automatic merge. Hand commands enter a line
of four groups of eight Delay Cells. Group j, starting at zero, spans
x = 118 + 25j through 125 + 25j on y = 753. Probe the diode at
(130 + 25j,753) above each display. The lamps below display passing
pulses with afterglow. Two STEP arrivals 360 ticks apart remained
distinct across all four taps in two placements. Each additional
group added 228–236 ticks in those runs.

The tape shifts a sequence of events through space. Pausing the World
pauses the tape. At running speed a pulse eventually leaves the last tap.
Use the Seal rows for storage that must survive a long idle period.

## LF-M07 · PGM transition sequencer

Eight cyan-framed patches select when the extra output toggles. Start
low at count zero. Pause, choose a **radius-zero** brush and replace the
single centre cell of a marked patch on Play. Use Diode Plate 294 to
toggle on that step or Odd Gate 297 to skip it. Erasing a patch instead
cuts the horizontal path. The wire leaves at (720,770) and the PGM lamp
is directly above it.

| Step | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| x on row 770 | 285 | 338 | 391 | 444 | 497 | 550 | 603 | 656 |
| Default ID | 297 | 294 | 297 | 297 | 294 | 297 | 297 | 297 |
| Settled output | 0 | 1 | 1 | 1 | 0 | 0 | 0 | 0 |

For example, STEP to count two. Replace the diode at (338,770) by an
Odd Gate. The lamp dies away but the count stays two. Put the diode
back and the lamp returns. At count five, skipping the second toggle
at (497,770) instead turns the output back on. The
[native probe](../../../godot/tests/foundry_memory.gd#L155) tests both
edits in place. Changes take effect on the current count, even while
AUTO is off.

The [program row](../../../tools/worlds/foundry_memory.py#L199) is
another pass through the stored stages. Each ordinary crossing computes
H XOR V and restores each output by a second XOR with the other input.
The patch lies at the eastern correction only. A diode passes H XOR V
through unchanged, adding this stage to the running parity. The southern
correction still restores V for the four binary rows. Arithmetic and
the two store banks require no changes. As with other crossed logic,
allow settling and qualify the output before driving a sensitive load.

## Reproduce

From the repository root with the native runtime installed, run

```powershell
python tools/worlds/foundry_memory.py
& C:\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry_memory.gd
```

The Python entry point exports the same Play cells into
`build/foundry-memory.json` with test sockets replacing the mill outputs.
The [native probe](../../../godot/tests/foundry_memory.gd#L177) uses a
768 × 512 world with cabinet origin (40,48), then translates the entire
fixture by (+13,+11). Subtract 410 from each integrated y before applying
that second offset. It paints only socket materials, two program patches
and one removable diode. The native World owns all state transitions. The
[journal](memory-journal.md) records the results and failed approaches.
