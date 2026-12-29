# Busy Worlds · Windows Vulkan

Extract the complete folder on a local drive. The engine, Windows GEN helper and four projects travel together. The launchers check their runtime hashes against binding.json. No Python or Godot installation is needed to run them. Run one launcher at a time so they have the GPU to themselves. Profiles and captures are written beside the launchers. This is a development evaluator. Save experiments as new starts.

**Before** is PR #1083 Pass II at `d27811353e2aeb5f4c91e14baecaa2c5e9ce5152`. **After** is the current candidate. **Busy vs candidate** and **Busy reverse** substitute the earlier draft at `98c070a980d5950445de7af10e5ea04156b5b797` for Before (`-AgainstBusy`). For the original #1082 merge use `-Side Original`. See `binding.json` for exact commits and SHA-256 digests. Both runs the first two in order. **Reverse order** repeats with After first.

* **1 Acid** opens The Last City 5. Wait for **Breakable · live**, then press P. The starting camera is the map's ordinary camera. Zoom out to find the domes or use the automatic comparison below.
* **2 Shutter** opens Tower XL. Blast the orange hanger at 1804,573 with radius 4 and press P.
* **3 Theatre** and **4 Extreme** open Twist. Press Space. The intact annex can survive the tower.
* **5 Shelter** opens Shelter XL. Blast the header at 3285,1196 with radius 12 and press P.
* **Compare district** cuts the left support of a common deck in both builds and saves pictures. **Measure both** records Shelter, Extreme, acid, water, spillway, flood and shutter. **Photograph both** saves PNG sequences separately because taking a picture can stall the graphics card.

For DevRig or Main run `"Measure both.cmd"` from Command Prompt. From PowerShell one focused example is

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\evaluator.ps1 -Case dense -Side Both
```

Use `-Quality balanced` (default), `performance` or `high` for both builds. The test windows stay at 1920 × 1080. Use `-Pictures` for stills or `-Ledger` for a separate instrumented timing run. Close other GPU applications. Allow several minutes per full comparison. Each case starts a new game. Use `-Reverse` for the opposite order or `-Case all` for the extended cases. Leave `-Workers` at zero for automatic selection. Explicit 1, 2, 4 or 6 requests must match runtime readback for timed cases. The untimed district, bay and span use automatic selection. Keep the entire timestamped Runs folder, including binding.json, summary.csv, windows.csv, falls.csv and raw logs. In falls.csv a blank first_changed_census means the same per-turn body, moving, loose-cell, largest, fracture and held counts. The release comparison also checks order, turn, ID, size and origin. Neither check proves identical pixels or every contact. A missing result or an error is an incomplete comparison.

| Case | Action and measurement |
| --- | --- |
| wide | Whole 4096 × 2048 acidfall. This exceeds the lit view limit. Only use it for whole-map comparisons. |
| acid, dense | Same two filled domes, lit 1460 × 882 view at 2600,445. One sky key, or 12 fixtures occupying 24 rows. |
| water | Same fills with Water in place of Acid. These four cases compare turns 500–620. |
| dry | No dome fill. Remove 3150–3659,970–979 before playing. Measure through 360. |
| shelter | Shelter XL, 1024 × 576 view at 2749,901. One radius-12 blast before play. Measure through 280, including 82–101. |
| shutter | Release the hanger with the radius-4 blast. Measure through 160. |
| theatre, extreme | Twist, fall 0, fixed whole-tower view, 48 slots, through 480. |
| spillway | Editable 1536 × 768 reservoir, gate and two supports removed together. Record water including airborne parcels before the cut and after 360 turns. |
| flood | Two opposing spillways share a downstream pool in 3072 × 896. Stay on the original 1536 × 768 lit camera. Cut both gates and four supports together. Check both slabs, crest, pressure-driven spray and all 354,984,480 units including airborne water. |
| district | Six rooms on the shared deck at 1792 × 512. Cut the first support after turn 61. Check the five independent lit rooms for 90 turns. |
| bay, span | Lit 768 × 512 probe at 1600 × 900. Left support or all three, ten cells deep. These always capture pictures and a structural report. |

For a separate transport comparison, repeat Extreme with `-CompactSpans`. The candidate then permits the same exact sparse GPU transfer on Worlds below 1,048,576 pixels. This was cheaper in bytes but slower at p99 on Main. The normal path keeps direct CPU patches and the previous uploader at that size. Large Workbench Worlds use the new transport by default. The opt-in switch leaves the Before project unchanged.

Only pairs labelled **COMPARABLE** enter summary.csv and windows.csv. The runner compares start settings, every census, ordered releases and authored events except elapsed time. Extreme needs L0 and R0 together at 242 without a wait. The spillway needs the same surge, slab, final state and water balance. Inspect **NON-COMPARABLE** or **UNPAIRED** samples in exploratory.csv and the raw folders. Pictures have no timing summary. The World publication backend may change between builds.

Raw `turns` rows contain turn, elapsed microseconds, loose count, moving count, loose structural cells, largest piece, broken faces and Theatre modules held. `frames` rows contain completed turn, elapsed microseconds, cumulative submitted World bytes, piece texture uploads, light frames, traced shadow rows, piece bytes, last shadow mask, rear bytes, silhouette draws, piece publication turn, last uploaded World serial, latest simulation tick, render tick, render revision, simulation revision snapshot render serial, largest piece ID and its pose contribution (−1 unavailable, 0 previous endpoint, 1 advanced, 2 unchanged or new). A negative counter is unavailable. Original shadow rows use the merged rule of one dispatch per allocated row per lit frame. Totals are differences over the window. Frame gaps use nearest-rank percentiles. Worst-second throughput uses the first completed turn at least one second after each possible starting turn, divided by actual elapsed time. Slowest 30 reports mean milliseconds per turn. The two falls can diverge after the first break.

The summary counts the first draw of each newly published turn and repeats of the same pose pair. Existing interpolation can move debris on a repeated frame. The completion-to-draw figure stops at Godot frame_post_draw, before monitor scanout. Changes of World texture serial are counted independently. Where the uploaded serial matches the snapshot, world_current counts draws whose material revision matches. World lag measures simulation ticks since the rendered state, with zero for unchanged content. For a new pose publication, hero_previous and hero_advanced count how often the largest loose piece started at the previous endpoint or had progressed. New or static pieces have no interpolation gap. key_frame and key_to_draw isolate Shelter 88, Extreme 242 and spillway 80. release_frame is the worst frame with any new piece. The extra windows in windows.csv isolate Extreme 216–241 and 413–463, Shelter 82–101 and 102–280. Short windows omit metrics that require a full second or 30 turns.

With `-Ledger`, `ledger` records per-turn owner segments in microseconds and counts. `native_samples` gives cumulative coordinator counters at both ends of the window. Subtract the first sample from the last. Occupancy includes contact and relocation. `render_samples` contains completed turn, snapshot serial, the last GPU light pass in milliseconds and World submission in microseconds, CPU tile assembly time, delayed pass breakdown, caster GPU time and cumulative piece upload microseconds. The final fields give host image patch and cache microseconds, staging bytes, span count, mode and submitted bytes. Filter upload costs by changed serial and caster times by changed silhouette count. `stages` tracks turn start, submission, collection and publication in microseconds relative to the same engine clock as `start_us`. In After, queue, tick and post-tick service overlap drawing. The join is inside completion. Theatre edits can include synchronization. Wave and the three finish stages are inside tick. Do not sum overlapping measurements. The device reports completed frames with a lag. The same serial can appear more than once. Keep instrumented and photo runs separate from normal timings.

For source builds, run `python tools/destruction/package.py EMPTY_NEW_DIRECTORY GODOT_DIRECTORY --revision COMMIT` after materializing Git LFS. For a local build add `--dll PATH_TO_MATCHING_DLL`. The script uses the committed projects and shared capture scripts. The local DLL is identified separately in binding.json. Keep the official Windows x86-64 Godot 4.7 stable console and graphical executables together.
