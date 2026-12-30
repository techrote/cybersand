---
title: Logic Foundry III shared-address RAM and dual-rail writeback
status: Current
document-kind: guide
scope: Four words of four stock Seal Relays, address decoding, shared read bus and qualified write pulses
canonical-for: [logic-foundry-shared-address-ram]
last-reviewed: 2026-12-30
related-documents: [memory.md, accumulator-journal.md, circuits.md]
---

# Four words behind one two-bit address

## LF3-R01 · Wire a rack

Place [`ram(m,x,y)`](../../../tools/worlds/foundry3_ram.py#L115) on a clear
640 × 432 rectangle of a version-2 map. Two binary inputs select one
of four words, both for reading and writing. The amber lamps show all
sixteen held bits. A green SEL lamp marks the addressed row. Green Q
lamps along the bottom show only the selected word. The paired lights
at the top show arriving commands, cyan for ONE and amber for ZERO.
Bit weights run from one on the left to eight on the right.

The [ship installation](../../../tools/worlds/logic_foundry3.py#L16)
places the top left at (624,352). Coordinates below name actual circuit
cells. For a different installation add the displacement of the rack.
Bit i and row n both run from zero through three.

| Function | Relative coordinate | Installed coordinate |
|---|---|---|
| A0, A1 from west | (0,20), (0,36) | (624,372), (624,388) |
| Clear all from west | (0,52) | (624,404) |
| ONE from north | (132 + 136i,0) | (756 + 136i,352) |
| ZERO from north | (156 + 136i,0) | (780 + 136i,352) |
| Select gate sample | (70,110 + 80n) | (694,462 + 80n) |
| Stored Seal | (192 + 136i,128 + 80n) | (816 + 136i,480 + 80n) |
| Amber lamp sample | (182 + 136i,139 + 80n) | (806 + 136i,491 + 80n) |
| Shared Q to south | (204 + 136i,431) | (828 + 136i,783) |

Feed the west ports from one cell to their left. End each incoming
Synaptech 146 track one cell above its north port. A0 selects the low
address bit and A1 the high bit. For example, A0 dry and A1 wet on
the bench select row 2. Keep the address steady from before the first
return pulse until after the last bit has settled. The ports have
no separate write clock. The [CPU wiring](../../../tools/worlds/foundry3_cpu.py#L135)
routes the selected word into the arithmetic inputs and returns the
result through the eight north tracks.

| ONE pulse | ZERO pulse | Selected bit |
|---|---|---|
| No | No | Retain the previous value |
| Yes | No | Write one |
| No | Yes | Write zero |
| Yes | Yes | Avoid this combination. Arrival order can affect the result |

To replace a whole word, send one command on each pair. To preserve
part of a word, leave those pairs idle. To clear all words, stop
sending data and raise the master clear separately. On the standalone
bench hold it for 200 ticks, then release for 550 ticks. The master
clear and a selected ZERO meet at XOR and can cancel if they overlap.

## LF3-R02 · Trace a write and a read

[The decoder](../../../tools/worlds/foundry3_ram.py#L21) starts each row
with a sealed Brine reference. At local y = 76 + 80n, x = 35 and 62,
each stage tests an address bit. Coincidence Gate 296 admits a required
one. Fork Relay 295 admits a required zero. The two tests in series
produce the four mutually exclusive row signals after settling.

Each [input stretcher](../../../tools/worlds/foundry2_accumulator.py#L33)
uses a Seal and a chain of three Delay Cells to turn a short pulse into
a longer level. A [storage slice](../../../tools/worlds/foundry3_ram.py#L37)
gates each level by row select and uses [delayed qualification](../../../tools/worlds/foundry_memory.py#L15)
before it reaches the stored Seal. This matters because changing the
address can cause brief activity on [crossed wires](circuits.md#lf-c02--the-five-by-five-crossing).
The qualifier tests overlap at two times. Closely spaced glitches can
imitate that pattern. Avoid switching addresses while a write is arriving.

```text
ONE  -- stretch -- AND SEL ---------- qualify ---- west  \
                                                        Seal -- AND SEL -- XOR -- south Q
ZERO -- stretch -- AND SEL -- XOR -- qualify ---- north /                  ^
                              ^                                            |
                         master clear                               Q from above
```

The [Seal rule](../../../native/src/world_compound_kernels.inc#L134)
stores a one on a west signal, resets on a north signal and otherwise
holds. The read gate lies four cells east of each Seal. The row
contributions combine at the descending Odd Gate 297 bus. With one
selected row, XOR passes its bit, including zero. A transient on the
read bus while changing addresses need not indicate a changed Seal.
Compare the amber indicators against the green output after settling.

## LF3-R03 · Native experiments on 30 December 2026 UTC

**00:02.** A first trial used 20 Odd Gates above each input, in a
736 × 512 native World with two workers. It stored 5, 10, 15 and 9,
replaced the first word with 10, zeroed the third, then wrote 5 into
the low three bits of the second. Its previous high bit survived,
giving 13. The master clear returned all four words to zero. Another
write gave 7. This earlier 11,600-tick design passed but had yet to
exercise the excitable return rail or observe intermediate changes.

**00:04.** The [final fixture](../../../godot/tests/foundry3_ram.gd#L99)
replaced the input leads with twenty Synaptech cells per track. Each
track starts at its own Moist Cell under a radius-two Oil socket.
The two address sockets and CLEAR use Oil Floats. No state bytes are
preloaded. The [watch loop](../../../godot/tests/foundry3_ram.gd#L30)
checks all sixteen Seals each tick through address changes and writes,
allowing only explicitly addressed bits to change. The common clear
is checked at its endpoint. Logic and lamp thresholds are 240 and 48
in state A.

**00:05–00:07.** Two placements passed the same 20,880-tick sequence,
exit zero. Both loaded four distinct words, traversed all twelve
directed address changes, and retained every word. Pulses sent with
successive start offsets of 0, 19, 47 and 88 ticks replaced 5 with
10 and back. A simultaneous overwrite, writing zeros and a masked
write then gave the four words 10, 13, 0 and 9. The four shared read
bits and their lamps matched each selected value. After master clear,
cutting the first ONE Odd Gate prevented a write to row 1. Replacing
297 and repeating the same pulse yielded 1. A subsequent full write
yielded 7.

| Rack origin | World | Workers | First ONE high ticks, raw / widened / lamp | Elapsed ms |
|---|---|---:|---|---:|
| (624,352) | 1280 × 800 | 2 | 8 / 88 / 166 | 38,808 |
| (53,49) | 736 × 512 | 1 | 8 / 88 / 168 | 111,537 |

The sample points were local (132,0), (143,20) and (152,29). The lamp
remained visibly active long after the pulse. The bench waits 550 ticks
after changing address and checks a simultaneous write 600 ticks after
wetting the data pads, including 48 wet ticks. It checks staggered writes
600 ticks after releasing the final pad. These are tested observation
windows. They exclude propagation along the long CPU return paths,
continuous high data, overlapping clear and write, and changes of
address in flight. Use the held read bus for persistent levels.

### Reproduce

Local delta on `feat/logic-foundry` over
`fd2703ecdcabfed4a81821cdeed3deee8d3acb49`. Windows x64,
Godot 4.7.stable.official.5b4e0cb0f, Wave Flow, bridge default liquid
policy, entire World simulation window, no process timeout. Run each
headless command separately from the source root. The installed option
matches the actual RAM coordinates in an otherwise isolated bench.

```powershell
python -B tools/worlds/foundry3_ram.py
$env:APPDATA = (Resolve-Path 'build/ram3').Path
$env:LOCALAPPDATA = $env:APPDATA
& C:\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry3_ram.gd -- --installed
& C:\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry3_ram.gd -- --shifted
```

| Artifact | SHA-256 |
|---|---|
| Native Windows DLL | `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447` |
| RAM generator | `3be5aae89b959ac7b64bb7f61d31a18faa048b7a1e2a3dfb2269b360ac70b50e` |
| GDScript bench | `229e1fc521917770c4b36cbcd131f4d0c1a3c8a7d9274864606c18516b005b8e` |
| Generated Play rectangle list | `e6eb3b8e6e8767a1a4ebb58462be35392a6b488f18494bcc3ac610836aa514ca` |
