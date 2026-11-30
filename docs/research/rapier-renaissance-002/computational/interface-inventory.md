---
title: RR002 PhysicsServer interface inventory and exact packing experiment
status: Current
document-kind: reference
scope: Source-derived boundary calls, observation semantics and controlled method-level research
related-documents: [README.md, measured-results.md, opportunities.md]
last-reviewed: 2026-11-30
---

# Mechanical interface inventory

PhysicsServer cost is distributed across the transaction. Counting source calls
is useful for choosing experiments, but a call count is not a measured time or a
proof that removing it preserves authority. This inventory refers to accepted
main `2e8d81dd9510657e537e52a6e9e493e9576bf89c` and its selected addon.

## The ordinary bridge boundary

In [`CyberRapierPhysicsBridge.step`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd#L739-L768),
one manual static `space_step` call is followed by one active-body list call, one
active-transform batch call, an explicit query/callback flush, and three state
reads for every registered body. The step timer ends before those latter phases.
The batch can be empty while registered-body readback remains. Workbench actor
control, equipment observations and presentation can have additional reads;
this is not a complete count of every application call.

Geometry installation creates shape resources, assigns geometry, attaches them
with local transforms, updates mass/COM/inertia, reads state and retires old
resources according to the owning bridge. A single high-level shape operation
can invoke many wrapper/engine operations. The separate mutation review records
that source path. Static terrain chunks are bodies inside a shared space, not
independent worlds or separate worker pools.

## Workbench sample publication

[`pack_sample`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_physics_bridge.gd#L119-L160)
uses one current physical owner per part, with one or more occupancy proxies.
Let **B** be physical parts and **P** the total rectangle proxies. The packet has
17 doubles per proxy, but inertia, history, drive and response authority remain
per physical part. Repeating mass in proxy records does not grant each rectangle
an independent rigid body or impulse owner.

| Operation inside one successful publication | Source-derived count |
|---|---:|
| `body_get_direct_state` | B |
| Explicit mass, inertia and friction parameter reads | 3B |
| Direct transform and local COM getters | 2B |
| Linear and angular velocity validity getters | 2B |
| Linear velocity x/y and angular velocity getters while emitting proxies | 3P |
| Project gravity setting and body-node gravity-scale property | B each, outside the PhysicsServer subtotal |
| Packed numeric values emitted | 17P doubles |
| Body metadata/history rows | B each |

The explicit PhysicsServer/direct-state getter subtotal is `8B + 3P`. Local
Vector2 components, Transform2D math, Dictionary operations and allocation add
work but are not included in that count. The per-proxy velocity accesses retrieve
the same part's current state repeatedly within a synchronous Main-thread method.
The source currently permits at most eight rectangles per part; larger compound
partitions in a different bridge must not be described as current Workbench proxy
admission.

Mass and inertia are deliberately read from authored server parameters because
provisional frozen bodies have zero inverse mass. Replacing those parameter
reads with inverse-state inference would change the provisional-owner contract.
Likewise, retained active-body transforms may omit sleeping bodies; equipment
parts and sample publication explicitly read current RID state for this reason.

## Response application

Workbench validates the complete copied packet's owner, response kind, geometry,
sample history, properties and bounded age before mutating any RID. For each
otherwise valid candidate body, direct-state reads obtain current pose/COM for
geometry guards and torque rebasing. A nonzero positional correction reads and
writes transform and linear velocity; it can zero velocity components opposing
the correction. Nonzero central/angular impulses each invoke their respective
server operation, followed by explicit wake when a correction or impulse exists.

These operations have mechanical meaning. A correction is not energy-neutral,
and a buoyant body receiving a nonzero support impulse is explicitly woken even
if its visible pose appears settled. Dry unforced sleeping measurements therefore
cannot establish floating-fleet sleeping cost. An interface optimization must
retain full-batch validation and per-body consumed-sample authority, rather than
partly applying a packet before discovering an invalid peer.

## Exact-method local cache experiment

The negative direct-state substitution result in the baseline does not answer a
different question: what is the cost of repeatedly reading a property already
available inside one synchronous packing call? The method-level instrument
extracts `pack_sample` exactly from the accepted Git object and checks unique
source anchors. It retains that unchanged method as control. The experimental
method introduces one local linear velocity and one local angular velocity per
body and uses those locals for validation and proxy emission.

This reduces the named getter subtotal from `8B + 3P` to `8B`; it does not cache
anything across calls or remove mass, COM, owner, history or packet fields. The
derived reduction is **3P getter accesses**, not a predicted timing improvement.
Both methods run in an explicitly minimal field scaffold around actual
RigidBody2D nodes and the selected Rapier space. The scaffold does not reproduce
full Workbench admission, native coupling or application scheduling, and is
classified accordingly.

Fixtures use 1, 16 or 128 bodies and either one rectangle or eight exact vertical
strips per 8-by-8 square. One versus eight strips preserves occupied geometry;
the performance comparison is between methods within the same fixture, not
between different proxy counts. Bodies have zero gravity/damping, known initial
linear/angular velocity and no contacts. Every installed shape is counted.

Each step advances the selected backend once, then invokes both methods on the
same current RID state with no intervening integration. First-caller order
alternates. Every returned packet's serialized bytes and retained history are
compared after both timed calls, including warm-up. The byte oracle's cost is
recorded separately. Both owners advance their own sample serial/history equally.
Three shuffled fresh-process repetitions use 60 warm-up and 300 measured steps.
The largest fixture is a prospective expanded-capacity workload, not a claim
about the default eight-logical-actor setup.

```text
python tools/rapier_renaissance_002/computational/run_workbench_pack.py --godot PINNED_GODOT --runtime-repo CHECKOUT --output workbench-pack.json
```

The output retains exact original/generated methods, hashes, runtime identity,
actual counts, final packet hashes, raw paired timings and failures. A successful
method-level result would justify testing the same narrow cache in the actual
application; it would not justify a broad interface redesign or predict an FPS
gain. Even byte equality here does not qualify asynchronous physics ownership,
which is outside the scaffold and current accepted Main-thread transaction.

## Native telemetry names need their actual definitions

The accepted native adapter's `active_blocks_last_tick` and
`scheduler_jobs_last_tick` both expose the **sum of material `phase_jobs`**. They
are not two independent measurements, and the former is not a unique spatial
block count. `eligible_blocks_last_tick` maps to scheduled cores. The Wave solver
has separate tasks/solved-chunk/round counters, so zero material phase jobs cannot
establish zero native work.

[`get_wave_flow_status`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_native_cell_world.cpp#L2635-L2780)
publishes requested/observed worker information, task-completion mode and
cumulative completed tasks/dispatches, Wave rounds, last task/solved-chunk counts,
and optional cumulative phase timing. Workbench already copies that dictionary
into the immutable native snapshot's `lab_context.wave_flow`. A research observer
can retain selected fields from the copied snapshot without crossing native
owner boundaries. Cumulative deltas need matching owner/generation and sample
timestamps; a startup inventory alone is not a measured-window task total.

Opt-in participation snapshots are separately rate-limited and carry their own
completed tick, World generation and collection time. Their definition is maximum
distinct task-claiming participants in one dispatch of that completed tick; an
inline nonempty phase counts the owner as one. They are not simultaneous execution
or CPU utilization. Preserve that scope when considering future resource budgets.
