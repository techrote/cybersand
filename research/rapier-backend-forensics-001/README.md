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
| `addon-removal/` | 180 initial Linux binary controls and 360 controlled Linux source-variant processes |
| `addon-windows/` | Four actual Windows DLL builds and 360 matching source-variant process contracts |
| `platform-bit-export/` | 32 archived-binary replays resolve the retained-value versus JSON-format boundary |
| `snapshot-feature-crossing/` | Six captures and 18 replays between sequential and parallel feature profiles |
| `kernel-evidence/` | Complete hosted Linux/Windows 292-case kernel corpus and custody |
| `version-api/pending-state/` | Pending versus completed-step capture boundaries, 108 cases per OS |
| `snapshot-queue-candidate/` | Isolated serde-queue causal candidates and original-world joint migration behavior |
| `ccd-cache-crossing/` | Old/new CCD cache lifetime across completed-step captures |
| `collision-semantics/` | Joint filtering and event side effects of collision-only refresh |
| `wasm-threads/` | Actual browser workers, Rapier contact participation and hosting controls |

Each baseline Cargo experiment owns its lockfile and build target. Follow-ons
explicitly reuse the frozen baseline graph or audit their small adapter delta.
Keep generated binaries,
logs and caches outside the repository. Raw-core, addon, Godot export, browser and
physical-owner evidence have distinct scopes.

## Evidence and reproduction

Start with the [principal handoff](../../docs/research/rapier-backend-forensics-001/README.md).
Each lane retains its exact compiler, source/lock identities, actual finite
observations and failed preparations. The version lane includes a separately
audited one-line zero-dt snapshot candidate and hosted state-continuation records.
The addon lane retains both binary comparisons and the controlled four-build
campaign; every negative product observation remains visible. The platform lane
retains 16 native traces and six corrected-wrapper raw-WASM replays, including
the original signed-integer representation failure. The kernel lane retains
292 oracle matches, including 48 expected released-core zero-dt failures.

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

## Hosted campaign identities

The first full hosted campaign used source
`c19fe8bccb1c69bca792464f5d2d26bcf95c8414`, tree
`f8f80da3eb100da8c758b9f597d6f541bccd626b`:

| Campaign | Run | Result scope |
|---|---|---|
| Version/state | [46558576031](https://github.com/techrote/cybersand/actions/runs/46558576031) | Linux and Windows complete |
| Kernel/BVH | [46558576033](https://github.com/techrote/cybersand/actions/runs/46558576033) | Linux and Windows complete |
| Platform | [46558576271](https://github.com/techrote/cybersand/actions/runs/46558576271) | All builds and processes ran; original Linux trace-format gate failed |
| Addon source variants | [46558576195](https://github.com/techrote/cybersand/actions/runs/46558576195) | Four release builds and all 360 processes complete |
| Documentation/provenance | [46558580940](https://github.com/techrote/cybersand/actions/runs/46558580940) | Full-history M11 and repository documentation gates passed |

The next focused controls completed at source
`1dc8c449fdd8842bbc40a5545bae8a57db5e02f1`, tree
`8e7578aca730c68453057a2c76fc94861e4c0805`: queue/CCD
[46565889653](https://github.com/techrote/cybersand/actions/runs/46565889653),
collision semantics [46565889673](https://github.com/techrote/cybersand/actions/runs/46565889673),
worker-backed browser [46565889638](https://github.com/techrote/cybersand/actions/runs/46565889638),
and original-module unsigned replay
[46565889683](https://github.com/techrote/cybersand/actions/runs/46565889683).
Their completed outcomes and original negative controls are retained separately.
Windows source qualification completed in [46568458334](https://github.com/techrote/cybersand/actions/runs/46568458334)
at `14f1d1be74152903da54227e3878d75230a4af43`. Feature-crossing snapshots completed
in [46569375383](https://github.com/techrote/cybersand/actions/runs/46569375383)
at `45579f4322a2b24ad8c888f02be0940b1176e9e5`. The final runtime-only bit witness
completed on both OS in [46572986099](https://github.com/techrote/cybersand/actions/runs/46572986099)
at `799e896b0a30fb4b0c36b60d5cecb97c7b2a2a2f`.

The [campaign index](campaign-index.json) records 16 separately scoped campaign
entries and 16 original archive identities. Counts use their actual units;
processes, replay traces, cases and assertions are not pooled into one pass total.

Raw archives, binaries and streams are retained as source-bound Actions artifacts
with 90-day retention. The separately delivered original-evidence bundle preserves
all 16 unchanged archive ZIPs beyond that hosted window, with verified SHA-256,
size, CRC and 4,187 member hashes. Its exact identity is in the
[retention receipt](evidence-retention.json); [archive_evidence.py](archive_evidence.py)
reproduces the verification and packaging. Compact results, hashes and analysis
tools are committed.
Some committed Windows JSON copies have Git-normalized line endings; byte hashes
in acquisition records identify the original artifact members. Physical source
line-ending differences were explicitly verified against the published blobs.

Exactly three specialist agents own the first three lanes; the principal owns
addon binary comparisons, the candidate build apparatus, source/evidence review
and the synthesis handoff.

