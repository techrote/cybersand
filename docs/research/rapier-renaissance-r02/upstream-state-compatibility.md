# CYBERSAND — RAPIER-RENAISSANCE-R02

## Physics state semantics, persistence, determinism and migration research

> **Runtime evidence addendum — 30 November 2026:** the earlier no-runtime limitation below is superseded by the source-bound Linux campaign in [runtime-evidence-linux-2026-11-30.md](runtime-evidence-linux-2026-11-30.md). Run `46441444800` at R02 source `d652e9c296d2358d4a6b458dca6b59ca28fd09b1` executed the selected patched Godot Rapier 0.35.2 runtime and an isolated source-built v0.36.1 candidate, same-build StateManager continuation, v0.36 worker-count arms and cross-version import attempts. Draft/HOLD remains; Windows and real CyberSand native/Water/ObjectShard combined continuation remain outstanding.

**Branch:** research/rapier-renaissance-r02-state-semantics  
**Intake main:** 2e8d81dd9510657e537e52a6e9e493e9576bf89c  
**Research date:** 30 November 2026  
**Disposition:** Research / Draft / HOLD  
**Production changes:** none  
**Dependency replacement:** none  
**Save-format changes:** none  
**Mainline merge authority:** none

---

## Executive conclusion

CyberSand does **not** currently have one mechanical save format and it does **not** durably serialize complete Rapier state.

It has several deliberately different persistence contracts:

1. **CYSD1 level saves** are authored/application reconstruction. They store the native material payload and a very small Physics Pit body projection: position, angle, linear velocity, angular velocity and sleeping. Rapier bodies are reconstructed. Solver contacts, broad-phase history, sleeping-island history, joint impulses and other internal state are not persisted.
2. **CYPS native physical state** is a versioned continuation format for the native cellular World. It preserves substantially more scheduler, Water, pressure/inertial/ballistic and tick state, but it is not a Rapier snapshot and does not contain host-side transient body masks or controller graphs.
3. **Persistent Areas** wrap CYPS with a separate authoring envelope and explicitly refuse a live transient rigid-body mask. Native continuation is authoritative; authoring identity and camera state are separate.
4. **Ordinary Shared Workbench Save/Restore** stores authored baseline and actor configuration, not the evolved mechanical session. A later load reconstructs fresh native/Rapier state.
5. **Physical actor saves** therefore reconstruct authored body/joint/material topology. Live momentum, grabbed state, contact manifolds, joint warm-start impulses and private controller state are not normal Workbench persistence.
6. **ObjectShard M4 candidate #797** similarly proves authored fresh-process reopen, not restoration of the former live pose/sleep state.
7. **Godot Rapier StateManager2D exists in the vendored plugin and serde is compiled in, but CyberSand does not use it as a durable save contract.** Its snapshot is version-sensitive and semantically incomplete in ways that matter to CyberSand.

The practical consequence is favorable: upgrading Rapier does **not** require preserving a historical opaque Rapier blob for existing CYSD1, CYPS or ordinary Workbench files. But the upgrade **does** change reconstructed mechanical continuation, and therefore invalidates any assumption that old and new backends should produce bitwise-equal trajectories.

The recommended migration policy is:

- keep authored and native CyberSand state as the durable authority;
- define an explicit versioned **Mechanical Continuation Contract** for evolved rigid/articulated state that CyberSand actually wants to survive a backend change;
- treat opaque Godot Rapier snapshots as an optional exact-runtime checkpoint capsule, never as the durable migration format;
- require exact-runtime compatibility for bitwise snapshot/replay claims;
- require numerical/mechanical acceptance, not cross-version bitwise equality, for a deliberate Rapier upgrade;
- capture source/runtime provenance and coupling-boundary identity with every deterministic result.

---

## 1. Research identity and evidence classes

This report distinguishes three evidence classes.

### 1.1 Executed historical evidence

These are results already retained in CyberSand history, especially the coupling-lockstep qualification and existing save/restore tests. This investigation recovered and reinterpreted them; it did not re-run them.

### 1.2 New static findings

These are source-level findings made against the exact intake commit and exact upstream tags:

- CyberSand main 2e8d81dd9510657e537e52a6e9e493e9576bf89c.
- Godot Rapier v0.35.2, underlying rapier2d 0.35.1.
- prospective Godot Rapier v0.36.1, underlying rapier2d 0.36.1.
- Rapier v0.35.1 and v0.36.1 source and changelog.
- current upstream issues and open fixes as of 30 November 2026.

### 1.3 New runtime experiments

**Executed on source-bound Linux GitHub Actions.** Run `46441444800` at R02 source `d652e9c296d2358d4a6b458dca6b59ca28fd09b1` exercised current patched Godot Rapier 0.35.2 and isolated source-built Godot Rapier 0.36.1. Detailed results, runtime hashes and limitations are in [runtime-evidence-linux-2026-11-30.md](runtime-evidence-linux-2026-11-30.md). This does not qualify Windows, Web, the full CyberSand native/Rapier host, Water or ObjectShard continuation.

No result in this document is presented as newly measured unless explicitly labelled historical executed evidence.

---

## 2. Physics state and ownership atlas

| State family | Current authority | Durable today? | Current durable representation | Reconstructed/derived state | Important omissions |
| --- | --- | --- | --- | --- | --- |
| Native material cells | CyberNativeCellWorld | yes | CYSD1 payload; CYPS continuation; Workbench authored baseline | render textures, colliders | host/Rapier internals |
| Native tick/scheduler state | native World | CYPS only | CYPS versioned physical state | worker scheduling workspaces | not in CYSD1 / ordinary Workbench |
| Native Water quantity/state | native World | solver-dependent | CYPS where admitted | presentation | Wave is explicitly refused by current physical-state path |
| Pressure/inertial/ballistic sidecars | native World | CYPS where admitted | CYPS extension state | working buffers | unsupported modes refuse instead of lying |
| Host transient rigid-body mask | generated from current rigid bodies | no persistent-area continuation | none | regenerated coupling input | Persistent Areas refuse capture while mask is live |
| Rapier rigid-body pose | Rapier PhysicsServer2D during play | narrowly | CYSD1 Physics Pit projection only | node transform presentation | most Workbench saves keep authored start, not live pose |
| Rapier linear/angular velocity | Rapier | narrowly | CYSD1 Physics Pit projection only | actor observations | normal Workbench save omits live momentum |
| Sleeping boolean | Rapier | narrowly | CYSD1 Physics Pit projection | Rapier activation/island state | sleep timer, previous pose and persistent-island history omitted |
| Collider geometry | authored scene / runtime subsystem | authored, subsystem-dependent | scene/catalog/authoring metadata | Rapier collider set/broad phase | runtime mutation needs explicit contract |
| Friction/restitution | authored physical material / bridge policy | indirectly | catalog/scene/current code | Rapier collider coefficients | CYSD1 body record does not carry coefficients |
| Joint topology | authored actor catalog/scene | yes as authoring | actor configuration/catalog | Rapier joint handles/solver graph | live impulses and solver caches omitted |
| Joint impulses/warm start | Rapier | no | none in CyberSand save contracts | transient solver state | backend-specific |
| Rapier broad phase | Rapier | no in CyberSand | optional Godot StateManager only | query pipeline/workspace | not a CyberSand durable contract |
| Rapier narrow/contact graph | Rapier | no in CyberSand | optional Godot StateManager only | some workspaces skipped | custom query dispatcher is skipped by serde |
| Rapier sleeping islands | Rapier | no in CyberSand | optional Godot StateManager only | some solve workspaces skipped | body sleeping flag alone is weaker |
| Rapier CCD internal state | Rapier | no in CyberSand | optional Godot StateManager PhysicsObjects | workspace/version-specific | not an application contract |
| Rapier soft bodies | none in current CyberSand | no | none | future | v0.36 introduces new snapshot state and compatibility break |
| Salva fluid particles | Godot Rapier fluids pipeline if used | no through StateManager | no | fluids pipeline recreated | distinct from CyberSand native Water |
| Player/controller private state | host | selective | CYSD1 metadata / authored actor config | grounded/contact state | not full deterministic replay |
| Workbench camera/authoring identity | Workbench host | yes | authoring envelope | live simulation | intentionally separate from CYPS |

### Ownership rule

For migration purposes, state should be classified as one of:

- **authoritative application state** — must have a versioned CyberSand meaning independent of a specific backend;
- **authoritative native-world continuation** — CYPS-owned state whose meaning is defined by the native World contract;
- **derived backend state** — may be regenerated from authoritative state;
- **transient solver state** — exists to make the current engine continue efficiently/exactly but should not automatically become durable product state.

That classification is more useful than asking whether a byte happens to be serializable.

---

## 3. CYSD1: authored level reconstruction, not replay

Principal references:

- docs/reference/level-saves-and-replay.md
- native/include/cybersand/demo_snapshot.hpp
- godot/scripts/demo_save_codec.gd
- godot/scripts/web_demo_controller.gd
- godot/scripts/web_rapier_probe.gd
- godot/native_extension/cyber_demo_bridge.hpp

### 3.1 Native payload

CYSD1 stores a fixed 1024 x 1024 cell payload with material/state/temperature data. Its purpose is a level/application save, not exact continuation of every native scheduler and host subsystem.

The bridge reconstructs a **candidate native World** from the payload and validates it before installing it. The live native World is therefore protected against a malformed replacement.

### 3.2 Physics Pit projection

The ordinary Physics Pit metadata records at most three bodies in the form:

[x, y, angle, vx, vy, angular_velocity, sleeping]

The load path reconstructs bodies, resets them, then reapplies velocity and sleeping state.

That record does not contain:

- rigid-body activation timer;
- previous pose used by Rapier sleeping eligibility;
- persistent island membership;
- broad-phase tree/pair history;
- narrow-phase contact manifolds;
- solver contact graph;
- contact warm-start impulses;
- joint impulses;
- CCD workspace;
- material coefficients;
- arbitrary runtime collider mutation;
- engine tick/internal counters.

### 3.3 Existing web probe demonstrates numerical reconstruction

The existing Web Rapier probe accepts small numerical error for body fields after round-trip because angle is saved as an angle and reconstructed as a transform basis. Cellular bytes are expected exactly; body transform/velocity components are compared numerically.

That is already the correct conceptual split:

- native material payload equality;
- mechanical reconstruction equivalence for a small rigid-body projection.

It should not be reinterpreted later as proof of Rapier-state replay.

---

## 4. CYPS: native physical continuation

Principal references:

- native/src/world_pressure.inc
- native/include/cybersand/persistent_area_continuation.hpp
- godot/native_extension/cyber_demo_bridge.hpp
- docs/architecture/pressure-flow-v1.md

### 4.1 What CYPS preserves

The current physical-state path writes a checksummed, versioned native continuation including, where admitted:

- physics-semantic configuration;
- tick/completed-tick and update epoch;
- hard-surface revision;
- adhesion and simulation/applied regions;
- pending explosions;
- canonical chunk contents;
- active/quiet scheduling fields;
- per-cell material/state/epoch/temperature;
- pressure/inertial sidecars;
- quantity/pressure/inertial/ballistic ledgers;
- gas-compartment history/state.

The restore path validates semantic compatibility and reconstructs a candidate World before adoption.

### 4.2 What CYPS is not

CYPS is **not**:

- a Godot scene save;
- a Rapier StateManager blob;
- a combined native-plus-Rapier checkpoint;
- a controller replay file;
- a record of live host transient masks.

Unsupported solver state is generally refused rather than silently truncated. Wave Water is a notable current example.

### 4.3 Restore exactness is semantic, not raw-memory identity

CYPS is a versioned semantic format. Restore may normalize internal representation while preserving the public continuation contract. Qualification therefore belongs at physical hash, tick/state and future-behavior boundaries, not at private heap byte identity.

---

## 5. Persistent Areas: native continuation plus authoring envelope

Principal references:

- native/include/cybersand/persistent_area_continuation.hpp
- godot/scripts/persistent_area_store.gd

The current Persistent Area design makes the split explicit:

- native CYPS is authoritative for admitted physical continuation;
- a separate Workbench envelope stores authoring identity and camera state;
- non-serializable Godot object identities are not persisted.

### Critical rigid-body boundary

Capture refuses when a live transient body mask pins the area.

This is an important architectural statement: the native save currently declines to pretend that a coupled rigid-body interaction can be resumed when the external body input is not part of the contract.

A future combined mechanical checkpoint must either:

1. capture at a fence where the next transient mask can be regenerated from restored rigid bodies before the next native tick; or
2. version and store the exact coupling input plus publication/epoch semantics.

The preferred direction is regeneration from restored authoritative rigid-body state at a well-defined boundary, not turning a derived mask into a second independent authority.

---

## 6. Workbench persistence

Principal references:

- docs/architecture/shared-workbench-authoring-data.md
- docs/systems/workbench-actor-composition.md
- godot/scripts/workbench_setup.gd
- godot/scripts/shared_workbench.gd

Ordinary Workbench Save stores authored state:

- baseline materials;
- acknowledged edits;
- actor spawns/configuration;
- provenance and authoring metadata.

It deliberately does **not** promise to store the live evolved simulation:

- momentum;
- transient physics;
- private controller memory;
- grabs;
- native tick/scheduler state;
- arbitrary live contact state.

Flatten is also not a live mechanical checkpoint. It copies current stored material IDs into authored baseline while leaving the currently running World and actors untouched. A later load is a fresh reconstruction.

### Migration consequence

Ordinary Workbench files are naturally backend-independent at the persistence layer, but their **future mechanical behavior is backend-version-sensitive**. A Rapier upgrade should preserve valid loading and authored intent, not bitwise continuation of an old engine trajectory.

---

## 7. Physical actors: authored topology versus live solver state

Principal references:

- godot/scripts/physical_actor_rig.gd
- godot/scripts/physical_actor_catalog.gd
- godot/scripts/rapier_physics_bridge.gd
- docs/systems/physical-actor-rigs.md

Physical actor definitions provide authored semantics such as:

- body/part geometry;
- mass;
- friction;
- bounce;
- offsets/angles;
- joint topology;
- control/equipment configuration.

During live play Rapier owns:

- exact poses and velocities;
- contacts;
- sleep activation;
- constraint impulses;
- current solver/contact graph.

The bridge explicitly installs friction/bounce into PhysicsServer state and uses a manual stepping transaction:

1. apply newest cellular response;
2. step Rapier once;
3. flush queries once;
4. publish authoritative body state back toward the cellular worker.

Normal Workbench persistence reconstructs actor topology from authored definitions; it does not persist all live solver state.

### Constraint state implication

For future durable mechanical continuation, CyberSand must decide which articulated quantities are product state. A sensible backend-independent minimum is:

- authored joint graph and parameters;
- body poses/velocities;
- explicit motor target/control state;
- generalized joint coordinates/velocities where needed for an articulation.

Warm-start impulses should normally remain backend-private. They may be retained only inside an optional exact-runtime snapshot capsule.

---

## 8. ObjectShard M4 candidate semantics

Source inspected separately from main:

- Draft PR #797
- head eac25f8f8994ec4d2f52a35862a5ca18b6f1f275

This candidate is **not merged into the intake main** and must remain independent.

Its current persistence evidence is authored reconstruction:

- fresh process reopens authored start bytes;
- reconstruction progresses;
- former live poses/sleep are deliberately not asserted as restored;
- the test records original_live_state_restored = false.

Runtime ObjectShard does preserve substantial live semantics during geometry mutation, including motion/COM handling, but that is a runtime transaction property, not yet a durable mechanical-state contract.

### Future ObjectShard requirement

If evolved ObjectShard state is later made durable, a backend-independent checkpoint needs at least:

- shard/material geometry or a canonical way to regenerate it;
- body transform;
- linear/angular momentum semantics;
- mass/center-of-mass/inertia derivation version;
- sleeping policy;
- authored/runtime identity and detached/attached ownership.

It should not serialize a Rapier handle as durable identity.

---

## 9. Native/Godot transaction boundaries

There are several distinct transactions.

### 9.1 CYSD1 native import

The native candidate World is reconstructed and validated before bridge installation.

### 9.2 CYSD1 host/Rapier reconstruction

After native installation, controller/player/Rapier state is reconstructed in host code. This is not one atomic native-plus-Rapier transaction.

### 9.3 CYPS import

The bridge restores a candidate native World and adopts it after validation. Again, this says nothing about an external Rapier graph.

### 9.4 Live rigid/native coupling

CyberRapierPhysicsBridge manually controls the Rapier space and defines the application/step/flush/publication order. Lockstep mode adds a publication/consumption fence around native body coupling.

### Required future combined checkpoint fence

A true combined mechanical checkpoint should name one legal capture boundary, for example:

- native worker has completed tick N;
- no native write transaction is in progress;
- Rapier response for the corresponding frame has been applied;
- Rapier has stepped and flushed exactly once;
- body state publication P is complete;
- no host geometry edit is half-applied;
- no unresolved body-mask input can be mistaken for durable native authority.

The checkpoint envelope should store N/P or equivalent receipt IDs so a restore cannot silently resume from mismatched halves.

---

## 10. Manual stepping and deterministic execution

Principal references:

- godot/scripts/rapier_physics_bridge.gd
- godot/tests/test_coupling_lockstep.gd
- tools/lockstep/run_coupling_lockstep.py
- docs/architecture/determinism-and-boundary-transfers.md
- docs/audits/2026-11-06-coupling-lockstep-feasibility.md

CyberSand does not simply rely on Godot's normal autonomous physics scheduling for the coupling witness. It can disable automatic space activity and call RapierPhysicsServer2D.space_step at a fixed delta, followed by a single query flush.

This is important because deterministic comparison requires a defined ordering boundary, not merely the same initial body positions.

---

## 11. Existing deterministic evidence

### 11.1 Native hash scope

CyberSand native state_hash / physical_state_hash are not universal application hashes. Existing documentation explicitly identifies omissions such as external rigid/controller state and some host inputs.

A matching native physical hash does not prove matching Rapier state.

### 11.2 Historical lockstep result

The retained lockstep investigation established for its qualified x86-64 fixture:

- repeated same-host lockstep episodes matched bitwise;
- native worker counts 1 and 4 matched;
- Windows and WSL/Linux matched after deterministic double-precision rotation packing;
- the final qualified arm ran to 1,800 ticks with matching recorded fields/hashes.

Async coupling intentionally diverged repeatedly because the native and Rapier sides raced.

### 11.3 Scope of that result

The historical worker-count matrix varied **CyberSand native worker threads**. It did not prove invariance to arbitrary Rapier internal Rayon pool sizes.

Godot Rapier v0.35.2 chooses its parallel worker count from the machine's performance-core count and does not expose the later GODOT_RAPIER_NUM_THREADS override. v0.36.1 adds an environment/project override, so a 0.36 migration can and should qualify Rapier worker-count invariance separately from native World worker-count invariance.

### 11.4 Determinism is source/runtime-qualified

A useful exact-comparison claim requires at least:

- CyberSand source;
- Godot version/build;
- Godot Rapier version/build hash;
- underlying Rapier/Parry versions;
- numeric features;
- platform/architecture;
- relevant worker settings;
- deterministic coupling mode;
- initial state and insertion/topology identity.

It is not a promise that future engine versions should reproduce an old trajectory bit for bit.

---

## 12. Installed versus prospective Rapier provenance

### Current CyberSand intake

godot/third_party/rapier2d.lock.json records:

- Godot Rapier Physics 2D v0.35.2;
- Godot 4.7 compatibility;
- Rapier2D engine.

third_party/rapier-bvh-build.lock.json records the source-built Windows/Linux replacement:

- rapier2d 0.35.1;
- Rust 1.98.0;
- serde-serialize;
- parallel;
- single-dim2;
- CyberSand cooperative deferred-BVH repair.

Godot Rapier v0.35.2 itself enables Rapier enhanced-determinism.

### Prospective upstream

As of 30 November 2026:

- Godot Rapier latest release: v0.36.1, published 20 November 2026;
- it depends on rapier2d 0.36.1;
- it also enables enhanced-determinism;
- Salva moves from 0.10 to 0.11.

---

## 13. Godot Rapier StateManager: what it really serializes

Relevant upstream files:

- src/nodes/state_manager.rs
- src/spaces/rapier_space.rs
- src/rapier_wrapper/physics_world.rs
- src/types.rs

### 13.1 StateManager schema

Raw state includes:

- root node path;
- Rapier space state;
- physics-server implementation id;
- per-physics-node state keyed by stable relative node path;
- shape-owner state.

The plugin offers:

- JSON;
- GodotBase64, which is JSON encoded through Godot Marshalls;
- Rust bincode.

The StateManager source file itself is unchanged between v0.35.2 and v0.36.1, but the nested PhysicsObjects type is not.

### 13.2 PhysicsObjects v0.35.2

The snapshot contains:

- IslandManager;
- broad phase;
- narrow phase;
- impulse joint set;
- multibody joint set;
- CCD solver;
- collider set;
- rigid-body set;
- removed-body/collider user-data maps;
- world handle.

### 13.3 PhysicsObjects v0.36.1 additions

v0.36.1 adds:

- SoftBodySet;
- broad_phase_before_queries_update, with serde default, to preserve determinism when query updates temporarily mutate the BVH.

This is a direct binary-schema change.

### 13.4 Fluids are not part of PhysicsObjects

Godot Rapier's PhysicsWorld owns a separate Salva fluids_pipeline. SpaceExport serializes RapierSpaceState plus PhysicsObjects; it does not serialize that fluids pipeline.

Therefore StateManager should not be treated as “literally all physics state” for future CyberSand architecture. This is separate from CyberSand native Water, which has its own CYPS semantics.

### 13.5 Scene topology limitation

StateManager loading contains explicit TODOs around physics-node shape additions/removals and notes that changed shapes may not be caught smoothly. This is directly relevant to ObjectShard-style runtime geometry mutation.

---

## 14. Rapier state internals that affect continuation

### 14.1 Sleeping state is more than a boolean

Since Rapier 0.35, sleeping is based on persistent islands.

RigidBodyActivation serializes:

- normalized linear threshold;
- angular threshold;
- time until sleep;
- time since eligible;
- sleeping;
- previous pose used to observe actual displacement.

IslandManager serializes persistent island topology and active-set epoch/history, while some solve-group workspaces are skipped.

A CyberSand projection containing only sleeping=true/false cannot reproduce that full continuation state. It can still be an acceptable product-level reconstruction contract if exact solver replay is not required.

### 14.2 Joint warm-start state exists

ImpulseJoint serializes its applied impulse vector. Some derived solver-body ids are skipped/defaulted.

This makes the distinction concrete:

- authored joint parameters are application state;
- current joint impulse is engine continuation state;
- solver indexing/color is derived/workspace state.

### 14.3 Broad phase contains future-affecting history

BroadPhaseBvh serializes the tree, pair map and multiple persistent history fields. Some workspace buffers are skipped. The source explicitly states that prev_updated_leaves needs serialization for deterministic snapshot restoration.

This is strong evidence against assuming that “recreate colliders at the same transforms” is bitwise equivalent to continuing the same broad-phase state.

### 14.4 Narrow phase contains persistent contact state

NarrowPhase serializes contact/intersection graphs and persistent solver-contact metadata. Several workspaces are skipped/defaulted.

Most importantly, query_dispatcher is explicitly skipped.

---

## 15. Known Godot Rapier snapshot semantic hole

Both Godot Rapier v0.35.2 and v0.36.1 document the same limitation in world_import:

Rapier marks NarrowPhase.query_dispatcher as skipped by serde and exposes no setter. Godot Rapier normally constructs the narrow phase with its custom separation-ray dispatcher. After importing a snapshot, the deserialized narrow phase falls back to Rapier's default dispatcher. Replacing the narrow phase would recover the dispatcher but discard the saved contact graph and desynchronize it from the imported broad phase.

Consequences:

- StateManager restoration is not semantically identical for scenes using separation-ray simulation contacts.
- This limitation already exists in CyberSand's currently vendored version.
- Adopting StateManager as a durable CyberSand format without qualifying this path would be a regression in contract quality.

The R02 fixture therefore treats StateManager as an experimental exact-runtime capsule, not an established save authority.

---

## 16. Rapier 0.35 state changes already matter to current CyberSand

Rapier 0.35 rewrote sleeping around persistent islands and explicitly changed IslandManager and RigidBodyActivation serialization formats.

It also reworked:

- CCD;
- contact defaults;
- contact representation;
- persistent contact graph / solver;
- deterministic parallel execution.

CyberSand already sits on the post-0.35 model. Any older historical snapshot assumptions from pre-0.35 Rapier are therefore not transferable to the current runtime.

---

## 17. Rapier 0.36 snapshot compatibility break

Rapier v0.36.0 changelog explicitly states:

**Snapshots serialized with previous versions cannot be loaded anymore.**

The release adds soft bodies and puts soft bodies in snapshots, alongside collision/solver changes.

This alone is sufficient to reject “opaque Rapier snapshot is a version-independent save format.”

### Godot wrapper consequences

Godot Rapier's outer StateManager schema has no CyberSand-style version/migration envelope. Its nested PhysicsObjects acquires a required SoftBodySet in v0.36.

Therefore:

- **RustBincode v0.35.2 → v0.36.1:** layout-incompatible; unsupported.
- **RustBincode v0.36.1 → v0.35.2:** layout-incompatible; unsupported.
- **JSON/GodotBase64 v0.35.2 → v0.36.1:** top-level PhysicsObjects now requires soft_body_set without a serde default; old JSON is expected to fail rather than create that field.
- **JSON/GodotBase64 v0.36.1 → v0.35.2:** unknown outer fields may be tolerated by serde, but nested Rapier structures changed and upstream explicitly denies snapshot compatibility. This is not a supported migration route even if a particular file happens to parse.

No production design should depend on lucky permissive JSON parsing across these versions.

---

## 18. Rapier 0.36 mechanical behavior changes

Cross-version bitwise equality is not a sensible acceptance criterion because v0.36 intentionally changes physics.

Examples include:

- soft bodies/deformables;
- broad-phase/contact behavior;
- sleep eligibility based on actual pose displacement;
- contact impulse canonicalization;
- constraint/contact fixes;
- query/broad-phase behavior.

A migration should instead define invariants per use case:

- stable rest;
- no explosive energy injection;
- bounded position/velocity error after restore;
- preserved articulated topology and motor intent;
- preserved material/collider semantics;
- acceptable Water/rigid exchange;
- no missing/duplicate bodies;
- no silent shape loss;
- no persistence corruption.

---

## 19. Rapier 0.36.1 determinism warning

Open upstream issue dimforge/rapier#1054 reports that Rapier/Parry still use platform floating-point transcendental paths that can defeat enhanced-determinism in 0.36.1.

As of 30 November 2026, the corrective work is in open PRs including:

- dimforge/rapier#1074;
- dimforge/parry#468;
- dimforge/glamx#10 and #12.

This matters because Godot Rapier enables enhanced-determinism in both the current and prospective versions.

The correct CyberSand response is not to assume 0.36.1 is non-deterministic everywhere. It is to require the exact prospective build to pass the existing Windows/Linux lockstep oracle plus new Rapier-worker-count tests before deterministic claims are carried forward.

Articulated/joint cases deserve particular attention because the open upstream work explicitly exercises angular joint paths.

---

## 20. Soft-body future warning

Rapier issue #1038 reports a 0.36-generation soft-body snapshot that round-trips its bytes yet diverges between:

- the uninterrupted live world; and
- the restored snapshot world.

Repeated restored worlds remain deterministic with each other.

That issue is a JavaScript/3D report, so it is **not proof** that Godot Rapier 2D v0.36.1 has the same defect. It is, however, exactly the class of failure R02 must defend against: serialized bytes can be self-consistent while omitting future-affecting transient/internal state.

Before CyberSand admits deformables as durable mechanical state, it needs a direct 2D/Godot continuation witness.

---

## 21. Compatibility matrix

Legend:

- **Exact**: bitwise deterministic continuation is a legitimate target under the stated identity.
- **Mechanical**: loading/reconstruction should remain physically acceptable, but bitwise equality is not required.
- **Authored**: preserves authored intent, not evolved mechanics.
- **Refuse**: format/domain should reject rather than silently degrade.
- **Unknown**: requires execution.

| Source state | Same CyberSand + same Rapier build | Rapier 0.35.2 → Godot Rapier 0.36.1 | Cross-platform | Contract |
| --- | --- | --- | --- | --- |
| CYSD1 native cell payload | exact bytes expected | file schema independent of Rapier | exact native payload | Authored/Mechanical |
| CYSD1 Physics Pit body projection | numerical/mechanical | should load, trajectory may legitimately change | numerical/mechanical | Mechanical |
| CYPS native physical state | exact native continuation within supported CYPS contract | independent of Rapier bytes; coupled host not included | native contract only | Exact native / not combined |
| Persistent Area CYPS | exact within admitted domain | same native caveat | native contract only | Exact native; refuses live mask |
| Workbench authored save | authored reconstruction | should load if application schema unchanged | authored | Authored |
| Physical actor authored configuration | authored reconstruction | should load; new solver may move differently | authored | Authored |
| ObjectShard #797 authored reopen | authored reconstruction | prospective, independent candidate | prospective | Authored |
| Godot Rapier StateManager bincode | candidate exact-runtime checkpoint, with known dispatcher caveat | **unsupported/incompatible** | unknown | Exact-runtime only |
| StateManager JSON/Base64 | candidate exact-runtime checkpoint, with known dispatcher caveat | **unsupported/not a migration path** | unknown | Exact-runtime only |
| Reconstructed body pose/velocity/sleep | mechanical | expected migration IR candidate | tolerance/invariants | Mechanical |
| Joint authored graph + body projection | mechanical, warm start lost | expected migration IR candidate | tolerance/invariants | Mechanical |
| Soft-body snapshot | unknown; direct 2D test required | new in 0.36 | unknown; #1054/#1038 warning | Unknown |
| Salva fluid particle state via StateManager | not captured as PhysicsObjects | not a durable path | unknown | Refuse/unsupported |

---

## 22. Architecture alternatives assessment

### Alternative A — serialize complete engine state as the durable save

**Strengths**

- strongest chance of exact same-build continuation;
- preserves contact/island/joint history that projection loses;
- useful for rewind/debug checkpoints.

**Weaknesses**

- version-locked;
- backend-locked;
- build-feature sensitive;
- StateManager has known dispatcher and shape-topology limitations;
- fluids are outside PhysicsObjects;
- upstream explicitly breaks snapshot compatibility at v0.36;
- opaque state is poor migration material.

**Assessment:** useful as an optional exact-runtime capsule, unsuitable as CyberSand's sole durable save.

### Alternative B — serialize authoritative CyberSand state and reconstruct physics

**Strengths**

- backend-independent;
- migratable;
- intelligible/versionable;
- matches existing Workbench philosophy;
- avoids binding product saves to Rapier internals.

**Weaknesses**

- loses warm starts/contact history;
- per-body sleeping is weaker than island continuation;
- articulated/deformable systems need richer canonical state;
- restore may exhibit a short mechanical transient.

**Assessment:** preferred durable architecture, but current body projection is too small for all future systems.

### Alternative C — hybrid

Persist:

1. versioned backend-independent CyberSand mechanical state;
2. native CYPS where needed;
3. optional opaque backend checkpoint with strict provenance.

Restore policy:

- if exact backend/build compatibility is proven, an exact capsule may accelerate or strengthen continuation;
- otherwise discard the opaque capsule and reconstruct from the canonical mechanical state;
- never require an old engine snapshot to understand a save.

**Assessment:** recommended.

### Alternative D — migrate through engine snapshots

Load old opaque snapshot in old runtime, export another opaque snapshot for new runtime.

**Assessment:** reject. Upstream snapshot schemas are intentionally incompatible and semantic state can change. If an old runtime is needed for migration, it should decode old state into a **CyberSand intermediate representation**, not translate one opaque engine blob into another.

---

## 23. Recommended Mechanical Continuation Contract

Introduce a future versioned CyberSand envelope only after this research is accepted. R02 does **not** implement it.

Suggested conceptual sections:

### 23.1 Envelope/provenance

- CyberSand mechanical-state schema version;
- source/runtime build identity;
- Godot version;
- backend id;
- Godot Rapier version;
- underlying Rapier/Parry version;
- numeric/build features;
- platform/architecture;
- native and Rapier worker settings where relevant;
- capture-boundary receipt.

### 23.2 Native continuation capsule

- CYPS bytes/version/hash for an admitted native World.

### 23.3 Backend-independent rigid bodies

Stable CyberSand identity plus:

- transform;
- linear velocity;
- angular velocity;
- enabled state;
- sleeping semantic/hint;
- body type;
- mass policy;
- authored/runtime geometry revision;
- physical material coefficients/profile identity;
- CCD policy if product-significant.

### 23.4 Backend-independent constraints

- stable endpoint identities;
- joint type/topology;
- anchors/axes/limits;
- motor/control target state;
- generalized coordinates/velocities where product-significant.

Do not define solver warm-start impulses as durable application state unless a future requirement specifically proves that is necessary.

### 23.5 Mutable geometry/ObjectShard

- canonical geometry/material source;
- geometry revision;
- mass/COM/inertia derivation version;
- attachment/detachment ownership.

### 23.6 Coupling boundary

- native completed tick;
- rigid publication/consumption receipt;
- whether the next body mask is to be regenerated;
- no in-flight host edit or partial geometry transaction.

### 23.7 Optional backend capsule

- format id;
- exact backend/build compatibility key;
- opaque bytes/hash.

This capsule is disposable when migrating.

---

## 24. Sleeping contract recommendation

Do not silently promote Rapier's entire activation/island implementation into CyberSand durable state.

Define two tiers:

### Durable mechanical save

Sleeping is a **semantic state/hint**. Reconstructed bodies may need Rapier to rebuild island/contact history. Acceptance is mechanical.

### Exact-runtime checkpoint

Opaque StateManager/Rapier state may preserve activation timers, island topology and contact history. Acceptance can be bitwise under exact runtime identity, subject to the known StateManager limitations and actual qualification.

This prevents a future Rapier sleeping rewrite from becoming a CyberSand file-format break.

---

## 25. Material contract recommendation

Current reconstruction often relies on current scene/catalog material definitions.

For long-lived mechanical saves, do not rely only on a model name whose friction/bounce could later change.

Store either:

- explicit physical coefficients and combine-policy-relevant state; or
- a versioned immutable physical profile id whose historical definition remains available.

Visual material identity and mechanical coefficients can remain separate.

---

## 26. Collider/geometry contract recommendation

For immutable authored actors, a versioned catalog/profile may be sufficient.

For runtime mutable systems such as ObjectShard, persist a canonical backend-independent geometry description or canonical source material region plus derivation version.

Do not use Rapier collider handles or broad-phase indices as durable identity.

---

## 27. Water coupling contract recommendation

Current CYPS is strong for admitted native Water continuation but does not include Rapier.

For a future combined save:

1. capture only at the defined coupling fence;
2. save CYPS;
3. save canonical rigid mechanical state;
4. on restore, rebuild/restore rigid bodies;
5. regenerate transient body masks from restored rigid bodies;
6. only then permit the next native tick.

If a solver requires retained coupling history beyond that, add it deliberately to the versioned contract. Do not infer it from current success.

---

## 28. Determinism taxonomy

R02 recommends using three explicit terms.

### 28.1 Bitwise deterministic continuation

Every qualified recorded bit matches. Appropriate only for:

- same semantic experiment;
- source/runtime-compatible builds;
- deterministic coupling schedule;
- stable initial topology/order.

### 28.2 Numerically equivalent continuation

Differences are bounded by declared tolerances and do not amplify beyond the experiment's allowed envelope.

Useful for same-engine reconstruction paths that involve trigonometric re-packing or platform representation differences.

### 28.3 Mechanically acceptable continuation

The trajectory may differ but required physical invariants and player-visible behavior remain acceptable.

This is the correct primary criterion for an intentional Rapier-version migration.

---

## 29. Qualification contract for a Rapier migration

A future RAPIER-RENAISSANCE implementation should not be admitted by one golden hash.

### Gate A — source/schema

- exact dependency/build provenance;
- no accidental save schema mutation;
- current CYSD1/CYPS/Workbench files still parse according to their contracts;
- old opaque StateManager snapshots are explicitly classified unsupported rather than silently accepted.

### Gate B — same-build snapshot continuation

On both current and candidate builds:

- rest;
- moving;
- dense contacts;
- geometry mutation with same shape topology;
- articulated joints;
- repeated restoration;
- fresh-process StateManager restore.

Record exact body bits and numerical deltas.

### Gate C — application reconstruction

For the same scenarios, reconstruct only backend-independent body projection/authored topology and compare:

- maximum pose/velocity error;
- sleep behavior;
- energy stability;
- contact topology;
- joint constraint error.

### Gate D — coupled CyberSand

- native Water/rigid interaction;
- body-mask fence correctness;
- native physical hashes;
- rigid-body trace;
- no mismatched tick/publication restoration.

### Gate E — worker matrix

Keep **two dimensions separate**:

- CyberSand native workers: 1 versus representative N;
- Rapier internal workers on v0.36: 1/2/4/N via GODOT_RAPIER_NUM_THREADS or exact equivalent.

### Gate F — fresh process / platform

At least:

- Windows owner runtime;
- source-matched Linux/WSL;
- repeated fresh processes.

Cross-host bitwise equality remains a scoped engineering oracle, not a universal engine promise.

### Gate G — migration acceptance

Compare current and candidate backends with mechanical tolerances/invariants, **not old/new bit identity**.

---

## 30. R02 reusable apparatus

Added in this branch:

- godot/tools/rapier_renaissance/state_semantics_fixture.gd
- tools/rapier_renaissance/run_r02_state_semantics.py
- tools/rapier_renaissance/r02_matrix.json
- tools/rapier_renaissance/README.md

The fixture is deliberately outside normal test discovery.

It can produce:

- uninterrupted baseline trace;
- same-process StateManager restoration trace;
- repeated StateManager restorations from identical bytes;
- fresh-topology body-projection reconstruction;
- fresh-process StateManager restoration;
- fresh-process body-projection reconstruction;
- JSON/Base64/bincode snapshot files;
- lossless f64 body-state bit traces;
- numerical body values for tolerance analysis;
- platform/engine/Rapier provenance.

Scenarios cover:

- rest;
- moving;
- dense contacts;
- same-shape geometry mutation;
- articulated bodies.

Coupled native Water and ObjectShard are registered in the matrix as separate source-matched experiments because pretending to emulate those systems in a generic Rapier micro-scene would weaken the evidence.

---

## 31. Experimental result ledger

### 31.1 Newly executed by R02

A source-bound Linux campaign now exists. See [runtime-evidence-linux-2026-11-30.md](runtime-evidence-linux-2026-11-30.md) for current/candidate StateManager, worker-count, projection and cross-version results. Historical results below remain separately classified.

### 31.2 Recovered executed evidence

| Experiment | Result | Interpretation |
| --- | --- | --- |
| CYSD1 Web Rapier save/restore | native payload exact; body projection numerical tolerance; sleeping exact | application reconstruction, not solver replay |
| CYPS/Persistent Area continuation tests | physical hash/tick equality within admitted domain | strong native continuation only |
| Coupling lockstep same-host repeats | bitwise repeatable in qualified fixture | schedule fence removes async race |
| Native workers 1 vs 4 | equal in qualified fixture | native parallelism invariant for fixture |
| Windows vs WSL/Linux lockstep amended run | matched 1,800 ticks | scoped cross-host evidence for current exact runtime |
| Async coupling repeats | deliberately diverged | race is causal, not random test noise |
| ObjectShard #797 authored reopen | authored bytes reopen; former live pose/sleep not asserted | authored persistence only |

### 31.3 New static findings requiring runtime confirmation

- StateManager snapshot is not a durable cross-version format.
- v0.36 requires a new SoftBodySet and upstream declares previous snapshots incompatible.
- StateManager loses Godot Rapier's separation-ray query dispatcher on import in both current and candidate versions.
- shape additions/removals are not smoothly handled by StateManager load.
- StateManager does not include Salva fluids_pipeline.
- 0.36.1 enhanced-determinism has an open upstream platform-math defect report.
- future soft-body continuation requires direct testing despite snapshot serialization.

---

## 32. Required owner/CI experiments

Highest priority:

1. Run R02 suite on current source-matched Windows v0.35.2 package.
2. Run the same suite on source-matched Linux/WSL.
3. Build isolated Godot Rapier v0.36.1 candidate without changing production dependency locks and run the identical suite.
4. Explicitly attempt old v0.35.2 JSON, GodotBase64 and bincode snapshots in v0.36.1 and record refusal/failure behavior.
5. Run v0.36.1 with GODOT_RAPIER_NUM_THREADS = 1, 2, 4 and default; compare within each scenario.
6. Add a separation-ray witness before/after StateManager import because upstream source already identifies a semantic failure.
7. Run a coupled Water mechanical checkpoint witness at the defined manual-step/native-publication fence.
8. Run ObjectShard #797 separately: authored reopen control plus an experimental backend-independent live mechanical projection. Do not modify #797's accepted persistence claim.
9. If soft bodies become a real requirement, add a 2D Godot deformable-contact snapshot continuation witness before admitting them to any durable contract.

Owner physical evaluation is especially valuable for:

- dense-contact restore;
- articulated restore;
- Water/boat continuation;
- ObjectShard collapse/precision-tool scenarios.

---

## 33. No-go conclusions

R02 finds no basis for any of the following assumptions:

- “CyberSand saves complete Rapier state.”
- “Same pose and velocity imply identical future mechanics.”
- “Godot Rapier StateManager is version-independent.”
- “JSON StateManager export is a safe migration format.”
- “A matching native physical hash proves matching application physics.”
- “Sleeping=true is the complete sleep state.”
- “Cross-version bitwise equality is a meaningful upgrade requirement.”
- “enhanced-determinism removes the need for source/platform qualification.”
- “A serialized soft-body snapshot necessarily contains every future-affecting state.”
- “Workbench Save is a live gameplay checkpoint.”

---

## 34. Recommended migration decision

Before changing the Rapier dependency:

1. preserve existing CYSD1, CYPS and Workbench contracts unchanged;
2. add no opaque Rapier bytes to those formats merely because StateManager exists;
3. use the R02 apparatus to characterize exact-runtime snapshot behavior;
4. define the minimum backend-independent evolved mechanical state CyberSand actually wants to preserve;
5. establish a combined native/Rapier capture fence;
6. qualify v0.36 mechanically and deterministically;
7. only then decide whether an optional same-build Rapier snapshot capsule is worth retaining for debugging/rewind.

The durable product boundary should remain **CyberSand semantics first, backend snapshot second**.

---

## 35. Principal source index

### CyberSand intake

- https://github.com/techrote/cybersand/tree/2e8d81dd9510657e537e52a6e9e493e9576bf89c
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/reference/level-saves-and-replay.md
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world_pressure.inc
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/include/cybersand/persistent_area_continuation.hpp
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/persistent_area_store.gd
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/web_demo_controller.gd
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/demo_save_codec.gd
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/architecture/shared-workbench-authoring-data.md
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/architecture/determinism-and-boundary-transfers.md
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-11-06-coupling-lockstep-feasibility.md
- https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/tests/test_coupling_lockstep.gd
- https://github.com/techrote/cybersand/pull/797

### Godot Rapier

- https://github.com/appsinacup/godot-rapier-physics/tree/v0.35.2
- https://github.com/appsinacup/godot-rapier-physics/tree/v0.36.1
- https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/src/nodes/state_manager.rs
- https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/src/rapier_wrapper/physics_world.rs
- https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/src/spaces/rapier_space.rs

### Rapier

- https://github.com/dimforge/rapier/tree/v0.35.1
- https://github.com/dimforge/rapier/tree/v0.36.1
- https://github.com/dimforge/rapier/blob/v0.36.1/CHANGELOG.md
- https://github.com/dimforge/rapier/issues/1054
- https://github.com/dimforge/rapier/pull/1074
- https://github.com/dimforge/parry/pull/468
- https://github.com/dimforge/rapier/issues/1038
