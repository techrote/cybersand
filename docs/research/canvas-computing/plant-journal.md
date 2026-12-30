---
title: The Logic Foundry production experiments
status: Current
document-kind: guide
scope: Chronological plant trials, negative controls and evidence boundaries for the authored machine
canonical-for: [logic-foundry-plant-journal]
last-reviewed: 2026-12-29
related-documents: [plant.md]
---

# Production experiments

## 2026-12-29 22:30 UTC · layout and source checks

On Windows x64, branch `feat/logic-foundry` at `99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b` plus local work, read Stockworks and its Vulkan assertions, Smartlab, Reaction Atlas N06/N34/N37, and the native stock and power kernels. The idea was to meter products into a second production line with a sacrificial floor. A diode rail above that floor also blocks loose stock. Instead, use the rail and its hanging cassette as the product itself. Count arrivals in a separate pan, combine them with ore inventory, then control a water shutter. Reserve a second independent port for salt recovery.

Two authoring traps found before running the apparatus. A Steam Bell reads a cell **below** it, so a flat cap of fins can starve the detector. Leave a separate bare inspection bay. Also, `tools/exemplar_maps/art.py:357–364` substitutes Memory Mesh for Synaptech next to shutter heads on write. A directly coupled Diode Plate avoids silently reducing a repeating shutter to one event.

## 2026-12-29 22:33 UTC · a false release in the native fixture

Tested the two feeds together, then a completely unpowered copy at the same position. Both showed 107 Water cells in the boiler and 109 in the salt basin by tick 50. Checking the first ten ticks found the hand-placed curtain disintegrating while the input diode stayed at zero. At tick zero a Shutter Cell had b = 0. The diagnostic rectangle API defaults its explicit b argument to zero whereas normal painting seeds b = 1 for a closed head and b = 48 for a slat. Switched the whole fixture to ordinary radius-zero `emit_disc` and repeated. The idle copy now kept both shutters closed, no steam and no brine to tick 400. Another trap is the finite demo bridge, which refused x = 1025. Native pressure-cell inspection exposes the stored a register even where a pressure observation is unavailable. Read the real adjacent slat for mechanical movement.

## 2026-12-29 22:35 UTC · move the sensors to the product

With both physical keys set, the first version admitted 78 glass grains through the filter and all 98 new filings, but had not acknowledged 120 Brine and 1012 Steam cells together at tick 1200. Brine formed near (125,339) at the foot of the salt heap. The original probe on the opposite wall at (232,319) finally latched by tick 2000. The original reflux chamber was too wide to feed the far fins reliably. Moved the probe to (125,340), the bell from x = 591 to 542 and the curtain from x = 619 to 559, reducing the hot leg to 29 cells of Hearthstone. The next run had the Brine latch and 128 glazed joints by tick 250, the Steam latch by 600, active dew at (569,218) by 900, and 16 coolant, 7 vapour and 20 leach slat transitions by 1200. These are plant-only native samples, before adding equipment, not universal propagation times. Test environment and reproducible successor fixture below.

## 2026-12-29 22:36 UTC · the pump was armed and dry

Added the #361 equipment block with an empty pipe, a 4,128-cell elevated cistern and three lit links. The first test reported all links done, two live roots and zero drained Water. The 18 × 4 drain at (525,129) was still dry at tick 1200. A second read at (447,129) showed all 72 cells wet. Moving the intake there allowed 593 emissions by tick 1200. In this Wave Flow fixture an occupied cell may contain a fraction of a nozzle emission, so use the quantity ledger for the balance.

## 2026-12-29 22:39 UTC · did the water actually circulate?

The first long run passed 4,128 whole-cell equivalents through the nozzle by tick 6000. A stopped flow, a decorative cycle or a finite initial pipe charge could all have looked like a working pump in a short recording. The cistern is the only initial stock in this isolated bed. The empty pipe and net receipt make a useful negative control. The boiler below is a different system. Its Steam count dropped from 981 at tick 2400 to 476 at 7200. Vapour can dissipate in the native steam lifecycle. No indefinite heat-cycle claim follows.

## 2026-12-29 22:40 UTC · Vulkan visual review and Q7 change

The early 1600 × 900 Workbench capture at native tick 1802 showed a wet moss bed, real falling nozzle parcels, two heaps and a rising vapour column. The heat-shield finish behind the labels rendered as a strong grid, crossing the letterforms. Changed heading backs to carbon fibre and strengthened the colour contrast. The composite gained a separate Q7 AND after the Steam Seal and before the nozzle lamp. The plant bench deliberately keeps that point connected directly for testing its own hot-side function. In the full build, a Q7 low can prevent the one-shot from firing. Once it fires, dropping Q7 cannot stop it.

The early visual checkpoint on NVIDIA TITAN RTX, Forward+ Vulkan, used an earlier local composite over the same baseline as the bench. Its local screenshot SHA-256 was `95003cb4d582376d2a8cc31463e57d624c6d2ea7cd520adf51fd248232edc598`. The receipt showed 350,065 Water units drained, 304,470 injected as 1,194 **ballistic parcels**, and 45,595 remaining. This describes the earlier Workbench observation only. See the integrated evaluation for the current authored map. Do not substitute this for a rerun of either checkpoint.

## 2026-12-29 22:41 UTC · native checks and reproduction

Reproducible source at `7e526015bd6e8cf2abb11d003ce22d869e2ac9ae` on `feat/logic-foundry` over the baseline above. Test inputs were prepared while the files were local changes. Generated plant input SHA-256 remained `050a25207a3b10b6cb8a9cf03fa4e9c7a008126bc1b9db4887abde5faba45e47` through the caption edits. Observer file SHA-256 `8823e15521f22844205231dc38801fcb76ec0fcf61cd13ede82e612e67b2a24d` on this checkout. Windows x64, Python 3.13, Godot 4.7 stable 5b4e0cb0f (exe SHA-256 `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8`), Rapier 0.35.2 and stock CyberNativeCellWorld DLL `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`. Headless native diagnostic World, 1536 × 896 full simulation window, default bridge liquid policy plus Wave Flow, nozzle cells issued at rest. No renderer or actor. Each trial has a bounded tick count. No wall-clock timeout was imposed.

```powershell
python tools/worlds/foundry_plant.py
& C:\Godot47\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry_plant.gd
& C:\Godot47\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry_plant.gd -- --long
```

Both commands exited 0. The first seven rows are the regular test. The last row is the long repeat. Each fresh World takes ordinary painted stock and Brine keys before its first tick. Glass and filings are cells **below** the relevant screen. The slat counts are changes of presence immediately below coolant, vapour and leach heads respectively. A transition here need not mean a full stroke.

| Condition | Tick | Glass | Bolts recovered | Steam | Brine | Slat changes | Emitted | Pipe remaining |
|---|---:|---:|---:|---:|---:|---|---:|---:|
| Idle | 400 | 0 | 0 | 0 | 0 | 0/0/0 | 0 | 0 |
| Q0 with fresh key instead of Brine at local (20,39) | 400 | 0 | 0 | 0 | 0 | 0/0/0 | 0 | 0 |
| Both commands, cuts at (139,160) and (45,240) | 400 | 78 | 0 | 0 | 0 | 0/0/0 | 0 | 0 |
| Salt only | 1200 | 0 | 0 | 0 | 120 | 0/0/20 | 0 | 151257 |
| Hot only | 1200 | 78 | 98 | 912 | 0 | 16/7/0 | 0 | 0 |
| Both | 1200 | 78 | 98 | 912 | 120 | 16/7/20 | 593 | 42 |
| Both translated, four workers | 1500 | 82 | 98 | 889 | 142 | 21/10/25 | 918 | 100 |
| Both, extended | 7200 | 78 | 98 | 476 | 146 | 113/32/117 | 5233 | 68 |

All but the translated trial used origin (780,458) and one requested worker. The translated trial used (799,471) and four. In each trial the alloy hopper passed stock with no Sand below any of the three challenged screens. Each active brine line set all 128 Flood Patches. Dew reached 255 on every active hot line. Long-run drain 1,334,483 = injected 1,334,415 + remaining 68 in native Water units. One emission cost 255 units. Dividing 1,334,415 by 255 gives 5,233 whole cells. That is over 1,100 more than the cistern initially held. The pipe began empty. Absolute yields vary with location and release timing.

## 2026-12-29 22:44 UTC · service recess becomes a machine

Removed the decorative fan and ladder below the fresh feed on the local delta over the first checkpoint. This made the control path from the program strip to the new finite Oil pan visible. The standalone plant input has the same SHA-256 and 365 Play rectangles as before. The separate oil module belongs to the integrated build and is outside the plant-only readback.
