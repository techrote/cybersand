# RAPIER-BACKEND-FORENSICS-001

**Research / Draft-HOLD.** Evidence and focused upstream prototypes for
[RAPIER-RENAISSANCE-SYNTHESIS-001, PR #825](https://github.com/techrote/cybersand/pull/825).
This directory does not implement another CyberSand bridge or select a runtime.

Intake accepted main: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
Initial synthesis head: `2266f547aa4e299e34c94ff17c723428b4b3c691`;
rechecked head: `98e8bd06eca11b4ef47d6bad99cc9492c37f1d15`.
The synthesis decision retains the repaired addon 0.35.2, a main-thread owner,
generation-bound value commands and separate native/Rapier pools.

## Fixtures

| Directory | Question |
|---|---|
| `version-api/` | Raw Rapier 0.35.1/0.36.1 API, snapshots, reconstruction, sleeping and CCD |
| `kernel-parallelism/` | Zero-dt query boundary, collision-only refresh, real serial/parallel BVH kernels |
| `platform-capability/` | Native/WASM features, exact traces, target builds and actual allocator calls |
| `addon-removal/` | Official-versus-selected addon lifecycle controls, plus a separate unqualified source-patch build prototype |

Each Cargo experiment owns its lockfile and build target. Keep generated binaries,
logs and caches outside the repository. Raw-core, addon, Godot export, browser and
physical-owner evidence have distinct scopes.

## Evidence and reproduction

Start with the [principal handoff](../../docs/research/rapier-backend-forensics-001/README.md).
Each lane retains its exact compiler, source/lock identities, actual finite
observations and failed preparations. The version lane includes a separately
audited one-line zero-dt snapshot candidate; the addon lane includes 180 fresh
Godot process receipts and preserves every negative product observation.
The platform and kernel receipts identify which requested arms actually ran.

Follow the lane's report/README and runner `--help`; use targets and raw-output
directories outside this repository. Keep whole-world continuation, semantic
reconstruction, version transfer and target/build compatibility as separate
comparisons. An expected negative control is still a negative backend result.

## Interrupted preparations

The first source checkpoint preceded final qualification. Local
compilation encountered a shared-volume ENOSPC failure, then the executor disconnected.
Workspace source and lockfiles survived; temporary target directories were reset.
Interrupted builds are not passes. Completed observations are retained only where
their actual results survived. New executions bind their own source, lockfile,
compiler, platform and artifact identities.

Exactly three specialist agents own the first three lanes; the principal owns
addon binary comparisons, the candidate build apparatus, source/evidence review
and the synthesis handoff.

