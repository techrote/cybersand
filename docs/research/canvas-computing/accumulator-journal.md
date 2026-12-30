---
title: Logic Foundry V2 registered additions and delivery timing
status: Current
document-kind: guide
scope: Four-stage physical byte accumulation after accepted events, editable Oil sockets, reset and ALU settling evidence
canonical-for: [logic-foundry-registered-additions]
last-reviewed: 2026-12-29
related-documents: [memory.md, circuits.md]
---

# A register that supplies the next addition

Each [accumulator](../../../tools/worlds/foundry2_accumulator.py#L176)
has four rows of eight full adders and eight Seal Relays per row.
A delivery enters on the west. One row stores its computed byte. That
physical row of Seals supplies the next row's west operand. No one
re-enters a result or restores a hidden state between deliveries.
After four accepted pulses the rows hold until cleared. This is a
finite pipeline. No instruction pointer or general backward bus is
present.

## LF2-A01 · Read and edit the recipe

Use the Play plane, Oil 16, radius 2. Pause first for precise placement.
Each amber or cyan value row reads left to right, weights 1 to 128.
Fill a socket to include its weight. Erase the same circle to remove it.
Edit an ingredient before admitting its row. After admission, changes
to its socket change the live arithmetic above that row's register.
The previously stored byte still supplies the next addition.

| Register | Initial A | Event 1 | Event 2 | Event 3 | Event 4 |
|---|---:|---:|---:|---:|---:|
| PRICE | 5 | +41 → 46 | +59 → 105 | +58 → 163 | +67 → 230 |
| HEAT | 9 | +7 → 16 | +21 → 37 | +64 → 101 | +69 → 170 |

In the [integrated routing](../../../tools/worlds/logic_foundry2.py), PRICE at (40,1302) accepts every
delivery and HEAT at (770,1302) accepts only Brine deliveries. These are
independent stage indices. After one non-Brine delivery and one Brine
delivery, for example, PRICE should hold 46 and 105 while HEAT should
hold 16. The standalone runs below send identical command sequences
directly to each rack. They do not exercise the upstream sorting or
the integrated return lines.

Use local coordinates relative to the 720 × 300 rack origin. Columns
`i = 0…7` and stages `n = 0…3` both start at zero. The numbered hold
lamp reports stage admission. The eight register lamps report the
result. A hold lamp can precede the arrival of the stored data.
C8 is the live carry out. Only the low eight bits enter the next row.

| Cell or socket | Local x | Local y |
|---|---:|---:|
| Incoming event, active from west | −1 | 14 |
| ZERO, one-shot liquid input | 20 | 4 |
| Seed weight i | 132 + 58i | 13 |
| Ingredient weight i | 146 + 58i + 28n | 13 + 70n |
| Stage admission Seal | 71 + 16n | 32 + 70n |
| Live sum bit before admission | 146 + 58i + 28n | 45 + 70n |
| Stored Seal bit | 160 + 58i + 28n | 75 + 70n |
| Stored lamp sample | 174 + 58i + 28n | 75 + 70n |
| Carry tap | 672 | 39 + 70n |

For manual reset stop sending deliveries, then wet ZERO. Its Moist Cell
fires once. Erase the socket and allow the reset to traverse every row
before admitting another event. The test uses 48 wet ticks and 612 dry
ticks. Each separated short input is a delivery command. Avoid issuing
a reset at the same moment as a delivery. The merge uses XOR and a pair
of overlapping commands can cancel or shorten each other.

## LF2-A02 · Build the stage and locate a broken wire

The [input circuit](../../../tools/worlds/foundry2_accumulator.py#L22)
puts a single Oil Float 286 under a sealed 13-cell Oil disc. ZERO uses
a Moist Cell 224 instead. A Seal feeds a short command forward while
three adjacent Delay Cells schedule its release. This stretches the
command to a bounded long one. The [stage selector](../../../tools/worlds/foundry2_accumulator.py#L44)
samples a signal both directly and after a Delay Cell. Coincidence Gate
296 opens the reset path if both are high. Fork Relay 295 admits a
delayed pulse if the direct command has already fallen.

A previous-row Seal is required after row one. A further Fork blocks
a second capture by a completed row. A delayed admission Seal allows
the first pulse through and arms the following row. These control
paths use the [same pulse and retention rules](memory.md) as the first
Foundry. The reset and write wires cross southbound sum bits. Two
local delayed-level tests guard each bit against brief crossing noise.

Each [adder slice](../../../tools/worlds/foundry2_accumulator.py#L95)
uses the [ripple construction](circuits.md). The carry flows east and
the sum travels south. The output register is displaced 28 cells east
so its stored bit becomes the next adder input on a clear vertical
line. To break one such connection, remove only an Odd Gate on that
line just below the stored Seal. A useful bench example is local
(334,83), weight eight from the first row into the second. Restore
Odd Gate 297 before resetting and trying again.

## Experiment log

All entries below are UTC, 29 December 2026, branch
`feat/logic-foundry`, local accumulator, fixture and journal over
`715a66ae7849b21e7b304df7b7c9f1ba2ebefca1`. Windows x64, Godot
4.7.stable.official.5b4e0cb0f, headless, native DLL SHA-256
`2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`.
The fixture uses an 832 × 384 native World, Wave Flow and bridge
default liquid policy, with a fixed full simulation window. It paints
a real Moist Cell socket to generate input pulses independently of the
plant. It directly observes compact state. This does not measure
factory throughput or Vulkan rendering.

### 23:20 · Reuse without persistent feedback

The 294–299 graph reads from west or north. Synaptech can transmit a
pulse back across the rack, but its Moore coupling and refractory
period make it a poor candidate for carrying eight independent,
sustained values through active carry lines. This is a design inference,
not a proof of impossibility. Instead, build four independent rows and
turn each register into a real operand. Keep the earlier rows visible
so a dropped delivery or cut wire can be found.

### 23:23 · The last zero was ambiguous

With 9 and ingredients 7, 21, 64, 155, the first run held 16, 37, 101
and zero. The final sum 256 truncates to zero. An uncaptured fourth row
would also read zero. Changed the last ingredient to 69 so the expected
fourth result is 170. A fifth pulse must not append anything.

### 23:25 · Admission precedes writeback

The first strict run reported a failure 300 ticks after event four.
All four admission flags were high but the stored HEAT byte still read
zero. At the later sample the Seals and lamps read 170. A command
must first travel down the stage chain and then across its register.
Do not infer completion from the admission flag alone.

### 23:27 · Measure before issuing the fifth event

Reran both profiles with the [readback fixture](../../../godot/tests/foundry2_accumulator.gd#L68).
The first four arrivals were 300 ticks apart. The observer watched the
last byte between 300 and 519 ticks after the fourth command. HEAT
first matched 170 at +355 and PRICE matched 230 at +346. Both retained
the match at +520, still without a fifth pulse. Earlier rows were already
readable at +300. These are observed delays for the bench, not hard
bounds for a differently routed input line.

| Bench | Origin | Workers | SHA-256 of generated rectangle list |
|---|---|---:|---|
| HEAT | (40,24) | 1 | `c03b6d51fd274e9431d9cb8e1aa8aadd5171b430907c71a0bc8998a60c2ca5c3` |
| PRICE | (53,35) | 2 | `707168480189190164bb66bdcafe8fed2aa9f925d40e593b9cfd7e2f3caa86d6` |

The admission flags progressed 0, 1, 3, 7, 15. In the HEAT run, erasing
seed A0 changed 9 to 8 while the stored sequence stayed 16, 37, 101,
170. A subsequent delivery did not rewrite it. ZERO cleared all four
rows. Four new events yielded 15, 36, 100 and 169. After a second clear,
removing just the weight-eight wire at bench (374,107) left 15 in the
first register but passed 7 down to the next operation. The second row
therefore stored 28, compared with 36 before the cut. The lamps agreed
with their source Seals after the settling intervals.

The PRICE run also held all four results when the seed changed from
5 to 4. Clearing and repeating gave 45, 104, 162 and 229. Both standalone
runs passed in 63,097 ms total, through tick 6,740 for HEAT and tick
5,140 for PRICE. The test runner returned zero errors.

### Reproduce

Use Python 3.13 with NumPy 2.5.5, the official Windows Godot 4.7
console and the native library above from the source root. The commands
use an isolated local profile. No process timeout was imposed.

```powershell
python tools/worlds/foundry2_accumulator.py
$env:APPDATA = (Resolve-Path 'build/acc-v2').Path
$env:LOCALAPPDATA = $env:APPDATA
& C:\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry2_accumulator.gd
```

## LF2-A03 · Live Oil and the upper arithmetic deck

### 23:35 · A single edit can ripple through every bit

The [Oil conversion](../../../tools/worlds/logic_foundry2.py#L17) changes the
editable operands and mode controls. Internal Brine references in the
[adder](../../../tools/worlds/foundry_logic.py#L59) and
[operator decoder](../../../tools/worlds/foundry_display.py#L21)
stay sealed. On Play, use Oil 16 at radius 2 to set or erase the
same disc to clear. For bit i, A is at (176 + 136i,131) and B at
(214 + 136i,131). INV is (72,151) and BIT is (116,167).

The [transition fixture](../../../godot/tests/test_foundry2_fast.gd#L42)
uses the [map loader](../../../godot/tests/test_foundry.gd#L28) to
install rows 0 through 415 at their authored coordinates. It runs a
single 1536 × 416 World per worker configuration. The first case
uses the untouched start. For each subsequent case only changed pads
receive a radius-two Oil or empty stamp between simulation ticks.
Several stamps in one case act together. For real mouse gestures
see the [Workbench input test](../../../godot/tests/test_foundry2_controls.gd).

For each edit, measure the start of the last uninterrupted run of
correct samples ending at +850. Tick 1 means correct from the first
sample, which includes unchanged values. A group is correct only if
all its probes meet the expected digital state. The test prints
the first Q and C8 match and the full sequence of byte and carry changes.

| Group | Native state_a probes |
|---|---|
| Q | Eight bus bits at (214 + 136i,390), high from 240 |
| C8 | Masked unsigned carry or no-borrow at (1461,268), high from 240 |
| Digits | Green one, amber zero and common filament samples at (211,355), (254,330) and (270,357), repeated every 136 cells, plus C8 at (1461,286). Lit from 48 |
| Operator | Four one-hot decoder leads at (1327 − 16i,183), high from 240. Four mode lamps at (1361 + 35i,226) and 25 glyph pixels at (1345 + 19c,274 + 27r), lit from 48 |

With 255 + 0 steady, wet B0 alone. The carry tap rose at +155
while the byte still read 255. Successive Q samples were 254 at +254,
252 at +259, 248 at +261, 240 at +263, 224 at +265, 192 at +267,
128 at +270 and zero at +273. The sampled lamps were all correct
at +345. Capturing a word on the rising carry would have stored
the previous result. Keep writes disabled during changes.

### 23:36 · A false match in subtraction

Leaving those operands in place and setting INV changed the operation
to 255 − 1. At +252 the byte and no-borrow flag both matched 254 and 1.
At +254 the byte dipped to 126. It recovered at +255. The lamps took
longer to catch up. An earlier edit of B0 in 93 + 78 changed the result
from 171 through 170 and 168 to 172. Erasing the same plug produced
173 and 175 before restoring 171.

The timings use the Windows native library and Godot console above,
headless, with the same Wave Flow settings and fixed simulation window.
The uncompressed V2 Play SHA-256 was
`3f716d8da64034104bf12764f0394ed2b5618fbe483444863c62f3657cc49929`.
The upper 416 rows alone hash to
`ec878f3c10b39fbbb598b6c8287e868da156b856f756772cd059f6b83e600d87`.
The fixture uses a local Foundry II delta over the revision above.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Force 'build/acc-v2').FullName
$env:LOCALAPPDATA = $env:APPDATA
& C:\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/test_foundry2_fast.gd
```

Append `-- --serial` to use one native worker instead of two.

### 23:38 · Two-worker trace through tick 11,900

The two-worker trial passed all 14 cases in 193,935 ms on the shared
desktop, with no process timeout. It also checked the input leads and
individual generate and propagate bits after each 850-tick interval.
The table follows the exact edit order. Q and C8 show final values.
All other numeric columns show ticks since that row's edit.

| Operation | Q | C8 | First joint match | Q steady | C8 steady | Digits steady | Operator steady |
|---|---:|---:|---:|---:|---:|---:|---:|
| 93 ADD 78 | 171 | 0 | 263 | 263 | 1 | 331 | 276 |
| 93 ADD 79 | 172 | 0 | 261 | 261 | 1 | 321 | 1 |
| 93 ADD 78 | 171 | 0 | 261 | 261 | 1 | 322 | 1 |
| 0 ADD 0 | 0 | 0 | 259 | 259 | 1 | 328 | 1 |
| 255 ADD 0 | 255 | 0 | 259 | 259 | 1 | 298 | 1 |
| 255 ADD 1 | 0 | 1 | 273 | 273 | 155 | 345 | 1 |
| 255 SUB 1 | 254 | 1 | 252 | 255 | 137 | 309 | 352 |
| 0 SUB 1 | 255 | 0 | 273 | 273 | 155 | 304 | 1 |
| 93 SUB 93 | 0 | 1 | 275 | 275 | 157 | 333 | 1 |
| 170 XOR 170 | 0 | 0 | 122 | 257 | 122 | 327 | 312 |
| 170 XOR 85 | 255 | 0 | 255 | 255 | 1 | 288 | 1 |
| 170 XNOR 85 | 0 | 0 | 253 | 253 | 1 | 321 | 334 |
| 7 XNOR 93 | 165 | 0 | 259 | 259 | 1 | 327 | 1 |
| 93 ADD 78 | 171 | 0 | 238 | 259 | 1 | 327 | 354 |

In subtraction, Q = 0 and C8 = 1 together indicated unsigned equality.
Changing 93 − 93 to 170 XOR 170 made C8 fall at +122, leaving the
expected byte and carry. Q nevertheless changed at +223 and only
settled back at zero at +257. Sampling the bus for 100 consecutive
ticks could therefore misidentify a transient as a settled result.

**Provisional timing.** In this sequence, Q and C8 settled together
within 275 ticks, the digit samples within 345, and every monitored
group within 354. The final 497 samples per trial were correct.
The 850-tick observation interval provides margin for these cases.
Use it after the last edit when checking these examples. Earlier
intermediate values can still trigger connected machinery. Disable
dispatch and writes before making a change that could spend stock.

This measurement covers threshold crossings at selected cells on
the cropped deck. It excludes the delivery registers, factory timing,
Vulkan frame latency and brightness across entire lamp faces. It
does not bound every operand transition, cell placement, world size,
or interaction with further edits.

### 23:41 · Repeat with a single worker

The one-worker run passed the same 11,900 ticks in 352,184 ms.
All 14 trace lines matched the two-worker run exactly, including
each intermediate Q or C8 change, first matches and group timings.
To compare a replay, retain the lines containing `changes[t,Q,C8]`
in order, each ending in one LF, and compute SHA-256 over their UTF-8
bytes. Both runs yielded
`68c46086af9f7780f283a90a259258f6b2defbe7b5788f899213785bce11e791`.
Concurrent desktop work varied during the runs. Elapsed times are
included for reproduction only.
