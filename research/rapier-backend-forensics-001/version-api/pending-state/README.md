# Pending-edit snapshot boundaries

This separate workspace preserves the original version fixture and its recorded
results. It uses the same exact dependency lock and the same sequential f32/2D,
serde, enhanced-determinism and default block-solver profile. It contains a small
raw-core experiment; no CyberSand bridge or save format is introduced.

## What the fixture distinguishes

Each version runs 27 edits at two capture boundaries: immediately after the edit,
and after one subsequent positive-time physics step. Each captured world is
continued for 120 steps against two restored worlds: ordinary serde restore, and
restore followed by visiting every existing impulse joint through `iter_mut`.
That visit is an API witness for the newer core's modification tracking, not a
proposed general reconstruction procedure. At continuation step 61 a small
impulse wakes logical body 1, exposing connectivity differences that sleeping
bodies can otherwise hide.

The fixture compares body observations, query collider identities, normalized
island partitions and complete serialized bytes separately. Upstream explicitly
warns that raw island numbers are unstable, so numeric island IDs are not used as
the partition oracle. The initial point queries must identify the intended
colliders; force/sleep controls must start with the target sleeping. Expectations
for the original world's joint connectivity are also recorded: matching an
existing limitation is different from implementing the requested relation.

The completed-step case really advances simulation time. It does not establish
that zero-time stepping, collision-only refresh or a query-only operation has the
same state-boundary contract.

Additional small witnesses compile the old/new raw removal signatures, event
handler interface, dispatcher trait, solver flag and Parry query result access.
A deliberately custom dispatcher suppresses contacts for ordinary balls; its
restore test distinguishes lost application behavior from custom-shape codecs.

## Reproduce

Use Python 3.11+ and Rust on `PATH`; the recorded local run uses Rust 1.100.1.
The commands are portable to Windows when its shell's path/environment syntax is
used. Generated outputs and `CARGO_TARGET_DIR` must be outside the repository.

```text
python research/rapier-backend-forensics-001/version-api/pending-state/run.py --output OUTSIDE_REPOSITORY --summary-file FULL_RECEIPT_JSON
```

The runner builds both packages with `--release --locked`, defaults to one Cargo
job, bounds builds to 1800 seconds and each process to 30 seconds, and checkpoints
the full receipt after every case. `--versions 035` or `--versions 036` narrows the
version set; `--cases joint_remove joint_rewire` narrows the edit cases. Dispatcher
and API witnesses still run. `--skip-build` requires explicitly prepared matching
binaries and omits a build receipt.

Each of the 108 case processes writes its complete observations outside the
repository. Four additional processes run dispatcher/API witnesses; two list
processes inventory the executable's cases. Negative snapshot comparisons are
preserved as data. The runner fails if processes fail or fixture preconditions do
not qualify; it does not convert an observed upstream difference into a crash.

Reduce a full receipt for repository review with:

```text
python research/rapier-backend-forensics-001/version-api/pending-state/compact.py --receipt FULL_RECEIPT_JSON --output COMPACT_JSON --source-commit TESTED_COMMIT
```

The compactor records the full receipt hash and retains every matrix row. The
source-commit argument is a label; verify its file hashes independently before
claiming that the run used that commit.

## Qualified local observations

[evidence-local-linux.json](evidence-local-linux.json) records the completed
Linux matrix, with all 108 case preconditions passing. Its source hashes were
independently matched to commit
`c19fe8bccb1c69bca792464f5d2d26bcf95c8414`.

| Pending edit | Core 0.35.1 | Core 0.36.1 | Existing-joint visit after restore |
|---|---|---|---|
| Impulse-joint insertion | Lost island link; body difference at step 61 | Same | Restores exact continuation on 0.36.1 only |
| Impulse-joint removal | Stale island link; body difference at step 61 | Same | Does not recover removed-joint events |
| Impulse-joint rewiring | Old link survives; new link absent | Same | Does not reproduce the ordered unlink/link edit |
| Multibody insertion/removal | Lost connectivity edit; body difference at step 61 | Same | Does not process multibody chain events |
| Joint enabled-state edit | Original world retains stale connectivity, and restored world matches it | Pending edit is lost on raw restore | 0.36.1 visit restores the tested cases exactly |
| Body removal | Island bytes differ; no body/partition difference observed in 120 steps | Same | Does not recover the omitted event |
| Other body, collider, sleep/force controls and joint-anchor edit | Exact continuation in the tested trace | Same | No general reconstruction claim |

All 54 **completed-step** capture counterparts reproduced full serialized bytes
for 120 continuation steps. This does not turn the old core's enabled-joint
behavior into the intended connectivity; the original-world expectation flags
retain that separate negative result.

The custom contact policy was absent after ordinary restore on both versions;
body behavior first differed at step 3 in the eight-step witness. On 0.36.1,
rebinding through `NarrowPhase::set_query_dispatcher` restored exact body and
serialized continuation. All shapes in this test are standard balls.

## Apparatus history and limits

The first matrix failed qualification in four body-enable rows because an
unrelated joint made the nominal point-query baseline unsuitable. That control
was isolated before qualification. [apparatus-history.json](apparatus-history.json)
retains the initial source/result identities and failing preconditions;
[apparatus-initial-to-qualified.patch](apparatus-initial-to-qualified.patch)
preserves the source correction. The complete initial outputs remain outside Git.

The findings bound capture timing and omitted queues in these finite fixtures.
They do not qualify arbitrary shapes, application IDs, Godot resources, parallel
execution, cross-version bytes, or universal determinism. The main
[version report](../../../../docs/research/rapier-backend-forensics-001/version-api.md)
provides immutable upstream sources and the migration implications.
