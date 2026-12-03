# Worker controls and botanical cache lifetime

Static review of frozen source `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`, native input selection `e8d49d56440cbfc90f92df480559a403ac2ebcfd`.

**No path was found that changes the worker count or chunk/core geometry beneath a live botanical certificate cache.** This is a source audit, with no new native or application execution and no change to the candidate's admission status. [source-review.json](source-review.json) records all 20 inspected files, their Git blob IDs and SHA-256 values, immutable source URLs, exact functions, and limits.

## Ordinary controls

| Control | When it takes effect | Native ownership |
| --- | --- | --- |
| Engine Lab: Save worker request for next launch | A later launcher reads the saved JSON preference before constructing its worker/adapter | Fresh native World construction; no mutation of the running World |
| Workbench: Pool workers | Explicit Apply solver/tuning or Load; changing the spinner alone stages an option | A separate prepared World receives the requested worker count; commit swaps the entire native owner |
| Workbench: Fine cores | The same explicit Apply/Load boundary | A new World uses 32-cell cores or the 64-cell default; incompatible geometry is refused |
| Diagnostic reset / physical-state import | Only after candidate construction and validation | Whole-World replacement, with newly constructed chunk/cache storage |
| Persistent-area suspension and reinstall | Exclusive owner handoff | The same complete World moves with its configuration, chunks, cache and worker pool |

The Engine Lab route is [`_save_workers()`](https://github.com/techrote/cybersand/blob/6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b/godot/scripts/workbench_engine_lab.gd#L268), [`feature_launcher._ready()`](https://github.com/techrote/cybersand/blob/6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b/godot/scripts/feature_launcher.gd#L5), then [`CyberNativeCellWorld::create_world()`](https://github.com/techrote/cybersand/blob/6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b/godot/native_extension/cyber_native_cell_world.cpp#L309). The UI explicitly says to close and relaunch. The saved request is validated as a finite integral value from zero through 32. Startup applies its existing hardware clamp, and no-thread Web forces one native worker. The existing preference test was inspected, not rerun by this audit.

The Workbench route starts with the staged [`Pool workers` option](https://github.com/techrote/cybersand/blob/6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b/godot/scripts/workbench_water_spray_panel.gd#L212), then `_apply_wave()` → `shared_workbench.apply_liquids()` → `shared_workbench.apply()` → `main.workbench_apply()` → the simulation owner's prepared install guard. [`prepare_liquid_candidate()`](https://github.com/techrote/cybersand/blob/6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b/godot/native_extension/cyber_prepared_liquid_world.hpp#L306) edits a **copy** of the current configuration and calls `PreparedWorldBuilder::prepare()`. [`commit_liquid_world()`](https://github.com/techrote/cybersand/blob/6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b/godot/native_extension/cyber_prepared_liquid_world.hpp#L1111) checks token, owner generation, revision, physical hash and other retained dependencies before swapping the complete `unique_ptr<World>`. It then refreshes `worker_threads_` from the installed World.

## Native geometry and cache representation

`World` copies configuration at construction and exposes `config()` as a const reference. Its private worker/chunk/core configuration has no subsequent assignment in the tracked native sources. `ParallelState` constructs the persistent worker pool from that configuration. Multiworker admission requires aligned chunk, core and activity geometry.

[`BotanicalNoopCache::packed_geometry()`](https://github.com/techrote/cybersand/blob/6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b/native/include/cybersand/botanical_noop_cache.hpp#L16) selects packing for one worker, or when chunk and core sizes are both divisible by eight. Its representation is fixed when optional storage is first allocated. Both coordinator allocation sites read the same owning World configuration after source writers drain. Unsupported packing geometry retains the byte representation. `World::clear()` destroys chunk/cache storage while retaining execution configuration; default World move operations move the complete owner and its configuration together.

The native adapter exposes worker readback, not a live worker setter. Its only scheduling-core option is the prepared 32/64 selection. The world-generator `recipe.chunk_size` parameter belongs to generation data, not a mutable native World geometry. Restore can decode different saved geometry, but does so before constructing a separate World.

## Required wording limits

- **Fine cores changes deterministic update geometry.** Do not claim exact trajectories across 32- and 64-cell cores. Changing only worker count remains subject to the independently executed worker-parity witnesses.
- Applying Workbench settings uses the existing retained-cell reconstruction contract. It does not establish arbitrary exact live-state continuation; Wave momentum reset and unsupported exact Wave restore remain explicit.
- Requested pool size and useful participating workers are separate observations.
- Ordinary Worlds with no botanical history allocate no certificate payload. Boundary source-core requests can allocate neighboring ordinary chunks. Allocated capacity can persist after botanical removal, and a suspended persistent World can retain its complete cache until that World is retired.

No additional defect or required source correction was identified in this lifecycle trace. The original ordinary-material tail failure, early-cut refusal, incomplete matched controls, package gates and physical owner acceptance remain independent requirements.
