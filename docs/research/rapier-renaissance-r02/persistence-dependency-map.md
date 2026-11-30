# RAPIER-RENAISSANCE-R02 — persistence dependency map

**Research branch:** \`research/rapier-renaissance-r02-state-semantics\`  
**Intake main:** \`2e8d81dd9510657e537e52a6e9e493e9576bf89c\`  
**Disposition:** Research / Draft / HOLD

This map records the persistence dependencies recovered by R02. It is descriptive only; it does not change any save format.

## Durable and reconstructive paths

\`\`\`text
                           CYBERSAND DURABLE / AUTHORED AUTHORITY
                                          |
                 +------------------------+-------------------------+
                 |                        |                         |
              CYSD1                    Workbench                  CYPS
          level/application           authored save          native physical
                save                     state               continuation
                 |                        |                         |
       +---------+---------+       +------+-------+                 |
       |                   |       |              |                 |
native cell payload   Physics Pit  baseline/edits actor config   candidate native
       |              body record      |              |             World
       |                   |           |              |              |
candidate native      x/y/angle     rebuild native   catalog/       validate
World reconstruction  vx/vy/omega   World           scene defs      |
       |              sleeping         |              |              |
       |                   |           |              +-----> rebuild Rapier
       |                   +-------------------------------> bodies/joints
       |                                                       |
       +-------------------------------------------------------+
                                                               |
                                              DERIVED / LIVE RAPIER STATE
                                                               |
                         +-------------------------------------+------------------+
                         |                     |                |                  |
                    broad phase          narrow/contact      islands          joint/solver
                       history               graphs          + activation       warm starts
                         |                     |                |                  |
                         +---------------------+----------------+------------------+
                                               not durable in current CyberSand
\`\`\`

## Persistent Areas

\`\`\`text
Persistent Area envelope
  |
  +-- authoring identity / camera / provenance
  |
  +-- CYPS native bytes + SHA + physical hash + completed tick
  |
  +-- explicit refusal when a live transient rigid-body mask pins the area
\`\`\`

The refusal is significant: current native continuation does not claim that external rigid-body coupling state is inside CYPS.

## Live coupling transaction

\`\`\`text
cellular/native result
        |
        v
apply newest cellular response to Rapier
        |
        v
manual Rapier space_step(fixed_delta)
        |
        v
space_flush_queries
        |
        v
publish current Rapier body transform/velocity state
        |
        v
pack bounded body projection for native worker
\`\`\`

Lockstep mode adds a publication/consumption fence. Async mode deliberately allows timing-dependent divergence.

## Workbench authored persistence

\`\`\`text
Workbench Save
  |
  +-- baseline materials
  +-- acknowledged edits
  +-- actor spawns/configuration
  +-- provenance/authoring metadata
  |
  +-- NOT live momentum
  +-- NOT contact manifolds
  +-- NOT joint warm-start impulses
  +-- NOT native tick/scheduler continuation
  +-- NOT grabs/private controller state
\`\`\`

A later load is therefore a reconstruction of authored intent, not an exact mechanical checkpoint.

## ObjectShard M4 candidate (#797)

\`\`\`text
authored ObjectShard bytes/config
        |
        v
fresh-process reopen / reconstruction
        |
        v
new live Rapier body state
\`\`\`

The candidate explicitly does not assert that the former live pose/sleep state is restored. Runtime geometry mutation has stronger transactional semantics than durable persistence, but those are separate contracts.

## Godot Rapier StateManager — experimental exact-runtime capsule

\`\`\`text
StateManager2D
  |
  +-- root node path
  +-- RapierSpaceState
  +-- per-node / shape-owner state
  +-- PhysicsObjects
        |
        +-- rigid bodies / colliders
        +-- broad phase
        +-- narrow phase/contact graphs
        +-- islands
        +-- joints
        +-- CCD
        +-- v0.36: SoftBodySet
        +-- v0.36: broad_phase_before_queries_update
\`\`\`

Important exclusions/limitations:

- Rapier \`NarrowPhase::query_dispatcher\` is skipped by serde; Godot Rapier documents loss of its custom separation-ray dispatcher after import.
- StateManager shape add/remove support is explicitly incomplete.
- the separate Salva fluids pipeline is not part of \`PhysicsObjects\`.
- Rapier v0.36 explicitly breaks previous snapshot compatibility.

Accordingly this path is suitable only for an optional exact-runtime checkpoint after qualification, not as CyberSand's durable migration format.

## Recommended future dependency direction

\`\`\`text
                 versioned CyberSand Mechanical Continuation Contract
                                      |
              +-----------------------+-----------------------+
              |                       |                       |
           CYPS bytes        canonical rigid/articulated   capture receipt
                               mechanical state             / fence identity
              |                       |                       |
              +-----------------------+-----------------------+
                                      |
                            backend reconstruction
                                      |
                                      v
                                  Rapier N
                                      |
                         optional exact-runtime capsule
                         (discardable during migration)
\`\`\`

The migration dependency should therefore be:

\`\`\`text
old CyberSand state -> versioned CyberSand intermediate semantics -> new backend
\`\`\`

and not:

\`\`\`text
old opaque Rapier snapshot -> new opaque Rapier snapshot
\`\`\`
