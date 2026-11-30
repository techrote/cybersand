---
title: RAPIER-RENAISSANCE-002 computational architecture dossier
status: Current
document-kind: reference
canonical-for: [rr002-computational-architecture]
scope: Applied scheduling, resource allocation and PhysicsServer research; Draft/HOLD and no production qualification
related-documents: [measured-results.md, wrapper-mutation-source-review.md, cross-review.md]
last-reviewed: 2026-11-30
---

# Computational architecture dossier

**Research / Draft / HOLD.** Primary application source is accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`. This lane changes no production
dependency, scheduler default, physics setting or authoritative simulation law.
The [reusable apparatus](../../../../tools/rapier_renaissance_002/computational/)
separates actual source facts, isolated measurements and proposed experiments.

## Research index and status

| Record | Purpose |
|---|---|
| This dossier | Execution ownership, real worker controls, instrumentation boundaries and reproduction |
| [Measured baseline results](measured-results.md) | Initial 165 retained runs, negative controls, causal interpretation and limits |
| [Advanced measured results](advanced-results.md) | 123 additional runs: energy versus anchor quality, constraint topology, exact Workbench packing and multi-world resources |
| [Computational attribution](bottleneck-attribution.md) | Which findings concern scheduling, native work, wrapper mutation, solver quality, interface transfer or lifecycle; explicit whole-app latency limits |
| [Wrapper mutation source review](wrapper-mutation-source-review.md) | Source-derived repeated bookkeeping and structural cross-review |
| [Independent contact/COM review](evidence/structural-contacts-independent-review.json) | 81 retained structural countercontrols plus native Cargo oracle: actual joints, COM-only updates, queries and contact recycling |
| [Cross-review](cross-review.md) | Application-observer and requirements review, with unresolved risks distinguished from defects |
| [Callback-cadence review](callback-review.md) | Independent all-body/action/Wave trace comparison and inclusive timing interpretation |
| [Longitudinal observer review](longitudinal-review.md) | Sampling, reset receipts, association and residency-monitor risks before the long campaign |
| [Constraint/energy protocol](constraint-energy-protocol.md) | Equal physical duration across timestep, iterations and payload; v3 apparatus |
| [Multiple-space protocol](multiple-space-protocol.md) | Pool residency, sequential steps, memory scope and teardown controls |
| [Resource ownership](resource-ownership.md) | Distinct native candidate/resident Worlds and prepared Rapier spaces; accepted persistence and memory-accounting limits |
| [Profiler scope review](profiler-scope-review.md) | Selected binaries omit internal profiling; source spans have distinct event denominators, shared read/reset windows and a feature-build inconsistency |
| [Interface inventory](interface-inventory.md) | Actual body/proxy getter counts, response semantics and native counter definitions |
| [Opportunity register](opportunities.md) | Evidence-ranked alternatives, arguments, qualification costs and successor questions |
| [Independent application review](evidence/application-independent-review.json) | Retained-observation equality and inclusive clock intervals across the principal's 18-run campaign |
| [Evidence manifest](evidence/manifest.json) and [baseline analysis](evidence/analysis.json) | 25 raw archives, 288 process runs: 279 valid and nine retained failed initial joint-admission attempts; 123 new runs cover energy, topology, spaces and exact packing |
| [Source publication map](evidence/source-publication-map.json) | Local/repository commit correspondence with identical complete Git trees |
| `run_server_probe.py` / `server_probe.gd` | Accepted-runtime body, sleeping, geometry, query, lifecycle and joint controls |
| `run_worker_pool.py` / `worker_pool_probe.cpp` | Exact native pool primitive with synthetic tasks and serial result oracle |
| `run_workbench_pack.py` / `workbench_pack_probe.gd` | Exact copied sample-packing method and local-property-cache experiment |

The first local checkpoint was `816b39853`; the executor stopped responding around
14:31 UTC and returned with its temporary filesystem replaced around 14:35. That
checkpoint's temporary Git objects and smoke raw files were lost. Its source
findings and code were recovered from retained tool output. Recovered apparatus
uses schema v2 and new hashes. **No full timing matrix had run before the outage.**
Old smoke observations are not relabelled as new measurements. Subsequent code
commits use a persistent shared Git object store, and raw output is saved outside
the temporary filesystem. The cause of the environment loss is unknown.

Later shared-disk pressure required removing 25 redundant uncompressed raw copies
only after byte-for-byte comparison with the retained gzip archives and their
already published Git blobs. All original bytes remain recoverable; the
[reclamation record](evidence/redundant-raw-reclamation.json) binds original and
compressed hashes and paths. This is storage deduplication, not missing evidence.

The selected Linux runtime is Godot `4.7.stable.official.5b4e0cb0f` and accepted
Rapier SHA-256 `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
The addon is v0.35.2, using Rapier 0.35.1 with the qualified cooperative deferred-BVH
join repair. Its exact addon base commit is
`172c66f5a88bf1164c2b8cf2d775ed889edefd75`. The runner verifies both selected-library
hash and exact executable version against repository provenance. The source-built
pool instrument is a separate apparatus, never an accepted application runtime.

## Questions and evidence classes

| ID | Question | Discriminating control |
|---|---|---|
| C1 | Does the bridge's step timer describe a mechanical transaction? | Separate step, active-body list, transform batch, flush, state reads, packing and queries |
| C2 | Can sleeping objects remain costly outside the solver? | Equal registered-body counts, free versus forced sleeping, with actual sleep/motion checks |
| C3 | Is a direct-state object cheaper than repeated state calls? | Equal solver calls and exact final-state comparison; three calls versus one object plus properties |
| C4 | How do native pool waits depend on useful tasks? | Exact header, all-worker versus actual-task completion, tiny versus substantial arithmetic, serial oracle |
| C5 | Does empty-space transition create special lifecycle cost? | Repeated last-body retirement versus a distant retained static sentinel |
| C6 | Which clocks describe actual progress? | Callback, native tick, body sample and completed mechanical-step identities in the principal investigator's full application trace |
| C7 | What do articulated constraints require? | Actual 2/8/32-body pin chains, anchor errors, and a 32-body joint-disabled control |

**Measured** means a run retained from this mission. **Historical** means another
retained investigation. **Source** means an exact implementation fact. **Theory**
means a derived relationship. **Hypothesis** means an explanation that still needs
a discriminating experiment. Hosted Linux or hosted Windows results are not owner
Windows 11 / Ryzen 5 5600X / TITAN RTX results.

## Execution and ownership

Native C++ owns cells. One GDScript native owner calls its exclusive adapter and
coordinates the native pool. Pool workers never call Godot. Main owns live
PhysicsServer RIDs and scene objects, applies validated copied feedback, executes
one manual Rapier step, and publishes the next body sample. Immutable publications
cross ownership boundaries; display poses do not replace authoritative mechanics.

```mermaid
sequenceDiagram
    participant Main as Godot Main
    participant Owner as Native owner
    participant Cells as Cellular pool
    participant Rigid as Rapier pool
    participant View as Presentation
    Main->>Owner: Copied body sample
    Owner->>Owner: Mask and coupling preparation
    Owner->>Cells: Material phase jobs
    Cells-->>Owner: Joined phase results
    Owner->>Owner: Coupling and terrain observation
    Owner-->>Main: Immutable completion
    Main->>Main: Owner, terrain and sample fences
    Main->>Rigid: One manual space step
    Rigid-->>Main: Mechanical state
    Main->>Main: Batch, flush, state reads and next sample
    Main->>View: Retained material and body presentation
```

This is a dependency map, not a claim that every arrow represents a separate
thread or that rendering waits for a fresh material frame. Main can process input
and presentation while waiting for native completion. Rapier workers can execute
concurrently inside the synchronous server call. The render consumer can retain a
previous valid publication.

Source anchors at accepted main: [Main callback/transaction](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/main.gd),
[native owner](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/simulation_worker.gd),
[World phased execution](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world.cpp),
[persistent pool](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/persistent_worker_pool.hpp).

### Stepping modes have different meanings

| Mode | Actual contract | Interpretation |
|---|---|---|
| Ordinary Workbench | `engine_lab_wait_native_sample=true`; Main waits for the exact completed sample, and native refuses a second tick for the same prepared sample | Slow wall throughput normally slows both semantic clocks; it does not by itself establish reduced buoyancy per simulated second |
| Engine Lab independent clocks | User can disable completion wait and sample wake | Different sample-age and feedback-cadence experiment; separate mechanical qualification required |
| `CYBERSAND_WORKBENCH_COUPLING_CLOCK=1` | At most three fresh interstitial coupling responses under sample/revision/effect/terrain/time gates | A coupling response is not a native material tick |
| Desktop outside Workbench | Asynchronous coupling by default; optional lockstep has different fences and bounded escape | Ordinary Workbench's 1:1 assumptions are not universal |
| Accepted Web | Main callback waits for native work; no independent desktop-style owner loop | Desktop scheduling capacity does not establish Web behavior |

Engine Lab changes callback cadence while retaining a 1/60-second simulation
step. A 30 Hz callback target is not necessarily a 1/30-second integrator.
[Engine Lab source](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_engine_lab.gd).

Pause needs an owner acknowledgement. The native owner sets its pause-ack serial
only after consuming the pause command in a turn that did not execute a native
tick. A baseline taken merely when Main's paused flag changes can include an
in-flight native completion. Manual Step deliberately bypasses the ordinary
sample wait, then publishes a body sample and sends a native step command. Pair
step receipts and owner identities, rather than subtracting unrelated display
snapshots. The full application lane investigates this boundary.

## Worker controls that actually exist

| Control | Accepted behavior | Consequence |
|---|---|---|
| Global native request zero | Logical CPUs below 4 → 2 workers; 4–11 → 4; 12+ → 6 | Owner's 12 logical CPUs imply six; the initial nine-CPU host implies four |
| Positive global native request | Clamped to 1 through min(32, hardware concurrency) | Read back constructed capacity |
| Prepared Workbench explicit workers | Accepts 1–32 without the desktop hardware-count clamp in this path | This differs from the global constructor |
| One-worker World | No persistent pool; work runs on native owner | One-worker mode is not merely a smaller pool |
| Native completion barrier | Default waits for all awakened workers; existing optional task barrier waits for real tasks | Both paths already exist; research does not promote the alternative |
| Accepted Rapier addon | Computes performance/physical-core count once and supplies an explicit positive size to each space's Rayon pool | No accepted project setting for worker count; `RAYON_NUM_THREADS` cannot override that explicit size |
| Godot separate physics thread | Current project does not select one; manual calls remain Main-owned | Enabling it is a distinct integration experiment |

Sources: [native constructor](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_native_cell_world.cpp),
[prepared World](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_prepared_liquid_world.hpp),
[accepted addon thread selection](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_project_settings.rs),
[per-space pool construction](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/physics_world.rs).

Six native plus six Rapier workers does not establish twelve simultaneously busy
cores. Ordinary sample fences serialize much useful work; idle pools sleep.
Conversely, every live Rapier space owns a pool, retained native Worlds can own
additional pools, and rendering overlaps some work. Count resident threads,
runnable demand, process CPU and waiting separately. The caller does not perform
pool tasks in the native parallel mode. Tiny one-task dispatches are a primitive
overhead control; two-task arms also cover the adapter's configured parallel
threshold. Neither synthetic task is a real World workload.

## Instrumentation boundaries

| Metric | Includes | Does not establish |
|---|---|---|
| Native `simulation_time_ms` | World tick plus immediate adapter revision/failure bookkeeping | Mask preparation, feedback extraction, polling, publication or rendering |
| Native owner step time | Broader owner turn | Pure kernel cost or a subtractable pair without matching identities |
| Bridge `last_step_time_ms` / trace solver timer | Static `space_step` call, wrapper and underlying engine entry/work/completion | Pure solver time; excludes following batch/readback/flush |
| Flush time | Explicit query/callback flush | All Godot-facing interface costs |
| Active-body count | Wrapper active batch, including the admission-specific discrepancy in the measured report | Registered bodies, independently observed Rapier awake state, contacts or CPU utilization |
| Observed native workers | Maximum useful participants in a dispatch; inline path can report 1 | Per-worker time share or proof that a pool existed |
| Physics callback rate | Scheduling opportunities | Completed mechanical steps; callbacks can be held |
| Render/process rate | Callbacks/submissions according to metric | GPU completion, display scanout or semantic simulation progress |

The generic bridge already batches active transforms, then performs three state
reads per registered body, including sleeping bodies. Workbench packing obtains
direct state and mass/inertia/friction, builds history and dictionaries, and emits
17 packed doubles per rectangle proxy. The isolated eleven-value float packet is
a smaller interface control, not full Workbench reproduction.
[Generic bridge](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd),
[Workbench packing and feedback](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_physics_bridge.gd).

Accepted addon features omit profiling; its profiling spans become no-ops. Pure
broad phase, narrow phase, solver and wrapper synchronization need a separately
identified diagnostic build if such attribution becomes decision-relevant.
The [profiler source review](profiler-scope-review.md) records why its existing
global span means cannot substitute for a joined per-step event trace.
Preserve the accepted runtime as control. Native start/completion clocks are
updated after every successful tick, outside the adjacent independent-coupling
block. Initial negative sentinels are unavailable data, not timestamps.

## Reproduction

```text
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile baseline --output baseline.json
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile readback --output readback.json
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile constraints --output constraints.json
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile lifecycle --output lifecycle.json
python tools/rapier_renaissance_002/computational/run_worker_pool.py --output pool.json
```

The same server command works on Windows with its exact accepted DLL and Godot
executable. Python uses argument arrays and a disposable project, leaving the
installed application unchanged. Linux thread counts are unavailable on Windows
in this instrument and are reported as -1. The pool runner additionally needs a
C++20 compiler accepting GCC-style flags; this is not required for server tests.

Profiles use three shuffled fresh-process repetitions by default, seed 2002,
explicit warmup and fixed step counts. Results include source/runtime/apparatus
identities, toolchain, host, settings, raw samples, final states and failures.
Summaries must compare run medians and ranges; hundreds of steps inside one
process are not hundreds of independent repetitions.

Free bodies use zero gravity, zero damping and known velocity. The 0.1-pixel
position bound is an apparatus sanity limit for accumulated float translation,
not a gameplay acceptance threshold. Sleeping bodies must remain asleep with
drift below 0.001 pixel. Pile fixtures require finite state only; passing them
does not qualify stack quality. Joint fixtures use real pin joints and measure
anchor separation without inventing a product threshold. Self collisions are
disabled in chains, unlike production actors. The 512-body cases forecast API
load; they do not claim current Workbench admission supports that body count.

## Lifecycle, historical evidence and cross-review

The accepted wrapper resets empty spaces for deterministic handle behavior. Its
reset constructs a temporary PhysicsWorld, including a Rayon pool, but copies
only physical objects/pipeline/fluid state into the retained world. Last-body
retirement can visit reset twice. The sentinel control tests the consequence;
ordinary fragment retirement normally retains terrain and does not empty space.
Do not promote an empty-transition finding into a generic fragmentation claim.

PR #804 PERF-ENGINE-001 at `ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19` retains
Windows observations of requested 250-microsecond polling sleeping 7–15 ms, Wave
scan improvements and epoch-clear hitches. Its waitable-timer experiment reported
58–60 physical steps/s across twelve windows versus 41–60 in its control. Trigger,
CPU cost and graphical recording-off qualification remained gaps. These are
historical external experimental results, not this Linux mission's measurements.
[Exact handover](https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/handover-001D-production-candidates.md).

The hydromechanical lane's donor adapter control was independently checked before
the outage. With body pose/mass/dt unchanged and no native or Rapier tick, moving
an equal-volume gauge wall from x=141 to x=142 restored wet area 144→288. Exact
72-node midpoint integration with one dry exterior gauge gives impulse -7.488
and torque +27.456, matching the donor response. This supports an observation
approximation before the backend, not a solver/scheduling defect. Hydro owns the
raw archive, reconstructed tests and broader qualification.

Structural cross-review identified repeated wrapper housekeeping with cubic
aggregate predicate-scan work during full compound replacement. See the separate
source review. Retained shape RIDs do not prove retained contact manifolds.
Installation time must include subsequent deferred work before claiming an
improvement, and no isolated mutation gain establishes application FPS.

## Owner and successor research

The owner machine has six physical cores/twelve hardware threads and a GPU/driver
load absent from the headless controls. Repeat matched actual Workbench scenes at
native worker counts 1,2,4,6, then test a higher count only if a causal question
remains. Record scene/cell/body/shape/joint counts, activation, sample age, actual
completed clocks, rendering configuration, CPU time and frame tails. Compare
instrumentation on/off and cold/settled runs. Use the same accepted runtime.

Potential changes need separate qualification: batching observation, dirty-only
sleeping-state refresh, localized geometry replacement, coordinated resource
budgets, narrow direct-engine interfaces and selective mechanical update modes.
Each can alter ownership, wake semantics, query freshness, callback indices,
persistence or deterministic ordering. Prioritize evidence that identifies a
real limiting layer, then preserve mechanical correctness while reducing work.
