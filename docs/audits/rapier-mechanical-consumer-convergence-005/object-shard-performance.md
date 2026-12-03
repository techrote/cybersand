# Actual coherent-material performance campaign

`godot/tests/benchmark_object_shard_owned.gd` measures the cumulative material
consumer through the supported production owner APIs. It performs no independent
solver advancement and supplies no synthetic native acknowledgement.

## Workloads and measurements

The full campaign has 32 profiles: populations 0, 1, 2, 4, 6, 8 and 12 with
native workers 1, 2, 4 and 6 at four segments per interval, followed by the
four-body/one-native-worker specimen at one, two, eight and sixteen segments.
Each nonempty body contains 90 actual Wood cells. Bodies start above a native
floor and can contact each other; the twelve-body layout forms four three-body
stacks. Native material and mechanics advance through the same owner, with one
native semantic tick and an aggregate mechanical duration of 1/60 second per
completed interval.

Each profile retains 48 measurements from its fresh falling population,
continues ordinary gravity/contact to interval 180, then retains 48 settled
measurements. Actual active/sleeping counts are recorded throughout; sleep is
not forced. Nonempty profiles then remove six witnessed structural cells, apply
and verify each resulting collider/mass/centre-of-mass/inertia update, admit the
separated fragment, deliver a finite upward impulse and retain 32 measurements
of continuing fragment mechanics. Exact material accounting and clock
relationships are checked alongside these operations. Every profile shuts down
its owner and releases its scene/world resources.

The raw rows separate total interval cost, population synchronization, native
preparation, segment delivery and observation, actual solver advancement,
actual query flushing, completed-observation flattening, native completion,
inclusive native occupancy, native contact capture, chemistry, discovery and
terrain generation. Mutation records include witnessed native-edit cost,
actual mechanical geometry installation and terrain reconciliation. Each phase
retains all raw timing samples, population samples and empirical nearest-rank
p50/p95/p99/worst summaries. Native accounted storage and Godot tracked static
memory are labeled separately; neither substitutes for full process RSS.

## Interpretation

Timing scopes are nested. Solver, query and observation costs are inside the
segment method; native contact capture is inside occupancy; geometry/terrain
installation is inside population synchronization. Adding these columns would
double count work. The attached native route does not separately instrument its
geometry rebuild or World-only tick with the standalone `geometry_ns` and
`world_ns` counters. Those values are explicitly unavailable here; actual
native edit and completion methods are measured inclusively instead.

“Cold” refers to a fresh World and material population within a reused process.
It excludes engine startup, library loading and graphical rendering. The
reported interval throughput excludes the campaign's out-of-band diagnostic
snapshots, but includes its light per-method timing instrumentation. It is not
graphical FPS and is not a legacy/owned comparison. No universal performance
improvement can be inferred from these absolute measurements. Native workers
are changed independently; the selected mechanical addon configuration is
retained.

Run the full campaign with:

```text
godot --headless --path godot --script res://tests/benchmark_object_shard_owned.gd
```

`-- --material-performance-quick` selects the zero-body and four-body, one-native-
worker/four-segment profiles for apparatus validation. The original two-profile
diagnostic validation completed 3,796 checks without failures. Full cumulative
measurements are retained separately with exact engine, native library, backend
library and GDScript source hashes. Raw terminal records begin with
`OBJECT_SHARD_OWNED_PERFORMANCE_ROW`; the final process summary is
`OBJECT_SHARD_OWNED_PERFORMANCE`.
