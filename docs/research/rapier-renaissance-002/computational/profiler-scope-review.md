---
title: RR002 wrapper profiler availability and measurement scope
status: Current
document-kind: reference
canonical-for: [rr002-computational-profiler-scope]
scope: Frozen-source observability review; no profiling runtime build or production change
related-documents: [README.md, bottleneck-attribution.md, interface-inventory.md, opportunities.md]
last-reviewed: 2026-11-30
---

# What the wrapper's existing profiler would measure

The accepted Linux and Windows binaries do **not** select the addon's `profiling`
feature. Their internal profiler functions compile to no-ops. The executed
application and server probes therefore report their declared external timing
scopes; they do not silently possess separate broad-phase, narrow-phase or
constraint-solver measurements. This source review examines the available
instrumentation before recommending an experimental rebuild.
[Accepted Linux provenance](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/addons/godot-rapier2d/runtime-provenance.linux.json),
[Windows provenance](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/addons/godot-rapier2d/runtime-provenance.windows.json).

The source is addon commit `172c66f5a88bf1164c2b8cf2d775ed889edefd75`.
[inspect_profiler_contract.py](../../../../tools/rapier_renaissance_002/computational/inspect_profiler_contract.py)
reads exact Git objects and emits a
[source/provenance receipt](evidence/profiler-source-contract.json), including
file hashes, feature lists and symbol line anchors. It does not compile Rust or
run a physics process.

## Scope and denominator map

| Observation | Scope in the frozen source | Event denominator and interpretation |
|---|---|---|
| Application `last_step_time_ms` | The static `space_step` call | One call; includes wrapper entry/preparation and engine work, excludes the subsequent explicit transform batch, flush and registered-body readback |
| Profiler `Step` | `PhysicsWorld::step` | One world step; narrower than the complete exported space call |
| Profiler `Solver` | Rayon pool installation and the whole Rapier `PhysicsPipeline::step` | One pipeline call; includes pipeline phases and waiting, not only constraint solving |
| `ActiveSync` | Iterate active bodies and update wrapper observations | One world-step scope |
| `Events` and its collision/contact-force children | Nested event processing | Parent and children overlap; adding them double counts |
| `Fluids` | Optional Salva fluid pipeline | Only recorded when that world has Salva fluids; this is not CyberSand cellular Water timing |
| `FlushQueries`, `FlushCollect`, `FlushDispatch` | Whole flush and nested collection/dispatch | One corresponding flush scope; parent and children overlap |
| `FlushCall` | A dispatched body-state callback's callable invocation | One invocation, potentially many per flush; not automatically the total callback time per flush |

The application boundary is in
[`CyberRapierPhysicsBridge.step`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd#L739-L767).
Internal scope placements are in
[`PhysicsWorld::step`](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/physics_world.rs#L226-L346)
and [`RapierSpace` callbacks/flush](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/spaces/rapier_space.rs).
All these internal timers use elapsed `Instant` time. They are wall durations,
not summed worker CPU time. A parallel call can consume more CPU-seconds than
its elapsed duration.

## Means cannot be treated as a joined per-step trace

Each span has one **global** elapsed-time sum and event count. Reading a monitor
swaps both accumulators to zero and returns sum/count. The headless reporter
also reads/resets them every 120 report opportunities. Different consumers and
read times therefore define different averaging windows. Per-world gauges are
stored into global last-written slots; they are not an aggregate census of all
live worlds. There is no world ID or completed-step identity in these values.
[Accumulator, monitor and reporter implementation](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_profiler.rs).

Even a single reader and world do not make every mean subtractable. `FlushCall`
increments once for each body-state callable; `FlushDispatch` increments once
for the complete dispatch scope. As an **algebraic example, not a measurement**,
a ten-microsecond dispatch containing two calls totaling six microseconds has
four microseconds of other dispatch work. Subtracting the three-microsecond
per-call mean from the ten-microsecond per-dispatch mean incorrectly gives seven.
The correct subtraction requires aligned totals and their event counts. The
same caution applies to conditional fluid spans and differently nested events.

This limits a simple proposal to use existing `rapier/*` values as proof that
Godot callback overhead, constraint solving or fluid work dominates a particular
CyberSand transaction. The values could be useful exploratory monitors after
build validation, but their names alone do not define those application scopes.

## Build availability is also a separate check

The frozen `SPANS` table declares array length **12** but contains **11** entries,
matching eleven enum variants. The source-review instrument reproduces that
inconsistency directly from the pinned Git object. No profiling-feature build
was attempted in this mission; no measured compiler-failure claim is made. An
instrumented candidate needs to resolve and build-verify that source before
advertising the profiler. The inconsistency is inside the excluded feature and
does not describe the accepted binaries' executed path.

## A useful successor instrumentation contract

A diagnostic build should retain one immutable observation per named world and
completed outer step, with raw duration totals, event counts and an explicit
nesting map. Optional consumers should read copies of that observation rather
than redefine its window by clearing shared accumulators. Distinguish the
whole Rapier pipeline from its collision and constraint phases, and retain
callback count alongside callback time. Record native owner/sample/epoch
identities at the application boundary so internal work can be associated with
the correct transaction.

Compare that build against unchanged accepted bytes on identical completed work
and mechanical trajectories. Timestamp calls, atomic accounting, gauge scans,
formatting and reporting can perturb the measured execution. Preserve the
instrumentation level and output frequency in variant identity. This is a
bounded observability proposal for later qualification; it does not implement
an engine profiler redesign or repeat the companion's upstream repair work.
