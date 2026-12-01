---
title: Rapier backend forensics — platform capability and executable kernel profiles
status: Current
document-kind: research
scope: Source-backed Windows/Linux/Web capability boundaries and isolated raw Rapier probes; no production backend selection
canonical-for: [rapier-backend-forensics-platform-capability]
last-reviewed: 2026-12-01
related-documents: [version-api.md, kernel-parallelism.md, ../../decisions/ADR-009-rapier-2d-rigid-body-backend.md]
---

# Platform capability investigation

**Disposition: Research / Draft-HOLD.** The synthesis owner selected the repaired Godot Rapier 0.35.2 backend, one main-thread owner per space, and separate native/Rapier pools in [PR #825, inspected head 2266f547](https://github.com/techrote/cybersand/tree/2266f547aa4e299e34c94ff17c723428b4b3c691). This investigation supplies capability and migration evidence to that owner. It does not change CyberSand's selected libraries, feature defaults, bridge or production architecture.

**Finding:** the relevant Rapier kernels do not require different Windows, Linux and Web physics laws. The real platform differences are worker creation/progress, SIMD instruction availability, pointer-width and allocation behavior, host clocks, and deployment/ABI contracts. A threaded Godot Web export does not imply a parallel Rapier solver. Both upstream Web profiles omit Rapier's `parallel` feature, including the profile that uses pthreads.

## Evidence identities and limits

The [source record](../../../research/rapier-backend-forensics-001/platform-capability/source-evidence.json) pins upstream source, registry checksums, inspected R03 reports and independently checked Actions run identities. The [executable fixture](../../../research/rapier-backend-forensics-001/platform-capability/src/lib.rs), [runner](../../../research/rapier-backend-forensics-001/platform-capability/run_matrix.py), [Cargo lock](../../../research/rapier-backend-forensics-001/platform-capability/Cargo.lock) and [incremental results](../../../research/rapier-backend-forensics-001/platform-capability/results.json) describe this mission's experiment.

| Evidence | Exact identity | What it establishes |
| --- | --- | --- |
| Accepted CyberSand source | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` | Existing selected backend and owner contracts |
| Rapier source tag | 0.36.1, `3406750a38286a0d3c7d0f4be2f9d53153e81d90` | Inspected kernel implementation |
| Parry source tag | 0.31.1, `3383f51cbbe9af70565427e7a66c605e1557c1fc` | Geometry/SIMD/feature implementation |
| Godot Rapier candidate | 0.36.1, `7bd25b62de20078419f059e6a157df5ded350902` | Wrapper APIs and target build recipes |
| Raw fixture toolchain | Rust 1.100.1, LLVM 23.1.5; Node 24.22.3 | This experiment's compiler/runtime, not CyberSand's selected build lineage |
| Prior R03 report | PR #810, `ac8cd18ce40d0a55d238e76f3324a5166b0066e5` | Inherited candidate Godot/Emscripten/browser evidence, explicitly separate from fresh raw-kernel runs |

Published Rapier 0.36.1 carries a different `.cargo_vcs_info` commit (`475caa3f…`) and `dirty: true`. The version/API lane compared all 239 published `src` files against the release tag and found no differing or missing files. Preserve the crate archive checksum and this audit; do not equate a package version string with Git identity. The fixture's resolved dependency graph is its own locked research graph, not the selected addon's full Cargo graph.

## Capability matrix

| Capability | Windows x64 / Linux raw kernel | Raw `wasm32-unknown-unknown` | Godot Web compatibility | Godot Web threaded |
| --- | --- | --- | --- | --- |
| Rigid bodies, contacts, joints, CCD, sleeping, queries | Common kernel | Common kernel; no intrinsic need for OS threads | Same Rapier source family | Same Rapier source family |
| Sequential step | Available without `parallel` | Available without `parallel` | Upstream solver profile | Upstream solver profile |
| Rayon worker creation | OS threads when `parallel` is enabled | Requires a separately configured worker adapter for real parallelism | Not enabled by upstream recipe | Not enabled by upstream recipe |
| Godot/host threading | Separate from solver workers | Not a Godot module | No pthreads / shared-memory profile | pthreads / shared-memory profile |
| SIMD | Four-lane solver, native instructions or fallback | Four-lane solver; `simd128` is a target feature | Depends on compiled target flags and loaded module | Depends on compiled target flags and loaded module |
| Serialization | Optional `serde-serialize` | Same feature is exposed; raw target serialization build is not qualified here | Enabled in addon recipe | Enabled in addon recipe |
| Enhanced determinism | Explicit core feature; forced by relevant addon versions | Same core feature | Forced by relevant addon versions | Forced by relevant addon versions |
| SharedArrayBuffer / isolation | Not a native OS requirement | Depends on an actual shared-memory adapter | R03 exact package passed without isolation | R03 exact package required isolation |

The matrix's source basis is [Rapier's features](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/crates/rapier2d/Cargo.toml), [Parry's feature and SIMD definitions](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/lib.rs), the [addon Web workflow](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/web_builds.yml) and its [build action](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/actions/build/action.yml). No row claims that compiling a target proves a full CyberSand export works.

Raw Rapier soft-body code in 0.36 is another common kernel capability. It does not follow that the Godot adapter exposes it. R03 records an invalid-returning Godot soft-body entry point; wrapper admission and product authoring remain distinct work.

## Fresh finite experiment

The fixture creates 128 dynamic bodies in 16 columns above one floor, alternating balls and boxes. Inputs use fixed insertion order, dyadic offsets/velocities, gravity -9.8125 and a fixed 1/64-second step. It advances 768 steps, hashes position/rotation/velocity bits and sleeping state after every step, and performs one ray query per step. It observes finite values and counts allocation calls through a wrapper around Rust's System allocator. Its exported functions return values only; it introduces no CyberSand adapter.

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

The runner attempts a non-parallel raw module, a `simd128` module and a parallel-enabled raw module, each instantiated directly in Node. It inspects module imports, declared target features, memory sharing, repeated digest, pool admission and ambient Rayon pool size. Windows `cargo check` is a separate compilation-only arm. The deliberately incompatible `simd8` + enhanced-determinism build reached Parry's intended compile-time guard and failed with its explicit determinism diagnostic (exit 101; retained output SHA-256 `4ed907c1b713ae531852475dd0597b0b55ea4a4c0c003eb8e0fd9e0049c5463e`). This is an observed feature rejection, distinct from incomplete compiler invocations.

## Parallelism and actual Web limits

Rayon-core 1.13.0's [fallback contract and implementation](https://github.com/rayon-rs/rayon/blob/7af20d7692d5decbcb4adcaa079cd607e3e50814/rayon-core/src/lib.rs) distinguish two cases. Its implicit global pool can fall back to the current thread when OS thread creation returns Unsupported. Explicit pool builders return the error. A sequential fallback does not autonomously progress arbitrary asynchronous `spawn` work. This matters when reviewing nested scheduling, even if parallel iterators appear to work.

Rapier's [step scheduling](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/solve.rs) checks the available Rayon worker count: one worker uses the inline deferred BVH path and the same staged solver with one worker. Removing `parallel` removes Rayon from the active kernel dependency path. Choosing one thread with `parallel` still retains Rayon APIs and its scheduling environment. The kernel lane owns the deeper unrelated-work and deferred-join analysis.

For actual multi-worker browser execution, worker startup, shared memory, atomics and compatible synchronization must be supplied by a host integration. [wasm-bindgen-rayon](https://github.com/RReverser/wasm-bindgen-rayon) is one adapter route for raw Rust/JS; it is not the Godot Emscripten ABI. Godot's side-module build requires its own target, features, rebuilt standard library and matching dynamic-link host. Emscripten documents that [threaded deployment and main-thread blocking](https://emscripten.org/docs/porting/pthreads.html) have additional browser constraints. A real thread adapter would therefore be a new experiment, not an automatic consequence of turning on a Cargo feature.

The relevant addon Web recipes omit Rapier `parallel` in **both** [0.35.2](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/.github/workflows/web_builds.yml) and [0.36.1](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/web_builds.yml). The threaded variant's atomics/pthreads flags establish host compatibility; they do not create Rapier solver workers. Navigator hardware concurrency, total Worker count and Godot's threads feature are insufficient evidence of solver parallelism.

## SIMD and determinism

Both inspected Rapier versions already use the four-lane `wide` path; this is not a new 0.36-only optimization. [Parry's SIMD aliases](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/lib.rs) select four lanes by default and eight with `simd8`. The [wide implementation](https://github.com/Lokathor/wide/blob/a0519073776eb89579b8e12c6c7689df13f93c53/src/f32x4_.rs) selects SSE, Wasm SIMD128, ARM NEON or scalar arrays according to target features. Lack of SIMD instructions does not remove contacts, joints or CCD.

`simd8` changes the grouping width and is explicitly incompatible with enhanced determinism; both Rapier and Parry contain a compile-time guard. It must not be silently enabled on an AVX-capable owner machine as if it were merely a free throughput option within the same deterministic profile.

[Parry's enhanced-determinism feature](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/crates/parry2d/Cargo.toml) enables deterministic math and scalar glam operations; [ordered map selection](https://github.com/dimforge/parry/blob/3383f51cbbe9af70565427e7a66c605e1557c1fc/src/utils/hashmap.rs) and Rapier's [signed-zero normalization](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/utils/mod.rs) address additional platform differences. The feature composes with ordinary four-lane SIMD and parallelism. Godot Rapier **[0.35.2 already enables it](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/Cargo.toml)**, as does 0.36.1; migration does not newly acquire it.

Application construction order, timesteps, callbacks, input computations, compiler settings and dependency graph remain part of the reproducibility conditions. Same-version/profile trace agreement does not authorize cross-version opaque snapshot interchange or prove CyberSand's coupled replay is deterministic.

## Allocation, footprint and deployment

Rapier's [pipeline](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/mod.rs) retains work buffers to reuse capacity. This is useful reuse, not a global allocation-free guarantee. The measured late-tick counts above are counterexamples for this exact warm specimen even though 125 bodies slept. Allocation counts are diagnostic observations under the instrumented allocator; they are not timing benchmarks, RSS, or proof of leaks.

Rust's [System allocator contract](https://doc.rust-lang.org/std/alloc/struct.System.html) differs by host, and the [unknown-unknown Wasm target](https://doc.rust-lang.org/rustc/platform-support/wasm32-unknown-unknown.html) uses a linear-memory allocator. Freeing a world and releasing its logical allocations does not imply a browser's Wasm memory buffer shrinks. Neither the fixture's native requested-byte count nor a module's linear-memory page count measures whole CyberSand memory. Keep terrain/contact capacity and allocation timing in application budgets.

The initial release fixture executable receipts were 2,314,800 bytes for sequential and 2,898,344 bytes for parallel. These are this instrumented executable's sizes, including retained program code and toolchain choices. They are not Rapier addon size estimates. Final module sizes and gzip receipts, if built, are recorded per profile in the results file; build options must accompany comparisons.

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

For synthesis, retain one source/lock/patch lineage with explicit target profiles; retain the selected repaired backend until migration evidence admits another. Web sequential execution is a supported capability, not a reason to invent different physics laws. Future solver threads on Web require explicit progress, ABI and hosting experiments. Allocator budgets and coupled persistence remain application responsibilities; neither a feature flag nor a successful raw module removes them.
