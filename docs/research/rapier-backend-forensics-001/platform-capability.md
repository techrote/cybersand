---
title: Rapier backend forensics — platform capability and executable kernel profiles
status: Current
document-kind: research
scope: Source-backed Windows/Linux/Web capability boundaries and isolated raw-core/addon probes; no production backend selection
canonical-for: [rapier-backend-forensics-platform-capability]
last-reviewed: 2026-12-01
related-documents: [version-api.md, kernel-parallelism.md, ../../decisions/ADR-009-rapier-2d-rigid-body-backend.md]
---

# Platform capability investigation

**Disposition: Research / Draft-HOLD.** The synthesis owner selected the repaired Godot Rapier 0.35.2 backend, one main-thread owner per space, and separate native/Rapier pools in [PR #825, inspected head 2266f547](https://github.com/techrote/cybersand/tree/2266f547aa4e299e34c94ff17c723428b4b3c691). This investigation supplies capability and migration evidence to that owner. It does not change CyberSand's selected libraries, feature defaults, bridge or production architecture.

**Finding:** the relevant Rapier kernels do not require different Windows, Linux and Web physics laws. The fresh hosted experiment now records matching finite per-step traces across Windows x64, Linux, plain raw Wasm, SIMD128 Wasm and a one-thread Rayon fallback, under the stated feature/profile conditions. The real platform differences are worker creation/progress, SIMD instruction availability, pointer-width and allocation behavior, host clocks, and deployment/ABI contracts. A separate browser experiment also observed actual Rapier narrowphase work on four Web Workers while preserving the finite control trace. A threaded Godot Web export does not imply a parallel Rapier solver. Both upstream Web profiles omit Rapier's `parallel` feature, including the profile that uses pthreads.

## Evidence identities and limits

The [source record](../../../research/rapier-backend-forensics-001/platform-capability/source-evidence.json) pins upstream source, registry checksums, inspected R03 reports and independently checked Actions run identities. The [executable fixture](../../../research/rapier-backend-forensics-001/platform-capability/src/lib.rs), [runner](../../../research/rapier-backend-forensics-001/platform-capability/run_matrix.py), [Cargo lock](../../../research/rapier-backend-forensics-001/platform-capability/Cargo.lock) and [incremental results](../../../research/rapier-backend-forensics-001/platform-capability/results.json) describe this mission's experiment.

| Evidence | Exact identity | What it establishes |
| --- | --- | --- |
| Accepted CyberSand source | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` | Existing selected backend and owner contracts |
| Rapier source tag | 0.36.1, `3406750a38286a0d3c7d0f4be2f9d53153e81d90` | Inspected kernel implementation |
| Parry source tag | 0.31.1, `3383f51cbbe9af70565427e7a66c605e1557c1fc` | Geometry/SIMD/feature implementation |
| Godot Rapier candidate | 0.36.1, `7bd25b62de20078419f059e6a157df5ded350902` | Wrapper APIs and target build recipes |
| Native/Node fixture toolchain | Rust 1.100.1, LLVM 23.1.5; Node 24.22.3 | This experiment's compiler/runtime, not CyberSand's selected build lineage |
| Hosted platform source | `c19fe8bccb1c69bca792464f5d2d26bcf95c8414`, [run 46558576271](https://github.com/techrote/cybersand/actions/runs/46558576271) | Actual Linux and Windows native processes, three actual raw-Wasm modules, feature rejection and target check |
| Worker-backed raw Wasm | Source `1dc8c449fdd8842bbc40a5545bae8a57db5e02f1`, [run 46565889638](https://github.com/techrote/cybersand/actions/runs/46565889638) | Actual Chromium worker participation and isolation refusal; distinct nightly/profile |
| Windows source-built addon | Source `14f1d1be74152903da54227e3878d75230a4af43`, [run 46568458334](https://github.com/techrote/cybersand/actions/runs/46568458334) | Four actual MSVC DLLs loaded by official Godot 4.7; 360 process observations with unchanged Linux case/oracle definitions |
| Prior R03 report | PR #810, `ac8cd18ce40d0a55d238e76f3324a5166b0066e5` | Inherited candidate Godot/Emscripten/browser evidence, explicitly separate from fresh raw-kernel runs |

Published Rapier 0.36.1 carries a different `.cargo_vcs_info` commit (`475caa3f…`) and `dirty: true`. The version/API lane compared all 239 published `src` files against the release tag and found no differing or missing files. Preserve the crate archive checksum and this audit; do not equate a package version string with Git identity. The fixture's resolved dependency graph is its own locked research graph, not the selected addon's full Cargo graph.

## Capability matrix

| Capability | Windows x64 / Linux raw kernel | Raw `wasm32-unknown-unknown` | Godot Web compatibility | Godot Web threaded |
| --- | --- | --- | --- | --- |
| Rigid bodies, contacts, joints, CCD, sleeping, queries | Common kernel | Common kernel; no intrinsic need for OS threads | Same Rapier source family | Same Rapier source family |
| Sequential step | Available without `parallel` | Available without `parallel` | Upstream solver profile | Upstream solver profile |
| Rayon worker creation | OS threads when `parallel` is enabled | Actual four-worker narrowphase participation with the isolated adapter below; plain build falls back to one | Not enabled by upstream recipe | Not enabled by upstream recipe |
| Godot/host threading | Separate from solver workers | Not a Godot module | No pthreads / shared-memory profile | pthreads / shared-memory profile |
| SIMD | Four-lane solver, native instructions or fallback | Four-lane solver; `simd128` is a target feature | Depends on compiled target flags and loaded module | Depends on compiled target flags and loaded module |
| Serialization | Optional `serde-serialize` | Same feature is exposed; raw target serialization build is not qualified here | Enabled in addon recipe | Enabled in addon recipe |
| Enhanced determinism | Explicit core feature; forced by relevant addon versions | Same core feature | Forced by relevant addon versions | Forced by relevant addon versions |
| SharedArrayBuffer / isolation | Not a native OS requirement | Depends on an actual shared-memory adapter | R03 exact package passed without isolation | R03 exact package required isolation |

The matrix's source basis is [Rapier's features](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/crates/rapier2d/Cargo.toml), [Parry's feature and SIMD definitions](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/lib.rs), the [addon Web workflow](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/web_builds.yml) and its [build action](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/actions/build/action.yml). No row claims that compiling a target proves a full CyberSand export works.

Raw Rapier soft-body code in 0.36 is another common kernel capability. It does not follow that the Godot adapter exposes it. R03 records an invalid-returning Godot soft-body entry point; wrapper admission and product authoring remain distinct work.

## Fresh finite experiment

All fresh platform executions here use the 2D, f32 kernel. The fixture creates 128 dynamic bodies in 16 columns above one floor, alternating balls and boxes. Inputs use fixed insertion order, dyadic offsets/velocities, gravity -9.8125 and a fixed 1/64-second step. It advances 768 steps, hashes position/rotation/velocity bits and sleeping state after every step, and performs one ray query per step. It observes finite values and counts allocation calls through a wrapper around Rust's System allocator. Its exported functions return values only; it introduces no CyberSand adapter.

The initial observations below used the [fixture frozen at published checkpoint `94a4a175`](https://github.com/techrote/cybersand/blob/94a4a175e120e66a231435e9742b20ee8d25dd6f/research/rapier-backend-forensics-001/platform-capability/src/lib.rs). The hosted extension retains those physics inputs and aggregate hashing, and adds bounded per-step category digests, query fields and body-zero bit samples. That instrumentation has a new source identity. It uses fixed storage (512 KiB on 64-bit native, 256 KiB on Wasm32), so its memory baseline and artifact sizes must be interpreted separately. Detailed traces are external artifacts; compact receipts retain their hashes and check that each trace ends at the reported aggregate digest.

Completed initial native observations:

| Profile | Fresh process repeats | Recorded trace digest | End state / query checks | Allocations during last 64 ticks |
| --- | ---: | --- | --- | ---: |
| Linux, no `parallel`, enhanced determinism | 2 | `21f0cccee30b7cfe` | 125/128 sleeping; 768 hits; all sampled values finite | 257 |
| Linux, parallel, dedicated pool configured for 1 worker | 2 | `21f0cccee30b7cfe` | Same | 614 |
| Linux, parallel, dedicated pool configured for 2 workers | 2 | `21f0cccee30b7cfe` | Same | 614 |
| Linux, parallel, dedicated pool configured for 4 workers | 2 | `21f0cccee30b7cfe` | Same | 614 |

These eight finite observations support trace agreement for this specimen and graph. They do not prove universal determinism, scheduler liveness under unrelated work, or production speedup. The digest is a compact comparison witness over the specified fields, not an injective serialization of all engine state.

The native result field `current_rayon_threads` is sampled outside the world's dedicated-pool installation, so it reports the ambient/global pool (four under the runner's environment), not the solver's active worker count. `configured_threads` records the dedicated pool requested for that run. Rapier's adaptive solver may use fewer workers than the configured pool; this 128-body fixture does not establish that all four workers executed constraints.

The original native structured results and binary size/hash receipts survived an executor restart; their temporary raw logs and binaries did not. The results file retains the actual observed fields and the earlier failed build attempts. Initial WASM builds hit filesystem exhaustion; subsequent retries were killed with signal 9 while the shared environment was under resource pressure, including a Windows type-check attempt. Those events do not demonstrate target incompatibility. The prepared recovery profile selects no LTO, opt-level 1 / 16 codegen units for dependencies, and an explicit Rapier-only opt-level 0 / 256 codegen units override; that override was not executed before the second interruption. Read the actual recorded outcome before asserting a successful raw-WASM run or Windows check.

The separate [historical review](../../../research/rapier-backend-forensics-001/platform-capability/historical-review.json) classifies that initial campaign as resource-blocked and binds the untouched results file by SHA-256. Its older aggregate label is retained as historical output. Fresh hosted runs use new output files; they do not relabel the interrupted campaign.

The runner defines a non-parallel raw module, a `simd128` module and a parallel-enabled raw module, each instantiated directly in Node. It inspects module imports, declared target features, memory sharing, repeated digest, pool admission and ambient Rayon pool size. Windows `cargo check` is a separate compilation-only arm; the later Windows hosted campaign also links and executes native binaries, as recorded below. The deliberately incompatible `simd8` + enhanced-determinism build reached Parry's intended compile-time guard and failed with its explicit determinism diagnostic (exit 101; retained output SHA-256 `4ed907c1b713ae531852475dd0597b0b55ea4a4c0c003eb8e0fd9e0049c5463e`). This is an observed feature rejection, distinct from incomplete compiler invocations.

## Hosted native and raw-Wasm results

[Run 46558576271](https://github.com/techrote/cybersand/actions/runs/46558576271), source `c19fe8bccb1c69bca792464f5d2d26bcf95c8414`, completed the previously blocked target work. The [artifact acquisition record](../../../research/rapier-backend-forensics-001/platform-capability/hosted/acquisitions.json) preserves artifact IDs, archive digests and verified download hashes. The unmodified [Linux result](../../../research/rapier-backend-forensics-001/platform-capability/hosted/linux-results.json) and [Windows result](../../../research/rapier-backend-forensics-001/platform-capability/hosted/windows-results.json) retain their original campaign verdicts. Linux job `142339839260` failed its trace-representation gate; Windows job `142339838980` passed. The Linux failure and its repair are explained below instead of being hidden behind a green aggregate label.

All native arms used Rust 1.100.1 at compiler commit `20ddd01716a87c0fcf06ae4752d85a4abc15bcdf`, LLVM 23.1.5, the committed dependency graph, opt-level 3, thin LTO, one codegen unit and enhanced determinism. The three raw-Wasm modules used that compiler/profile; only the named SIMD/parallel features differed.

| Actual execution | Repetitions | Observed digest | Observed worker or module facts |
| --- | ---: | --- | --- |
| Linux sequential; parallel pools configured for 1, 2 and 4 workers | 2 per profile, 8 total | `21f0cccee30b7cfe` | Native processes; dedicated requested pool size is recorded separately from ambient Rayon count |
| Windows x64 sequential; parallel pools configured for 1, 2 and 4 workers | 2 per profile, 8 total | Same | Actual Windows processes, not a cross-target type check |
| Plain raw Wasm | 2 in Node 24.22.3 | Same | No imports; unshared memory; `parallel` absent |
| Raw Wasm with `+simd128` | 2 in Node 24.22.3 | Same | Declared SIMD128 target feature; no imports; unshared memory |
| Raw Wasm with Rapier `parallel` | 2 in Node 24.22.3 | Same | No worker adapter; unshared memory; implicit Rayon pool reports 1; explicit two-worker construction returns an error |

Every arm ended with 125 of 128 bodies sleeping, 768 query hits and finite sampled state. “Plain” means no added SIMD or atomics flags here; the compiler still declares baseline features including bulk memory, multivalue and reference types. This is not an MVP-only Wasm or old-browser compatibility claim. Windows and Linux also reached the intended `simd8` plus enhanced-determinism compile guard with the expected diagnostic. The Linux-to-MSVC target check completed independently. These observations establish executable raw-core capabilities for this fixture; they do not qualify a Godot DLL or Emscripten export.

The [comparison receipt](../../../research/rapier-backend-forensics-001/platform-capability/hosted/cross-host-comparison.json) verifies all 16 native per-step artifacts and compares all 768 rows of each. Their exact trace-document SHA-256 is `1f22ee84641a28e47da55c11710e9a7e4dd28bacaea4f95670bd4a4ac15543f6` (117,873 bytes). The Windows checkout used CRLF for the manifest, lock and Rust files, so its raw source hashes differ from Linux. The comparator fetched those four files at the published commit and verified that each observed hash is exactly the LF or CRLF rendering of that source. It did not waive arbitrary source differences or infer graph equality from version labels. The retained verdict is `NATIVE_EQUAL_WITH_NEWLINE_EQUIVALENT_SOURCE_AND_PROFILE`.

### Trace representation failure and bounded repair

The first raw-Wasm wrapper returned Wasm `i32` values directly to JavaScript. Values with the high bit set appeared as negative Numbers even though the Rust export's semantic type was `u32`. Each of the six original trace artifacts therefore contained 4,927 negative words and correctly failed the unsigned trace schema. The aggregate `u64` digest was already normalized and matched the native digest in all six observations.

The repair applies `>>> 0` to each exported trace word. A separate [minimal ABI witness](../../../research/rapier-backend-forensics-001/platform-capability/wasm-i32-abi-evidence.json) records the actual Wasm `-1` return and its conversion to 4,294,967,295. This changes only the JavaScript representation; it does not change Rust physics, inputs or compiled modules.

The [bounded replay receipt](../../../research/rapier-backend-forensics-001/platform-capability/hosted/wasm-replay.json) records actual cloud execution of the three original, hash-verified Wasm modules through the corrected wrapper, twice per module. No Rust or native binary was rebuilt. All six corrected traces equal the unsigned-normalized original traces and the native trace, yielding **22 equal finite per-step traces: 16 native and six corrected Wasm observations**. The combined comparison preserves the six original trace errors and original Linux failure. Its separate replay section records `REPLAY_PASS`; it does not rewrite history.

The first corrected replay's compact receipt survived a subsequent executor restart, while that replay's temporary raw files did not. A subsequent [hosted replay-only run 46565889683](https://github.com/techrote/cybersand/actions/runs/46565889683), at source `1dc8c449fdd8842bbc40a5545bae8a57db5e02f1`, succeeded using the same original modules. Its [separate review](../../../research/rapier-backend-forensics-001/platform-capability/hosted/wasm-replay-hosted-review.json) verifies all six retained trace files against the original native artifact. Artifact `15448150883` has archive SHA-256 `11c68cd9bcafc7fc14668924775f38bd9f301df69d08976c52b6d540d76aba69`. The raw corrected outputs are recoverable from that hosted artifact. The original failed job and first local replay receipt remain unchanged. This is another execution of the same three profiles, not six new target configurations.

## Source-built Godot addon on Windows

[Run 46568458334](https://github.com/techrote/cybersand/actions/runs/46568458334) closed the Windows addon loading and finite topology-control gap. It built the same four source variants used by the Linux addon campaign and ran the unchanged 15-case GDScript fixture with requested Rayon pools of one/four and three process repeats: **360 actual Windows Godot processes**. The [independent review](../../../research/rapier-backend-forensics-001/platform-capability/hosted/windows-addon-review.json) passed 5,730 checks, including the archive digest, prepared source identity, same upstream source/lock/features/profile, four PE x64 DLLs, all 720 runtime streams and 28 build-stage streams. Artifact `15450087005` has archive SHA-256 `a54967d603ab6609a6b7a021f9ac1d33770f7604d8f5faf2efc1dd7e9a3c8fd2`.

Both native addon builds used Rust 1.100.1 at `20ddd01716a87c0fcf06ae4752d85a4abc15bcdf`, LLVM 23.1.5, upstream release settings and the same 99-file source fingerprint. The Windows recipe retains upstream static CRT configuration. Official Godot 4.7's console and main executables were separately hashed; its [console wrapper source](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/windows/console_wrapper_windows.cpp) already assigns the child to a kill-on-close Job Object, waits for the job tree and returns the child exit code. The fixture required actual Rapier server entry points; it did not infer loading from a successful compiler invocation.

| Source variant | Topology-correct Windows observations | Linux control | Exact cross-host parsed observations |
| --- | ---: | ---: | ---: |
| Stock 0.36.1 addon | 24/90 | 24/90 | 84/90 |
| Anchor lifetime repair | 66/90 | 66/90 | 78/90 |
| Anchor lifetime plus child placement repair | 78/90 | 78/90 | 78/90 |
| Anchor lifetime, placement and child-map refresh | 90/90 | 90/90 | 78/90 |

All registered causal hypotheses matched, including the expected incorrect stock/partial-repair cases. Each case was repeatable across the six requested-pool/repeat combinations within Windows. These counts qualify the isolated patch/control sequence on this target; they do not promote a candidate or replace the architecture owner's physical acceptance. Requested pool sizes do not measure solver worker participation. The [addon lifecycle report](addon-lifecycle.md) owns the causal patch interpretation.

Exact cross-host comparison excludes only `godot`, `thread_environment` and `thread_name_counts`; all physical numbers, query order and identities remain. It found **318/360 equal observations**. A separate, consistent renaming of process-local body/shape RIDs changes no comparison outcome. The remaining 42 contact rows contain 336 differing decimal scalar occurrences, with a maximum parsed-JSON difference of approximately `1.00044e-11`. The [precision review](../../../research/rapier-backend-forensics-001/platform-capability/hosted/windows-addon-precision-review.json) enumerates every affected row/site: all differences occur in declared `Vector2` position/linear-velocity fields, and both reported values map to identical IEEE-754 f32 bits. For example, Linux emits `751.332641601562`, Windows emits `751.332641601563`, and both round to the f32 value `751.3326416015625` (`443bd54a`).

This supports a formatting explanation without replacing the exact comparison. The frozen GDScript uses `JSON.stringify(result)` with its defaults. Godot's [JSON float branch](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/io/json.cpp) defaults to reduced decimal precision and calls `String::num`; its [number formatter](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/string/ustring.cpp) delegates to `snprintf`, aliased to `_snprintf_s` on Windows. Original engine bits were not exported by this fixture, and JSON also collapses signed zero. The retained exact inequality and the separate f32-equivalence analysis therefore remain distinct evidence. Neither result diagnoses or erases the synthesis owner's earlier coupled-platform differences.

### Runtime-only byte witness

A separate [runtime-only follow-on](../../../research/rapier-backend-forensics-001/platform-bit-export/README.md), [run 46572986099](https://github.com/techrote/cybersand/actions/runs/46572986099) at source `799e896b0a30fb4b0c36b60d5cecb97c7b2a2a2f`, then directly tested the formatting explanation. It reused the exact archived addon libraries and Godot executables, without a rebuild. Each OS ran 16 processes: the two existing contact cases, four variants, worker requests one/four, and one repeat. The only GDScript change adds a second print after the original JSON print and all case observation/cleanup. Its helper reads the retained result values; it does not query or mutate physics. A separate [source review](../../../research/rapier-backend-forensics-001/platform-bit-export/peer-review.json) verifies that boundary and the distinction between a retained Variant value and hidden engine state.

The [artifact review](../../../research/rapier-backend-forensics-001/platform-bit-export/hosted/cross-host-review.json) passed 25,124 checks over both published source sets, prepared fixtures, command/runtime streams, baseline comparisons, complete numeric path sets, byte encodings and constant controls. All 32 processes preserve their own platform's original observations and topology result. Across the 16 Windows/Linux pairs, **all 4,048 retained numeric values have identical direct f64 bytes**, and their f32 projections also match. There are 253 float fields per process. These f64 bytes capture the actual retained GDScript FLOAT Variants; f32 is a projection for general fields. Declared `Vector2` components in the verified standard-precision build are exactly widened f32 values. This is not a capture of every tick or the full solver state.

The new original JSON observations still compare equal in only **2/16 pairs**; the other 14 retain the historical decimal difference. Seven exact f32 constants reproduce the same Windows/Linux default JSON differences without a physics calculation, while full-precision JSON strings and both byte encodings agree. Positive/negative-zero controls preserve different byte encodings but both serialize as `0.0`, even with full precision. The bounded experiment therefore identifies an actual formatting difference in this fixture instead of treating the small decimal delta as a physics divergence. The older 318/360 comparison and its artifact remain unchanged, and the separate synthesis coupled-platform differences remain unresolved by this experiment. [Verified artifact custody](../../../research/rapier-backend-forensics-001/platform-bit-export/hosted/acquisitions.json) retains both archive IDs/digests and provenance.

## Parallelism and actual Web limits

Rayon-core 1.13.0's [fallback contract and implementation](https://github.com/rayon-rs/rayon/blob/7af20d7692d5decbcb4adcaa079cd607e3e50814/rayon-core/src/lib.rs) distinguish two cases. Its implicit global pool can fall back to the current thread when OS thread creation returns Unsupported. Explicit pool builders return the error. A sequential fallback does not autonomously progress arbitrary asynchronous `spawn` work. This matters when reviewing nested scheduling, even if parallel iterators appear to work.

Rapier's [step scheduling](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/solve.rs) checks the available Rayon worker count: one worker uses the inline deferred BVH path and the same staged solver with one worker. Removing `parallel` removes Rayon from the active kernel dependency path. Choosing one thread with `parallel` still retains Rayon APIs and its scheduling environment. The kernel lane owns the deeper unrelated-work and deferred-join analysis.

For actual multi-worker browser execution, worker startup, shared memory, atomics and compatible synchronization must be supplied by a host integration. [wasm-bindgen-rayon](https://github.com/RReverser/wasm-bindgen-rayon) is one adapter route for raw Rust/JS; it is not the Godot Emscripten ABI. Godot's side-module build requires its own target, features, rebuilt standard library and matching dynamic-link host. Emscripten documents that [threaded deployment and main-thread blocking](https://emscripten.org/docs/porting/pthreads.html) have additional browser constraints. The fresh plain-Wasm experiment directly observes the one-thread fallback and refused explicit pool construction. The separate [worker-backed specimen](../../../research/rapier-backend-forensics-001/wasm-threads/README.md) below has now completed those actual browser observations with the unmodified kernel. It remains a distinct raw Rust/JS capability experiment.

The relevant addon Web recipes omit Rapier `parallel` in **both** [0.35.2](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/.github/workflows/web_builds.yml) and [0.36.1](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/web_builds.yml). The threaded variant's atomics/pthreads flags establish host compatibility; they do not create Rapier solver workers. Navigator hardware concurrency, total Worker count and Godot's threads feature are insufficient evidence of solver parallelism.

## Actual worker-backed browser experiment

[Run 46565889638](https://github.com/techrote/cybersand/actions/runs/46565889638) completed all five cases at source `1dc8c449fdd8842bbc40a5545bae8a57db5e02f1`. The [retained result](../../../research/rapier-backend-forensics-001/wasm-threads/hosted/results.json), [source provenance](../../../research/rapier-backend-forensics-001/wasm-threads/hosted/provenance.json) and [independent artifact review](../../../research/rapier-backend-forensics-001/wasm-threads/hosted/review.json) preserve exact identities. The review passed 51 checks over the archive, published Git source blobs, generated assets, original browser observations, trace documents, worker identities and cross-case controls. Artifact `15448655250` has archive SHA-256 `bc3bcc64efa12af0cee369a601b211dbc2623973339c7df09af18e2e1ea64a3f`.

The actual browser was **Chromium 141.0.7390.37**, installed through Playwright 1.56.0 on hosted Linux. The build used `nightly-2026-11-25`: Rust 1.102.0-nightly, compiler commit `739adecd444342128b4ef32cbbd8352856cb1651`, LLVM 23.1.6. Its explicit profile was opt-level 2, no LTO, 16 codegen units and abort panics. The adapter was [wasm-bindgen-rayon at `4eea1fa`](https://github.com/RReverser/wasm-bindgen-rayon/tree/4eea1fa55a965ad516ef9f9e9449704c7eac91c5), with wasm-bindgen/CLI 0.2.130, shared memory, atomics, bulk memory and a rebuilt standard library. The [lock comparison](../../../research/rapier-backend-forensics-001/wasm-threads/graph-delta.json) confirms identical source/checksum identities for all 73 shared package versions; the adapter adds dependencies and features. This is a different build from the stable-compiler native/Node matrix.

Each isolated case created a fresh browser context, a coordinator Worker and an upstream Rayon worker pool. A broadcast recorded distinct JavaScript worker realms and logical Rayon indices. That bootstrap observation is separate from the physics measurement: a 2,048-body/4,096-collider diagnostic counted contact-filter callbacks during ten real Rapier steps.

| Case | Requested pool size | Actual narrowphase callbacks by worker index | Owner callbacks | Observation |
| --- | ---: | --- | ---: | --- |
| Isolated, repeat 1 | 1 | `[20480]` | 0 | One actual worker executed all observed contact filters |
| Isolated, repeat 2 | 1 | `[20480]` | 0 | Same finite result in a fresh context |
| Isolated, repeat 1 | 4 | `[4032, 5312, 4608, 6528]` | 0 | All four actual workers participated in Rapier narrowphase |
| Isolated, repeat 2 | 4 | `[6656, 3712, 4480, 5632]` | 0 | All four participated again; work distribution varied |
| Plain hosting | 4 requested | No physics observation admitted | — | Explicit shared-memory transfer refusal during pool initialization |

The hook returns the same dynamic-pair decision and does not edit contacts. Upstream [contact recycling](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/pair_update.rs) is disabled whenever active hooks are present, so both large diagnostic worlds explicitly disable recycling to hold that path constant. Hooked and unhooked per-tick digests match in every case, and all eight large-world traces match across one/four workers and both repeats; final digest `38a4fdb25de8f5f4`. The original 128-body control retains its original recycling setting. Its four browser trace documents exactly match the native and corrected Node trace SHA-256 `1f22ee84…`. These are **four additional browser control traces**, separate from the 22 native/Node traces above.

The missing-isolation control identifies a precise failure boundary. With no COOP/COEP headers, `crossOriginIsolated` was false and the `SharedArrayBuffer` constructor was hidden. The module nevertheless instantiated. During `initThreadPool`, the browser rejected `Worker.postMessage` with `DataCloneError` because transferring a SharedArrayBuffer requires `self.crossOriginIsolated`. This was an immediate reported refusal, not a timeout or a failure to compile Wasm. The first runner's `shared_memory=false` field in this plain-hosting case is an inconclusive `instanceof` check because that constructor is unavailable; it does not establish unshared memory. The retained generated wrapper explicitly requests `shared:true`, and the browser's error identifies the rejected transfer.

The processed worker module was 3,115,447 bytes, 768,545 bytes gzipped. Its fixture, adapter, serializer, toolchain and profile differ from the plain-module matrix, so their size difference is not a measured cost of threading alone. Final shared linear memory was 11,796,480 bytes in one-worker cases and 18,546,688 bytes in four-worker cases, including this diagnostic, stacks, retained capacity and instrumentation. These values are not a standalone Rapier heap budget or browser RSS.

This experiment establishes actual worker-backed **narrowphase callback participation**. It does not count solver workers, prove simultaneous execution of all callbacks, or measure a speedup. Four fresh pool contexts and three successive worlds in each isolated context exercised bounded startup plus world creation and destruction. They do not establish a long-lived pool teardown/reinitialization contract, application scheduler liveness, browser snapshot correctness, all-browser support, or the Godot Emscripten ABI. The chosen CyberSand Web recipe and ownership architecture remain unchanged. No additional build is needed to support this bounded capability claim.

## SIMD and determinism

Both inspected Rapier versions already use the four-lane `wide` path; this is not a new 0.36-only optimization. [Parry's SIMD aliases](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/lib.rs) select four lanes by default and eight with `simd8`. The [wide implementation](https://github.com/Lokathor/wide/blob/a0519073776eb89579b8e12c6c7689df13f93c53/src/f32x4_.rs) selects SSE, Wasm SIMD128, ARM NEON or scalar arrays according to target features. Lack of SIMD instructions does not remove contacts, joints or CCD.

`simd8` changes the grouping width and is explicitly incompatible with enhanced determinism; both Rapier and Parry contain a compile-time guard. It must not be silently enabled on an AVX-capable owner machine as if it were merely a free throughput option within the same deterministic profile.

[Parry's enhanced-determinism feature](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/crates/parry2d/Cargo.toml) enables deterministic math and scalar glam operations; [ordered map selection](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/utils/hashmap.rs) and Rapier's [signed-zero normalization](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/utils/mod.rs) address additional platform differences. The feature composes with ordinary four-lane SIMD and parallelism. Godot Rapier **[0.35.2 already enables it](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/Cargo.toml)**, as does 0.36.1; migration does not newly acquire it.

Application construction order, timesteps, callbacks, input computations, compiler settings and dependency graph remain part of the reproducibility conditions. Same-version/profile trace agreement does not authorize cross-version opaque snapshot interchange or prove CyberSand's coupled replay is deterministic.

The wrapper also contains explicit math guards. Its [`src/types.rs`](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/types.rs) is the identical Git blob `28f520c1d78f5c7cdd9066218db9665ad1496786` in addon 0.35.2 and 0.36.1. The 2D rotation conversion and transform update use the complex rotation components and deterministic square roots instead of a platform atan2/trigonometric round trip. Migration does not newly acquire these guards either. They do not cover arbitrary calculations elsewhere in the host application.

The synthesis owner's [retained coupled-platform review](https://github.com/techrote/cybersand/blob/98e8bd06eca11b4ef47d6bad99cc9492c37f1d15/docs/research/rapier-renaissance-synthesis-001/evidence/persistence-hosted-deb53-cross-platform.json), covering source `deb53e5`, reports six differing rest/control/capture traces among 32 Windows/Linux comparisons; 26 match. The differing arms retain equal sleep flags, with maximum x/y differences of approximately 0.020523/0.005615 pixels. Capture neutrality passes separately within each platform. This is inherited coupled-simulation evidence, not a fresh raw-core result or an isolated diagnosis of Rapier. The [review record](../../../research/rapier-backend-forensics-001/platform-capability/inherited-synthesis-cross-os.json) preserves the exact source and scope. The fresh exact-lock raw-core comparison now narrows the dependency claim: this finite isolated specimen agrees across both native targets. It neither erases the coupled differences nor identifies their cause. A different coupled fixture, addon/core version, host input path and scheduling context prevent a causal attribution from these two reports alone.

## Allocation, footprint and deployment

Rapier's [pipeline](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/mod.rs) retains work buffers to reuse capacity. This is useful reuse, not a global allocation-free guarantee. The measured late-tick counts above are counterexamples for this exact warm specimen even though 125 bodies slept. Allocation counts are diagnostic observations under the instrumented allocator; they are not timing benchmarks, RSS, or proof of leaks.

Rust's [System allocator contract](https://doc.rust-lang.org/std/alloc/struct.System.html) differs by host, and the [unknown-unknown Wasm target](https://doc.rust-lang.org/rustc/platform-support/wasm32-unknown-unknown.html) uses a linear-memory allocator. Freeing a world and releasing its logical allocations does not imply a browser's Wasm memory buffer shrinks. Neither the fixture's native requested-byte count nor a module's linear-memory page count measures whole CyberSand memory. Keep terrain/contact capacity and allocation timing in application budgets.

The initial release fixture executable receipts were 2,314,800 bytes for sequential and 2,898,344 bytes for parallel. The hosted extension added bounded trace storage and exports; its actual artifact sizes are:

| Instrumented hosted artifact | Bytes | Gzip level 9 bytes |
| --- | ---: | ---: |
| Linux sequential | 2,315,936 | 1,008,304 |
| Linux parallel | 2,899,560 | 1,174,407 |
| Windows sequential | 1,672,192 | 836,185 |
| Windows parallel | 2,014,720 | 961,621 |
| Plain raw Wasm | 1,667,012 | 575,927 |
| SIMD128 raw Wasm | 1,646,491 | 566,666 |
| Parallel-enabled raw Wasm, without a worker adapter | 2,160,079 | 675,865 |

The [hosted result files](../../../research/rapier-backend-forensics-001/platform-capability/hosted/linux-results.json) preserve per-artifact hashes and build commands. These are complete instrumented fixture binaries/modules, not the size of Rapier alone, Godot addons or production exports. Different executable formats and retained code make cross-target size differences descriptive, not performance rankings.

Plain and SIMD128 Wasm each made 2,972 allocation calls and 609 reallocations during the complete specimen, including 257 allocations in its last 64 ticks. Their requested live byte total returned to zero after dropping the world, while linear memory grew from 21 to 33 pages on the first run and stayed at 33 on the second. The parallel-enabled fallback made 613 late-tick allocations, retained 6,120 requested live bytes after drop, and grew from 22 to 34 pages before remaining there. Global Rayon state is a plausible source of retained allocations, but this experiment does not attribute every byte or diagnose a leak. The stable second-run page count directly demonstrates retained linear-memory capacity despite dropping and reconstructing the world.

The [Windows addon configuration](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.cargo/config.toml) statically links the CRT to avoid a redistributable dependency at load time. The [Linux build](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/linux_builds.yml) targets a glibc 2.28 floor through cargo-zigbuild. A cross-target Rust check proves neither DLL loading nor that glibc floor.

Godot Web uses `wasm32-unknown-emscripten`, not the raw target used in this fixture. Its side-module flags, exception convention, shared-memory profile, Godot API generation and template lineage matter independently of kernel semantics. Profiling is another explicit build choice: [Rapier timers](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/counters/timer.rs) require `profiler` and a usable host clock. Zero stage times without that feature are not proof that stages cost nothing.

## Inherited actual Godot/Web evidence

[R03's frozen capability matrix](https://github.com/techrote/cybersand/blob/ac8cd18ce40d0a55d238e76f3324a5166b0066e5/docs/research/rapier-renaissance-r03/capability-matrix.json) records stronger integration evidence than a raw module can provide. This mission read that report and checked the following run statuses directly; it did not rerun or re-label their artifacts.

| Run | Reported experiment | Status independently checked here |
| --- | --- | --- |
| [46443518791](https://github.com/techrote/cybersand/actions/runs/46443518791) | Locked 0.36.1 threaded/non-threaded Web export/editor builds with Godot 4.7 and Emscripten 4.0.20 | Completed / success |
| [46443146217](https://github.com/techrote/cybersand/actions/runs/46443146217) | Candidate-only side-module substitution in frozen evaluator; Linux Chromium and Windows headed Firefox | Completed / success |
| [46441341895](https://github.com/techrote/cybersand/actions/runs/46441341895) | Windows/Linux native export/editor builds | Completed / success |
| [46442184863](https://github.com/techrote/cybersand/actions/runs/46442184863) | Accepted-vs-candidate Linux RID comparison | Completed / success |

The reported browser matrix includes compatibility passes with isolated and plain hosting, threaded passes with isolation, and expected refusal without isolation. The 32 observed Workers in its threaded Firefox case do not mean 32 Rapier workers. Its native comparison records zero numerical delta across 61 samples, exact repeats, 100 reset cycles and 36,000 ticks per runtime. Those bounded observations do not cover all compound-lifetime, destruction, scheduler or persistence cases. In particular, they do not replace #808's separate negative compound-removal evidence or owner's physical evaluation.

## Reproduce and consume

Install the fixture's recorded Rust toolchain and the `wasm32-unknown-unknown` and `x86_64-pc-windows-msvc` standard-library targets; provide Node and Python 3. Then run, with a work directory outside the repository:

```sh
python3 research/rapier-backend-forensics-001/platform-capability/run_matrix.py \
  --jobs 1 --work-dir /tmp/rapier-platform-repro \
  --output /tmp/rapier-platform-results.json
```

`--native-only` permits a Windows raw-kernel campaign; it omits WASM and the cross-target check. `--resume` keeps completed observations and retries unfinished profiles. `--only wasm_simd128_deterministic`, for example, limits a recovery run to one arm; the overall result remains incomplete until all required arms pass. `--low-memory` changes the recorded compiler profile, including the Rapier-only override above, and its sizes must be compared only against that profile. Raw command output and binaries remain under the external work directory; the compact JSON contains command identity, outcomes and hashes. A successful summary requires the intended feature rejection reason, all required runtime records and matching finite trace checks. Resource failure is never treated as the expected negative control.

For synthesis, retain one source/lock/patch lineage with explicit target profiles; retain the selected repaired backend until migration evidence admits another. Web sequential execution is a supported capability, not a reason to invent different physics laws. Actual raw browser worker participation is now evidenced; using such machinery through Godot would still require its own ABI, progress and hosting qualification. Allocator budgets and coupled persistence remain application responsibilities; neither a feature flag nor a successful raw module removes them.
