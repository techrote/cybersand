# Destruction at Scale · Windows Vulkan

Extract the complete folder on a local drive. The engine, Windows GEN helper and both projects travel together. The launchers check their runtime hashes against binding.json. No Python or Godot installation is needed to run them. Keep the two launchers separate so they have the GPU to themselves. Profiles and captures are written beside the launchers. This is a development evaluator. Save experiments as new starts.

* **1 Acid** opens The Last City 5. Wait for **Breakable · live**, then press P. The starting camera is the map's ordinary camera. Zoom out to find the domes or use the automatic comparison below.
* **2 Shutter** opens Tower XL. Blast the orange hanger at 1804,573 with radius 4 and press P.
* **3 Theatre** and **4 Extreme** open Twist. Press Space. The intact annex can survive the tower.
* **Compare bays** cuts the left support of a common deck in both builds and saves pictures. **Measure both** records every matched case. **Photograph both** saves PNG sequences separately because taking a picture can stall the graphics card.

For DevRig or Main run `"Measure both.cmd"` from Command Prompt. From PowerShell one focused example is

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\evaluator.ps1 -Case dense -Side Both
```

Use `-Quality balanced` (default), `performance` or `high` for both builds. The test windows stay at 1920 × 1080. Use `-Pictures` for stills or `-Ledger` for a separate instrumented timing run. Close other GPU applications. Allow several minutes per full comparison. Each case starts a new game. For each case, the baseline runs first. Keep the entire timestamped Runs folder, including binding.json, summary.csv and raw logs. A missing result or an error is an incomplete comparison.

| Case | Action and measurement |
| --- | --- |
| wide | Whole 4096 × 2048 acidfall. This exceeds the lit view limit. Only use it for whole-map comparisons. |
| acid, dense | Same two filled domes, lit 1460 × 882 view at 2600,445. One sky key, or 12 fixtures occupying 24 rows. |
| water | Same fills with Water in place of Acid. These four cases compare turns 500–620. |
| dry | No dome fill. Remove 3150–3659,970–979 before playing. Measure through 360. |
| shutter | Release the hanger with the radius-4 blast. Measure through 160. |
| theatre, extreme | Twist, fall 0, fixed whole-tower view, 48 slots, through 480. |
| bay, span | Lit 768 × 512 probe at 1600 × 900. Left support or all three, ten cells deep. These always capture pictures and a structural report. |

Raw `turns` rows contain turn, elapsed microseconds, loose count, moving count, loose structural cells, largest piece, broken faces and Theatre modules held. `frames` rows contain completed turn, elapsed microseconds, cumulative submitted World bytes, piece texture uploads, light frames, traced shadow rows, piece bytes, last shadow mask, rear bytes and silhouette draws. A negative counter is unavailable. Baseline shadow rows use the merged rule of one dispatch per allocated row per lit frame. Totals are differences over the window. Frame gaps use nearest-rank percentiles. Worst-second throughput uses the first completed turn at least one second after each possible starting turn, divided by actual elapsed time. Slowest 30 reports mean milliseconds per turn. The two falls can diverge after the first break.

With `-Ledger`, `ledger` records per-turn owner segments in microseconds and counts. `native_samples` gives cumulative coordinator counters at both ends of the window. Subtract the first sample from the last. Occupancy includes contact and relocation. `render_samples` contains completed turn, snapshot serial, the last GPU light pass in milliseconds and World submission in microseconds. The device reports completed frames with a lag. The same serial can appear more than once. Keep instrumented and photo runs separate from normal timings.

For source builds, run `python tools/destruction/package.py EMPTY_NEW_DIRECTORY GODOT_DIRECTORY --revision COMMIT` after materializing Git LFS. For a local build add `--dll PATH_TO_MATCHING_DLL`. The script uses the committed projects and shared capture scripts. The local DLL is identified separately in binding.json. Keep the official Windows x86-64 Godot 4.7 stable console and graphical executables together.
