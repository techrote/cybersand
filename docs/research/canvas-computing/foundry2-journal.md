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

## LF2-J03 · 23:38–23:46 UTC · Stored branch and conditional rewind

The first recoverable controller is
`85c0b2db9de8642aa312dccf49896948c113ee52`. That panel used a different
ZERO location. With the RUN lead clear, the Vulkan preview passed 54
checks including RUN alone, wet MIX mask 166 and LIMIT mask 8.
It measured 99 Oil and 71 Tar in the trays by tick 1202. After repairing
the receipt link in the longer two-worker native test the matrix settled
to one at 6500. A long ZERO at the old socket cleared the counter, kept
PRICE 46 and a separate rack clear erased that byte.

A second pass tested using RAM B bit one as the inversion input of a
two-way dispatch. The first exchange lamp broke the line by replacing
seventeen cells near (554,700). A redundant diode row also overwrote
the last XOR at (581,836). Moved the lamp off the wire and removed
the duplicate row. The unlit side of an XOR crossing does not make
it safe to pave over either branch. Read permission farther east.

Measured [upper-deck latency](accumulator-journal.md) was low enough
to try eight initial delays rather than fourteen. The combined short
start and partially revised branch gave zero Oil and Tar at 1202 in
a cold Vulkan preview. A manual STEP with the ALU already stable did
fire a press on the corrected eight-delay variant. Long vertical travel
to (214,715) makes the timing of Q0 at the panel different from Q0
at the ALU. The exact cause of the failed preview was not isolated.
Retain fourteen delays at start, eight on the recurring path.

In the first stored inversion run the Oil stroke at 4649 followed the
Brine stroke at 1921. On the second return the prefix reached 3 at
7000 and the third request was Oil again at 7013. The expected rewind
never arrived. The northbound excitable strip had been overwritten
by its own southbound pickup at x54. Stopped the stale trials, shifted
the strip west to x49 and fitted a five-cell turn. A port experiment
on an 800 × 640 crop of y640…1279 with an Oil-driven Moist Cell on
the Oil line at (750,1255) then observed an eight-tick high on (94,755)
at 1490, count one at 1553, a long pulse at 1626–1711 and count zero
at 1687. The inverted selection was back at 1810, before the read
at 1812 and the Bath pulse on y911 at 1924. This is a timing probe,
not a test of real transport through both presses.

## Reproduce the installation

Open a Windows PowerShell prompt at the checkout with the LFS DLLs
present and the Godot project imported. The same console executable
as in the [press log](press-journal.md) ran the native trials. No
scenario timeouts were applied to those trials. Two workers ran the
full 1536 × 1664 native cases with the Wave Flow bridge defaults.
The desktop trial uses its normal worker policy, a 1200-second packaging
limit and a local profile. Its waits are for native ticks and completed
Workbench operations. It does not trigger delivery or advance memory.

```powershell
python tools/worlds/logic_foundry2.py
$engine = 'C:\Godot47\Godot_v4.7-stable_win64_console.exe'
& $engine --headless --path godot -s res://tests/test_foundry2_return.gd
& $engine --headless --path godot -s res://tests/test_foundry2.gd -- default bath cut loop
& $engine --headless --path godot -s res://tests/test_foundry2_controls.gd
& $engine --path godot --windowed --resolution 1600x900 --rendering-driver vulkan --rendering-method forward_plus -s res://tests/test_workbench_foundry2.gd -- --lighting --panorama --independent-simulation
```

The [compact reference](foundry2-control.md) maps both rails, all
slots and the incoming event ports. The [index](foundry2-index.json)
binds the generator and Play hashes for this revision. See the
[bundle builder](../../../tools/windows/logic_foundry2_package.py)
for the independent archive and saved-plane checks.

## LF2-J04 · 23:47–23:51 UTC · Edited starts and failure recovery

The Windows evaluator source is
`2211a6df3d484850f51b6432dfa9e5d4e7ff6d9a`. Source, platform, workers
and policy follow the reproduction section. V2 manifest SHA-256
`6fcf77a7df1ca691b604b6f0284c69a919ee73346f7c535f9c389090ec77f0e8`,
compressed plane
`7e038ba78b55acf69cf8cdb0d7e636e7926ad15b29bdb6e9d26ef6ddf31e777c`,
expanded plane
`5f6bca77eb0f44367797d7b6d5076d2a864cbd66facf40c0ee9634c2c84cbcbb`.
The unchanged V1 expanded hash is
`d9689efb7ed76b8a3ab606454e39af1532ae7cba52887a9ed96dde3b8bfcc308`.

- On the intermediate b387e426…f695e plane with the revised common
  rail and the original, disabled loop pickup, the one-Bath native
  return reached (94,715) at 3162. With the cut in place the head
  fired at 933 but the program stayed at zero. Repair plus STEP
  produced a second command at 3981, only one local receipt at 4160
  and only one common return at 5838. The panel showed one by 6500.
  ZERO at (80,732) cleared it while PRICE retained 46, then PRICE
  ZERO cleared the byte. Both scenarios exited together with no
  failures. Only the isolated optional loop pickup changed afterward.
- The final [eight-step crop](matrix-journal.md) repeated all 8,560
  ticks in 91,668 ms on the final Play. Terminal stop survived an
  extra pulse with every LIMIT dry. The [catalogue checks](../../../godot/tests/test_visual_overhaul.gd#L91)
  also passed, 1,251 assertions.
- The final [headless Workbench controls](../../../godot/tests/test_foundry2_controls.gd#L96)
  passed 129 checks. Live mouse gestures set B0 at 343 and erased
  it at 686. Q0 was low at 685 and high at 1027. AUTO and MIX 1
  changed at 1028 and 1029. Generation stayed at 3 until Restore.
- A [separate save test](../../../godot/tests/test_foundry2_order_save.gd)
  adds only a test file over the evaluator revision. The paused mouse
  set MIX 1 and LIMIT 1, then saved and reopened in another Workbench
  generation. Both 13-cell discs returned. At tick 4501, the tray
  contained 88 Brine, 71 Verdigris Copper, zero Oil and zero Tar.
  The face showed one, LIMIT alone was bright, PRICE was 46 and
  HEAT 16. All 29 checks passed. This headless run has no GPU
  evidence. Its exported CYSSTRAT v2 SHA-256 was
  `6aaa5c529c660145a5ac15d7097629b9d97d3dcc0cf4132f24f547c06bb13ea7`.
  The payload still matches the 7,667,712-byte baseline. Ten edit
  rectangles represent the two discs. A base-plane hash alone does
  not describe a player's program.

Use an empty export folder for this optional start. The test writes
**One Bath.cysstrat** there and removes its uniquely named test save.

```powershell
$env:CYBERSAND_PIXELBOATS_OUTPUT = 'C:\cs-foundry\build\one-bath'
& $engine --headless --path godot -s res://tests/test_foundry2_order_save.gd -- --lighting --panorama --independent-simulation
```

## LF2-J05 · 23:52 UTC · Two complete circuits of the stored branch

**Verified for the specific two-word program.** In
[the two-worker loop trial](../../../godot/tests/test_foundry2.gd#L34)
remove STEP at tick zero, set LOOP and SWAP, wet RAM B WR at 450,
erase it at 870 and issue STEP at 1150. B1 remained high without
the write signal. Neither press had run before STEP. Clear AUTO at
10000 during the final stroke. Full map, 13,200 ticks, zero failures.

| Native lead | Rising ticks |
| --- | --- |
| Brine stroke → local arrival | 2089 → 2270, 7197 → 7378 |
| Oil stroke → local arrival | 4817 → 4998, 9925 → 10106 |
| Common ACK | 4310, 6674, 9418, 11782 |
| PRICE input | 3986, 6350, 9094, 11458 |
| HEAT input | 3294, 8402 |

The long automatic clear was high at samples 6940–7000 and
12040–12100. Count returned to zero after each second receipt.
At 12500 the Seals were clear while the panel was still changing.
By 13000 the face was back to zero, the next choice was Bath and
the racks held all four PRICE results and two HEAT results.
The return to zero is visible separately from cumulative work.
Different loop lengths, changes during read and deliberate
simultaneous commands are outside the verified envelope.

## LF2-J06 · 23:52 UTC · Portable Windows run

From repository HEAD 2211a6df3d, Python 3.13 with NumPy ran
`python tools/windows/logic_foundry2_package.py DEST C:\Godot47`.
Both generator pairs were byte-identical in the archive staging tree.
The 1600 × 900 Vulkan 1.4.312 Forward+ run on NVIDIA TITAN RTX
with Rapier 0.35.2 passed 112 checks, wrote 19 views and captured
the two local ARRIVED lenses at 1083 and 3422. It cut and restored
the Q0 trunk, saved and reopened the layered map, ran the unmodified
program and restored fresh trays. Counts are occupied cells in the
[tray window](../../../godot/tests/test_workbench_foundry2.gd#L4).
The prefix value is a bit mask. The numeral is the visible decoded frame.

| Tick | Event | Oil / Brine | Tar / Verdigris | Prefix | Face |
| ---: | --- | --- | --- | ---: | ---: |
| 652 | Q = 171, Oil selected | 0 / 0 | 0 / 0 | 0 | 0 |
| 1702 | Oil deposited | 99 / 0 | 71 / 0 | 0 | 0 |
| 2989 | Bath selected | 99 / 0 | 71 / 0 | 1 | 0 |
| 4402 | Brine deposited | 99 / 96 | 71 / 71 | 1 | 1 |
| 6352 | Two returns | 99 / 188 | 71 / 71 | 3 | 2 |
| 8501 | Third return | 99 / 188 | 71 / 71 | 7 | 2 |
| 11602 | Stopped at four | 196 / 188 | 71 / 71 | 15 | 4 |

Thus delivery two to each bed added liquid without transforming
another 71 tiles. The counted unit is an arrival. At halt RUN was
dark, LIMIT lit, PRICE 46/105/163/230 and HEAT 16/37/0/0.
The decoder already points at word five. Inhibition stops that
selection from spending a fifth dose.

After the successful Workbench record, Godot reported one
`f.is_null()` at `_save_to_cache` in shader_rd.cpp:695 during
shutdown. Process exit was zero. The native run, views and saved
start were present. The cause of the shader cache write is unknown.

| Portable file | SHA-256 |
| --- | --- |
| CyberSand-Logic-Foundry-II-2211a6df3d.zip (138,060,646 bytes) | `6b7335f4b676ce2fb571efa768ac7386c022f7187b189a7ab44e27d5d59d2273` |
| Logic Foundry II.cysstrat | `da6860fd07ec004bf84e6f740012a7a88444d01c727eb0fba1c3cf1d315de66d` |
| receipt.json | `a496e7247602fd0364907691dd8c1c77588e193b3c760ddcc4be2219a3dc920e` |

### 23:53 UTC · Extract and launch

Archive CRC passed. Extracted into a separate folder containing a
space, verified all 5,290 listed SHA-256 entries and tried the copied
launcher with a wait and a read-only startup script to observe the
ordinary feature launcher. The packaged profile's Foundry-II-copy
and the extra Foundry-II-One-Bath test save both decoded as layered
documents. The application opened foundry2, paused at 1536 × 1664,
Oil 16, radius two, Vulkan on the TITAN RTX. No errors in the new
launch log. The earlier cache diagnostic did not recur in this
check. Timeout 225 seconds. The extracted working folder supplied
locally has the optional one-Bath preset under My starts. The ZIP
contains the original start and the instructions for making the edit.

The executable, generator, map files and desktop test in the ZIP
use 2211a6df3d. Subsequent repository additions are the edited
save test, retrieval questions and evidence. No generated archive,
personal profile or native library changes belong to this delta.
