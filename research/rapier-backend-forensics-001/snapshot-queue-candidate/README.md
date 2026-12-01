# Pending queue serialization: isolated causal candidate

This research fixture asks whether the skipped persistent-island event queues
explain the pending-edit snapshot divergences measured by the unmodified
[pending-state fixture](../version-api/pending-state/README.md). It is an upstream
source experiment for `RAPIER-RENAISSANCE-SYNTHESIS-001`, with Research/Draft-HOLD
disposition. It does not change CyberSand's selected backend or persistence
format.

## Candidate and controls

The candidate only removes `serde(skip)` attributes from these existing fields:

| Published core | Impulse joint set | Multibody joint set |
| --- | --- | --- |
| 0.35.1 | `island_events` | `island_chain_events` |
| 0.36.1 | `island_events`, `modified_joints`, `all_joints_modified` | `island_chain_events` |

The event enum already implements Serde in both cores. No field type, queue
processing, solver, callback or scheduling code changes. The runner verifies the
published crate archive SHA-256, every original file, the exact patch hash, and
the two expected changed source files per core. It checks those isolated source
copies again after execution. See [candidate-manifest.json](candidate-manifest.json)
for all exact identities and the recoverable diffs in `patches/`.
The [separate predictions](hypotheses.json) distinguish the expected stock
negatives, the queue-preservation hypothesis and the old/new zero-time controls
from observations that must still be obtained.

**The candidate changes the opaque snapshot wire layout.** Additional fields are
now part of the serialized struct. Existing stock bincode snapshots are not a
compatible candidate format. This is evidence about the cause of pending-state
loss, not a proposed production patch, stable save format, or migration codec.

The original Rust pending-state fixture and lockfile are copied from the exact
hashes pinned at CyberSand commit
`c19fe8bccb1c69bca792464f5d2d26bcf95c8414`. The candidate workspace changes only
the two Rapier dependency sources from registry packages to isolated local paths.
Its Cargo-generated lockfile must preserve every other package entry and every
dependency; a broader lockfile change fails the runner.

Ten cases run for both cores, stock and candidate, at both pending-edit and
completed-positive-step capture boundaries: completed control, impulse joint
insertion, removal, three enable/disable access paths, rewiring, multibody joint
insertion/removal, and body removal. This gives **80 case processes** and 40
stock/candidate pairs. Each case continues for 120 steps with the original
fixture's body, query, island-partition and full serialized-state comparisons.
The runner separately compares stock/candidate observations before the edit and
at the final uninterrupted original-world endpoint. A source edit that changes
those physics observations fails the paired-control check.

Candidate restore equality is an experimental outcome, not a prerequisite for
recording a completed run. In particular, preserving 0.35.1's original queue
state would not repair its already observed stale enabled-joint connectivity.
Custom dispatchers and the separate zero-time BVH boundary are outside this
queue candidate's changes.

## Old/new zero-time boundary control

The same stock build also runs two separate fixed-body query/snapshot controls
from [src/zero_dt_crossing.rs](src/zero_dt_crossing.rs), one per core. It inserts
128 fixed balls, checks visibility after a positive step, moves all balls,
performs a zero-time step, then checks query hits before/after same-version
snapshot restore and the next positive step. Body pose/velocity finiteness is
recorded at these boundaries.

Source archaeology places the new early return in Rapier commit
[`79fd711a97fe42e7bd4a17ef48ef2e4e5e967cf6`](https://github.com/dimforge/rapier/commit/79fd711a97fe42e7bd4a17ef48ef2e4e5e967cf6),
present in 0.36.0/0.36.1. The old 0.35.1 path still reaches its final BVH refresh
and join. This control supplies the direct version crossing; it does **not**
establish that zero-time stepping is safe for dynamic bodies. The earlier
released/candidate zero-time receipts remain unchanged and separately scoped.

## Run

Use Linux, Python 3.11 or later, GNU `patch`, and the campaign's Rust 1.100.1.
The job is intended for a hosted cloud runner. It needs access to crates.io for
the pinned dependencies and published Rapier archives.

```sh
python3 research/rapier-backend-forensics-001/snapshot-queue-candidate/run.py \
  --work-dir "$RUNNER_TEMP/rapier-queue-work" \
  --output "$RUNNER_TEMP/rapier-queue-results"
```

Both directories must be outside the repository, separate and non-nested; the
work directory must be new or empty. Upload the entire result directory even if
the command fails. It includes `summary.json`, each full case report, the two
actual Cargo lockfiles, raw zero-time snapshot bytes, and bounded process logs.
The repository receives only reviewed compact evidence, never these generated
archives, build outputs or logs.

Both stock and candidate use `opt-level=0`, `codegen-units=256`, one Cargo build
job, and the same pinned sequential `f32`, 2D, Serde, enhanced-determinism,
default-block-solver feature graph. These environment profile overrides apply
to the dependencies as well as the fixture binaries. This matches the variants
within this causal run; it is different from the earlier Opt2 version fixture.
No performance comparison is intended. Each build is bounded to 1,800 seconds
and each probe to 30 seconds by default.

For source-only preparation with a locally available verified crate cache:

```sh
python3 research/rapier-backend-forensics-001/snapshot-queue-candidate/run.py \
  --prepare-only \
  --crate-cache /path/to/cargo/registry/cache \
  --work-dir /tmp/rapier-queue-prepare \
  --output /tmp/rapier-queue-prepare-results
```

`--prepare-only` verifies and applies the exact diffs and copies the pinned
fixtures. It does not compile or execute either physics core. The retained
[preparation-evidence.json](preparation-evidence.json) records that source audit;
runtime conclusions require a completed hosted receipt.
