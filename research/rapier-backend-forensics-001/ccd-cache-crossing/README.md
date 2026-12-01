# CCD fixed-target cache and completed-step snapshots

This small follow-on uses the unpatched stock dependencies already compiled by
the queue candidate's hosted Linux job. It investigates a separate source change:
core 0.35.1 consumes its scene-change cache-invalidation flag only when the CCD
pass runs, while 0.36.1 invalidates the cache immediately when scene changes are
handled. The exact relevant code is in each published crate's
`src/pipeline/physics_pipeline/substep.rs` and
`src/dynamics/ccd/ccd_solver.rs`; both archives are identified by the preceding
queue receipt.

## Fixture

A radius-0.05 non-bullet ball starts at x=-10 with vx=300, zero gravity, and a
fixed wall initially at x=100. One positive step populates the fixed-target CCD
cache while moving the ball to x=-5. The wall is moved to x=2.5. A second positive
step with CCD disabled moves the ball to x=0 and consumes the wall mutation.
The query pipeline must already see the wall at its new location before capture.

At that completed positive-step boundary, the fixture retains three worlds:

1. The uninterrupted original, including its live CCD solver.
2. A same-version bincode restore, whose CCD solver is reconstructed by default.
3. The same restore with `original.ccd_solver.clone()` assigned explicitly.

All three must have identical initial observations and serialized bytes. CCD is
then enabled for six further steps without touching body/collider state. Each
step records position/velocity bits and compares observations and all serialized
world bytes. The explicit live-cache clone isolates CCD workspace state from the
other workspaces that a full world restore also reconstructs.

Two controls repeat the setup with CCD enabled during the wall edit and with the
wall already at x=2.5 from the start. The pre-execution hypothesis is divergence
only for 0.35.1's moved-wall/CCD-disabled capture; the restored-with-live-cache
branch should continue like the original. Results may falsify that prediction.
This source is prepared for execution; it does not yet claim that outcome.

## Hosted follow-on command

Run after the queue experiment, with the same Rust 1.100.1 installation:

```sh
python3 research/rapier-backend-forensics-001/ccd-cache-crossing/run.py \
  --queue-work "$RUNNER_TEMP/rapier-queue-work" \
  --queue-results "$RUNNER_TEMP/rapier-queue-results" \
  --work-dir "$RUNNER_TEMP/rapier-ccd-work" \
  --output "$RUNNER_TEMP/rapier-queue-results/ccd-cache"
```

It creates a new scratch workspace from the exact original lock and pinned source,
adds only two fixture binaries, and reuses the preceding target directory under
the same Opt0/codegen256 profile. It does not apply the queue patches to these
cores or alter the original fixture. The build is bounded to 300 seconds and
each core's three-control process to 30 seconds. Upload the result directory even
on failure. Source, binary, compiler, base-receipt and lock identities are recorded.

The question is whether rebuilding an omitted cache can change continuation after
an otherwise completed step in an old version with a stale-cache defect. This is
research evidence for the synthesis owner, not a new save contract, production
patch, backend selection or performance comparison.
