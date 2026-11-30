---
title: CyberSand physics architecture and ownership dossier
status: Planned
document-kind: research
scope: Source-bound physics architecture research; main and active programmes remain separate cohorts
canonical-for: [rapier-renaissance-physics-architecture]
last-reviewed: 2026-11-30
related-documents: [README.md, ../../architecture/rigid-body-and-cellular-coupling.md, ../../architecture/simulation-tick-and-threading.md, ../../decisions/ADR-009-rapier-2d-rigid-body-backend.md]
---

# CyberSand physics architecture and ownership dossier

**Draft/HOLD.** Native cells have one serialized owner; live Rapier bodies have a
main-thread owner; copied, identified samples and responses connect them. A
dependency update can preserve this boundary. Direct integration must reproduce
its lifecycle, admission and failure semantics, not merely remove a language
boundary.

Unless another revision is stated, source findings refer to accepted main
[`2e8d81dd9510657e537e52a6e9e493e9576bf89c`](https://github.com/techrote/cybersand/tree/2e8d81dd9510657e537e52a6e9e493e9576bf89c).
The [intake manifest](../../audits/2026-11-30-rapier-renaissance-001/intake-source-manifest.json)
binds important source bytes. Source inspection identifies mechanisms; frequency,
mechanical effect and cost require separate observations.

## Authority and data flow

```mermaid
flowchart TD
    Main["Main transaction owner"] --> Bridge["Rapier bridge and actor session"]
    Bridge --> Server["Godot PhysicsServer and addon"]
    Server --> Rapier["Bodies, colliders and solver"]
    Bridge --> Samples["Copied samples and identities"]
    Samples --> Worker["Serialized cellular owner"]
    Worker --> Native["Native World and body masks"]
    Native --> Responses["Responses, terrain and receipts"]
    Responses --> Main
    Responses --> View["Material and actor presentation"]
    Bridge --> View
```

The two presentation inputs are distinct. A rendered actor pose can align with the
material packet that observed it while controls and collisions read current
physics state. Presentation age is not automatically simulation-step delay.
A native material hash or screenshot does not identify complete coupled state.

Sources: [Main transaction](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/main.gd#L2544-L2707),
[bridge stepping](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd#L739-L797),
[Workbench sample/display paths](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_physics_bridge.gd#L99-L188),
[native masks](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_native_cell_world.cpp#L612-L665).

## Workbench transaction

```mermaid
sequenceDiagram
    participant Main as Main owner
    participant Bridge as Physics bridge
    participant Addon as Rapier addon
    participant Worker as Cellular owner
    participant View as Presentation
    Worker-->>Main: Response, terrain and completed sample
    Main->>Main: Check owner, epoch, terrain and sample
    Main->>Bridge: Apply native response and actor commands
    Bridge->>Addon: Explicit fixed-delta step
    Addon-->>Bridge: Active transforms
    Bridge->>Addon: Flush callbacks and read dynamic state
    Main->>Bridge: Complete actor step and copy next sample
    Bridge-->>Worker: Identified value packet
    Worker->>Worker: Prepare masks and advance cells
    Worker-->>View: Immutable material publication
    Bridge-->>View: Copied matching actor pose
```

These are logical dependencies, not a claim that rendering and worker execution
are serial. Main can hold a callback for a required sample/terrain revision.
PUBPRES separates an early physics mailbox from later material extraction/upload;
its continuation stays on Main and does not recursively run the whole callback or
issue fresh input. **PUBPRES is on accepted main**; older unmerged descriptions are
historical. Pauses, failed native state, preparation, wrong epochs and unavailable
terrain prevent admission. The asynchronous demonstration and optional lockstep
routes have different gates; this is not a universal scene schedule.
