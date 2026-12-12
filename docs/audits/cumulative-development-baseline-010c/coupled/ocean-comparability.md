# Read-only review of the CP13 ocean comparison

This review covers the bounded comparison between boat donor `519482693611b1d5602218f5b77219cc10b12a69` and the frozen cumulative application `0be0eaf1a7a30e714e8d55819696434d829f5d13`, using final native module `2ad7566c69252155834033b91b1fb8347fb009acf2a0c5298cf580c430f439a8`. It adds no runtime case to C's 398-check campaign. C independently parsed the original terminal JSON from A's donor and B's cumulative executions; the results and limits are below. This review started no runtime or test process.

## Comparable inputs and dependency scope

The original `test_pixelboats_large_world.gd` and `test_pixelboats_large_world_native.gd` are unchanged between those sources. The cumulative graphical fixture changes only optional-compactor telemetry: four direct worker-property reads become a capability report. Its traversal, physical, rendering, control and timing predicates remain unchanged.

| Input | Required comparison scope |
| --- | --- |
| Source and native module | Build each native module from its corresponding source; record both hashes and build flags. A donor application using the cumulative native module is not the donor comparison. |
| Dependencies | Use the same Godot 4.7.2, compiler/build configuration and common Rapier binary in both lanes. The common Rapier 0.35.2 binary has SHA-256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`. CP13's historical Linux Rapier LFS object instead identifies `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` (117,275,416 bytes). Thus this is donor source under common dependencies, not a reconstruction of its historical executable. |
| Display and audio | Same Xorg configuration, llvmpipe, Compatibility/OpenGL and Dummy audio. The fixture requests a 1920×1080 window. Its `framebuffer_size` records the saved **world-view crop**, not the whole window: cumulative crops are **1409×793**, with a **480×270 camera view** during paused inspection. Compare observed sizes. |
| Scenario and mechanics | Original graphical fixture with no expedition override: Long Coast, 8192×1024, balanced motorboat, one actor, five rigid bodies and eight joints. Preserve the far-edge edit, actual keyboard rearm, W/Brace controls, native body masks, material contacts and all original assertions. |
| Water | Compare actual native settings, not UI labels. The cumulative receipt starts with Wave, two substeps, ballistic spray enabled, face release and signed inertia disabled, 883,445 Water cells and 225,278,475 Water units. Compare the native parameters and spill settings. Both requested and observed worker counts are four. |
| Publication | Cumulative reports full RG8 publication, two image slots, and inactive exact-upload, static-region and emission reuse. Keep optional treatment flags absent or matched, including alternate publication, early physics publication, sample-idle, pose-mask and image-slot treatments. |
| Environment | Isolate user data/config/cache and avoid overlapping simulations or compilation. Preserve exact command, relevant experiment flags and actual renderer identity. |

The donor render-journal compactor is off unless `CYBERSAND_RENDER_PENDING_COMPACT == "1"`. Use the ordinary graphical fixture with that variable absent or zero. The compact fixture explicitly enables it and cannot represent the ordinary donor baseline. Cumulative's absent capability is a reporting difference, not an enabled-treatment comparison.

## Graphical and native workloads differ

The graphical fixture explicitly sets `settings.enabled=false` before loading Long Coast. Its external wave driver is therefore **off**, despite the ordinary Long Coast preset enabling rough-inlet forcing. It still executes native Wave, real hull coupling and actual pilot motion.

The separate native-only fixture performs **64 warm-up and 128 measured ticks**, with an **active Water driver and no rigid bodies**. Its native timing cannot substitute for the coupled graphical interval or be described as the same workload.

## Measurement and interpretation

Use the explicit play counters and interval, not the later whole-fixture totals. The final cumulative graphical receipt records 180 native and 180 physical turns in 34.803313 seconds with 158 rendered frames: 5.171921 native/physical steps per second and 4.539798 rendered frames per second. Startup/editing, paused view inspection and offscreen continuation are separate phases. The final top-level counts of 194 native and 193 physical turns include those later operations.

The native-time distribution contains **148 observed publication samples for 180 turns**. The fixture records the latest native duration when a changed snapshot becomes visible; it is not a complete per-tick trace. Label its median 92.746956 ms as **sampled native step wall time**. Frame timing, native work, physical progression and upload measurements remain separate; their aliases must not be added together.

The [original cumulative graphical result](../pixelboats/final-ocean-dummy/large_display/results-from-console.json) and [execution receipt](../pixelboats/final-ocean-dummy/original-run-receipt.json) retain those inputs. Any later comparison must verify them against the donor's original receipt before calculating ratios. A changed check count alone does not imply changed predicates because some assertions execute once per observed publication.

A matched pair measures the selected workload in the two complete checkpoints under the stated hosted conditions. It does not identify **010C specifically** as the cause: cumulative native/mechanical contracts, publication paths and shaders also changed. A single pair does not establish run-to-run variability. Report any setting or framebuffer mismatch, the dependency substitution, and the actual observed difference. This does not qualify owner hardware, reproduce historical owner FPS, prove a full Long Coast traversal, or turn the low combined throughput into performance acceptance.

## Independent result reduction

The [read-only reduction](receipts/ocean-comparison-review.json) retains the original console paths and hashes, both native rows, measured-play inputs, source checks and calculated ratios. Each original console contains exactly one expected structured result. Donor native module `41043cc15dc48591efa0f0da4be9270a8411b6c6ddb6623302127c06eacb05d2` was built from the unchanged donor source. Compiler/link flags and the Godot-cpp archive match the cumulative build. Ten independently hashed source pairs match, including the entire `project.godot`, `main.tscn`, scene/canvas/profile/controller, native fixture, Wave header and liquid-policy header.

**The matched native-only steady simulation/publication interval shows a substantial regression.** Both original executions pass 1,135 checks. All 20 compared workload/frontier values match: 64 warm-up and 128 measured ticks, four requested/observed workers, 225,278,475 Water units, 886,509 Water cells, 14,064,404 render-packet bytes, no full-refresh packets, 660 resident/21 active chunks, 127 local-edit witnesses, and checkpoint capture at tick 192 followed by 16 exact continuation turns.

| Native-only measured interval | CP13 donor | Cumulative | Cumulative change |
| --- | --- | --- | --- |
| 128-tick wall interval | 2.497639 s | 4.490176 s | 79.78% longer |
| Completed native turns / wall second | 51.248399 | 28.506678 | **44.38% lower** |
| Native step median | 18.300 ms | 29.668 ms | 62.12% higher |
| Native step 95th percentile | 22.812 ms | 64.336 ms | 182.03% higher |

These rates are recomputed from each original counter and elapsed time. They describe the steady native simulation plus packet-publication interval. The complete fixture also performs initialization, editing and checkpoint work and takes approximately 35.849 s for donor versus 28.364 s for cumulative; those other operations differ in cost. Therefore the measured steady regression is not a claim that the complete fixture or every application operation became slower. Checkpoint capsules differ in size; no cross-version checkpoint byte identity is claimed.

**The graphical runs are unmatched view-workload observations.** Both use four requested/observed workers, the same initial Water quantity/cell count and Wave parameter dictionary, and one actor/five bodies/eight joints. Both acknowledge actual controls, keep the roster stable and retire owners. However, donor saved world-view crops are 1713×964 with 960×540 camera views, versus cumulative 1409×793 with 480×270 views. The shared construction readback also retains `workbench_pressure_large_repair=false` for donor and `true` for cumulative. Neither difference is silently normalized.

| Graphical observation | CP13 donor | Cumulative |
| --- | --- | --- |
| Original assertions | 495 passed | 447 passed |
| Measured play | 36.297022 s | 34.803313 s |
| Rendered frames | 216 | 158 |
| Measured rendered FPS | 5.950901 | 4.539798 |
| Native turns / wall second | 180 / 4.959085 Hz | 180 / 5.171921 Hz |
| Physical turns / wall second | 181 / 4.986635 Hz | 180 / 5.171921 Hz |
| Visible native timing samples | 173 | 148 |

No FPS regression percentage or rendering-cause attribution is calculated from this unmatched pair. The native-only matched regression remains valid within its stated interval, and the poor cumulative graphical throughput remains an owner-testing limitation. No additional execution was commissioned to normalize the views.

## Bounded source attribution check

A subsequent source-only trace compared CP13, the actual 009 baseline `b9c2bce5da53e061b402cc9865c7cfef3d58e0b7`, and the frozen combined native source `cb00a33e008fc418bbbf1ccf28edb7c203925adb`. **The responsible cost is not isolated.** The check identified where source changes predate 010C without assigning measured time to them.

- Each measured iteration invokes the external driver once, one native `simulation_tick`, one `take_render_snapshot(false)`, and packet validation. The native-step sample includes the driver and tick; the full interval additionally includes packet extraction and validation. Initialization, terrain-edit qualification and checkpoint work occur outside that interval. No duplicated tick or publication call was found.
- The fixture installs an empty body sample and executes directly against the native adapter. It does not run Rapier, the Workbench worker loop, GDScript vehicle controllers, shaders or the optional render-journal compactor. It creates no tank terrain owner, coherent owner or M5 owner.
- The combined implementations of `advance_wave_flow`, Wave flux/apply/write/wake paths, `begin_tick`, `finish_tick`, `tick_phased`, `mark_cell_dirty` and `copy_render_cells` are already present in 009. Those function bodies did not change between 009 and the combined build. The substantial CP13-to-cumulative Wave execution and general material/scheduler differences therefore predate this integration at source level; their timing contribution is unmeasured.
- `World::tick`, the adapter's `take_render_snapshot`, and `native/src/render_snapshot.cpp` match CP13 through the combined build. The restored `World::impart_wave_flow` is byte-for-byte the CP13 function. Its underlying wake implementation is the inherited 009 implementation. Driver admission adds custody/frontier guards, without adding a second forcing operation.
- The restored flooding routine is the CP13 routine. The empty-body fixture has no enabled compartment owner or changing live body sample, so it performs no reservoir transfer. The adapter's M5 contact paths return immediately when no M5 owner exists; their presence already predates 010C. The additional tank cargo-import flag is an adapter state reset, not another simulation pass.
- The original fixture selects Wave with the shared default FreeMass liquid policy. Bulk pressure, gas/inertia/pour experiments, absorption/material custody and settled discovery are not newly enabled by this integration. The pressure head-repair default changed from 4,194,304 to 268,435,456 **cells** before 010C; it explains the disclosed derived metadata difference and is not an enabled PF solver in this Wave case. The default-on botanical cache is also inherited from 009; its invalidation routine has an explicit never-populated early return. No diagnostic profiling or verification macro was enabled in either recorded compiler command.

These source facts exclude several unexercised explanations and distinguish inherited implementations from restored integration seams. They do not establish that all measured overhead was inherited, identify a responsible commit, or apportion the 44.38% throughput difference. No intermediate-009 timing, new profiling, build, runtime, optimization or numerical change was performed for this check. Publication remains unblocked with the substantial measured regression and **cause not isolated** both explicit.
