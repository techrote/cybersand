---
title: Complete Godot Rapier 0.35.2 to 0.36.1 commit atlas
status: Current
document-kind: research
scope: Draft/HOLD source classification of all 33 commits; no production migration
canonical-for:
  - rapier-renaissance-001-addon-commit-atlas
last-reviewed: 2026-11-30
related-documents:
  - README.md
  - static-compound-lifecycle.md
---

# Complete addon commit atlas

The specified interval contains exactly 33 commits. Every row links the immutable
commit whose complete diff was inspected. Categories describe the actual change,
not just its title. Intermediate dependency branches and disabled paths must not
be mistaken for final 0.36.1 behavior. The raw inventory retains author/committer
dates, commit messages and per-file changes; this table records their implications.

| Order | Commit | Category | Source interpretation and boundary |
|---|---|---|---|
| 1 | [7e28a049](https://github.com/appsinacup/godot-rapier-physics/commit/7e28a04931db01a133d968515aa978a575705fa1) | Performance/configuration | Adds usable Rapier profiling and changes per-world pools to one process-wide shared pool. Profiling needs the profiler build feature; shared scheduling is not proof of a deferred-work fix. |
| 2 | [641585de](https://github.com/appsinacup/godot-rapier-physics/commit/641585de3467a898b99320b84b52afd1203e617d) | Documentation | README star-count maintenance; no physics capability change. |
| 3 | [85326f97](https://github.com/appsinacup/godot-rapier-physics/commit/85326f970ed5fdb2b09c332548fb1c56e490ab8b) | Collision semantics | Directional area layer/mask and exit handling; begins static compound seam suppression; query, body-motion and heightmap corrections. Several behaviors share one commit, so its title understates scope. |
| 4 | [4c84afb9](https://github.com/appsinacup/godot-rapier-physics/commit/4c84afb988fead7dbf8a4c709715a7cfd9a315e3) | Dependency staging | Temporarily disables compound ray feature mapping pending upstream Parry support; do not treat this intermediate state as the final release behavior. |
| 5 | [dc15d31c](https://github.com/appsinacup/godot-rapier-physics/commit/dc15d31c817f31365308d3720f7289342a4660c5) | Static geometry | Flattens nested compound parts, tracks original shape provenance and preserves standalone fallback for ineligible shapes; temporarily uses a Parry branch. |
| 6 | [d6f7a3fa](https://github.com/appsinacup/godot-rapier-physics/commit/d6f7a3faccc9c1adbc43ff197d38277084a0db93) | Version metadata | Updates the development version label; no independent solver feature. |
| 7 | [0cd266c5](https://github.com/appsinacup/godot-rapier-physics/commit/0cd266c5c323635e5e60280e8ae4cef2f4ef9a5a) | Documentation | README project showcase update; no runtime capability. |
| 8 | [d91e9ea4](https://github.com/appsinacup/godot-rapier-physics/commit/d91e9ea4e4f3b74320bf1aebb91795506975baf3) | Developer tooling | Removes an IDE reference to a nonexistent script; no physics behavior. |
| 9 | [faa72e15](https://github.com/appsinacup/godot-rapier-physics/commit/faa72e15b330cd2305e92eda3ed7024fdad92149) | Fluid regression | Adds a failing Fluid2D regression fixture; a test's presence does not prove the defect fixed at this intermediate commit. |
| 10 | [c5931364](https://github.com/appsinacup/godot-rapier-physics/commit/c593136428e5aa6c37d2141ed2f0db8ab50848fc) | Collision/fluid integration | Corrects layers, adds get_version, compound-fluid boundary registration and compound membership handling. Public version introspection is new; fluid simulation was already available. |
| 11 | [9d932eba](https://github.com/appsinacup/godot-rapier-physics/commit/9d932ebaef56c61010f6bde801c13ddceb290078) | Fluid rendering | Fixes the Fluid2D canvas-layer cutoff/render path; separate from the particle solver. |
| 12 | [c82969a7](https://github.com/appsinacup/godot-rapier-physics/commit/c82969a71fe10e139444de40651a50c621a65679) | Source maintenance | Rust lint/format cleanup, principally blank-line style; no claimed capability. |
| 13 | [eaf7163a](https://github.com/appsinacup/godot-rapier-physics/commit/eaf7163addc955e56d46b616e769aab58d4668e9) | Build tooling | Improves Windows/Cygwin script handling; source build support is distinct from a validated artifact. |
| 14 | [9b59cb59](https://github.com/appsinacup/godot-rapier-physics/commit/9b59cb598abfb1a4d8711ccb59fc9d52c1d91da1) | Fluid buffers | Adds fluid buffer-length regression coverage and changes remaining-times collection; do not infer a full fluid-lifecycle repair from the test title. |
| 15 | [8d014213](https://github.com/appsinacup/godot-rapier-physics/commit/8d014213cbaef96f1d0313a36d627cd2ce6d88ec) | Documentation | README maintenance; no physics capability. |
| 16 | [461abdeb](https://github.com/appsinacup/godot-rapier-physics/commit/461abdeb329e81a5eea95eff9ff4e308bf0dbe26) | Core dependency/API migration | Moves to Rapier0.36/Parry0.31, supplies an empty SoftBodySet, updates subshape query data and rigid contact-hook access, and removes the temporary Parry patch. This does not expose addon soft bodies. |
| 17 | [ea14c116](https://github.com/appsinacup/godot-rapier-physics/commit/ea14c11668ded37953610c1e48cbda135785a9c9) | Example/release | Fluid iteration example and 0.36.0 release point; an example is not a new solver. |
| 18 | [29ce4faf](https://github.com/appsinacup/godot-rapier-physics/commit/29ce4faf410a2026b49c875d107ff228f4e334f6) | Area lifecycle | Reference-counts overlapping shape pairs so an area's override survives until the last pair exits; removes overrides when leaving space; old JSON refcounts default to one. |
| 19 | [41791374](https://github.com/appsinacup/godot-rapier-physics/commit/4179137422a24c4318d1fcf7d0d71c954319fcdf) | Shape queries | Fixes Shape2D.collide with the same shared resource by immutable lookup; includes shared/distinct shape and motion controls. |
| 20 | [455e480c](https://github.com/appsinacup/godot-rapier-physics/commit/455e480cb98a49861b0b9383d554d8b63eaf3979) | Source maintenance | Query/math lint cleanup; do not claim a new numerical algorithm. |
| 21 | [4056ab9f](https://github.com/appsinacup/godot-rapier-physics/commit/4056ab9f5a41b26e545b1e70c882ace147eb8689) | Manual query refresh | Adds space_update_queries by synchronizing modified collider poses/AABBs without a physics step; scans colliders and saves/restores broad-phase state to avoid refresh timing changing trajectories. Binary serialized states change. |
| 22 | [1a0b6940](https://github.com/appsinacup/godot-rapier-physics/commit/1a0b6940250e3e6076c798c1c8364408ac39506b) | Artifact packaging | Separates editor libraries with register-docs from export libraries without it; build and test both selectors rather than assuming one artifact covers both. |
| 23 | [85fa652a](https://github.com/appsinacup/godot-rapier-physics/commit/85fa652af39bc69e0ff407f35f4de3f2d9f6f01d) | CI coverage | Adds serde-serialize checks to CI; coverage configuration is not a result for CyberSand. |
| 24 | [6e050530](https://github.com/appsinacup/godot-rapier-physics/commit/6e05053045873ce40ba2f55f6242866a16f5244f) | Body motion queries | Corrects transformed body AABBs and removes the internal fixed 32-candidate cap in favor of a vector of hits; broader completeness can change work/allocation. |
| 25 | [07fe274e](https://github.com/appsinacup/godot-rapier-physics/commit/07fe274edc6f39345d70f433f58cd8754fd6d920) | Force callbacks | Creates direct body state for force integration callbacks, passes user data, and dispatches before state synchronization; verify callback timing against consumers. |
| 26 | [b162df75](https://github.com/appsinacup/godot-rapier-physics/commit/b162df75b6db1afcb170119614f4f5d9a651a752) | Joint nodes | Refreshes custom joint state when body and IK-axis properties change at runtime; tests 2D/3D joint-node behavior. |
| 27 | [8c2b890e](https://github.com/appsinacup/godot-rapier-physics/commit/8c2b890eedf4d6e0d580340ccfdb3ed733a29d46) | Rest queries | Accepts rest_info contacts inside the prediction tolerance rather than only contact distance below the requested margin; impacts query interpretation. |
| 28 | [233192e4](https://github.com/appsinacup/godot-rapier-physics/commit/233192e4f46d018550c8abfdc179508997029231) | RID lifecycle | Queues off-thread free_rid calls in a mutex-protected vector and drains them during automatic/manual stepping. This is a narrow handoff, not general Godot thread safety. |
| 29 | [c15cdae4](https://github.com/appsinacup/godot-rapier-physics/commit/c15cdae411de93229ad2691c8792e1a434d6c34e) | Solver configuration | Adds cached solver worker-count setting and positive GODOT_RAPIER_NUM_THREADS override; zero selects automatic sizing; first initialization fixes the process-wide pool. |
| 30 | [c824e6ce](https://github.com/appsinacup/godot-rapier-physics/commit/c824e6ceef5b769f9659603415a7fe8538ebe0d9) | Release dependencies | Finalizes addon0.36.1 with Rapier0.36.1 and released Salva0.11 dependencies; inspect resolved Cargo.lock rather than version label alone. |
| 31 | [350cbf2a](https://github.com/appsinacup/godot-rapier-physics/commit/350cbf2a724d7476c71646d12ba506383c816047) | Fluid buffers/macOS build | Bounds fluid velocity/acceleration iteration by their own arrays and corrects macOS signing/lint paths. The word sign refers to code signing, not a physics arithmetic sign correction. |
| 32 | [c6c3bd67](https://github.com/appsinacup/godot-rapier-physics/commit/c6c3bd67baf77b0a4b2486e677b84b11ffe3e2ad) | macOS packaging | Adjusts signing order after separating editor payloads; platform packaging change. |
| 33 | [7bd25b62](https://github.com/appsinacup/godot-rapier-physics/commit/7bd25b62de20078419f059e6a157df5ded350902) | macOS packaging | Temporarily removes static archives from the framework during signing and restores them afterward; final candidate tag. |

## How to use the interval

The modern addon is not simply the old wrapper linked to a new solver. Static
compound representation, callbacks, area reference counts, query refresh, thread
configuration and editor/export selection all change independently. A migration
matrix must therefore cover the wrapper operations CyberSand uses as well as core
solver behavior. The confirmed static anchor-removal finding intersects current
terrain delta removal; see [the source-causality note](static-compound-lifecycle.md).

The core dependency commit allocates and passes an empty soft-body set. Neither
that field nor the inherited PhysicsServer3D method names provide functioning
Godot soft-body integration. Similarly, manual query refresh uses an addon-owned
AABB/pose synchronization path; it must not be equated with core
PhysicsWorld::detect_collisions or zero-duration stepping.

The 33-commit count is a change inventory, not a risk score. Documentation,
packaging, regression tests, API compatibility and simulation behavior have
separate evidence obligations. No claim that all commits improve CyberSand or
that all newly added tests passed on the owner platform follows from this atlas.
