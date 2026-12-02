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

The subsequent isolated ABBA comparison used four processes per backend at
each population, 576 first refreshes and 4,608 unchanged refreshes in total.
Every physical and snapshot-byte oracle passed. The retained distributions in
`production-query-evidence.json` compare cumulative donor library `0ef754be…`
with production library `902f32a5…` under the same pinned engine and fixture:

| Colliders | Unchanged p50, donor → production (µs) | Unchanged p95 (µs) | Unchanged p99 (µs) | First refresh p50 (µs) |
| --- | --- | --- | --- | --- |
| 32 | 6 → 1 | 7 → 1 | 30 → 2 | 8 → 9 |
| 256 | 48 → 1 | 84 → 1 | 140 → 2 | 61 → 63 |
| 1,024 | 234 → 1 | 364 → 2 | 440 → 4 | 270.5 → 287 |

These are explicit query-refresh costs, not coupled throughput or rendering
FPS. Samples below the timer's one-microsecond resolution are retained as zero;
they do not establish zero execution cost. The remaining first-refresh cost
still scales with collider population. Reproduce with `query_reuse_compare.py`
using `--godot`, `--baseline`, `--candidate` (the build-artifact directory), and
a new `--output` directory.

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

An additional parameter study executes the frozen #854 flight script and
reader unchanged: 20 specimens per process, two repeats at six allowed-error
treatments, for 240 observations and 2,880 manual integration steps. The actual
registered setting is read back, every other solver setting must stay equal,
and the default/explicit-default physical traces must match. All apparatus
checks passed; every missing-barrier and disabled-CCD control was detected.
The original-size fixed/kinematic/dynamic penetration failures remained at
every treatment. Reducing normalized allowed error to 0.001 additionally broke
the previously passing tiny-shape cases. Both-bullet exclusion remained
visible. This rejects a global error-setting adjustment as a closure claim.
`production-ccd-parameter-evidence.json` records source/runtime identities,
individual dispositions and exact raw-receipt hashes. The source-level cause
of each trajectory remains a separate question from this parameter result.

```sh
python3 research/rapier-backend-repair-001/ccd_parameter_study.py \
  --godot GODOT --backend BACKEND --output CCD_STUDY
```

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
change the runtime library or lock. The admitted source and actual executable
are retained with the receipt for independent archive verification. This
executable is not shipped as Godot.

Hosted run 46833415254 exposed an apparatus admission error on Windows: default
Git checkout converted this directory's Rust fixture to CRLF, so its strict
comparison to the committed LF blob refused before compilation. The failed
receipt remains failed and contains no lifetime observations. A scoped
`.gitattributes` rule now preserves exact LF Rust bytes on Windows; the byte
comparison was not relaxed. The corresponding Linux lifetime witness passed.
Backend construction and the 162/128 actual-engine campaigns had completed on
both hosts before the Windows apparatus refusal.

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

The first local campaign passed all eight processes. A subsequent 96-cycle,
1,024-body ABBA completed all 384 physical World lifetimes but failed resource
admission because one control's live phase had only one sampled observation;
the frozen reader requires two. Its complete raw output remains retained.
The full ABBA was repeated with a 25 ms external sampler instead of 50 ms,
without changing physical work, observation holds, or the required phase census.
That separate repeat passed: 384 Worlds and 393,216 admitted body lifetimes.

Across the valid long repeat, every retired-phase median returned to 13
threads. Sixteen-cycle retained-RSS medians rose by 2.99/3.69 MB for the two
donor processes and 5.44/2.82 MB for the two production processes from the first
to final block. Changes between the final two blocks were 0.006/0.268 MB for
the donor and 0.539/0.238 MB for production. The larger first production repeat
is retained. These finite-lifetime observations show slowing growth, without
proving either an allocation leak or universal reclamation. The raw-core weak
ownership witness supplies a different, scoped payload-release measurement.
`production-resource-evidence.json` keeps the complete process identities,
summary hashes, sampled retention summaries and failed-campaign disposition.

Use `--counts 1024 --cycles 96 --sample-seconds 0.025` to reproduce the long
resource campaign. Changing external sample cadence cannot turn an already
invalid historical process into a valid one.

`resource-donor-consumption.json` records the intact completed Linux and Windows
donor resource campaigns from run 46792623677. Each had 112 instrumented coupled
processes, 28 paired profiles and 192 additional World lifetimes. Those original
runtime identities remain distinct from subsequent production repairs.

## Independent hosted archive admission

`audit_hosted.py` reads a retained original ZIP without replacing its bytes. It
checks the pinned archive digest and member CRCs, exact Git source/tree, selected
build lock and patch identities, all archived runtime/log hashes, compiler and
engine attribution. It then recomputes all 162 original and 128 supplemental
physical oracles from raw stdout with source-matched readers. Exploratory CCD
failures remain separate from the 108 required mass/query passes. Core lifetime
results, negative controls and any archived executable are checked independently.

```sh
python3 research/rapier-backend-repair-001/audit_hosted.py \
  --archive ORIGINAL_ZIP --archive-sha256 ARTIFACT_DIGEST \
  --expected-source SOURCE_SHA --platform windows --run-id RUN \
  --artifact-id ARTIFACT --output NEW_AUDIT_JSON
```

The a8949036 Linux archive passed this audit. Its Windows counterpart correctly
refused the unexecuted lifetime gate described above; a deliberate wrong-digest
control also refused. An archive audit is distinct from fresh engine execution
and from the owner's physical graphical acceptance.

The source-exact successor at `5543d7208e9f0b3c741facaae33416a2820ba317`, run
46837920524, passed the complete independent audit on both Linux and Windows.
Each original ZIP contains 162 passing original observations, 108 required
supplemental passes, 16 exploratory CCD clamps, four retained transverse CCD
misses, 12 passing core lifetimes, and six detected held-owner controls. The
actual core executable is now archived and its digest verified on both hosts.
`production-hosted-evidence.json` retains both the earlier failed apparatus
disposition and these successful successor identities; no receipt is replaced.

## Pair-contact World identity

Rapier body handles are local to a World. Two different Worlds may allocate the
same slot and generation, so comparing or looking up only the handles does not
identify a physical pair. The addon pair-impulse getter previously used the
first body's World with the second body's bare handle. A foreign body could
therefore return the impulse of an unrelated local contact. The production
patch `addon-0.35.2-contact-world-identity.patch` requires both bodies to belong
to the same World before reading pair impulses. Refused foreign pairs retain
the getter's existing zero result. This does not change contact solving or
establish a complete impulse ledger across CCD substeps.

`cross_space_contact.py` runs six repeated two-World lifetimes with overlapping
handle slots, distinct masses and velocities, and a physical impact in each
World. It independently compares same-World impulses with mass times observed
velocity change, then requires all cross-World pair results to be zero. It also
checks repeated reads, binary snapshots, detached/reinserted membership,
exactly one explicit step per World, and complete resource retirement. A
failure of those positive controls invalidates the fixture rather than being
reported as a passing isolation result. The source-exact baseline at
`69b0e6474198f6c62c149c2676c0b1cb83b85937` produced six valid failing rows;
every cross-World read aliased a real local contact. That negative receipt is
retained separately from corrective qualification.

```sh
python3 research/rapier-backend-repair-001/cross_space_contact.py \
  --godot GODOT --backend BACKEND_DIRECTORY \
  --expected-build-source SOURCE_SHA --output NEW_EVIDENCE_DIRECTORY
```

The runner verifies the source-built backend manifest, all current build
inputs, the exact Godot executable, and committed apparatus bytes. The Linux
and Windows selected-backend workflow runs this additional gate without
altering the original 162-observation oracle or its supplemental expectations.

The corrective source `81aed514a61d370198828db8937bd23d234533c8` passed the same
six valid isolation rows on local Linux with actual Godot 4.7. All foreign
impulses became zero while every local analytical impact and read-only control
remained valid. Its unchanged 162-row boundary oracle, 108 required supplemental
observations, and 12 core ownership lifetimes also passed. The four exploratory
transverse misses remain failed. `completion-contact-isolation-evidence.json`
retains the baseline and corrected raw results, exact build manifests, and the
separate failed lifetime invocation that omitted the existing cache argument.
These are local Linux observations, not hosted Windows qualification.

Independent review caught a Windows harness identity mismatch before hosted
execution: the console launcher and the engine process are different files.
The corrected reader binds both to the committed official Windows hashes and
compares the in-process receipt with the engine executable. The Linux repeat
at apparatus source `ae682a8af55bd1ac104f43be71b68611916a3ed6` passed without
changing any physical oracle or the candidate runtime.
