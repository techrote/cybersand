---
title: The Logic Foundry
status: Current
document-kind: guide
scope: Opening, modifying and replaying the editable material computer on Windows
canonical-for: [logic-foundry]
last-reviewed: 2026-12-29
related-documents: [WIP-JOURNAL.md, materials.md, circuits.md, memory.md, display.md, plant.md]
---

# The Logic Foundry

The sleeper ship's recovery deck uses an **eight-bit material computer** to
decide which cassettes to spend, when to dose Oil and whether the greenhouse
gets recycled Water. The arithmetic, state and display are all editable
Play cells. An existing Workbench equipment block services the liquid loop.
There is no map script running the calculation.

## First run

1. On a Windows x64 Vulkan desktop extract the entire ZIP to a writable
   folder. Run **Open The Logic Foundry.cmd**. It uses Godot 4.7 Forward+
   at 1600 × 900 and a local Profile. From a matching checkout open Shared
   Workbench, then **Maps → The Logic Foundry**. Use the Observer camera.
2. Press **P**. Read the top row **from the left**, with weights 1, 2, 4,
   8, 16, 32, 64, 128. A lit green bar means one. The default **93 + 78 =
   171** gives **1 1 0 1 0 1 0 1** and a plus on the 5 × 5 panel. Brief
   wrong numbers during propagation and fading lamps are visible.
3. Follow the two middle rails while the startup delays fill. Q0 enables
   the glass release. Recovered glass and sorted metal together release
   the bolts. Their filings work the coolant shutter. Steam reaches the
   bell and cold fins. Q1 starts a salt wash. Brine releases the cistern,
   wet moss starts the pump and Q7 with remembered steam enables the
   return nozzle. The pipe starts empty. Watch the separate program strip
   open a short Oil window. Give the plant about 1,800 simulation ticks
   (30 seconds at 60 ticks/s). Use **Home** to see the whole machine.
4. Pause with **P**. Middle-drag to pan, wheel to zoom, **Shift + wheel**
   for fine steps. Use **Show tools** if needed. **Restore start** rebuilds
   the setup and replenishes consumed stock. **Ctrl+S** under a fresh name
   keeps an editable starting layout. Active latches, fluid ledgers and
   spent links reset on loading. The package includes a spare
   **My starts → Foundry-copy** and the same **Logic Foundry.cysstrat**.

## Change the calculation

**Pause before every edit.** Select Paint, the **Play** plane, **Brine 24**
and **radius 2**. The map opens with these brush defaults. Left-click a socket centre once to set it. Right-click to
empty it. The running brush rejects Brine. Undo with **Ctrl+Z** while paused.
Use radius **0** for one-cell repairs and patches. Return to radius 2 for pads.

On a fresh start fill B0 at **(214,131)**. Resume. **93 + 79 = 172**.
Both dispatch bits are now low. The automatic counter waits and the Oil
tray stays empty. Erase the same plug and resume to see the response.
To change several inputs without spending the initial stocks, edit before
the first tick. During a running experiment dry the dispatch keys at
(756,445) and (742,445) and AUTO before changing data. Allow 850 ticks
to settle after an edit before storing the result. The tested allowance
includes the lamp tails. Removing power cannot reverse an earlier release.

| Control | Centre in Play cells | Reading |
|---|---|---|
| A and B, slice i = 0…7 | (176 + 136i,131) and (214 + 136i,131) | Wet adds weight 2 to the power i to that operand |
| INV and BIT | (72,151) and (116,167) | 00 ADD, 10 SUB, 01 XOR, 11 XNOR |
| C8, amber lens | (1461,286) | Carry for ADD, A ≥ B for SUB, dark otherwise. SUB with zero result and C8 high means equal |
| A CLR and WR | (65,483) and (128,483) | Clear then write Q0…Q3. Hold each for 200 ticks followed by 180 dry. WR alone sets bits and leaves earlier ones set |
| B CLR and WR | (65,586) and (128,586) | The second row has independent controls and the same timing |
| AUTO | (168,695) | Runs when wet and Q0 is high. Drain for 300 ticks after erasing |
| ZERO and STEP | (65,695) and (117,695) | With AUTO off, wet for 100 ticks, then dry for 240. Each contact is one command. Workbench **.** advances one simulation tick |

## Three one-cell experiments

- **Break dispatch.** Before Play erase the diode at (405,414). The result
  remains 171. Salt still dissolves but the glass cassette stays intact.
  Fit Diode Plate 294 to repair it.
- **Draw a pixel.** Erase (1344,270) in ADD. The top left pixel joins the
  plus. Refit 294 to restore the original ROM. The [display guide](display.md)
  maps all 100 sites and explains lens afterglow.
- **Reprogram the dose.** Replace 294 at (338,770) with Odd Gate 297.
  The remaining toggle at step five turns the output on instead of off.
  Replacing both that first diode and (497,770) with 297 suppresses the
  whole dose. The [program table](memory.md) gives all eight patches.
  This counter saturates at eight accepted commands. The amount delivered
  depends on actual transport. It does not count grains.

## Rebuild, inspect and extend

The [editable manifest](../../../godot/data/exemplar_maps/foundry.json)
and [compressed Play plane](../../../godot/data/exemplar_maps/foundry.play)
are built by [logic_foundry.py](../../../tools/worlds/logic_foundry.py).
Edit the generators for lasting source changes. From the repository root
(or **player** in the evaluator) with Python 3.13 and NumPy 2.5.5, run
`python tools/worlds/logic_foundry.py` to replace both files. A new setup
save is independent of those files. The launcher needs no Python.

| Look up | Evidence |
|---|---|
| [Port, state, timing and supply tables](materials.md) | [Circuit arrangements, crossing and carry](circuits.md) |
| [Registers, tape and counter](memory.md) | [Timing trials and missed resets](memory-journal.md) |
| [Decoder, pixel matrix and scenery](display.md) | [Display and Workbench gestures](art-journal.md) |
| [Recovery, liquid links and actor equipment](plant.md) | [Plant trials, dry and cut controls](plant-journal.md) |
| [Searchable records by ID and alias](retrieval-index.json) | [Integration log, failures and measurements](WIP-JOURNAL.md) |

The application is a fixed eight-bit datapath with a patchable sequencer,
two four-bit stores and four editable 25-bit glyphs. There is no instruction
fetch or general-purpose CPU. The registers have visible outputs and no
automatic write-back to the operands. A held shutter may cycle. The three
liquid links fire once per installation. The gallery consumes real stock.
Recheck timing after moving a crossing or changing a liquid policy.

Windows evidence uses integrated source
`99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b` with the complete authored map at
`ed480b1d4111401b095c4b7251473d90d11eaa6f`. Native DLL SHA-256
`2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`.
The package's **receipt.json** identifies its exact revision, runtime,
GPU and trial. **Views** contains nine captured frames. **SHA256SUMS.txt**
covers the initial files before the first user launch.

With a matching Godot 4.7 console executable on PATH as `godot`, run these
from a checkout with Git LFS materialized. For the last command choose
an unused destination and the directory containing both Windows editor
executables. The builder reads committed HEAD, imports a fresh project,
rebuilds the map, runs the Workbench trial and checks the resulting ZIP.

```powershell
godot --headless --path godot --import
godot --headless --path godot -s res://tests/test_foundry_cells.gd
godot --headless --path godot -s res://tests/test_foundry.gd
godot --headless --path godot -s res://tests/test_foundry_banks.gd
godot --headless --path godot -s res://tests/test_foundry_controls.gd
godot --path godot --rendering-method forward_plus --rendering-driver vulkan -s res://tests/test_workbench_foundry.gd -- --lighting --panorama --independent-simulation
python tools/windows/logic_foundry_package.py C:\FoundryTrial C:\Godot47
```
