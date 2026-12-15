---
title: Post976 Web runtime capacity and payload review
status: Current
document-kind: evidence
scope: Source inspection, authenticated payload measurements and source-bound browser startup negatives; not browser concurrency qualification
canonical-for: []
last-reviewed: 2026-12-13
related-documents: [../../operations/web-desktop-post976-001.md, ../../operations/web-threading.md, ../../architecture/simulation-tick-and-threading.md]
---

# Post976 Web runtime capacity and payload review

**Experimental / Draft / HOLD.** This record distinguishes current-source
construction bounds from actual browser observations. It does not establish a
safe aggregate native-worker limit, close historical Firefox contention, or
qualify overlapping private application owners.

## Source and payload identities

Application ownership was inspected at integration source
`c22d2c31e537a052bf5f1ca6e84f456d06332518`, tree
`50a002287eafa7e172979706aedd99330c34560b`. Native implementation files remain
the admitted main implementation.
The pinned engine is Godot `4.7.stable.official.5b4e0cb0f`, source commit
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`; Emscripten is `4.0.20`, source
commit `6913738ec5371a88c4af5a80db0ab42bad3de681`.

The first threaded producer was source
`8348b17e96b527ea0e69ad2e79a33d39b8c95454`, tree
`5b83e977a32106ce3b4f1249ab60e389704b3d2d`, in
[run 49083345394](https://github.com/techrote/cybersand/actions/runs/49083345394).
Its GitHub application artifact `16663326891` was downloaded and its outer ZIP
SHA-256 verified as
`0aa8c73f68d42b4e073adb2bb757e8289ab23e21688e687ebbd82e18b3b1e355`.
The packaged `index.js` confirms the pinned engine behavior below.

| Packaged payload | Uncompressed bytes | ZIP member compressed bytes |
|---|---:|---:|
| `index.side.wasm` | 43,268,615 | 10,534,466 |
| Current native threaded side module | 7,007,731 | 1,828,621 |
| `index.wasm` | 1,601,069 | 600,991 |
| `index.js` | 2,958,897 | 374,708 |
| `index.pck` | 26,926,768 | 18,394,303 |

Removing Rapier does not remove the 43,268,615-byte engine side module implicated
in the historical second-instance Firefox initialization failure. Smaller
application payloads alone cannot establish that the failure is corrected.

## What the template's 32 workers mean

The build keeps `threads/emscripten_pool_size=32` and
`threads/godot_pool_size=2` as the historical reference. Godot exports the former
as the Emscripten prewarm count. The generated template allocates those browser
Workers and waits for their WebAssembly module initialization before completing
runtime startup. Each receives the compiled module, shared memory, and dynamic
module information. These are separate worker/module instances, not 32
independent linear-memory heaps.

The generated `PThread.getNewWorker()` can allocate another worker when the
unused list is empty. **32 is a prewarm count, not a hard capacity bound.**
Emscripten's default pool strictness does not provide a production refusal here.
Godot's `Module["emscriptenPoolSize"] || 8` expression also means a configured
zero falls back to eight rather than disabling prewarm.

`PTHREAD_POOL_DELAY_LOAD` is a compile-time engine option, absent from these pinned
templates. There is no equivalent safe runtime switch in the current exporter.
Native pool dispatch waits synchronously for native workers; changing startup to
unawaited worker loading requires separate engine construction and lifetime
qualification. On-demand worker growth can introduce browser event-loop
dependencies and additional memory demand. It is not evidence of safe gameplay
capacity.

The ordinary engine starts two Godot task workers. The Web audio driver can start
another pthread in addition to its AudioWorklet. Godot's worker pool can also grow
for dedicated pump tasks. The current template uses a 2,097,152-byte default
pthread stack; prewarmed idle browser Workers do not necessarily own such a native
stack until a pthread is assigned.

Primary source: Godot
[`export_plugin.cpp`](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/web/export/export_plugin.cpp),
[`detect.py`](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/web/detect.py),
[`worker_thread_pool.cpp`](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/object/worker_thread_pool.cpp),
[`audio_driver_web.cpp`](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/web/audio_driver_web.cpp),
and Emscripten
[`libpthread.js`](https://github.com/emscripten-core/emscripten/blob/6913738ec5371a88c4af5a80db0ab42bad3de681/src/lib/libpthread.js)
and
[`settings.js`](https://github.com/emscripten-core/emscripten/blob/6913738ec5371a88c4af5a80db0ab42bad3de681/src/settings.js).

## Current native and application construction inventory

Each native World with a requested worker count greater than one owns exactly
that many persistent `std::jthread` workers. A one-worker World takes the serial
native path and owns no persistent worker pool. The native Auto policy resolves
to 2, 4 or 6 according to logical processors. Initial adapter construction also
clamps an explicit request to the observed host processors. Prepared Workbench
Worlds can accept an explicit count independently of that bootstrap clamp.

| Owner or operation | Relevant transient ownership | Qualification consequence |
|---|---|---|
| Ordinary current Workbench | Active native World plus transactional candidate Worlds | A per-World request does not bound replacements globally |
| Three-area persistence, third non-HOT prefetch | Two retained resident Worlds plus private adapter bootstrap, source-validation World and restored candidate: five Worlds at peak | At six workers per World this can require 30 native pthreads |
| All three areas already HOT | Existing resident handles; advance-only prefetch has no fresh World construction | Distinct workload from non-HOT restoration |
| Batch Lab | At most two active TileHosts per controller; each initially constructs a native bootstrap World before a later poll installs its explicit one-worker tile World | Bootstrap pools can coexist even though completed tiles use serial native execution |
| Architecture starter generation | A separate Batch controller with the same two-slot bound | Can overlap the ordinary Batch Lab controller; the bounds are not shared |
| STRATA decorative planes | Three retained planes reset to explicit one-worker Worlds; one bootstrap pool is transiently constructed at a time | Retained planes do not each imply a persistent pool; ordinary UI refuses STRATA in persistent profiles |
| Materials Lab experiments | A retained experiment, comparison reference and fresh candidate; bootstrap/reset/installation may temporarily overlap | Additional private owners require their own source/provenance admission; no broad browser availability claim follows from constructor presence |
| Private preparation threads | Prefetch, Batch initializers/analysis, paint planner, generation edit and auxiliary jobs | Compatibility Web uses bounded inline adapters; threaded Web retains the existing private jobs |
| Art preparation | Existing Godot WorkerThreadPool task on threaded Web; bounded inline continuation on compatibility Web | Not an extra dedicated GDScript Thread per proposal |

For only two residents plus non-HOT prefetch, a high-core Auto=6 host has a
potential `5 × 6 + 2 + 1 + 1 = 34` pthread overlap: native Worlds, Godot tasks,
audio and private prefetch. On a lower-core host the bootstrap can resolve to
four while prepared Worlds remain explicit six, so that same calculation is 32.
The historical residency probe's `worker_resolution()` can instead resolve the
whole requested profile to four. Its pass must not be relabelled as a six-worker
high-core capacity proof.

The ordinary Batch and Architecture controllers are independent. Their four
bootstrap Worlds can coexist with a persistent preparation, giving a conservative
nine-World construction overlap. With four preparation threads, one prefetch
thread, two Godot workers and audio, `9N + 8` already exceeds 32 at `N=4`, before
other optional owners. This is a source-backed upper-bound counterexample to a
simple per-World four-worker guarantee, **not a measured simultaneous browser
occupation, deadlock or new Firefox failure**.

Implementation references:
[`persistent_worker_pool.hpp`](../../../native/src/persistent_worker_pool.hpp),
[`cyber_native_cell_world.cpp`](../../../godot/native_extension/cyber_native_cell_world.cpp),
[`simulation_worker.gd`](../../../godot/scripts/simulation_worker.gd),
[`batch_lab_controller.gd`](../../../godot/scripts/batch_lab/batch_lab_controller.gd),
[`batch_lab_tile_host.gd`](../../../godot/scripts/batch_lab/batch_lab_tile_host.gd),
[`architecture_stage_panel.gd`](../../../godot/scripts/batch_lab/architecture_stage_panel.gd),
[`workbench_layer_owner.gd`](../../../godot/scripts/depth/workbench_layer_owner.gd),
and [`material_lab_experiment.gd`](../../../godot/scripts/material_lab_experiment.gd).

## Payload recovery and its narrow exclusion policy

The first producer's Godot format-4 PCK was parsed using the pinned engine's pack
format, and every one of its 3,846 file payloads was verified against the stored
MD5. Total file bytes were 26,572,525. The `tests/` subtree accounted for
13,902,398 bytes. Top-level `tests/test_*` compiled entrypoints and remaps alone
accounted for **7,630,695 bytes**. That is measured removable file content, not a
prediction of the final compressed download reduction.

The next export candidate omits those standalone entrypoints from the PCK and
computes their literal `res://` reverse dependency closure. At the inspected
source this includes 15 additional editor-only scripts: four Gentek tools, nine
other test entrypoints and two test fixture scripts that extend test entrypoints.
It does not remove the whole tests, fixtures, support or tools directories.
The persistent-area native fixture, browser owner controls and ordinary Batch
Lab's `tools/world_art_render_rig.gd` remain packaged.

Every original source file remains in the imported editor stage for qualification.
If a product script or `tests/support` gains a dependency on an excluded
entrypoint, the exporter refuses rather than silently pruning product code.
The generated `web-export-policy.json` is part of the application input manifest.
The 17 build-tool tests include retention, transitive dependent exclusion and
product-dependency refusal controls. A successful final export, PCK readback and
actual browser application launch remain required to qualify the candidate.

## Residual and next evidence

Keep the 32-worker engine reference and current native implementation unchanged
until source-bound browser evidence justifies a change. The selector's Auto,
1, 2, 4 and 6 options describe accepted per-World requests only. Compatibility
Web and explicit one-worker native execution avoid persistent native worker
pools, but do not turn arbitrary authoring work into zero-cost browser work.

Qualify ordinary workloads separately from aggregate stress. Record actual
native counts, browser running/unused worker counts, startup phases, native
progression, callback time, memory and failure boundaries. A startup-only 32
versus smaller-prewarm comparison can isolate initialization costs, but must not
be promoted to gameplay capacity evidence. An actual aggregate capacity guard,
if needed, should be an independently reviewable platform prerequisite with
constructor refusal, existing-world preservation and complete retirement tests.
No such shared native change is part of this payload candidate.

## Desktop owner compatibility witness and correction

The focused desktop review found a real GDScript compatibility regression in
c22 before browser admission. The existing `test_material_primitives_worker.gd`
declares a gated `_worker_loop()` override. The recovered browser adapter had
changed its parent signature to `_worker_loop(bool = false)`, so pinned Godot
4.7 refused to parse the unchanged test. This negative result is retained; the
earlier forced-synchronous adapter passes did not cover the desktop override
contract.

The correction restores the established zero-argument `_worker_loop()` hook.
Its unchanged desktop route calls a separate `_run_owner_loop(false)` body;
bounded browser turns call `_run_owner_loop(true)`. No native implementation,
test predicate, timer value or simulation rule changes.

The corrected worker was tested as an explicit local delta on c22 against the
producer8348 Linux extension. Its SHA-256 is
`8c7b85a2a40d70d4b3177bc7c44ddc91332c03070d952d2d539816f9778ede92`.
The engine was the exact pinned 4.7 binary, SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
All original compiled input fingerprints were compared with c22; the simulation
source/header subset contains 228 files. The only runtime-script correction in
the test stage is the named hook/body split. User storage was isolated per case.

| Unmodified existing witness | Result | Relevant behavior |
|---|---:|---|
| `test_material_primitives_worker.gd` | 74 checks, zero failures | Two real default owners, gated Thread entry, queued authoring order, native refusal and retained terminal receipts |
| `test_live_scenario_receipts.gd` | 148 checks, zero failures | Real gated Thread, bounded supersession, native commit/publication generation, Stop preservation and post-Stop refusal |
| `test_render_world_generation.gd` | 24 assertions, zero failures | Native and existing scalar-control publication, reset generation, rejected replacement and immutable retained snapshots |
| `test_render_cadence_worker.gd` | 43 checks, zero failures | Actual native progress independent of snapshot consumption, ACK hold/resync, pause, reset and retirement; five native events, four publications, three holds and one ACK in this execution |
| `test_web_synchronous_owner.gd` | 67 assertions, zero failures | Existing bounded synchronous ownership predicates |
| `test_web_synchronous_pacing.gd` | 184 checks, zero failures | Target-rate admission, evolved Sand state and real paused native Step |

All six processes exited successfully with no error or warning lines. The four
desktop cases establish 289 checks on the actual default Thread route; the 251
synchronous checks remain separate. Event-dependent assertion counts and timings
describe this execution, not a fixed benchmark score. These focused host results
do not substitute for browser execution or the full desktop admission population.

## Actual Firefox startup boundary on source f7

The Windows Firefox `142.0.1` results in
[run 49083642715](https://github.com/techrote/cybersand/actions/runs/49083642715)
bind application and runtime source
`f7b77331b3bf3bef171fb024e9ef293dc8d93bb0`, tree
`36d9c8e0e5f844e4ef629c0242a90ec2a58a3493`. These are **failed ordinary
readiness witnesses**, not results for later source candidates. The threaded
core evidence artifact is
[`16666880086`](https://github.com/techrote/cybersand/actions/runs/49083642715/artifacts/16666880086),
whose authenticated outer ZIP SHA-256 is
`8f01c0c407251bf0f5e698025d0d0d8be94bfe401c7320bbf6d20f9f8a9ba12f`.

The observed WebGL renderer is ANGLE with Microsoft's Basic Render Driver,
Direct3D11. Godot reports its driver as `opengl3`; the selected palette remains
the original `full_crossfade`, source and variant SHA-256
`919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396`.
These are software-rendered hosted observations and give no physical GPU credit.

| Original case | Native configured capacity | Completed Main process callbacks at failure capture | Largest browser RAF interval, ms |
|---|---:|---:|---:|
| Compatibility performance | 1 | 1 | 230,721.96 |
| Compatibility persistence | 1 | 4 | 210,906.12 |
| Compatibility persistent backup | 1 | 4 | 175,601.78 |
| Compatibility persistence adversarial | 1 | 5 | 159,741.38 |
| Threaded ordinary Workbench | 4 | 1 | 242,303.02 |
| Threaded material catalogue | 4 | 1 | 237,362.48 |
| Threaded browser shell | 4 | 1 | 249,711.54 |

All seven captures show a healthy native generation 2 at paused tick 0, matching
render upload generation 2, worker startup success and no pending microscenario
error. The compatibility performance capture reports 205.1 ms across its one
completed Main process callback and 167.32 ms across four completed synchronous
owner turns. Those scopes can overlap and exclude browser graphics execution;
they must not be summed into a frame or treated as completed interactive play.

The exact f7 Main blob
`a85973d550936fdf9ce9b4d2fa3f7047e02619e3` permits missing Rapier through its
explicit Web cellular boundary. The recorded `rapier_start_error=2` therefore
does not explain these readiness failures. The ordinary Workbench failure
capture eventually has `workbench.ready=true` and an actual UI screenshot.
That later observation does not satisfy the original 90-second predicate.
The three persistence cases remain at **Capturing**, with storage acquired and
available but zero write requests, publication requests or IndexedDB commits.
They do not qualify save/load, and they do not demonstrate a durable-write
correctness failure.

The large RAF gaps and few completed application callbacks support a
first-presentation/graphics blocking hypothesis. They do not independently time
shader compilation, driver execution or a GPU fence. The original full-shader
failure remains intact while the separate viewport/backend and explicit
presentation-contract comparisons are investigated. No simulation optimization
or template-pool change is justified by these records.

### Observed threaded pool metadata

In each of the three threaded startup failure captures, the browser constructor
instrumentation records 32 Workers created and 32 not explicitly terminated.
Emscripten reports `runningWorkers=8`, `unusedWorkers=24`,
`pthreads=8` and `finishedThreads=8`; allocated WASM linear capacity is
300,154,880 bytes. These are bookkeeping snapshots, not measured CPU participation
or proof that eight native simulation workers ran. The active World's Auto
request resolves to configured capacity 4 on this host.

No additional Worker allocation or engine side-module out-of-memory exception is
recorded in these startup cases. They never reach the same-browser contention
scenario or overlapping authoring/residency owners. Consequently they establish
neither the high-core six-worker envelope nor an aggregate 32-worker guarantee,
and they do not clear the historical Firefox contention failure.

The separate threaded plain-host case passes its three original refusal checks:
missing cross-origin isolation and SharedArrayBuffer are reported before the
application starts, no Worker is created, and no unhandled browser exception is
recorded. This is a hosting-capability refusal witness only.
