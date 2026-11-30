---
title: Rapier core change and exposure atlas
status: Current
document-kind: research
scope: Draft/HOLD source assessment of Rapier 0.35.1 to 0.36.1 and its Godot exposure
canonical-for:
  - rapier-renaissance-001-core-atlas
last-reviewed: 2026-11-30
related-documents:
  - README.md
  - addon-commit-atlas.md
  - soft-bodies.md
  - direct-c-api.md
---

# Rapier core change and exposure atlas

The selected baseline already contains Rapier's major 0.35 solver, sleeping, CCD
and broad-phase redesigns. Modernization to 0.36.1 adds important fixes and a large
deformable-body system, but should not be credited with every recent feature in
upstream documentation. Availability in Rapier, inclusion in the compiled addon,
public Godot methods and actual CyberSand use are separate claims.
[Baseline 0.35.1 changelog](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/CHANGELOG.md),
[modern changelog](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/CHANGELOG.md).

## Capabilities already present in the baseline

| Area | Already in Rapier 0.35.1 | Consequence for upgrade claims |
|---|---|---|
| SIMD | Four-lane `wide` implementation is unconditional, with scalar fallback; old `simd-stable`/`simd-nightly` toggles were removed. | "Enabling SIMD" is not a new 0.36 benefit. Eight lanes are a distinct optional feature with restrictions. |
| Parallel solver | Persistent contact graph and staged parallel constraint processing within the active set. | Large connected piles were already eligible for intra-island parallel work. |
| Mostly static scenes | Broad-phase redesign, collision-group filtering and exclusion of same-parent collider pairs. | These improvements precede the modern addon's static-shape aggregation. Their effects must not be counted twice. |
| Contact economy | Contact clustering, contact recycling, warm-start controls and default 2D block solving. | A change in rectangle representation can alter clustering and contact identity even when the core features remain the same. |
| Sleeping | Persistent islands sleep/wake together; eligibility uses actual pose displacement at a body's farthest point. | Old velocity-only sleep assumptions are already inappropriate for the baseline. |
| CCD | Sweep-based pose clamping, automatic fast-dynamic versus fixed sweeps, with explicit bullets adding moving targets. | Enabling a Godot CCD mode is not the only route by which a body receives CCD. |
| Solver effort | Per-body additional solver iterations increase whole connected-component substeps. | A local setting can increase work across a pile or joint chain. |
| Invalid numerical state | Nonfinite bodies/colliders are quarantined and disabled by the pipeline. | This is a numerical containment feature, not a transactional application recovery mechanism. |
| Worker configuration | Optional dedicated pool APIs on core pipeline/world. | The addon chooses its own shared-pool ownership and does not expose every core pool operation. |
| Determinism feature | `enhanced-determinism` can compose with parallel work and four-lane SIMD upstream. | It does not establish deterministic Godot callbacks, native cell integration, event order or durable snapshots. |

The baseline changelog describes these mechanisms and several workload-specific
speedups. Those measurements are upstream examples, not CyberSand results, and are
not transferred to this dossier as predicted gains.
[0.35 baseline mechanics](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/CHANGELOG.md).

## Actual changes between the selected core versions

| Release/family | Source change | Exposure and practical implication |
|---|---|---|
| 0.35.2 contact reporting | Total reported contact impulse no longer includes one extra solver substep and no longer varies with warm-start coefficient. | Reaches addon contact reporting; force thresholds and diagnostics need version-aware interpretation. |
| 0.35.2 multibodies | Near-singular Coriolis energy guard; motor/limit compliance correction; exact Jacobian row accounting. | Relevant to multibody experiments. It is not evidence of a change to every ordinary rigid joint. |
| 0.35.2/0.35.3 MJCF | Corrected margin, actuator model and constraint-based friction-loss behavior. | Core import/binding capability; no accepted-main MJCF consumer identified. |
| 0.36 soft bodies | Particle bodies, material plasticity, tearing/cutting, clusters, deformable colliders and optional FEM. | Core available and empty set included in addon world; public addon creation/control absent. Substantial integration work remains. |
| 0.36 solver settings | Additional PGS iterations per body/component, separate from extra substeps. | Core public; no corresponding addon extra parameter found. Modest wrapper addition is plausible, with component-wide cost semantics. |
| 0.36 CCD | Fixed-target cache invalidation; multistep AABB and velocity corrections; improved heavy-body fast-motion classification. | Automatic effect in the addon; must be checked under exact geometry and timestep settings. |
| 0.36 zero time | Dynamics skipped for nonpositive `dt` after applying changes and contact updates. | Core behavior; separate open reports concern broad-phase visibility. It is not equivalent to addon's `space_update_queries`. |
| 0.36 queries | Collision-only world helper; Parry 0.31 subshape reporting; additional polyline/shape access. | Some capabilities are internal. Godot result dictionaries keep their own shape-index contract. |
| 0.36 contacts | `ContactPair::contacts`, `rigid_mut()` and renamed rigid-impulse flag accommodate deformables. | Addon source was adapted, but uses the rigid contact path and an empty tear handler. |
| 0.36.1 dispatcher | `NarrowPhase::set_query_dispatcher` can restore a custom dispatcher without replacing its graph. | A narrow opportunity for fixing addon import behavior; currently not used by its import path. |
| 0.36 persistence | Prior-version snapshots cannot be read as the new world representation. | A version upgrade requires rebuilding physics state or deliberate migration, not blind binary reuse. |
| 0.36 C interface | Official C11/C++17 binding with world ownership, bulk state, queries, soft bodies and snapshots. | Supplies a future native ABI, but not a finished CyberSand backend. |

The 0.35.2/0.35.3 corrections matter because the baseline core is **0.35.1**, even
though the baseline addon is named **0.35.2**. Addon and core version numbers are
not interchangeable.
[Release interval](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/CHANGELOG.md#L1-L105),
[dispatcher setter](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/mod.rs#L457-L463).

## Contact impulses, solver work and physical units

For a resting mass supported against constant gravity, the expected total normal
impulse over a step is approximately `mass × gravity × dt` once transients settle.
The old reporting error can make the reported value too large without proving
that the body received that excessive physical impulse. At the default four
solver substeps, removing one extra contribution produces a 20% reduction in the
reported value under the documented conditions. Thresholds derived from old
contact reports must therefore be recalibrated against physical units, rather
than assuming a new contact material became 20% weaker.
[Reporting correction](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/CHANGELOG.md#L98-L100),
[current impulse accumulation](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/solver/contact_constraint/contact_constraint_element.rs#L56-L61).

The addon reads `solver_manifolds()` because clustered solver impulses are not
necessarily stored on the original per-subshape manifolds. It then filters
predictive points using separation, contact skins, relative velocity and the
configured allowance before publishing contact values. An application should
state whether it needs current-step impulse, geometric proximity, cached resting
contact, or an averaged support force. Sleeping contacts and cached manifolds
need an age/epoch policy before they can drive damage or material transfer.
[Addon contact publication](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L421-L469).
The experimental investigator's [mechanics report](../experiments/foundation-mechanics.md)
owns retained runtime observations; this atlas supplies their source interpretation.

Rapier distinguishes **external physics steps**, **solver substeps**,
**PGS iterations within a substep**, **stabilization iterations**, and **CCD
substeps**. These controls are not interchangeable. Extra solver substeps reduce
the time increment used to rederive soft constraint bias; additional PGS work
iterates the component within each such increment. Both per-body requests can
expand to a whole connected component, with the largest request winning there.
[Per-body semantics](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/rigid_body.rs#L218-L240).

The addon exposes the older extra-substep control as
`BODY_PARAM_ADDITIONAL_SOLVER_ITERATIONS`, along with contact skin, dominance,
soft CCD and massless behavior. The new extra-PGS control is not in that parameter
enum. Global PGS, stabilization, CCD and selected tolerances are mapped into
`IntegrationParameters`, while joint warm-starting is explicitly enabled. Other
fields use core defaults. A benchmark changing a project setting must record the
effective core settings rather than infer them from a similarly named UI control.
[Addon extra parameters](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_server_extra.rs#L43-L83),
[parameter mapping](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L206-L227).

The core defaults use a length unit of 1, while the addon's default 2D length unit
is 100. Normalized contact slop, prediction distance, correction speed and linear
velocity caps scale with that unit. The core default CCD substep count is 1; the
addon registers 2. These are reasons to match world settings when comparing a
standalone Rust harness with Godot. Source compatibility alone does not make their
numerical setups equivalent.
[Core defaults](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/integration_parameters.rs#L406-L435),
[addon defaults](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_project_settings.rs#L99-L120).

## CCD semantics and editable static geometry

Automatic CCD for fast dynamic bodies against fixed geometry was already present
in the baseline. Explicitly enabling CCD adds sweeps against kinematic and dynamic
targets. Setting global `max_ccd_substeps` to zero disables CCD altogether. In the
addon, Godot's non-disabled 2D CCD modes are reduced to the same boolean, and the
getter reports `CAST_RAY` for either enabled choice. They should not be interpreted
as two distinct Rapier algorithms merely because Godot names two modes.
[Baseline CCD contract](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/CHANGELOG.md),
[Godot mode mapping](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_server_impl.rs#L1120-L1145).

The modern fixed-target cache invalidation is especially relevant to terrain that
changes while no currently active body triggers CCD. The multistep corrections
also affect predicted bounds and fast-motion classification. These upstream fixes
do not compensate for an addon retaining an obsolete collider: a correct core
can still collide against geometry that its wrapper failed to remove. Consequently,
geometry lifecycle correctness must precede conclusions about modern CCD or
static-world speed.
[CCD fixes](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/CHANGELOG.md#L60-L74),
[compound lifecycle assessment](static-compound-lifecycle.md).

## Queries, contacts and refresh operations

There are three distinct operations to keep separate:

| Operation | What the source does | What it does not establish |
|---|---|---|
| Core `PhysicsWorld::detect_collisions` | Runs the collision pipeline using the world's prediction distance and updates broad/narrow phase. | No dynamics integration; compatibility with every immediately preceding/following operation still needs validation. |
| Core nonpositive-`dt` physics step | Applies user changes and contact updates, maintains the solver contact graph, then returns before dynamics, CCD and tears. | Not a universal substitute for ordinary positive-time stepping or an addon refresh API. |
| Addon `space_update_queries` | Scans enabled modified colliders, derives world pose from parent/local pose, updates collider pose and broad-phase AABBs. | Does not run the core collision pipeline, solve contacts or advance kinematic targets. |

[Collision-only helper](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_world.rs#L171-L186),
[zero-time path](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_pipeline/substep.rs#L470-L483),
[addon query refresh](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L493-L544).

The addon saves a clone of the original broad phase before its first intervening
query refresh and restores that saved phase before the subsequent physics step.
This preserves simulation change processing while making edited geometry visible
to queries. It also introduces a state/copy cost that must be measured for large
worlds rather than called free. The saved broad phase is represented in serialized
physics objects, which is one reason this addon interval changes snapshot data.
[Saved-query phase field](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L151-L159),
[restore before step](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L297-L303).

Parry's subshape identifiers improve source geometry provenance, but the addon
must translate a compound part back to a Godot shape index and preserve that
mapping after mutation. A subshape identifier, a collider handle, a Godot shape
RID and a cell/material identifier are different lifetimes. No caller should
persist them interchangeably. The observed anchor-removal problem belongs to
this wrapper lifecycle, while upstream reports about collision-only initialization
or zero-time broad-phase updates are separate leads. One should not use one report
as proof of the other.
[Mapping and lifecycle](static-compound-lifecycle.md),
[retained issue reports](../../../audits/2026-11-30-rapier-renaissance-001/upstream/selected-issue-reports.json).

## Sleeping, replay and snapshot restoration

Sleep eligibility is a component-level physical state in the baseline and modern
core. A pile can remain active because an attached/contacting participant moves,
even if most body velocities look small. Conversely, actual displacement rather
than residual solver velocity can permit sleep. Tests should distinguish forced
sleep, natural sleep, contact-induced waking and application impulses. Checking
only `body_get_state(SLEEPING)` at one instant cannot establish energy behavior or
long-term stability.
[Activation semantics](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/rigid_body_components.rs#L1316-L1477).

The addon's `enhanced-determinism` feature is always enabled for all four Rapier
package variants. Matching precision, SIMD width, block-solver behavior, inputs,
entity ordering, engine glue and source/build identity remains necessary for a
meaningful replay claim. Deterministic solver arithmetic alone does not determine
Godot callback order, native worker publication, wall-clock scheduling or external
randomness. This dossier treats determinism as a property to measure under a
defined complete configuration, rather than a synonym for a Cargo feature.
[Addon features](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/Cargo.toml#L47-L57),
[upstream feature contract](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/CHANGELOG.md#L259-L268).

Core 0.36 explicitly rejects previous-version snapshot compatibility. Even within
one version, the addon import path has an additional dispatcher concern: it
constructs a new world, then replaces all physics objects from the snapshot. The
custom narrow-phase dispatcher is skipped by serde, so deserialization supplies
the default dispatcher. The addon comment describes separation rays losing
simulation contacts and says no setter exists. Exact Rapier 0.36.1 does have
`set_query_dispatcher`, which replaces only the dispatcher `Arc` and leaves the
contact graph in place. A narrow wrapper change could reinstall the addon's
separation-ray dispatcher after import; this is a source-supported opportunity,
not a qualified snapshot fix. Custom query workspaces and replay behavior still
need independent validation.
[Addon import](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L880-L903),
[core setter](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/geometry/narrow_phase/mod.rs#L457-L463).

## Integration choices supported by the evidence

The automatic upgrade surface includes rigid solver fixes, impulse reporting,
CCD changes and Parry query behavior. The addon-public surface additionally
includes manual query refresh, worker configuration, bulk transform access and
extra rigid parameters. CyberSand's accepted bridge already uses manual space
stepping, active-body lookup and batched transforms, followed by individual body
state refreshes. Availability of more bulk APIs does not by itself prove that
those individual reads are a bottleneck or that all state can be removed.
[Accepted bridge step](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd#L739-L788),
[lexical API inventory](../../../audits/2026-11-30-rapier-renaissance-001/physics-api-main.json).

Modest wrapper candidates include additional PGS requests, explicit quarantine
reports, useful bounded bulk diagnostics and dispatcher restoration. These are
estimates of interface size, not claims that each change is safe without tests.
Topology-changing soft bodies, direct native ownership, material identity and
persistence remain substantial work. The official C interface makes that work
more concrete, while the current addon preserves an established Godot ownership
boundary. Both routes remain Draft/HOLD in this research.
[Soft bodies](soft-bodies.md), [direct C API](direct-c-api.md).
