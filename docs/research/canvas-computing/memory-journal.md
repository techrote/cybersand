---
title: Memory and timing experiments
status: Current
document-kind: guide
scope: Chronological circuit development, rejected layouts and measured native results
canonical-for: [logic-foundry-memory-journal]
last-reviewed: 2026-12-29
related-documents: [memory.md]
---

# Memory and timing experiments

## 29 December 2026, 22:30 UTC · read the ports first

Initial review on Windows x64, branch `feat/logic-foundry` at `99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`. In `native/src/world_compound_kernels.inc:116–143`, every 294–299 input comes from the north or west. An all-gate loop cannot carry a sustained level back upstream. A downward wire is a column of Odd Gates with quiet west ports. A Signal Lamp is absent from `signals()` in `native/include/cybersand/material_expansion.hpp:14–28`, so copying a lit lamp into logic fails. The 250 Spark Fuse remains spent after use. The 228 Shutter Cell does toggle, but its slat and state byte do not appear in the signal predicate.

## 22:31 UTC · avoid clock races

The tempting four-cell D latch uses two stacked Fork Relays driven from the same west write line. The upper relay tests north data and feeds a reset diode. Its output inhibits the lower relay that sets a Seal. On release with data low, a delayed lower write could set the latch as reset falls. Another hazard occurs when a changing data line crosses a write bus through three XORs. The steady truth table alone cannot prove safe capture. Investigate filtered writes and separate reset, use actual painted stock for all transitions, and vary placement.

## 22:33 UTC · one missing cell changed the bank function

Ran the authored two-word clear/write rack and `godot/tests/foundry_memory.gd` with the unmodified Windows runtime below. Each branch ANDed its raw command with a delayed copy. A=5 and B=10 stored and held, yet both clear attempts failed. Native readback on A showed reset high on WRITE, low on CLEAR. In the original rectangle list the reset wire ended right on the write crossing. Its south XOR repeater at crossing row +1 was absent. Extending the original column through +4 before stamping the crossover repaired the inversion. The 2,600-tick small bench then observed 5/0, 5/10, 0/10, 15/10 and 15/0.

## 22:35 UTC · serial ones instead of a feedback toggle

A dry START state advances if a pulse sees its predecessor already latched. The same pulse must end before the new state reaches the next stage. A single Delay Cell between admission and storage buys about 30 ticks. Eight such stages shift ones into a thermometer word, with four parity rows reading the binary count. The other use of pulse width is ZERO. A Moist Cell sets a Seal and its pulse passes through three Delay Cells to reset the Seal. This long pulse reaches each stage's delayed reset test and blocks its own admission via a Fork Relay. Short pulses never pass that test. Separate physical reset wires crossing every clock were avoided.

## 22:36 UTC · a genuine open circuit

A pad change from a full square to a circular radius-two plug made a direct east wire off the rightmost probe go dark. The outermost probe now sees dry cladding. The counter stayed at zero for the entire 1,375-tick run under nominal enable. Moving the tap to the central probe's southern output recovered the 118-tick oscillator. Use that central pickup when copying the module. Although a painted pad looks full, only one brine cell occupies its bottom row.

## 22:37 UTC · counter, cut and recovery

On Windows x64, 4.7.stable.official.5b4e0cb0f, Wave Flow enabled, unmodified native DLL `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`, headless. Ran the [focused commands](memory.md#reproduce) on this worktree delta from the main revision above. At two placements and one/two workers the bench spent 9,870 ticks per run. A cold 240 ticks left all controls idle. A painted one yielded first clock rises at 552 and 551 respectively, then nine more rises each 118 ticks apart. All high widths were eight. The eight stored stages set at 615, 733, 851, 973, 1091, 1211, 1329 and 1447 in the first run. Binary 1 through 8 first appeared at 648, 783, 882, 1036, 1122, 1255, 1358 and 1519. During the transition 3 to 4 a preliminary run also exposed 2 and 0 on the parity outputs. Allow settling before reading numbers.

AUTO disabled, wet ZERO, STEP, STEP, ZERO yielded 0, 1, 2, 0 after 300 wet and 240 dry ticks each. Removing the single diode in the pulse trunk at fixture (400,306) limited the result to three even under continuous enable. Repainting 294 restored eight. The isolated rows repeated all clear, hold and store results with the circular plugs. An idle row did not follow the other row or changed data. This is a native bench result. Workbench and Vulkan observations belong to the integrated run.

## 22:39 UTC · two commands in transit at the same time

Added the command tape before the AUTO merge, then repeated both placements.
The same World ran 10,880 ticks in each. STEP was wetted during offsets
0–99 and 360–459 of the tape test. There were exactly two pulses on
each of the four physical taps. The first placement gave [292,652],
[522,882], [756,1116] and [990,1350]. The translated rack gave [285,645],
[521,881], [749,1109] and [979,1339]. The second event entered before the
first exited. The tape followed real commands without storing lamp state
as data. Both runs ended with `MEMORY EVIDENCE []`.

## 22:40 UTC · preserve a set-only witness

Repeated the [focused commands](memory.md#reproduce) on the final
two-bank and tape fixture with an explicit second write to A. A=5
followed by data 10 and WR A gave 15, not 10. CLR A gave zero even
while data remained nonzero. B retained 10. Both placements passed
11,260 ticks each. The counter saturation, cut, repair, idle, tape
and clock timings above repeated. A width assertion now checks each
8-tick pulse directly.

The source checkpoint for those two commands is
`7e526015bd6e8cf2abb11d003ce22d869e2ac9ae`, captured after running on
that working delta. The Python exporter used 3.13.16 with NumPy 2.5.5.
SHA-256 of the generated rectangle list was
`fa71357d9f7b4109e908814a9820897ff3c06156e036c82bbaa7752ba5a37045`.
The Godot console and GUI SHA-256 values were
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`
and `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8`.
No process timeout was imposed. The native fixture used the default
liquid policy with Wave Flow selected, a fixed full window, one
worker at the first placement and two at the second. The probe compared
individual state fields and counts. This does not establish bit-exact
complete world replay or other-platform performance.

## 22:44 UTC · editable transition sequence and effect on the count

Repeated the same commands, Windows runtime, policy, placements and
unlimited process timeout with the [program row](memory.md#lf-m07--pgm-transition-sequencer)
added to `7e526015bd6e8cf2abb11d003ce22d869e2ac9ae`. The local changes
were `tools/worlds/foundry_memory.py` and `godot/tests/foundry_memory.gd`.
The generated Play fixture SHA-256 was
`704fc4bcd3f7e264bb4252547a2614c02ad88a1f62b39c95323e8198aaad2758`.
Both 14,320-tick native runs passed. Clock edges, eight count transitions,
decoded words and the two simultaneous tape events kept their earlier
timings. The automatic PGM wire rose at 760 then fell at 1116, or 765 and
1121 in the translated trial. No other output edges appeared during
the 1,450-tick automatic trace. Both measured high windows lasted 356 ticks.

At count two in the first placement, replacing the step-two diode by
297 changed the active line from 255 to zero and the observed lamp
from 84 to zero. Replacing the diode returned 255 and 80. The count
stayed two. Steps three and four kept the output at 255. Step five
dropped it to zero. Changing the step-five diode to 297 restored
255 and lamp 90, then repainting 294 gave zero and lamp zero. In
the other placement the corresponding lit lamp observations at
count two were 88 and 82, and the edited step-five lamp reached 80.
The unary word still read 31 and binary five after both fifth-patch
edits. Neither run required a hidden state edit or a rebuild to change
the programme. Other patch masks and attached actuators require their
own timing checks.

## 22:46 UTC · cell timing and retained history

Ran the [native cell pockets](../../../godot/tests/test_foundry_cells.gd)
on the same Windows host, Godot and native DLL, with one worker, full
128 × 128 window, Wave Flow and the default liquid policy. The new local
script against `7e526015bd6e8cf2abb11d003ce22d869e2ac9ae` had SHA-256
`d2fcb02ff612ca85870981a62184c0a17f09d2168349eb85f89aed9d738f16d5`.
No process timeout. The standalone command completed 2,748 ticks with
zero failures.

```powershell
& C:\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/test_foundry_cells.gd
```

* **Clock.** A single confined Brine cell above (12,10) fed Tick Relay
  299 at (13,10). The dry control stayed low for 130 ticks. On each of
  two starts its first five rises came after 2, 60, 118, 176 and 234
  ticks. Each high lasted eight ticks. Erasing during a third live pulse
  cleared the relay and downstream diode within four ticks. Delay Cell
  222 in the parallel layout at (13,90) rose after 31, 149 and 267 ticks,
  also for eight ticks. First arrival depends on position and phase.
* **Storage.** The Seal at (30,30) held a high after the western feed
  was dry for 360 ticks. A simultaneous high on both ports cleared it.
  Releasing west before north left it low.
* **Bleed.** From a live probe at (12,47) the diagonal lamp at (13,48)
  read 98 after 80 ticks. Its own diagonal neighbour (14,49) read 97.
  The lamp at (16,51) beyond one empty diagonal stayed at zero. After
  source removal both lit lamps fell below 48 at tick 101 of that trial.
  A larger field can have a different decay time.
* **History.** Mesh at (13,68) drove its diode high on ticks 4 through
  11. After source removal and 240 ticks the Mesh read A/B = 0/128,
  the diode zero and the diagonal lamp 100. A fresh input gave no
  second event until a neighbouring Inhibitor erased the history.
* **Pair.** With left brine removed, a right arrival 30 ticks later
  produced an eight-tick pulse at (32,90). A separate Pair at (48,90)
  stayed low for 40 ticks when that gap was 170 ticks. Timed coincidence
  can join disjoint inputs. Use 296 for an AND of live levels.
