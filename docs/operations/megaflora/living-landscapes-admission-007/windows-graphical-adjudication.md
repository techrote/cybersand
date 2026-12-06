# Admission 007 Windows graphical failure adjudication

6 December 2026 UTC. Experimental / Draft / HOLD.

## Recovered original failure

Source `a50e9aad3d9a9cd59fbb9cc2a4effeb01ac3a841`, workflow run 47553821200, Windows landscape artifact 15948578060 (archive SHA-256 `a008a7fc3a7398bb73d8c9535fba9f00301295a790a134c743827fb8ad3d66f2`).

The artifact contains the complete application log, source/native identity, readback JSON and retained graphical frames. It does **not** show a crash, native source mismatch, recipe failure or incorrect cell-state assertion.

Four Living Landscapes completed their requested real Workbench progression:

| Scene | Requested ticks | Observed ticks | Elapsed s | Tick/s | Frame p50 ms | Frame p95 ms |
|---|---:|---:|---:|---:|---:|---:|
| Wetland Succession | 2048 | 2061 | 57.365 | 35.928 | 262.511 | 283.724 |
| Alpine Conifers | 2048 | 2053 | 80.133 | 25.620 | 342.532 | 360.881 |
| Fungal Underworld | 2048 | 2057 | 107.111 | 19.204 | 482.234 | 503.550 |
| Mangrove Delta | 2048 | 2049 | 562.923 | 3.640 | 557.751 | 598.518 |

Redwood Valley remained live and source-matched but reached 3,870 of 4,096 requested ticks when the test's 1,200-second watchdog expired:

- elapsed: 1,200.749469 s
- observed rate: 3.222987 tick/s
- shortfall: 226 ticks (5.52% of the requested progression)
- frame p50: 792.287 ms
- frame p95: 1,057.308 ms
- frame max: 1,246.389 ms
- before-frame retained; after-frame absent because the test returned at the watchdog

The resulting three reported failures are one primary cause plus two consequences: the Redwood progression deadline, then incomplete all-scenes coverage and incomplete frame population.

## Adjudication

The 1,200-second value is useful historical hosted throughput evidence, but the Admission 007 owner mandate does not define it as the scientific or functional acceptance threshold. It must therefore remain a historical **FAIL**, not be relabelled as a pass.

The current functional qualification uses `test_living_landscapes_007_app.gd`, which inherits the complete 006 graphical/Workbench witness for all eight additions and adds:

- complete live-cell readback for cut-site selection;
- actual ordinary eraser cut;
- native receipt and observed empty cell;
- Undo restoring the exact original material;
- authored-start save and reopen through the ordinary Workbench;
- explicit statement that authored-start persistence is not exact live-state continuation.

Its watchdog is 1.5x the old hosted value. Every result records the original deadline and whether that historical deadline would have passed. The extension is a functional watchdog only and is not a new performance admission claim.

The portable owner qualification executes the 007 superset once. It does not also execute 006 as a second copy of the same campaign, because doing so would duplicate hours of execution and make the historical speed watchdog an accidental correctness gate.

## Unchanged performance obligations

This adjudication does not waive or alter:

- original ordinary-material 0.95 median-retention threshold;
- applicable 1.10 p99 ceiling;
- B1/B2 adverse botanical observations;
- large-world botanical timing evidence;
- the historical A50 Windows graphical deadline failure;
- physical owner acceptance.

A current Windows graphical PASS requires a fresh source-bound 007 execution and an independently extracted portable consumer. Until those complete, Windows graphical delivery remains pending.
