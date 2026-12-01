# Native and standalone WASM performance corpus

`web_performance_native.cpp` is WEB-PERFORMANCE-LAB-001's laboratory executable.
It executes the repository's actual `World` and persistent pool. It does not
construct Godot, run Rapier, draw, upload textures, or pace game time. A Node run
of its WASM binary is **standalone WASM evidence**, not browser-game performance.
The parent Web programme retains product, browser policy and evaluator ownership.

## Build and invocation

Compile the following sources together with C++20, `-O3 -DNDEBUG -pthread` and
`-I native/include`:

- `native/src/world.cpp`
- `native/src/material_rules.cpp`
- `native/src/scheduler_geometry.cpp`
- `native/src/settled_world_discovery.cpp`
- `tools/bench/web_performance_native.cpp`

The ordinary build uses existing native/Wave counters. A separately compiled
diagnostic build adds `-DCYBERSAND_PERFORMANCE_LAB` to **every translation unit**.
The macro adds layout/storage to `World` and the pool; never mix objects built
with different definitions. Normal game builds do not define it and therefore
gain none of its clocks, atomic counters or storage. No live simulation setting,
material rule, scheduler strategy, physics quantum or persistence schema changes.

```sh
web_performance_native FIXTURE WORKERS WARMUP TICKS [SAMPLE_STRIDE]
```

The process prints one JSON object. There is one separately labelled cold tick,
then `WARMUP` ticks, then exactly `TICKS` measured ticks. The default sample stride
is one. Downsampling affects retained raw rows only; aggregate native percentiles
always use every measured tick. Keep stride one for regression/equivalence gates.
One worker is mandatory in a no-thread WASM build. Worker requests are explicit
and bounded to one through eight; this apparatus does not change Auto policy.

The caller must attach source HEAD/tree, actual input hashes, compiler/flags,
binary hashes, host/browser identity and original command. Those identities
cannot be recovered from timing results alone. A source change requires a rebuild.

## Fixed corpus recipes

All finite regions are fully reserved like the Workbench. A one-cell inert outer
boundary surrounds every fixture except the completely empty control. Every
fixture uses the accepted gameplay Wave parameters copied from
`CyberNativeCellWorld::select_gameplay_water` at intake `83f68cca`, except the
explicit `current-mixed1024` control. The `recipe_version` is one.

| Fixture | World side | Input and purpose |
|---|---:|---|
| `empty512` | 512 | No authored cells; reserved empty capacity and cold-to-sleep control |
| `near-empty512` | 512 | One 16×16 falling Sand block at (64,64) |
| `wave512` | 512 | Left half-height Water reservoir, shallower right basin and fixed divider; matches the retained native PUBPRES reservoir geometry |
| `representative1024` | 1024 | Alternating 32×24 Sand/Water blocks on a 96-cell lattice; a defined medium mixed workload, not a claim to represent every scene |
| `sparse512`, `sparse1024`, `sparse2048` | 512/1024/2048 | The same enclosed 128×128 active island at (32,32), containing 32×24 Sand and Water blocks; capacity and distant inert boundary scale while the active island does not |
| `dense2048` | 2048 | Lower two thirds Water with a dense 48-cell lattice of falling Sand above; explicit stress class |
| `active-front512` | 512 | `wave512` plus deterministic six-cell-radius Sand/Water sources every twelve ticks |
| `resting1024` | 1024 | Flat 64-cell-deep Water layer resting on the floor; use a warmup of at least 120 ticks and verify actual Wave solved chunks before calling the measured phase settled |
| `masked-wave512` | 512 | `wave512` plus eight deterministic moving native occupancy masks; this isolates mask interaction and does **not** simulate Rapier bodies or the full body bridge |
| `current-mixed1024` | 1024 | The same mixed-grid geometry with the default Current/FreeMass policy, allowing explicit solver-family cost comparison |

The full semantic horizon is `1 + WARMUP + TICKS`. Comparisons must match it,
recipe version and all inputs. Cold startup time covers World construction,
reservation, occupancy storage and authored setup. It excludes executable/WASM
fetch/compilation, Godot import and browser startup.

## Timing boundaries

Every sample retains complete `World::tick` elapsed time, command admission and
post-tick diagnostic readback as separate values. The native mean/p50/p95/p99/max
summarize the measured phase. Semantic ticks per second use the complete measured
loop wall interval, including commands and readback; they are not FPS. The
nominal game/wall ratio uses a 1/60 quantum solely as a reported conversion;
this unpaced apparatus never changes or accelerates production simulation time.

With the diagnostic macro, the disjoint World stages are:

| Field | Boundary |
|---|---|
| `begin_metadata` | Epoch advance/reset, pending deadline servicing and activity metadata/coverage reconciliation |
| `boundary_events` | Pending explosions and ballistic parcels |
| `pressure` | Pressure preparation, when that policy exists |
| `wave` | Complete existing Wave advance, including its pool dispatches |
| `active_chunks` | Collection of active storage chunks |
| `gather_cores` | Phased core collection; serial traversal ordering if used |
| `prepare_jobs` | Phase-job selection, write-domain preparation and activity scratch reset |
| `material_dispatch` | Phased material execution and dispatch/wait; inline execution when no pool is used |
| `merge_jobs` | Serialized reduction of completed job effects |
| `finish_activity` | Existing sleep aging, active-block and dirty-chunk accounting |
| `post_tick` | Optional discovery/settled-region maintenance and pressure certificate completion |

Their sum is bounded by the whole native timer. Existing Wave prepare/column/
flux/apply/merge/launch timers are nested within `wave`; do not add them again.
Likewise pool owner wait overlaps worker task execution and must not be added to
it as independent wall time. Idle/no-policy stages can retain clock-call cost.

Pool fields retain completed dispatch/task counts, elapsed dispatch and owner
wait, summed elapsed task spans, delay until the first task, the tail from the
last task's completion to owner wake, and telemetry-reduction cost. Peak open
task spans and maximum task duration are explicitly **cumulative** through that
sample; other pool sample fields are per-tick differences. A sleeping world can
have no new dispatch and still retain an earlier cumulative peak.

Task spans include preemption. Overlapping open spans prove overlap of those
regions, not simultaneous CPU execution. Summed task time divided by the
dispatch envelope can characterize span occupancy; it is not sampled worker CPU
utilization or pure synchronization cost. Pool instrumentation itself adds
clocks, two atomics and an optional peak update per task. Compare separately
compiled macro-off/on runs before trusting small performance changes. All
telemetry writes occur before the existing lifetime completion edge in both
completion modes; the mode itself is unchanged.

## Work, memory and equality

Rows retain visited cells, successful updates, active chunks/blocks, scheduling
cores, phase jobs, configured workers and actual task claimants. `visited_cells`
is the native per-cell-kernel count; Wave bulk work is separately described by
solved chunks/tasks and cannot be inferred from that count alone. The corpus
does not claim an exact per-tick active-cell population because the engine
tracks activity in blocks. Final populated cells are a separate ledger count.

Memory fields deliberately remain separate:

- cell/activity capacity is the existing resident-cell accounting;
- Current-owned storage is the existing estimate, not all live allocation;
- Wave-owned capacity covers its solver buffers;
- WASM linear capacity is obtained from the runtime when compiled for WASM;
- native Linux peak RSS, when available, is a process high-water mark.

Neither high-water capacity nor one process peak proves a leak. Repeated
replacement belongs to the separate application/lifecycle experiment. No
unavailable metric is manufactured from a differently scoped counter.

Terminal content, legacy state and versioned complete physical-state hashes are
computed outside every measured window. The physical hash includes retained
Wave state, unlike authored-level equality. Compare macro-off/on and worker
variants at equal full tick horizons. Preserve any mismatch; no speedup may be
promoted on a failed equality result. The Water quantity ledger is also retained.
Source-emitting fixtures intentionally change quantity through their prescribed
external edits. Native transient masks are not a claim of Rapier trajectory
equivalence, browser input fidelity, or owner-hardware acceptance.
