---
title: RR002 multiple physics-space resource protocol
status: Current
document-kind: reference
scope: Resident pool resources and sequential world execution; no production partitioning redesign
related-documents: [README.md, measured-results.md, advanced-results.md, wrapper-mutation-source-review.md]
last-reviewed: 2026-11-30
---

# Multiple physics spaces

The accepted addon constructs a worker pool inside each physics world. That is
different from adding static chunk bodies inside one world. A future spatial
partitioning proposal must distinguish those choices before estimating resource
use or assuming independent worlds are cheap.

The current application already has a narrower reason for overlapping spaces:
[`PreparedPhysicalSession.prepare`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/prepared_physical_session.gd#L28-L58)
constructs a private SubViewport with a new World2D and a suspended candidate
assembly. The accepted owner survives until the later adoption transaction
retires it. This preserves failure containment and authority, and must not be
removed merely to reduce temporary resources. The source establishes overlap as
a possible lifecycle state, not continuous simultaneous simulation demand.

## Question and controls

Measure one, two, four and eight simultaneously resident spaces. Each has exactly
one noncolliding dynamic 8-by-8 square body, zero gravity/damping, sleeping
disabled, and initial velocity `(12,0)`. One shared Godot shape resource is
attached once to each body; actual installed shape counts are read back. Each
space receives 20 warm-up and 120 measured manual steps at 1/60 second. Calls
are deliberately sequential on the sole caller.

This first `spaces` profile changes total body count together with world count.
The follow-up `space-layouts` profile holds **eight total bodies** at the same
initial world positions and velocities, partitioned evenly across one, two, four
or eight worlds. It tests the same independent free-body problem with different
world ownership. Exact final-state equality across layouts is checked by the
reducer. The distinction prevents the initial profile from being mistaken for a
fixed-body-count comparison.

The experiment tests:

- Whether resident thread count grows as predicted by per-world ownership.
- Space/body creation and full teardown cost at bounded space counts.
- Sequential aggregate step/flush work when the same total body count is split
  among independent worlds.
- Process virtual size versus resident memory and teardown quiescence.
- Correct known body motion in every world, without dropping work to reduce cost.

The instrument does **not** call PhysicsServer concurrently, redesign resource
ownership, or claim that all resident pools are runnable simultaneously. Its
Worlds do not exchange collisions, constraints or cells. Cross-partition contacts
would require a separate architecture and correctness investigation.

## Measurements and limits

For every admitted world, record space-plus-body admission time followed by a
Linux process-status snapshot. Record aggregate sequential `space_step` and flush
durations on every measured loop, plus the whole measured loop's wall duration.
Validate finite final state and known displacement independently for every body.
The 0.01-pixel numerical check is a fixture sanity bound for float accumulation,
not a product acceptance threshold.

Thread count, VmRSS, VmSize, VmData and VmStk are process-status observations with
their OS units retained. They are not precise allocator ownership or per-thread
stack-commit measurements. Shared library residency, caches and allocator arenas
can make the first admission different from later admissions. VmSize is virtual
address space, not physical RAM consumed. Process context-switch counters are
stored only as reported by `/proc/self/status`; they are not a complete sum of
every worker's context switches.

Teardown frees dynamic bodies, the shared shape and spaces, then records both
immediate and ten-millisecond-quiescent state. Last-body retirement may invoke the
separate empty-world reset identified in the lifecycle experiment. Consequently
this teardown timer includes more than destroying the retained worker pool.
Persistent allocator memory after teardown is not itself a live worker leak.
Any suspicious trend needs repeated bounded cycles and a longer stated
quiescence control before attribution.

Linux metrics are explicitly unavailable on the Windows version of this
instrument. The same fixture can still check mechanical execution there; owner
thread/memory evaluation needs Windows-specific accounting before quantitative
resource comparisons. Nine hosted logical CPUs are not the owner's six physical
cores, and idle resident thread counts cannot demonstrate SMT oversubscription.

## Reproduction

```text
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile spaces --output spaces.json
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile space-layouts --output space-layouts.json
```

Three shuffled fresh-process repetitions are the default. Each process has a
90-second timeout and at most eight spaces. Selected accepted binaries are
verified and remain unchanged. The disposable project uses private application
data/config directories, so this apparatus does not read or alter an owner's
saved application profile. Source, configuration, raw samples and runtime hashes
are retained as for the other server profiles.

## Linux allocator diagnostic

The `allocator-spaces` profile repeats eight worlds/eight bodies with default
child allocator configuration and `MALLOC_ARENA_MAX=2`. It is explicitly limited
to Linux/glibc and records the experimental environment. Runtime bytes and body
states remain controlled. The experiment asks whether a large VmSize increase
is sensitive to allocator reservation; it does not prescribe an application
environment change or treat VmSize as resident RAM. Thread counts, immediate and
quiescent teardown, RSS and final states remain separate observations.

```text
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile allocator-spaces --output allocator-spaces.json
python tools/rapier_renaissance_002/computational/analyse_spaces.py spaces.json space-layouts.json --output spaces-analysis.json
```

The retained allocator batch overlapped a brief sibling Python geometry process;
the [advanced report](advanced-results.md) therefore makes no allocator timing
improvement claim. Virtual reservations changed strongly while all six final
states remained equal and thread counts returned to baseline. This is a
resource-attribution control, not a long-running leak qualification.
