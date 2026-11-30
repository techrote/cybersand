---
title: Platform builds, gdext and physics ownership boundaries
status: Current
document-kind: research
scope: Draft/HOLD source assessment of addon 0.36.1, gdext 0.5.5 and Godot 4.7
canonical-for:
  - rapier-renaissance-001-platforms
last-reviewed: 2026-11-30
related-documents:
  - README.md
  - direct-c-api.md
  - salva-fluid-boundary.md
---

# Platform builds and ownership boundaries

The compared addon lockfiles both resolve gdext to 0.5.5 and Rayon to 1.12.0
(rayon-core 1.13.0). The modernization interval is therefore not a gdext or Rayon
upgrade. The modern addon manifest offers Godot API selections through 4.7, and
its packaged `.gdextension` declares Godot 4.7 as its minimum. Source-build
flexibility and compatibility of a specific official binary are different claims.
[Dependency receipts](../../../audits/2026-11-30-rapier-renaissance-001/upstream/source-snapshot.json),
[addon manifest](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/Cargo.toml#L12-L57),
[packaged selection rules](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/bin2d/addons/godot-rapier2d/godot-rapier2d.gdextension).

## Source-defined release matrix

These entries describe the pinned workflow definitions, not proof that every job
succeeded for every release or that CyberSand has qualified those targets. All
listed workflows select f32; the commented-out f64 matrix entries are not shipped
support evidence. Both 2D and 3D are built. Editor and export variants are compiled
separately, with editor documentation registration added only to the former.

| Platform | Targets in workflow | Important build distinctions |
|---|---|---|
| Linux | x86_64, aarch64, armv7 hard-float, i686 GNU | `parallel` and serde; Zig 0.14.1/cargo-zigbuild target glibc 2.28; `readelf` checks both variants' symbol floor. |
| Windows | x86_64, i686, aarch64 MSVC | `parallel` and serde; static CRT target flags. ARM32 is explicitly not in the matrix. |
| macOS | x86_64 and aarch64 combined into universal dynamic library | `parallel` and serde; shared build action compiles both architectures despite the one-entry matrix; separate architecture static archives; signing after packaging. |
| iOS | aarch64 device and x86_64 simulator | `parallel` and serde; framework packaging and install-name adjustment. No arm64-simulator target is shown in this matrix. |
| Android | x86_64, armv7, aarch64, i686 | `parallel` and serde; NDK r23c, API-23 linkers, 16 KiB maximum-page-size linker flags. |
| Web | wasm32-unknown-emscripten, threaded and nonthreaded side-module variants | serde, experimental Wasm/lazy function tables, release-wasm size optimization; **no addon `parallel` feature**. |

Pinned definitions:
[Linux](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/linux_builds.yml),
[Windows](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/windows_builds.yml),
[macOS](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/macos_builds.yml),
[iOS](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/ios_builds.yml),
[Android](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/android_builds.yml),
[Web](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/web_builds.yml),
[common action](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/actions/build/action.yml#L50-L88),
[target linker configuration](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.cargo/config.toml).

The common build action defaults to `api-custom` using a Godot executable selected
by setup; platform workflows request Godot 4.7-stable. Its default Rust toolchain
file names `stable`, which is a moving toolchain selector. Several workflows
instead name nightly-2025-12-12. Source SHA and a workflow file therefore do not
alone reproduce a historical official binary: compiler identity, resolved lock,
API input, target flags, linker and final binary hash belong in a build receipt.
[Toolchain selector](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/rust-toolchain.toml),
[build inputs](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/actions/build/action.yml#L13-L31).

The research stock/patched pair deliberately uses an exact Rust 1.98 compiler and
pregenerated `api-4-7`; it is a source-controlled causal comparison, not an exact
rebuild of the official API-custom/glibc-floor artifact. Its build definition and
receipts state those differences. No production library is replaced by this
apparatus.
[Research build definition](../../../../tools/rapier_renaissance/upstream/addon-build-definition.json),
[build runner](../../../../tools/rapier_renaissance/upstream/build_addon_candidate.py).

## gdext configuration does not select an ownership model

At most one `api-*` feature may be selected. API-custom reads the chosen Godot
binary; API-custom-json uses explicitly supplied API data. Double precision also
requires a double-precision Godot engine, and exact gdext 0.5.5 rejects a
`double-precision` build without API-custom or API-custom-json. Merely choosing
Rapier's f64 package does not make a default f32 Godot binary ABI-compatible.
[gdext API configuration](https://github.com/godot-rust/gdext/blob/e7b3a4a7dc9678a5502dc8432c258c702ff89429/godot/src/lib.rs#L110-L130),
[precision guard](https://github.com/godot-rust/gdext/blob/e7b3a4a7dc9678a5502dc8432c258c702ff89429/godot/src/lib.rs#L229-L237).

`experimental-threads` adds synchronization for access to Rust user instances
through `Gd<T>` and disables some single-thread checks. Upstream still describes
its safety contract as unfinished. This feature does not synchronize every
application global, supply a physics command queue, or authorize arbitrary Godot
calls from native workers. The addon exposes it as an optional feature, while the
ordinary release workflows request Rapier `parallel` without requesting gdext
`experimental-threads`. The two switches must not be treated as synonyms.
[gdext threading feature](https://github.com/godot-rust/gdext/blob/e7b3a4a7dc9678a5502dc8432c258c702ff89429/godot/src/lib.rs#L151-L155),
[addon forwarding](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/Cargo.toml#L29-L32).

Lazy function tables trade startup work and memory for first-use/per-call work and
later availability checks. Exact gdext explicitly rejects combining them with
experimental threads. This matters for the addon's Wasm feature, which enables
lazy tables. Enabling both features is not an available shortcut to a threaded
Web physics backend.
[Lazy-table contract](https://github.com/godot-rust/gdext/blob/e7b3a4a7dc9678a5502dc8432c258c702ff89429/godot/src/lib.rs#L144-L149),
[compile-time guard](https://github.com/godot-rust/gdext/blob/e7b3a4a7dc9678a5502dc8432c258c702ff89429/godot-ffi/src/lib.rs#L41-L52).

The default development and release safeguard levels differ. Reducing safeguards
is not an ownership fix and is not selected by this research. Similarly, gdext's
serde support explicitly provides no stable serialized representation, including
across some nonbreaking version updates. A durable CyberSand save format must be
engine-defined even when convenient Godot/Rapier serialization is available.
[Safeguards and serde](https://github.com/godot-rust/gdext/blob/e7b3a4a7dc9678a5502dc8432c258c702ff89429/godot/src/lib.rs#L187-L206).

## Godot queue, addon state and Rapier workers

Godot's built-in 2D physics factory explicitly constructs a
`PhysicsServer2DWrapMT`, taking `physics/2d/run_on_separate_thread` into account.
That wrapper queues commands, creates a worker-pool pump task when requested,
pauses command processing during synchronization, and restricts direct-space
state access to the main thread. This describes the built-in factory and wrapper,
not an automatic guarantee for every extension.
[Built-in factory](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/modules/godot_physics_2d/register_types.cpp#L40-L49),
[queue and synchronization](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/physics_2d/physics_server_2d_wrap_mt.cpp#L44-L99),
[direct-space guard](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/physics_2d/physics_server_2d_wrap_mt.h#L114-L118).

At the exact inspected versions, the Godot server manager returns the chosen
factory's object directly, and the addon factory returns a newly allocated
`RapierPhysicsServer2D` without constructing that wrapper. The source chain
therefore does **not** establish that enabling the separate-thread project setting
moves this addon into Godot's built-in command queue. The addon's cached flag and
`doing_sync` access checks are real, but their comment should not substitute for
registration-path evidence. This source interpretation was independently cross-reviewed against the same
pins. Actual worker identity has not been measured here; no concurrent access
experiment is implied.
[Manager return](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/physics_2d/physics_server_2d.cpp#L995-L1005),
[addon factory](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_server_2d.rs#L15-L25),
[addon access predicate](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_server_impl.rs#L387-L410).

The addon physics singleton stores its world/maps in an `UnsafeCell` and exposes
mutable access under its own ownership assumptions. The modern off-thread RID
freeing change queues frees behind a mutex and drains them before a normal step.
That is a narrow lifecycle repair, not a lock around all physics state and not a
new permission to step/read/mutate a world from competing owners. Manual extra
methods, callbacks and direct state must respect the application's existing
exclusive phase boundary.
[State owner](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_singleton.rs#L20-L55),
[deferred frees](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_server_impl.rs#L2603-L2621),
[drain before step](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_server_impl.rs#L2703-L2708).

The addon creates one process-wide Rayon pool shared by its spaces, sized at first
use. Worker count is cached: positive `GODOT_RAPIER_NUM_THREADS` takes precedence,
then a positive project setting, otherwise detected performance/physical cores.
Fresh processes are needed to compare this setting reliably. The source motivation
is to avoid a pool per space when spaces are stepped sequentially; it does not
establish that simultaneously driving multiple spaces through the unsynchronized
addon singleton is supported. Salva is a separate stage outside the rigid pool's
`install`, as detailed in the fluid assessment.
[Shared pool](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L185-L204),
[cached worker count](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_project_settings.rs#L496-L517),
[Salva stage](salva-fluid-boundary.md).

The safe architecture conclusion is narrower than a broad "multithreaded physics"
label: maintain one explicit owner of mutable world state, run supported internal
solver parallelism within its step, and publish copied immutable state across the
native/Godot boundary. A direct C binding offers an explicit shared/exclusive world
borrow gate, but still requires this ownership and callback discipline. None of
these source findings relaxes CyberSand's rule that native workers do not call
Godot APIs or own live RIDs.
[Direct C ownership assessment](direct-c-api.md).

## Web is a distinct integration target

The Web workflow uses Emscripten 3.1.74, a pinned nightly, `-Zbuild-std`, a
side-module link and a size-oriented profile. The threaded target enables atomics,
bulk memory and pthread linkage; the nonthreaded configuration omits atomics and
pthread linkage. Both select immediate-abort panic behavior. Neither workflow
requests the addon's `parallel` feature, so the presence of a threaded Wasm module
is not evidence that this release runs the Rapier Rayon solver in parallel.
[Web build](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/web_builds.yml#L12-L60),
[threaded flags](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.cargo/config.toml#L15-L26),
[nonthreaded flags](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.cargo/config.nothreads.toml).

The gdext documentation contains older `wasm32-unknown-unknown` wording in its
feature explanation, but the effective compile guard rejects non-Emscripten Wasm
targets. The addon workflow agrees with that guard. A build plan should follow the
effective target and tested release apparatus, while recording the documentation
mismatch rather than repeating it as a supported alternative.
[gdext effective target restriction](https://github.com/godot-rust/gdext/blob/e7b3a4a7dc9678a5502dc8432c258c702ff89429/godot/src/lib.rs#L157-L174),
[compile guard](https://github.com/godot-rust/gdext/blob/e7b3a4a7dc9678a5502dc8432c258c702ff89429/godot/src/lib.rs#L239-L244).

CyberSand's Web capability script reports Web/native, threaded/compatibility mode,
native worker count and a Rapier availability probe as separate facts. This is
appropriate: OS thread support, extension loading, addon class/method availability,
backend selection and actual solver worker configuration are separate checks. A
native Linux result cannot stand in for browser export, startup, memory, exception
behavior, side-module linking or sustained browser performance.
[Accepted capability probe](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/web_capabilities.gd).

## Qualification boundaries

The upstream API compatibility workflow performs `cargo check` for Godot API
levels 4.4 through 4.7 in both dimensions. That is useful compile coverage; it is
not a runtime certificate for the packaged Godot-4.7-minimum library on every
older engine. Likewise, successful signing, static-archive packaging or a glibc
floor check establishes its particular packaging property, not numerical physics
correctness or project compatibility.
[API compile matrix](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/.github/workflows/compatibility_checks.yml#L11-L29).

Future evidence should keep separate identities for official release binaries,
research source builds, editor/export variants, f32/f64, parallel/serial,
Godot API input, target toolchain and host engine. Preserve actual command lines,
feature selections and library hashes with results. The owned source-build
workflow is a Draft/HOLD apparatus for that purpose; no target is promoted by the
existence of its configuration alone.

Independent source cross-review by the concurrency investigator confirmed the
Godot factory chain, the separate direct-state gate, the rigid/fluid pool boundary
and the absent f64 Salva parallel forwarding on 2026-11-30. This supports the
narrow source findings; it does not add runtime concurrency qualification.
