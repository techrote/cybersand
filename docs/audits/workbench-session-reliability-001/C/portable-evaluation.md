---
title: Workbench session portable evaluation contract
status: Current
document-kind: audit
scope: Source-bound Windows package creation and independent shipped-launcher qualification
last-reviewed: 2026-12-02
---

# Portable Workbench session evaluation

The evaluator remains Draft/HOLD. Creating an archive does not establish that
its shipped launcher runs, and hosted execution does not establish physical
owner acceptance. The package uses the selected engine and retained source-bound
native/Rapier artifacts, with their original build identities preserved.

## Build inputs and admission

`tools/package_workbench_sessions.py` reuses the established committed project
archive, generator profile, VC runtime and four reviewed Rapier import stagers.
It requires a complete successful graphical Windows campaign from
`tools/ci/run_workbench_sessions.py`, including the exact clean source, every
registered case and phase, original process logs and completed context files.
The independent reducer reconstructs the outcome from those originals.

The dependency directory supplies the two pinned official Godot executables,
Godot notices, both applicable Microsoft notices, `vcruntime140.dll` and its
existing staging provenance. Materialize the retained Windows native and Rapier
DLLs and `godot/tools/gentek_reciprocal.exe`; the established project stager
verifies the reciprocal generator's existing Windows binding. The package
includes source assets and generation recipes. User profiles and prior import
caches are excluded.

```sh
python tools/package_workbench_sessions.py build \
  --dependencies dependencies --qualification evidence/windows \
  --output build/workbench-session-evaluator \
  --archive build/CyberSand-Workbench-Sessions.zip
```

The archive has a sibling `CyberSand-Workbench-Sessions.receipt.json` with its
actual SHA-256, byte size, manifest hash, source and tree. Existing output,
archives and archive receipts cannot be overwritten. The manifest binds every
shipped file, source archive inventory, generator copy, dependency and original
qualification receipt. `verify` rechecks the package against the exact checkout.

## Downloaded archive verification

Download the actual hosted artifact for the intended run and attempt into an
independent job. Preserve its run/artifact metadata and the original ZIP. Read
the actual ZIP and manifest hashes from that attempt's archive receipt, then:

```sh
python tools/package_workbench_sessions.py extract \
  --archive downloaded/CyberSand-Workbench-Sessions.zip \
  --sha256 ACTUAL_ZIP_SHA256 --manifest-sha256 ACTUAL_MANIFEST_SHA256 \
  --output "Fresh Workbench Evaluation"
python tools/ci/verify_workbench_session_launcher.py \
  --package "Fresh Workbench Evaluation" --output evidence/shipped-launcher \
  --working-directory "Unrelated Working Directory"
```

Extraction verifies the complete original archive and every extracted byte.
The absent destination must be a fresh path; the launcher verifier requires a
path containing spaces, a separate existing working directory and a new output
directory. It first verifies a pristine package without invoking Godot.

The first actual command is **Open Workbench.cmd**, including its ordinary first
import. Existing opt-in application readiness reports actual native Workbench
admission and presentation before the application's normal quit. The second
shipped command runs the retained Menu/F2 fixture through real Workbench scenes.
Both commands preserve the owner's default Compatibility driver. A successful
ANGLE matrix does not substitute for this default-driver package execution.
Timeouts, unsuccessful process exits, application errors, missing readiness or
changed packaged bytes fail verification. Original logs and process results
remain available for both attempts.

The external launcher uses the existing `bounded_campaign_process` owner with
scoped environment/output streams. A root CMD exit cannot qualify if the owner
observes retained active descendants or fails its cleanup gate. The complete
owner record is retained. Its existing Windows historical exact-handle proof may
remain unproven for children that already finished before final observation;
that limitation is reported verbatim and is never changed into a positive proof.
The narrow optional stream/environment parameters preserve existing callers and
the same process-group/Job ownership boundaries.

## Owner behaviour

Ordinary double-click launch performs no repeated test campaign. The package
keeps user data in its extracted folder and preserves the actual engine process
exit code. An unsuccessful process exit leaves the console visible for copying
its report. Automated verification explicitly disables that final failure pause
while preserving the status and original output.

`OWNER-EVALUATION.md` contains practical environment, Place/Reset/Restore,
Save/Reopen, preferences, cancellation and return/close routes. Only publish the
evaluator as verified after the downloaded archive's actual shipped commands
have qualified. Record Windows/default-driver limitations separately if that
execution is unavailable or incomplete.
