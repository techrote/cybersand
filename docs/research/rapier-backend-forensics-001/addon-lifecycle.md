---
title: Rapier backend forensics — addon compound lifetime controls
status: Current
document-kind: research
scope: Source-bound Linux binary comparisons and Linux/Windows controlled cumulative source-patch qualification; Research/Draft-HOLD, not production migration or upstream contribution approval
canonical-for: [rapier-backend-forensics-addon-lifecycle]
last-reviewed: 2026-12-01
related-documents: [README.md, version-api.md, kernel-parallelism.md]
---

# Addon compound lifetime controls

**The official Godot Rapier 0.36.1 Linux binary still reproduces the compound
removal hazard that blocks an unconditional upgrade.** Fresh tests compared it
with CyberSand's exact selected repaired 0.35.2 Linux library on pinned Godot
4.7. All 180 processes completed with valid receipts and no captured harness
errors. The selected runtime met all 90 specified topology/contact checks;
the official newer runtime met 24 and failed 66. These are repeated observations
over 15 small fixtures, not 66 independent defects.
[Structured results](../../../research/rapier-backend-forensics-001/addon-removal/results.json)

The new comparison extends the predecessor's existing evidence with disabled
anchors, three-child compounds, repeated removal and clear-all controls. It is
an isolated RID-level fixture: no CyberSand scene, cellular World, bridge or
production settings are loaded. The initial source build ran out of disk space;
the later hosted campaigns compiled all four controlled variants on each OS
and completed 720 additional processes, as recorded below.

## Exact input and result custody

| Input | Identity |
| --- | --- |
| Accepted-main source | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Selected addon/core | Godot Rapier 0.35.2 / Rapier 0.35.1, with selected cooperative BVH repair |
| Selected Linux library SHA-256 | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Official candidate | Godot Rapier 0.36.1 Linux x86_64 editor library from its release archive |
| Official library SHA-256 | `9ac402459932a4c69ecccdbba5e65c7691ddb36edd42acc5a2f130aed65c8d75` |
| Official archive SHA-256 | `2fbe3bf3a4a528c9b9b845a9511a1e51415030f06e335f93d1ae93ce5ae5d870` |
| Inspected candidate source | Addon commit `7bd25b62de20078419f059e6a157df5ded350902` |
| Godot | `4.7.stable.official.5b4e0cb0f`, Linux x86_64 |
| Godot binary SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |

The selected binary was fetched from the exact accepted-main LFS object and
matched its recorded hash and size. The official archive matched GitHub's
release-asset SHA-256 before the Linux member was extracted. A binary comparison
does not establish that our source-patch candidate was built.
[Acquisition, predecessor and source-build record](../../../research/rapier-backend-forensics-001/addon-removal/source-origin.json)

Each variant ran three fresh processes for each requested thread label `1` and
`4`. **The labels are environment requests.** Official 0.36.1's recorded named
Rapier worker inventory matches the requests. The selected 0.35.2 addon does
not implement this environment control; its two labels are additional process
repeats, not proof of one- versus four-worker execution. Godot host workers are
also distinct from solver participation. The full decoded process records,
including source/binary identity in the companion summary and raw-output
hashes, are retained in
[observations.jsonl](../../../research/rapier-backend-forensics-001/addon-removal/observations.jsonl).

## Observed mutation controls

Entries below are query hit counts at the original child centers after a flush,
one positive step and five more positive steps. Each row represents six fresh
processes per runtime. All recorded physics/query fields agreed across those
six processes for the same runtime and fixture. This bounded repeatability is
not a coupled application replay guarantee.

| Fixture | Expected and selected 0.35.2 | Official 0.36.1 | Interpretation |
| --- | --- | --- | --- |
| Two children, remove anchor 0 | `[0,1]` | `[1,2]` | Removed footprint survives; retained footprint is duplicated |
| Two children, remove nonanchor 1 | `[1,0]` | `[1,0]` | Useful passing control |
| Three children, remove anchor 0 | `[0,1,1]` | `[0,2,2]` | Duplicate retained collision representation remains even when removed-center query disappears |
| Three children, remove middle 1 | `[1,0,1]` | `[1,0,1]` | Useful passing control |
| Shared shape resource, remove anchor | `[0,1,1]` | `[0,2,2]` | Not dependent on unique shape RIDs |
| Disabled child 0, remove enabled anchor 1 | `[0,0,1]` | `[0,1,2]` | Anchor is the first enabled compound member, not invariably array index zero |
| Single shape to zero | `[0]` | `[0]` | Noncompound removal control passes |
| Clear four shapes | `[0,0,0,0]` | `[1,2,3,3]` | Empty adapter shape list does not prove empty physics geometry |
| Repeatedly remove index zero | `[0,0,0,0]` | `[1,2,3,3]` | Positive steps between removals do not cure the lifecycle defect |

Freeing the entire body and stepping cleared all queried locations in these
query-transition fixtures. That bounds the observed orphan's lifetime; it is
not an endorsement of replacing ordinary production body mutation with destroy
and recreate. The snapshots also retain Godot's shape list, local transforms,
reported shape indices and subject-RID matches. Correct visible authoring state
can coexist with incorrect actual collider state.
[Per-process evidence](../../../research/rapier-backend-forensics-001/addon-removal/observations.jsonl)

## Actual contact consequence

The contact fixture places two small floor rectangles at `(0,100)` and
`(40,100)`, removes one, then drops a radius-2 dynamic ball over each former
footprint. Gravity is 980; it advances 180 manual 1/60-second steps and retains
contact impulses, states and intermediate checkpoints.

After **anchor removal**, the ball over the removed floor in the official
0.36.1 runtime stops at `y = 93.0068435668945` and sleeps. It records nonzero
contact impulse. In the selected 0.35.2 runtime it falls to
`y = 4476.115234375`, with downward velocity about 2939.99 and no recorded contact
impulse. The retained floor supports its ball in both versions. Removing the
nonanchor floor is a passing contact control in both versions.
[Contact rows and checkpoints](../../../research/rapier-backend-forensics-001/addon-removal/observations.jsonl)

This connects the query anomaly to real collision response. It is not merely
a stale editor display or a duplicate query result. The initial Linux binary experiment does not
measure product performance or qualify Web or owner hardware. The later Windows
source campaign is recorded separately below.

## Source explanation and separate adjacent defect

In the inspected addon's
[`recreate_as_compound`](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/bodies/rapier_collision_object_impl.rs),
one compound collider handle is stored on the first enabled member's record.
`remove_shape_idx` erases that record before `recreate_shapes` destroys colliders
reachable through the remaining records. The previous anchor handle is then
unreachable by this cleanup path. That source sequence explains the retained
geometry and duplicated new compound. It is an addon lifecycle defect; the
experiment does not show that raw Rapier's `ColliderSet::remove` is defective.

The one-way child controls expose a **separate initial placement problem**.
The declared children lie at x=0,40,80, but before mutation the newer runtime
returns counts `[2,1,0,0]` at x=0,40,80,92; the selected runtime returns the
expected `[1,1,1,0]`. The official runtime retains the wrong pattern after
remove/resize/replace in these controls. Because initial placement is already
wrong, these fresh rows cannot independently establish a later resize/replace
bug. Placement must first be repaired before isolating refresh semantics.

The source makes this adjacent issue reviewable: `recreate_as_compound` creates
an excluded child's own collider, stores its new handle, then calls
`update_shape_transform` with the earlier copied record, whose collider handle
is stale. The predecessor's
[static-compound investigation](https://github.com/techrote/cybersand/blob/5e3c44ee47e9a183af25dd4af3a872ed5661bfa2/docs/research/rapier-renaissance-001/upstream/static-compound-lifecycle.md)
preserves additional placement/refresh candidate diffs. This mission does not
claim those candidates qualified from our unmodified official-binary tests.

## Controlled source variants: completed hosted qualification

[Run 46558576195](https://github.com/techrote/cybersand/actions/runs/46558576195)
at research source `c19fe8bccb1c69bca792464f5d2d26bcf95c8414` built stock addon
0.36.1 and three cumulative candidates from the identical pinned source/lock.
It used exact Rust 1.100.1, exact Godot 4.7 and the upstream release profile:
opt-level 3, fat LTO, one codegen unit, stripped debug information. All four
variants compiled. Each ran 15 cases with requested pools 1 and 4, three fresh
processes per case/profile: 90 observations per build, 360 total. Every apparatus
process completed without diagnostics or timeout.

| Source variant | Correct count/contact observations | Remaining negatives |
| --- | ---: | --- |
| Stock 0.36.1 | 24/90 | Original lifetime and excluded-child defects |
| Lifetime preservation | 66/90 | Four mixed/excluded-child cases have incorrect initial placement |
| Lifetime plus placement | 78/90 | Excluded-child resize and replacement fail |
| Lifetime, placement and refresh | 90/90 | All 15 finite case contracts match |

These outcomes exactly match the [hypotheses registered before execution](../../../research/rapier-backend-forensics-001/addon-removal/candidate-hypotheses.json).
Source-built stock reproduces the prior official binary's retained physics/query
observations after excluding Godot/thread metadata. Within each case/variant,
all six physics observations are identical across repetitions and configured
worker counts. This does not measure actual solver-worker participation.
The post-execution adjudicator also requires the correct body and logical
child-shape identity in every expected-positive query case; all 13 query cases
for the combined candidate satisfy that independent gate. Contact cases separately retain
motion, velocity, sleep and impulse observations.

The [adjudication](../../../research/rapier-backend-forensics-001/addon-removal/hosted/adjudication.json),
[build receipt](../../../research/rapier-backend-forensics-001/addon-removal/hosted/build-receipt.json)
and [custody record](../../../research/rapier-backend-forensics-001/addon-removal/hosted/custody.json)
retain source fingerprints, compiler/profile, patch and library hashes, exact
run/job/artifact identities and per-case measurements. All 720 runtime output
streams and 28 build-stage streams were rehashed against their producer receipts.
Artifact `15444494276` has SHA-256
`5ae5d693d9f3edba2f326f87052c00b3e2a2d8a410b870fa58213cf5a6a40a0b`.

The additional [placement patch](../../../research/rapier-backend-forensics-001/addon-removal/anchor-and-placement.patch)
and [refresh patch](../../../research/rapier-backend-forensics-001/addon-removal/anchor-placement-refresh.patch)
are byte-identical predecessor copies, Git blobs `64f1518692229a706d435354b9dfbb8327c62cde`
and `0f8a15385e516ab3955c52ecfe0b07a6248adb53`. All three cumulative patches change
one addon file. Placement reads the newly stored excluded-child handle before
setting its transform. Refresh also rebuilds standalone children when the compound
remains current. The controlled pattern distinguishes those defects from lifetime loss.

The [adjudicator](../../../research/rapier-backend-forensics-001/addon-removal/evaluate_candidates.py)
accepts `--campaign-root` and `--output`. Count/contact outcomes, query identities
and apparatus completion remain distinct fields. The contact support boolean
uses final height; the recorded velocity, sleep and impulse data strengthen the
observed support interpretation. Every configured `refresh_queries` value is
false, and query gates use the final positive-step state. Immediate pre-step
visibility and `space_update_queries` are outside this campaign's scope.

The same finite contracts were subsequently qualified with actual Windows
DLLs, as recorded below. These results do not qualify arbitrary shape mutations,
custom shapes, Godot Web behavior, physical owner acceptance or the separate
deferred-BVH liveness problem. The combined candidate remains
Research/Draft-HOLD under the synthesis owner's retained-backend decision.

## Windows source qualification and numeric export boundary

[Run 46568458334](https://github.com/techrote/cybersand/actions/runs/46568458334)
at source `14f1d1be74152903da54227e3878d75230a4af43` built four actual Windows
x64 DLLs with the same Rust 1.100.1 compiler, upstream source, locked dependency
graph and release profile. The 360 Windows processes reproduce exactly the
Linux correctness progression: stock 24/90, lifetime 66/90, placement 78/90 and
combined refresh 90/90. The independent review checked 5,730 conditions,
including the original runtime/build streams and binary identities. Platform-only
runner differences are recorded in the [Windows review](../../../research/rapier-backend-forensics-001/platform-capability/hosted/windows-addon-review.json)
and [platform analysis](platform-capability.md#source-built-godot-addon-on-windows),
which also documents the Godot console process-lifetime boundary.
The original Windows artifact is `15450087005`, SHA-256
`a54967d603ab6609a6b7a021f9ac1d33770f7604d8f5faf2efc1dd7e9a3c8fd2`.

After excluding exactly `godot`, `thread_environment` and
`thread_name_counts`, parsed observations agree across OS in 318 of 360 pairs. The remaining
42 pairs retain 336 scalar occurrences drawn from seven numeric-value pairs
at position/velocity paths. RID normalization changes none of these results, as recorded in the
[method controls](../../../research/rapier-backend-forensics-001/platform-capability/hosted/windows-addon-method-controls.json).
All those decimal differences project to identical f32 values, but that first
comparison alone did not directly inspect retained engine-value bytes.
[Original precision review](../../../research/rapier-backend-forensics-001/platform-capability/hosted/windows-addon-precision-review.json)

The subsequent [bit-export witness](../../../research/rapier-backend-forensics-001/platform-bit-export/README.md)
settles that narrower question using the exact archived DLLs/shared libraries.
[Run 46572986099](https://github.com/techrote/cybersand/actions/runs/46572986099)
executes 32 Godot processes, forming 16 cross-host pairs. The observation helper
runs after the original JSON output and cleanup; it reads the retained Variant
values without another physics call. All 4,048 numeric-field pairs match in
direct f64 bytes and f32 projections. Every replay also matches its earlier
same-OS observation after the same three metadata exclusions. The f32 export is generally a projection; for the declared
standard-precision Vector2 fields it recovers their original real_t value.

Default JSON still differs in 14/16 pairs. Seven explicit f32 constants reproduce
the OS formatting difference, while full-precision text and encoded bytes agree.
For example, the value 751.3326416015625 is printed as 751.332641601562 on Linux
and 751.332641601563 on Windows in the original path. Signed zero is separately
preserved by the byte export even though both JSON modes print 0.0.
The [cross-host review](../../../research/rapier-backend-forensics-001/platform-bit-export/hosted/cross-host-review.json)
records 25,124 checks with zero errors. These retained observations do not expose
all solver state or explain the synthesis owner's separate coupled-platform
rest differences. Both original exact-JSON inequality counts remain evidence.

## Preserved candidate and reproduction

The isolated
[anchor lifetime diff](../../../research/rapier-backend-forensics-001/addon-removal/anchor-lifetime.patch)
is copied from the pinned predecessor, with its Git blob and SHA recorded.
It destroys the removed record's collider before losing the handle. It is nine
added lines in the addon, not a Rapier core fork. The first paired build failed
with ENOSPC while compiling Rapier and Godot FFI. That failed preparation remains
in the original receipt. The completed hosted campaign above supersedes this
build limitation and qualifies three cumulative candidates in the finite fixture.

The [paired build runner](../../../research/rapier-backend-forensics-001/addon-removal/build_and_run.py)
validates 99 source/build inputs with an aggregate fingerprint, copies source
outside the application, preserves stock and candidate libraries, applies the
patch separately and runs the controls. The hosted campaign used the exact
upstream release profile; an optional relaxed research profile remains explicit
and must not be conflated with that result. Use a new scratch work directory:

```sh
python3 research/rapier-backend-forensics-001/addon-removal/build_and_run.py \
  --source /path/to/pinned-addon-source \
  --godot /path/to/Godot_v4.7-stable_linux.x86_64 \
  --work-dir /path/to/new-build-work \
  --output /path/to/results --profile upstream-release
```

For a binary-only comparison, the
[bounded runtime runner](../../../research/rapier-backend-forensics-001/addon-removal/run.py)
accepts `--godot`, `--library`, `--library-origin`, `--label` and `--output`.
It returns success for completed apparatus with valid receipts; actual topology
results remain independent fields. `--require-removal-correct` is a stronger
scoped product gate and must not convert original negative controls into passes.
The mixed one-way cases deliberately retain their initial-placement requirement,
so a lifetime-only patch is not assumed to clear that gate.

These results reinforce the synthesis owner's retained-backend decision and
provide an explicit future migration gate. They introduce no alternate
CyberSand ownership boundary or production workaround.
