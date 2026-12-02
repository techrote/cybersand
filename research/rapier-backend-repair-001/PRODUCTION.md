# Selected-line production corrections

This supplements the frozen backend-repair laboratory. It keeps Godot 4.7,
addon 0.35.2, Rapier2D 0.35.1, and the cooperative deferred-BVH join correction.
`production-repair` applies the qualified `boundary-repair` patches first.
It does not adopt the Rapier 0.36 migration. Runtime admission remains Draft/HOLD.

## Fully authored mass before the first wrench

The selected addon defers auto-computed mass properties and flushes them before
an immediate wrench. Its fully authored mass/COM/inertia branch previously
applied additional mass properties without recomputing the effective inverse
mass. There was no deferred flag for the wrench path to flush. At cold
attachment, the first linear and angular response could therefore be zero.
Subsequent authored changes could use old effective properties.

`addon-0.35.2-authored-mass-readiness.patch` sends this branch through the existing
forced mass publication path and removes a superseded deferred update. Authored
COM and inertia remain authored; automatic mass calculation remains on its
existing path. No physical step is performed. This is a response correction,
not an attachment-order workaround or a claim based only on public getters.

The supplemental analytical witness covers pre-attachment and post-attachment
authoring, awake and sleeping mutation, geometry replacement, and detachment/
reattachment. It checks central impulse, offset impulse, single-step force, and
torque impulse with a rotated nonzero COM. Expected linear response is `J/m`;
expected angular response is `cross(application_offset - rotated_COM, J)/I`,
or `angular_impulse/I`. Immediate and completed velocities, unchanged immediate
pose, explicit step count, and inverse-property reporting are separate evidence.
Godot 2D positions use project distance units, velocities distance units/second,
angular velocity radians/second, and force impulse equals force times the
explicit 1/60-second tick.

## Reusing an unchanged transient query view

The original boundary correction builds a separate collider/BVH query view so
queries after admitted edits can observe current geometry without advancing
time or mutating captured authoritative state. Repeated explicit refreshes
previously discarded and rebuilt that view even without any intervening edit.

`addon-0.35.2-query-view-reuse.patch` retains a successful view while its length
unit and prediction-distance parameters match. Every ordinary mutable World
access retains conservative invalidation. This patch makes no narrower claim
about which physical mutations can safely preserve a view. Capture continues
to exclude derived query data.

The supplemental fixture records the first refresh and eight unchanged
refreshes after each of 24 relocations at 32, 256, and 1,024 colliders. Every
epoch checks current hit, old-location absence, and exact snapshot-byte equality.
Retirement must invalidate the view and remove the retired object from queries.
Raw microsecond samples are retained; correctness has no performance threshold.
Timing from concurrent correctness campaigns is not an isolated comparison.

## Publishing completed solved contacts

The retained adversarial machinery reduction distinguishes physical impact from
point publication. The selected addon reevaluated approach using post-solve
velocities and could drop a point with a real nonzero solver impulse once the
solver had removed the closing velocity. At the configured distance boundary,
translations of the same fixture produced different contact receipts while
their physical momentum transfer remained valid.

`addon-0.35.2-solved-contact-publication.patch` publishes a point with a positive
normal impulse when that point belongs to the current manifold's solver contact
list and impulse computation is enabled. Requiring current membership excludes
cached impulses on points the solver did not select. Zero-impulse predictive
points retain the original distance/approach filter. Contact reporting caps,
collision filtering, and force-event thresholds are unchanged. This modifies
completed-state observation, not integration, geometry, or solver tolerance.

The frozen machinery positive and deliberate negative controls remain the
authority for its actual-engine qualification. A physically successful impact
alone does not qualify its required contact receipt.

## CCD applicability remains explicit

The existing fixed-target cache invalidation correction is preserved. The
supplemental one-step cases cover fixed, stationary dynamic, collinear moving
dynamic, and transversely crossing dynamic targets. A noncolliding free-flight
control checks the intended distance and velocity before any collision finding
is interpreted. These are exploratory applicability rows, not admission PASS
claims for complete collision response.

The selected core treats dynamic/kinematic targets as stationary at their
end-of-step pose and queries ordinary target AABBs. A transversely moving target
can therefore cross the projectile mid-step and be missed. A relative-motion
cast alone would not repair conservative candidate discovery or ensure a
reciprocal contact response after the target finishes its step. This limitation
is retained in the failure ledger; no speed cap, enlarged geometry, or extra
solver substeps are introduced to hide it.

An earlier local apparatus attempted 60,000 units/second, above the runtime's
40,000 cap, and did not reach its intended target in the one-step horizon. Its
20 CCD rows are CONTROL_INVALID; their old apparent `ok` values are not product
evidence. The original receipts and tested script bytes remain preserved in
`boundary-supplement`. Mass and query rows from that campaign are unaffected.
The corrected fixture uses 30,000 units/second and its free-flight control must
succeed. Comparisons must use matched corrected scripts.

## Reproduction

Build the exact locked selected variant:

```sh
python3 research/rapier-backend-repair-001/build.py \
  --variant production-repair --workspace BUILD --output BACKEND --godot GODOT
```

Run the original 162 observations without altering their source or oracle:

```sh
python3 research/rapier-backend-repair-001/run.py \
  --godot GODOT --library LIBRARY --output ORIGINAL --label production-repair \
  --library-origin source-build --workers 1,4 --repeat 3 --expect boundary-repair
```

Then run the supplemental 128 processes:

```sh
python3 research/rapier-backend-repair-001/production_run.py \
  --godot GODOT --library LIBRARY --output SUPPLEMENT \
  --variant production-repair --workers 1,4 --repeat 2
```

`--variant boundary-repair` preserves valid natural negative product results
while failing on incomplete execution, diagnostics, or invalid controls.
The production variant additionally requires all 96 mass and 12 query processes
to pass. The 20 CCD applicability processes remain separately visible. The
selected addon computes its own pool size from performance-core count and does
not read `GODOT_RAPIER_NUM_THREADS`. The preserved labels 1/4 identify repeated
processes; they do not establish different Rapier worker counts or actual solver
work. Native World worker configuration in coupled campaigns is separate.

`rapier-build.json` records exact build-source/tree, patch identities, compiler,
engine, library, and both core and cooperative-join receipts. The supplemental
runner records engine/library and every tested apparatus file hash, complete
stdout/stderr, raw query timings, and all physical observations. A source hash
for a built backend is distinct from the source hash of a subsequently added
qualification fixture.

For repeated local source-exact builds, `build.py --target-cache PATH` can reuse
Cargo's compilation cache. Source and final artifact directories must still be
new; all source, dependency-lock, patch, engine, core and join checks still run.
The cache is not a runtime artifact and cannot replace a build receipt.

## Shared geometry and repeated World retirement

`core_lifetime.py` compiles a separate executable using the already-built addon's
exact dependency graph, patched selected core, compiler, and release settings.
Its 12 World lifetimes cover shared compound primitives, disabled colliders,
replacement, ordinary detachment, body-generation reuse, prepared but unadmitted
colliders, a cloned collider observation, and retirement. Weak references verify
that geometry payloads remain alive while a legitimate observation owns them
and are released after their final owner retires. Six deliberate retained-owner
controls detect live geometry even with zero registered body/collider rows.

This is a scoped raw-core ownership witness. It is separate from actual Godot
addon ownership tests and from host RSS. The selected Parry constructor rejects
arbitrary nested composite shapes; applications must admit supported primitive
compound children or separate body shape slots. The fixture does not fabricate
support for nested composites or simulate an actual out-of-memory failure.

```sh
python3 research/rapier-backend-repair-001/core_lifetime.py \
  --workspace BUILD --backend BACKEND --godot GODOT --output CORE_LIFETIME
```

Pass the same `--target-cache PATH` if the original build used one. The runner
checks exact source and dependency identities before compilation, requires a
complete positive/retained-owner census, and verifies that the probe did not
change the runtime library or lock. This executable is not shipped as Godot.

`tools/rapier_backend_resource/production_churn.py` runs the original #856
`churn.gd` and `monitor.py` unchanged against the qualified cumulative backend
and the exact production candidate in ABBA order. Its default eight processes
cover 192 World lifetimes and 122,880 admitted body lifetimes at populations 256
and 1,024. Every World has live, refreshed, and retired observation phases;
immediate and integrated query footprints and complete retirement are required.

```sh
python3 tools/rapier_backend_resource/production_churn.py \
  --godot GODOT --baseline CUMULATIVE_LIBRARY --candidate BACKEND \
  --expected-build-source SOURCE_SHA --workers 4 --output RESOURCE
```

The runner verifies the original artifact hashes and current build-input blobs
against the exact build source. The apparatus itself must match its committed
source. Deliberate input drift must refuse execution. It retains raw process-tree
RSS, per-thread CPU samples, phase distributions, and post-retirement slopes.
These descriptive observations have no arbitrary leak threshold and are not
throughput results; allocator retention and shared-page accounting remain
possible explanations. The worker argument preserves a request label, not a
supported selected-addon setting. Present threads or sampled CPU progress do
not establish useful solver participation.

`resource-donor-consumption.json` records the intact completed Linux and Windows
donor resource campaigns from run 46792623677. Each had 112 instrumented coupled
processes, 28 paired profiles and 192 additional World lifetimes. Those original
runtime identities remain distinct from subsequent production repairs.
