---
title: The Logic Foundry III
status: Current
document-kind: guide
scope: Operating the programmable mill, writing an instruction and following the return to memory
canonical-for: [logic-foundry3]
last-reviewed: 2026-12-30
related-documents: [foundry3-control.md, foundry3-journal.md, foundry2.md, README.md]
---

# The Logic Foundry III

## LF3-G01 · First run

Open **Maps → The Logic Foundry III** or **Open The Logic Foundry III.cmd**.
Press **P** once. Give the machine time. The first result takes about
1,600 native ticks and the halt address takes about 17,000. At 60 ticks
per second those are roughly 27 seconds and 4 minutes 43 seconds. The
actual rate depends on the computer. **Home** shows the whole ship,
wheel zooms, middle-drag pans, **P** pauses and **.** advances one world tick.

Follow the amber bar over the active column at upper left. The row of
amber windows in RAM holds a number. Add the lit weights 1, 2, 4 and 8
from left to right. Green below RAM is the current read. The lower left
matrix shows the program counter (PC) with a patchable symbol beside it.
The presses are below the ALU on the right. When the shaft reports flow,
follow the pulse left under the trays and up the west wall to the PC.

| Slot | Arithmetic at WR | Result and physical path | Next slot after receipt |
|---|---|---|---|
| 0 | R0 plus 1 | 1, Brine over copper and mesh | 1 |
| 1 | Load 6 into R1 | 6, Oil onto Oilcloth | 0 |
| 0 | R0 plus 1 **again** | 2, Oil again | 3 |
| 3 | EXEC is dry | Halt with R0 = 2, R1 = 6, R2 = R3 = 0 | Holds |

Watch the ALU closely. After the last write, its unclocked output can read
3 as it sees the new 2 at its input. Only the WR window sends a result back.
A lamp can outlast a pulse and a two-bit jump can briefly show a third
address. Read the settled PC and RAM to see what actually happened.

## Two more programs

The portable evaluator includes **My starts → Alternate-III** and
**Countdown-III**. Each is a normal editable Workbench save. To make them
yourself, start with a fresh paused V3. Use **Play**, **Oil 16**, **radius 2**.
Zoom in until the little crosses are easy to hit. Left-click the centre to
set a bit. Right-click to clear. Recheck the tool after loading a save.
Start with **P** after patching.

* **Alternate** changes three switches. Erase (266,425), fill (266,465)
  and erase (266,1081). Slot 0 adds 2 and its Oil receipt jumps to 2.
  Slot 2 computes R2 XOR 3. Brine takes it to 3 with words [2,0,3,0].
* **Countdown** loads 2, then subtracts 1 in a loop. At x266 erase y425
  and 1001, fill y465, 585 and 625. At x344 erase y325, 465, 505 and 625,
  fill y425, 865, 1041 and 1081. Slot 1 now tests **zero**. The first
  2 and following 1 both request Oil. Zero requests Brine and its
  receipt jumps to HALT. For a longer order, try setting B 4 in slot 0
  as well. Keep the starting value even so the load takes the Oil path.
  Large orders can exhaust the finite beds or back up the outflow.

## Program a column

Oil switches are at **x266, 344, 422, 500** for PC **0, 1, 2, 3**.
Each row is independent. Set both weight switches for address 3. Setting
the same RAM address in several columns lets them share an accumulator.

| Legend | Centre y | What to write |
|---|---|---|
| RAM 1, 2 | 325, 365 | Address for both read and write |
| B 1, 2, 4, 8 | 425, 465, 505, 545 | Add the wet weights to get B |
| S, L | 585, 625 | In that order, 00 ADD, 10 SUB, 01 XOR, 11 LDB |
| TEST Z | 865 | Dry tests odd, wet tests zero |
| EXEC | 905 | Wet issues an operation, dry halts |
| BRINE 2, 1 | 961, 1041 | Next PC on a true result and Brine arrival |
| OIL 2, 1 | 1001, 1081 | Next PC on a false result and Oil arrival |

The inputs select a four-bit word A and a literal B. ADD and SUB wrap
modulo 16. LDB writes B regardless of A. Point both destinations to the
same slot to take an unconditional jump **after delivery**. To edit the
badge as well, see the [contact diagram](foundry3-control.md#lf3-c04--badge-contacts).

## Hold, step and clear

* **AUTO** (550,197) starts wet. Erase early to stop after the next
  receipt. The in-flight write, stroke and PC change still finish.
  Refilling AUTO alone does not start a stopped machine.
* **STEP** (581,197) starts wet for the first fetch. With AUTO dry,
  erase STEP, run dry for at least 240 ticks, then fill it for one issue.
  Allow a complete trip before stepping again. For a cold start without
  dispatch, erase STEP before pressing P.
* The **HOME socket** (92,200) pulses the PC back to zero. The **CLR RAM**
  socket (552,397) is maintained. Use them with AUTO off, no pending order
  and no pulses travelling. Fill HOME, wait at least 700 ticks, then erase.
  To wipe all words fill CLR for 1,000 ticks, erase and allow another
  1,000 ticks to settle before STEP. Neither control refills the plant.
* **Restore start** reloads the authored stock and program. Save a named
  copy of your paused edits before experimenting. Reopening a setup starts
  at tick zero. Workbench saves authored matter and layers, without a live
  instruction pointer, in-flight waves or the current contents of the Seals.

## Break it on purpose

On a fresh paused start use **radius 0** to erase just (1720,1384).
Brine can reach the tray and the first arithmetic write can still land.
The receipt cannot get home. PC stays zero. Restore start for a fresh
stroke. A broken return does not replay an edge when repaired. Cutting
(1000,257) instead interrupts SET0 on the write path. See the
[experiment log](foundry3-journal.md) for the different symptoms.

A dry staging side can keep **PENDING** lit. Check the elevated bore between
the tanks. Put the correct liquid back in the reserve above it, or clear
the obstruction. Oil belongs on the left and Brine on the right. Check
the [press service notes](plant3-journal.md) before opening the throat.
A receipt means a qualifying arrival at the sensor. It cannot certify a
fixed mass or fresh reaction surface. Do not issue a second command
during a wait.

[Wiring and timings](foundry3-control.md) · [RAM](ram3-journal.md) ·
[ALU](alu3-journal.md) · [Source index](foundry3-index.json) ·
[Foundry II](foundry2.md) · [Original Foundry](README.md)
