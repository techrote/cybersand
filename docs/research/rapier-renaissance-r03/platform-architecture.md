---
title: RAPIER-RENAISSANCE-R03 cross-platform physics architecture research
document-kind: research
status: Draft
last-reviewed: 2026-11-30
scope: Research-only source audit, isolated WASM primitives, proposed runtime distribution and qualification contracts; not a selected dependency
---

# RAPIER-RENAISSANCE-R03 — interim research record

Disposition: **Draft/HOLD — partial research; no migration admission.** No accepted runtime, production configuration, CI workflow, upstream repository or sibling programme changed. Main baseline `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Concurrent WEB-RENAISSANCE read-only snapshot `995c9dd3755e42819a9c2fb4d46226bc813331a3`. Neither sibling branch's later head is implied. The original local R03 environment could not compile or navigate Chromium, so its primitive-only observations remain historical. Subsequent branch-only GitHub-hosted R03 campaigns did perform exact-source Godot Rapier 0.36.1 builds, structural WASM inspection, Linux Chromium execution, headed Windows Firefox execution, native Windows/Linux source builds, and a same-host accepted-versus-candidate Linux RID comparison. These are research qualifications of explicit artifacts and scratch substitutions, not production selection or owner acceptance.

## 1. Source reconciliation

- [Runtime lock](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/third_party/rapier2d.lock.json): official Godot Rapier v0.35.2 single 2D archive, selected x64 Windows/Linux overrides; all other architectures and both Web payloads retain official upstream release bytes. Web SHA-256 threaded b4020962f6ff6c5f2c07436a94cdbf7b5e2096a5fc5832e4ff5526378ce88528, compat 5ff6933670c1377c24dcbac30d67758a307165eacdcbd33b25bf01669577c4c2. Git tree contains LFS pointers, not binary payloads; byte verification NOT performed.
- [Desktop build lock](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/third_party/rapier-bvh-build.lock.json): addon commit 172c66f5a88bf1164c2b8cf2d775ed889edefd75; crate 0.35.1; exact patch, original/modified join and lock hashes; Rust 1.98.0; serde-serialize, parallel, register-docs, single-dim2, api-custom; release debug=1 and strip=none. [Windows](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/addons/godot-rapier2d/runtime-provenance.windows.json) 9,987,072 bytes, [Linux](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/addons/godot-rapier2d/runtime-provenance.linux.json) 117,275,416 bytes; both exact source and workflow, not equivalent binary size/RSS. Keep originals immutable. [Historical qualification](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-10-24-physical-actor-bvh-validation.md) records 450 Windows + 300 Linux candidate stress passes; preserve preceding failures, inconclusive samples and exact scope.
- [Main builder](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/tools/build_web.py): checks WASM magic and selected hash, uses profile-matched dynamic-linking templates; retains exported Rapier hash and notices; Emscripten 4.0.20. [Historical Web CI](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/.github/workflows/web-demo.yml) restores an older, ephemeral toolchain cache (4.0.11), inconsistent with current builder; source/rebuilt/native/packaged/browser evidence must remain distinct.
- [Current Web branch toolchain lock](https://github.com/techrote/cybersand/blob/995c9dd3755e42819a9c2fb4d46226bc813331a3/third_party/web-toolchain.lock.json) pins Godot 4.7 engine, all four dlink templates, emsdk 4.0.20, godot-cpp and SCons. [Builder](https://github.com/techrote/cybersand/blob/995c9dd3755e42819a9c2fb4d46226bc813331a3/tools/build_web.py) binds native inputs, template hashes and exported module bytes. Rapier still uses the original two hashes, not a source rebuild. Consume this architecture as a donor at a frozen revision later; do not modify its branch.

## 2. Upstream changes and actual feature separation

[Release v0.36.1](https://github.com/appsinacup/godot-rapier-physics/releases/tag/v0.36.1), 2026-11-20. [Old lock](https://github.com/appsinacup/godot-rapier-physics/blob/v0.35.2/Cargo.lock), [new lock](https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/Cargo.lock): Rapier 0.35.1 -> 0.36.1, Parry 0.30.2 -> 0.31.1, Salva 0.10.0 -> 0.11.0; godot 0.5.5, Rayon 1.12.0 and rayon-core 1.13.0 unchanged. Latest gdext v0.5.6 is not resolved here. [New features](https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/Cargo.toml) enable enhanced-determinism; profiling now enables actual Rapier profiler. Do not infer application-level trajectory identity or snapshot compatibility from that feature.

[Old Web workflow](https://github.com/appsinacup/godot-rapier-physics/blob/v0.35.2/.github/workflows/web_builds.yml) and [new Web workflow](https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/.github/workflows/web_builds.yml) both omit **parallel** from the features for BOTH Web variants. Their Emscripten is 3.1.74, nightly-2025-12-12, -Zbuild-std. The threaded profile uses experimental-wasm, atomics and pthreads; [nothreads config](https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/.cargo/config.nothreads.toml) omits pthreads and atomics and adds experimental-wasm-nothreads. These are recipe observations, not binary inspection. Distinguish Godot engine workers, cellular workers, Rust FFI threading, Rapier/Rayon solver parallelism. The new [num_threads setting](https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/src/servers/rapier_project_settings.rs#L499-L511) is compiled only with parallel, read once; not a live tuning slider. A non-parallel Web build does not execute the parallel deferred-BVH join path. Keep the same audited patch lineage but prove applicability with feature tree/source/tests before asserting equivalence. A parallel Web candidate is a new experiment, not required for Web migration.

[Separate editor/export build action](https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/.github/actions/build/action.yml) adds register-docs only to editor builds; [descriptor](https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/bin2d/addons/godot-rapier2d/godot-rapier2d.gdextension) prioritizes editor.debug variants before generic debug and release. Both use release optimization. Preserve correct selector order and prove which library actually loads in editor, stand-alone game, debug export, release export. Official combined 2D archive grows 48,701,845 -> 111,471,098 bytes; static 2D archive 1,289,319,344 bytes. Do not vendor whole archives or imply app size. Static linkage is optional research requiring custom engine/module integration and new qualification, not the recommended default.

## 3. ABI and reliability

[Godot-Rust Web book](https://godot-rust.github.io/book/toolchain/export-web.html): experimental support, wasm32-unknown-emscripten, rebuild std and api-custom, side module linking, exception conventions. [Godot Web compile docs](https://docs.godotengine.org/en/latest/engine_details/development/compiling/compiling_for_web.html): GDExtension needs dlink template. [Emscripten dynamic-linking docs](https://emscripten.org/docs/compiling/Dynamic-Linking.html): main module supplies system libraries; side module unresolved calls may fail only when exercised; threaded dynamic linkage experimental. [Pthreads](https://emscripten.org/docs/porting/pthreads): worker startup/pool and main browser thread blocking differ from native POSIX semantics. [Rayon fallback](https://github.com/rayon-rs/rayon/blob/main/rayon-core/src/lib.rs): sequential fallback does not provide asynchronous progress. Never infer actual solver worker count from navigator.hardwareConcurrency or OS.has_feature("threads"). Keep Godot/Rapier calls on the existing designated ownership boundary. For new builds use actual template-matched toolchain as primary candidate, upstream 3.1.74 as controlled comparison; do not assume cross-version side-module compatibility or failure without execution. Retain Emscripten build IDs, flags incl. SIDE_MODULE, exception convention, atomics and feature list; inspect imports, exports, target_features, dylink metadata, required system symbols and entry point. Instantiate two extensions together to catch symbol/table/memory collisions.

Cross-origin isolation required for threaded shared-memory profile. Godot documentation also cautions about isolation for extensions, but actual [Web donor static-host report](https://github.com/techrote/cybersand/blob/995c9dd3755e42819a9c2fb4d46226bc813331a3/docs/audits/2026-11-30-web-renaissance/browser-static-host.md) records an exact intermediate Chromium compatibility export (17/17 ordinary checks) without COOP/COEP/CORP and threaded expected refusal (2 checks, zero workers). Do not universally claim nonthreaded requires isolation; test exact package and browser. Secure context, MIME, persistence and hosting are separate gates.

## 4. Evidence and minimal probes

New R03 [freestanding witness](../../../tools/research/rapier-r03/wasm_primitives.mjs) runs with Node 22 and clang/wasm-ld; see results adjacent to this report. Three freestanding builds and executions pass: scalar 421 bytes, SIMD 497 bytes, shared atomic 626 bytes. Fixed one-million-iteration integer recurrence yields 3229349563 for all. SIMD vector [12,13,14,15]; two Node workers perform 100,000 atomic increments each in a two-page shared memory: final 200000. These are not Emscripten/Rayon/Godot/browser physics tests. Single run timings are descriptive only. Initial Chromium 144.0.7559.96 navigation to local probe refused before any script executed: net::ERR_BLOCKED_BY_ADMINISTRATOR. No bypass. Git clone DNS failure; rustc, rustup, cargo, emcc, Godot and Firefox absent. Full source builds, extension loading, query, physics stepping, memory, initialization and long simulation remain NOT RUN here.

Existing exact-source apparatus: [preflight](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/tests/test_rapier_backend_preflight.gd) validates class/selection/version; [isolated RID test](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/web_capabilities.gd) 24 explicit steps, impulse, CCD, floor, active transforms and cleanup; [600-tick coupled test](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/web_rapier_probe.gd) step counts, one-pixel floor, contacts, pause/menu, save/restore and reset. The latter is application-dependent, so use separately. Headless Godot does not prove browser execution. [Historical evidence ledger](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/reference/validation-evidence.md) records Oct 25 common-Water actual compat77/threaded76 and open visual/manual gates.

[Web donor native runtime evidence](https://github.com/techrote/cybersand/blob/995c9dd3755e42819a9c2fb4d46226bc813331a3/docs/audits/2026-11-30-web-renaissance/native-runtime.md): actual Chromium 141 SwiftShader, isolated: 22/22 compat, 24/24 threaded, 28/28 residency each, isolated Rapier step/CCD and active transforms. 0 vs 33 observed JS workers (32 prewarm plus one); native cellular 24-tick Current/Wave physical-state parity across Linux and Web is NOT a Rapier trajectory proof. [Handover](https://github.com/techrote/cybersand/blob/995c9dd3755e42819a9c2fb4d46226bc813331a3/WEB-RENAISSANCE-001-HANDOVER.md) reports hosted Windows Firefox and Linux Chromium both profiles; intermediate source/artifact specific and owner acceptance pending. Do not conflate with 0.36.1.

### Minimal actual Godot probe recipe (not executed)
Stage a fresh scratch Godot project per candidate/target, no production edits. Copy selected add-on including actual materialized libraries, descriptor, license and notices; copy only web_capabilities.gd. Configure Godot 4.7 and physics/2d/physics_engine="Rapier2D", compatibility renderer; import to generate extension list; a single Node scene invokes CyberWebCapabilities.rapier_probe() after initialization, prints JSON and emits a DOM result in Web (no native cellular addon needed). On native run headless and normal debug; Web export with exact dlink template/thread flag, serve all files, test through both browsers and capture console/network/header/runtime results. Add query ray/shape intersection after known motion; compare pre-step/post-step update semantics incl. v0.36.1 space_update_queries; run 100 resets/free cycles then 3,600 and 36,000 fixed ticks with watchdog and recorded clock; report RID/body counts, raw floats and quantized semantic receipts, wall-time, allocated WASM pages and memory growth/peak RSS separately. Explicitly test wrong profile/absent extension/hash mismatch as refusal. This recipe is proposed, not a passing test.

## 5. Capability matrix (interim view; superseded by the final hosted evidence and machine-readable matrix below)

| Target | Solver | Engine/cellular workers | Provenance | Qualification |
| --- | --- | --- | --- | --- |
| Win x64 current | parallel + repair | desktop async cellular, main-thread Rapier | source-matched exact DLL | historical exact-artifact stress pass |
| Linux x64 current | parallel + repair | desktop async cellular, main-thread Rapier | source-matched exact SO | historical exact-artifact stress pass |
| Web compat current | sequential | no pthread, cellular 1 | official locked WASM | historical/donor browser scopes |
| Web threaded current | sequential | pthread + phased cellular pool | official locked WASM | historical/donor browser scopes |
| Web parallel experimental | unproven | pool and liveness to prove | none | NOT RUN, defer |
| v0.36.1 desktop candidate | parallel | desktop async cellular, main-thread Rapier | exact-source candidate artifacts | Win/Linux source build PASS; Linux bounded RID comparison PASS |
| v0.36.1 Web compat candidate | sequential | no pthread, cellular 1 | exact-source WASM candidate | Chromium + headed Windows Firefox isolated/plain-host PASS |
| v0.36.1 Web threaded candidate | sequential | pthread/shared-memory application profile | exact-source WASM candidate | Chromium + headed Windows Firefox isolated PASS; plain-host expected refusal PASS |
| Future ARM/mac/mobile | upstream target paths | platform-specific | no selected source builds | unqualified; defer |

Soft bodies: Rapier 0.36 adds soft-body support in the core engine, but Godot Rapier 0.36.1 does not currently expose a functional Godot soft-body backend: at exact candidate commit `7bd25b62...`, the 3D `soft_body_create()` implementation returns `Rid::Invalid`. Therefore soft bodies are a future wrapper/API programme, not a capability obtained merely by migrating CyberSand to 0.36.1. Cross-target memory, contact, persistence and scalar/parallel parity would require separate qualification.

## 6. Proposed distribution contract

Recommend a common pinned upstream commit + ordered, hashed patch series + resolved Cargo.lock, with explicit per-target profiles, not a separate Web fork. Three approaches: (A) retain official Web binaries and source-built desktop, low immediate cost but continuing provenance drift; (B) build four runtime targets from one source lineage, recommended moderate upfront investment and lower ongoing drift; (C) statically integrate into custom Godot engine, higher ABI/packaging ownership and maintenance, reserve only if evidenced dynamic-link blocker. Adopt B incrementally; no changes during research. Keep native desktop solver parallel and both Web solver sequential initially. Editor/export variants on desktop (and Web editor only if a supported usage exists), profiling opt-in, release symbols in separate immutable artifact where possible; stripping/relinking changes identity and needs new evidence. Build caches optional, locked toolchain source/hash reconstructible; no expired CI run as sole source.

A runtime ID must include addon commit/tree, crate and full resolved Cargo.lock SHA, patch IDs/order/base/post hashes, target triple, features and feature-tree digest, compiler versions/revisions, Godot engine/API dump/hash, emsdk + template hash, exception and shared memory modes, build/link flags, variant, binary SHA/size, license/SBOM and build receipt. Build identity is separate from selected artifact, app package and acceptance receipts. Embed/read back runtime capabilities where practical; otherwise bind actual library bytes via manifest and preflight. Mismatch must refuse with diagnostic, not silently choose GodotPhysics2D. Stage only necessary platform artifacts; preserve rollback bundle of exact prior desktop + Web selection and app compatibility metadata. Source reproducibility != bit reproducibility; record failed independent-directory rebuilds and actual hashes, no relabeling. Retain MIT add-on, Apache-2.0 crate notices, Salva/Parry/transitive notices and patch attribution. Do not publish upstream changes.

## 7. Sustainable CI admission and migration

PR fast gates: schema/lock/patch verification, target feature tree, selector tests (editor/debug/export/thread flags), LFS materialization/hash, native and Web link/import shape/ABI. On dependency change build Win/Linux parallel release/editor, Web sequential threaded and no-thread; use exact engine and matching templates. Control upstream stock vs patch on desktop; sequential control with/without patch on Web tests no behavioral effect, if patch still applies. Require actual native stepping and body queries, Web Chromium/Linux and Firefox/Windows isolated both profiles, plain compatibility and expected threaded refusal, browser loading + native addon coexistence, reset/long-run watchdog and memory measurements; extended Web parallel only if separately approved. Nightly/qualification long 36k ticks, many shapes/bodies, reset/cancel pool pressure, 1/2/4/auto solver profile on desktop, mixed workloads; run deterministic corpus in fixed insertion order and feature domains; use raw float and semantic tolerance comparisons, not native cellular hash as mechanical proof. Include snapshot version rejection and application reconstruction controls with R02; no ABI/save migration until R02 findings. Actual owner Windows/Firefox physical GPU, cold/warm startup, physical interaction and sustained stable stepping on selected candidate still pending. Measure browser frame interval, simulation tick rate, allocated memory capacity vs live bytes, artifact size and initialization independently. Maintain draft/HOLD until exact artifact passes; rollback requires matching application and save contract.

Open gates after the hosted R03 campaign: owner physical Windows/Firefox evaluation of exact candidate artifacts; Windows desktop runtime execution of the 0.36.1 candidate; broader mechanical corpus and adversarial parallel liveness with R01/001; persistence/snapshot migration with R02; profiling-overhead qualification; optional upstream-Emscripten comparison only if a future regression demands it; and any future Web `parallel` experiment as a separately admitted programme. The Emscripten 4.0.20 Web source-build/load question is closed positively by R03. No production migration permission.


## Hosted source-build continuation — 30 November 2026

[Run 46437112276](https://github.com/techrote/cybersand/actions/runs/46437112276), head `b73a36b7876813c4e022b7315ed187af5e6e04e0`: both profile jobs PASS. Upstream v0.36.1 source `7bd25b62de20078419f059e6a157df5ded350902`, Godot 4.7.stable.official.5b4e0cb0f, Rust nightly-2025-12-12 (f52090008), Emscripten 4.0.20 (6913738ec5371a88c4af5a80db0ab42bad3de681); no parallel Cargo feature. Export and editor side modules structurally passed (profile-correct imported memory shared flag, wasm32, dylink metadata and rapier_2d_init export). Actual log-reported artifact identities:

| Profile / variant | Bytes | SHA-256 |
| --- | ---: | --- |
| Compat export | 3275390 | 8457f5c15c82f6adb3e109605eb3c978b7f20deb590fca911c209876a9b42e25 |
| Compat editor | 3316989 | 04ea9b0247941aca22a93100c7ab3cd6a1c935037cc1be410e41398501c993bc |
| Threaded export | 3278173 | eaed0071a6067b3689e22c55f45507de3fe97e08b5c5509fee45d58cf087365b |
| Threaded editor | 3320946 | 1e4489e6ab685b65cec8d7b88de18f751feafed87019234a05c0b8f1c4554081 |

Artifact IDs 15387716695 (compat) and 15387517084 (threaded). This closes a compilation feasibility question, not runtime loading, behavior, or bit-reproducibility. The successful workflow did not enforce Cargo --locked and used some moving action refs; do not claim a complete immutable source-build contract.

[Run 46439101528](https://github.com/techrote/cybersand/actions/runs/46439101528), head `9afec76bdb7b7120f742c5f91ebf69e6c9ca1187`: both donor and candidate artifacts downloaded, but both browser jobs failed at the evaluator path assertion after extracting the outer Actions ZIP. No browser execution occurred. This is a transport/layout failure, not an ABI or physics failure. A subsequent commit `ca3bf4e0dda3cf5c0c8879ba64e9070c254c090a` added nested evaluator ZIP extraction. Its independent [run 46439668947](https://github.com/techrote/cybersand/actions/runs/46439668947) is not assumed passing. The substitution method retains the donor PCK/engine/native binaries; a scratch reseal is not a fully rebuilt application or a new production provenance receipt. In particular, Goblin HTML contains embedded original donor provenance; do not generalize ordinary index-route results to Goblin.

Documentation/provenance attempts [46435709830](https://github.com/techrote/cybersand/actions/runs/46435709830) and [46437127937](https://github.com/techrote/cybersand/actions/runs/46437127937) failed on explicit retrieval exclusion and matrix max-parallel respectively. Correct the policy inputs, not the validators. No acceptance status is changed. Prior failed runs retain their identities; fresh runs required.


## Actual browser candidate substitution — 30 November 2026

**Scoped PASS.** [Run 46439982966](https://github.com/techrote/cybersand/actions/runs/46439982966), workflow source `691dd60b3b6d87b4c7022a82107eec7c2710df22`; donor application `028f378c4bad681da10eee1bc22a1b1c4dfaa200`, candidate source build `b73a36b7876813c4e022b7315ed187af5e6e04e0`. Both jobs completed successfully. Original source and evaluator remain unmodified. This is a scratch substitution of the separately loaded WASM module, not source migration.

| Profile | Isolated ordinary browser checks | Plain-host control | Candidate export SHA-256 | Evidence artifact |
| --- | --- | --- | --- | --- |
| Compatibility | 22/22 pass | 22/22 pass without isolation headers | 8457f5c15c82f6adb3e109605eb3c978b7f20deb590fca911c209876a9b42e25 | [15389238114](https://github.com/techrote/cybersand/actions/runs/46439982966/artifacts/15389238114) |
| Threaded | 22/22 pass | 3/3 expected refusal checks | eaed0071a6067b3689e22c55f45507de3fe97e08b5c5509fee45d58cf087365b | [15388208733](https://github.com/techrote/cybersand/actions/runs/46439982966/artifacts/15388208733) |

Verified actual job-log report summaries and resealed Rapier SHA-256 equal to the original source-build logs. The source-pinned [native probe](https://github.com/techrote/cybersand/blob/028f378c4bad681da10eee1bc22a1b1c4dfaa200/godot/scripts/web_native_probe.gd#L152-L156) explicitly includes Rapier manual-step/CCD; the [browser harness](https://github.com/techrote/cybersand/blob/028f378c4bad681da10eee1bc22a1b1c4dfaa200/tools/web/browser_smoke.mjs#L265-L269) checks its terminal result. Thus the 22-check ordinary passes establish actual selected physics module loading and bounded stepping alongside the original native cellular side module, and ordinary Workbench startup, painting, authored-start download, malformed-import refusal, restore, close and reload. No browser exceptions or engine console errors were reported in these checks. This does NOT establish complete mechanical trajectory parity, persistence migration, editor variant execution, production source rebuild, Goblin provenance, browser-wide compatibility, Firefox or physical owner acceptance.

Preserved failure chronology: initial [46439101528](https://github.com/techrote/cybersand/actions/runs/46439101528) failed nested archive extraction; subsequent [46439668947](https://github.com/techrote/cybersand/actions/runs/46439668947) extracted correctly but redundant re-packaging attempted to create an existing hosting directory. Removing repackaging allowed in-place checksum verification and actual browser execution. Neither earlier failed run is relabelled.

## Independent native mechanical apparatus

Commit `5435ad9325a104a0a23b017d402e494dd21fee21` adds `tools/research/rapier-r03/native-probe` and the branch-only [native RID workflow](https://github.com/techrote/cybersand/actions/runs/46440517881). Accepted patched Linux binary is SHA-256 checked; candidate is built with locked source on the same host. The fixture requests 100 create/free cycles, two 3600-tick trajectories, 36000-tick endurance, active-transform batches, ray/shape queries, and static move visibility before/after explicit query update or stepping. It records samples, exact-repeat hashes, numerical differences and peak process RSS. The accepted baseline step initially failed; candidate build remained in progress when this checkpoint was recorded. Do not interpret failure without logs, or promote the apparatus to a validated fixture until the control succeeds. Desktop source-build campaign [46440777760](https://github.com/techrote/cybersand/actions/runs/46440777760) has separate Linux and Windows export/editor objectives. Its documentation run [46440787292](https://github.com/techrote/cybersand/actions/runs/46440787292) rejected matrix runner indirection; use literal GitHub-hosted jobs, preserve prior run and do not weaken provider policy.

**Research status:** decisive Web source-build + scoped browser interoperability feasibility established. Remaining: original v0.35.2 source-built Web control, exact repeat builds with immutable inputs, native source-built and RID results, queries/endurance, cross-target trajectories and persistence with R02, Firefox and owner evaluation. No accepted dependency replaced, no main merge, no runtime publication.


## Independent hosted repeat of the Web build

[Run 46439962212](https://github.com/techrote/cybersand/actions/runs/46439962212), head `a86af9a3baf1d691896a137f507074d409ef03fc`, completed both jobs successfully. The job-log SHA-256 and byte lengths exactly match all four first-run WASM outputs in the hosted source-build table: 2/2 compatibility and 2/2 threaded editor/export modules. This is a successful second observed hosted build under the same source recipe, not a general proof of byte reproducibility across paths, hosts or immutable future toolchains. Cargo --locked and immutable action/toolchain custody remain explicit improvements. No production artifact was selected.


## 8. Final hosted evidence and architectural conclusion

This section supersedes earlier interim **NOT RUN** wording where the later branch-only hosted campaigns executed the missing experiments. The durable machine-readable summary is [capability-matrix.json](./capability-matrix.json); the proposed identity contract is [provenance-contract.example.json](./provenance-contract.example.json).

### 8.1 Reproducible Web source builds on CyberSand's own toolchain

Final locked run [46443518791](https://github.com/techrote/cybersand/actions/runs/46443518791), workflow commit `49468a9aca75faacc287ed03c81ccba327d37555`, completed both Web profiles successfully using immutable action commits, `cargo --locked`, exact upstream Godot Rapier commit `7bd25b62de20078419f059e6a157df5ded350902`, Godot `4.7.stable.official.5b4e0cb0f`, Rust nightly-2025-12-12 and Emscripten 4.0.20. The locked run reproduced the earlier hosted candidate bytes exactly:

| Profile / variant | Bytes | SHA-256 |
| --- | ---: | --- |
| Compatibility export | 3,275,390 | `8457f5c15c82f6adb3e109605eb3c978b7f20deb590fca911c209876a9b42e25` |
| Compatibility editor | 3,316,989 | `04ea9b0247941aca22a93100c7ab3cd6a1c935037cc1be410e41398501c993bc` |
| Threaded export | 3,278,173 | `eaed0071a6067b3689e22c55f45507de3fe97e08b5c5509fee45d58cf087365b` |
| Threaded editor | 3,320,946 | `1e4489e6ab685b65cec8d7b88de18f751feafed87019234a05c0b8f1c4554081` |

Compatibility imports non-shared linear memory; threaded imports shared linear memory with a declared maximum. Both contain `dylink.0`, export `rapier_2d_init`, and contain no Rapier `parallel`/Rayon feature. Therefore upstream's Emscripten 3.1.74 release workflow is not an inherent compatibility requirement: the same 0.36.1 source lineage builds valid Web side modules with CyberSand's Emscripten 4.0.20.

### 8.2 Candidate-specific browser execution

Run [46443146217](https://github.com/techrote/cybersand/actions/runs/46443146217), commit `2dbb0388b6e7c627ee9105268e5a4b9c5c0292a8`, passed all four candidate jobs. Each used the exact frozen WEB-RENAISSANCE donor application `028f378c4bad681da10eee1bc22a1b1c4dfaa200`, replaced only the separately loaded Rapier side module with the R03 source-built 0.36.1 export, resealed and verified the scratch package, then executed the existing browser qualification harness.

- **Linux Chromium compatibility:** isolated core PASS and plain-host PASS.
- **Linux Chromium threaded:** isolated core PASS and expected plain-host isolation refusal PASS.
- **Windows headed Firefox compatibility:** 22/22 core checks PASS under isolation and 22/22 PASS on plain hosting; no JS workers were required.
- **Windows headed Firefox threaded:** 22/22 core checks PASS with `crossOriginIsolated=true`; 32 Workers were observed active with no worker errors. Plain hosting produced the expected pre-application refusal, 3/3 checks PASS, `SharedArrayBuffer=false`, application not started and zero Workers.

The Windows Firefox evidence artifacts are [compatibility 15389842675](https://github.com/techrote/cybersand/actions/runs/46443146217/artifacts/15389842675) and [threaded 15390322622](https://github.com/techrote/cybersand/actions/runs/46443146217/artifacts/15390322622). This establishes actual Godot 4.7 dynamic-link/runtime interoperability for the candidate in both browser profiles and both tested browser/OS combinations. It does **not** turn the scratch evaluator into a production package or substitute for owner physical acceptance.

### 8.3 Native source builds and bounded mechanical comparison

Run [46441341895](https://github.com/techrote/cybersand/actions/runs/46441341895) completed exact-source 0.36.1 export/editor builds for both Linux and Windows from the same upstream commit and locked dependency graph, with native `parallel` enabled. Evidence artifacts: [Linux 15391410012](https://github.com/techrote/cybersand/actions/runs/46441341895/artifacts/15391410012), [Windows 15390831591](https://github.com/techrote/cybersand/actions/runs/46441341895/artifacts/15390831591).

An initial native RID run [46440517881](https://github.com/techrote/cybersand/actions/runs/46440517881) is intentionally retained as a failed experiment: both accepted and candidate libraries loaded and registered Rapier2D, but unnecessary headless **editor** startup aborted while loading editor docks before the fixture ran. The repaired apparatus bypassed editor UI by using the portable extension registry and a fresh headless game process.

Repaired run [46442184863](https://github.com/techrote/cybersand/actions/runs/46442184863), artifact [15389592877](https://github.com/techrote/cybersand/actions/runs/46442184863/artifacts/15389592877), passed accepted and candidate controls. In this bounded fixture:

- 100 create/free/reset cycles passed for each runtime.
- Each runtime completed a 36,000-tick endurance sequence with finite state, active-transform batching, ray queries and shape queries.
- Two 3,600-tick repeats were exact within each runtime.
- Across 61 recorded samples, accepted patched 0.35.2 and candidate 0.36.1 had **zero recorded numerical difference** in position, basis, linear velocity or angular velocity, and zero sleeping-state mismatches; both produced trace SHA-256 `be25ec3ed6b93690df75713a876696ce0dc6ae25eb57f3198d35d9134e3e60da`.
- The bounded semantic difference intentionally observed is query refresh: 0.36.1 exposes `space_update_queries()`, allowing moved static/query state to be refreshed without a physics step; the accepted runtime lacks that method.

The timing and peak-RSS readings from this single hosted run are descriptive, not benchmarks. The exact trace result is strong migration evidence for this fixture, not proof that every CyberSand mechanical workload is bit-identical across versions or targets.

### 8.4 Source identity finding

The native Linux and Windows build receipts used the same pinned upstream commit and locked dependency graph but reported different raw checked-out `Cargo.toml`/`Cargo.lock` byte hashes. R03 therefore rejects raw host-working-tree text SHA as the primary cross-platform source identity. The contract uses Git commit/tree/blob identities first and, where a content digest outside Git is needed, requires an explicitly canonicalized representation. Artifact hashes remain raw-byte SHA-256.

## 9. Sustainable distribution decision

**Recommended architecture: one common physics source lineage with explicit per-target feature profiles and immutable artifact selection.** Do not maintain a Web fork merely to produce Web binaries, and do not force every target to use the same compile-time feature set.

Recommended profiles:

| Profile | Required feature policy | Parallelism policy |
| --- | --- | --- |
| Windows/Linux export | `serde-serialize,parallel,single-dim2,api-custom` | native Rapier parallel permitted; reliability patch applicability proven separately |
| Windows/Linux editor | export + `register-docs` | same as native export |
| Native profiling | native export + `profiling` | diagnostic-only artifact |
| Web compatibility | `serde-serialize,single-dim2,experimental-wasm-nothreads,api-custom` | **no Rapier parallel** |
| Web threaded | `serde-serialize,single-dim2,experimental-wasm,api-custom` | **no Rapier parallel**; engine/shared-memory threading remains a platform profile |
| Web profiling | corresponding Web profile + `profiling` | diagnostic-only and separately qualified |

The source seal must pin the Godot Rapier commit/tree, resolved Cargo lock, Rapier/Parry/Salva/godot-rust versions, ordered patch series with base/post hashes, exact Rust/Godot/Emscripten identities, Web dlink-template hashes, build flags and immutable CI action commits. The artifact seal binds descriptor, variant, features, feature-tree digest, binary SHA/size, capability declaration, license/SBOM receipt and evidence state.

Use lifecycle states **built → structurally validated → runtime-smoked → qualified → accepted**. Research candidates must never silently replace accepted runtimes. Rollback is an explicit immutable selected-runtime manifest pointing at the previous accepted bytes.

The desktop cooperative deferred-BVH reliability patch belongs to the common **source lineage**, but its applicability is feature-scoped: it is relevant to native `parallel` profiles and is not automatically inserted into either current Web profile. A future Web `parallel` experiment is a new architecture experiment, not a prerequisite for cross-platform convergence.

## 10. Migration implications and remaining owner gates

R03 supports proceeding to a methodical Rapier 0.36.1 migration programme, but does **not** authorize dependency replacement. Subsequent migration should:

1. Freeze the R03 source/provenance contract and exact accepted rollback manifest.
2. Reconcile R01/RENAISSANCE-001 reliability findings before choosing whether the native patch remains required on 0.36.1.
3. Reconcile R02 persistence findings before admitting any save/snapshot change. Rapier's versioned internal state and godot-rust serde are not a durable CyberSand application save contract.
4. Run the broader CyberSand mechanical corpus, not only R03's isolated fixture, with native solver thread counts 1/2/4/auto and long liveness/watchdog campaigns.
5. Keep Web Rapier sequential initially; qualify engine/cellular threading separately from solver parallelism.
6. Preserve editor/export separation and make profiling variants explicit non-production diagnostics.
7. Treat soft bodies as a later wrapper/API programme: Rapier core support in 0.36 does not make Godot Rapier 0.36.1 soft-body-capable.

**Owner-side Windows/Firefox gate still required:** execute an exact candidate package on the owner's physical Windows machine and Firefox, verify candidate hashes/build-info, exercise compatibility isolated and plain hosting, threaded isolated and expected non-isolated refusal, observe worker count and stability, perform sustained physics interaction/long stepping with memory observation, record cold/warm startup, and compare a canonical mechanical trajectory against the accepted Windows runtime and both Web profiles. CI-headed Windows Firefox is valuable platform evidence but is not a substitute for physical owner acceptance.

Additional unresolved gates: candidate native **Windows runtime** execution (R03 proved source build, not desktop Windows runtime behavior), broader determinism/trajectory corpus, R02 persistence migration, profiling overhead, and future platforms. No mainline merge, release publication, accepted-runtime replacement or upstream contribution is authorized by R03.
