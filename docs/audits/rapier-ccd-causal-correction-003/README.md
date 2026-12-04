# RAPIER-CCD-CAUSAL-CORRECTION-003 — apparatus checkpoint

Draft/HOLD. CCD INVESTIGATION PARTIAL. No backend, application fixture, threshold, selected runtime or production default change. No new physical result is claimed in this checkpoint.

## Retained replay

Source b66022c6f51728bb08161d38f19b1850df67b26a, tree bed195bbe53e294ac275463f59c01f76a109e357. Hosted run 47369886364: Linux job 145169604230 apparatus PASS, 38 physical PASS, 12 physical FAIL, unchanged historical dispositions and equal original/diagnostic projections. Windows job 145169603732 stopped before engine execution, after successfully materializing and verifying both extensions.

Both archives were downloaded and independently SHA-256 checked: Linux 15858607783, 50401 bytes, 5a5d02b0ef124b8c8416ab327f2947e42aa78dd0d1f87b217464e17f76e386e3; Windows 15858854472, 5598 bytes, 32b169034aaf971a62ba1ac3cde44e95ee1da42035e5a4077efbbbe0f0101ac1. The Linux archive contains original.log, trace.log, replay.json and receipts; the Windows archive contains LFS receipts and reference.json only. No actual Windows engine member hashes were preserved by the failed replay.

## Source-level apparatus correction

At backend producer ec3755372b78ab6929c86492b8e2a9eeeb3cfe52, .github/workflows/rapier-production-backend.yml (blob bbd4b0239b28e4522f0b32fe8ccbb004bb3b1696) passes the path returned by prepare_engine to build.py --godot. build.py (blob 8187b45f3866dc3ed034c0361c0db5880da81ba3) hashes that path, not a companion binary. The Windows helper (blob 2940cb9f7027fa437ba703e9d2a649af817a1adc) returns the console executable, records console_sha256 and separately runtime_sha256, and checks the pinned official archive SHA-512 and version. qualify_application.py (blob 72b9d04a63a1675e634e2c7f848a218a45bac60f) likewise hashes the invoked path. The predecessor replay selected runtime_sha256 rather than console_sha256. The known producer digest d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c is unchanged. The successor independently hashes the invoked file, checks receipt agreement, records both actual member digests and checks the companion receipt, retaining the original archive verification. It checks the same custody again after execution. A mismatch still fails closed. Actual Windows member bytes and physical execution require the hosted campaign; source semantics alone do not establish its success.

The original Linux run is not redundantly repeated. The Windows-only successor preserves both original fixtures and the independent reference. Synthetic identity controls are not physical tests.

## Outstanding

Fresh instrumented Rust/addon builds, exact Parry/Cargo resolution reproduction, executed fixed-circle and transverse-candidate causal localization, corrective A/B/C patches, broader raw-core and actual-addon controls, native terrain/fragment/environmental witnesses, cost measurements and Windows evaluator all remain NOT-RUN. Neither previously rejected CCD experiment is adopted. The selected backend remains unchanged. No physical owner acceptance.

## Independent executed retained-archive reduction

The sealed Linux archive was independently parsed in Python. Both terminal log hashes match process receipts; all 50 unique cases, all 56,384 apparatus checks in each terminal record, exact sample counts and elapsed time, finite 20-value samples, original and trace projections, initial authored position and velocity, unchanged first-interval predicate and fixed penetration threshold were validated. Result: 38 PASS, 12 FAIL, no disposition changes. This was an offline reduction of actual previous engine outputs, not a new engine execution.

For fixed-circle cases, both worker settings agree:

| Segments | First position divergence (completed step) | First velocity divergence (completed step) | Mover x at first position divergence (px) | Segment peak penetration (px) |
|---:|---:|---:|---:|---:|
|1|1|2|127.000007629395|1.523056030273|
|2|2|2|128.284194946289|1.784194946289|
|4|3|3|128.214233398438|1.714233398438|
|8|5|5|128.034439086914|1.534439086914|
|16|9|10|127.0|1.534439086914|

At s1 the mover is at x=127.000007629395 after the first interval and still moving at 12000 px/s; the next completed step is at x=128.023056030273, with arrested velocity. At s16 it first deviates at step 9, at x=127.0, still at 12000 px/s; velocity diverges at step 10. At s2/s4/s8 both deviations first become visible in the same completed sample. These distinctions do not identify the earliest internal instruction or continuous peak.

Both failed s1 transverse cases follow their freely predicted motion to within 0.01 px / px/s at every recorded sample across all eight native intervals. The first sample ends with mover x=0.0000152587890625, target y=250.000030517578, and both initial velocities retained. This localizes the observable missed response, not candidate absence versus cast rejection.

Offline reducer SHA-256 d75d2810c47660473561063593a232553cc2d1e3a03fa6cfa7bedbc8b6c1dddf; JSON output SHA-256 91c9e9cc8e699483dc66fb9971710643e3e134e1d137617f177b09f10916c89f. Full local outputs are retained with this conversation. No raw-core causal classification is promoted.

The first publication did not expose a dedicated Windows workflow run in the commit's returned run registry. The same Windows-only workflow is therefore installed at the existing predecessor workflow path on this successor branch only. No predecessor branch changes.

## Diagnostic source increment (uncompiled)

Authenticated the exact upstream sweep and CCD solver blobs. The addon Cargo.lock at 172c66f5a88bf1164c2b8cf2d775ed889edefd75 (blob c9167daa0752a1fd98b8bbbc64fcd351fa43e592) resolves Rapier2D 0.35.1, Parry2D 0.30.2, glamx 0.3.0 and Godot Rust 0.5.5. Retained producer receipt records resolved lock SHA-256 6711ce94ea78d86e20cdd5b3eb4f5c38499811afe3627f883d26fc370f6eb; no new Cargo execution has occurred.

Published [diagnostic-only patch and marked fixture](../../../research/rapier-ccd-causal-correction-003/README.md). The exact source transform was generated and diff reconstruction checked. No selected runtime was changed. No fresh compiler or actual trace run; fixed-circle and crossing internal causal classes remain unresolved. The diagnostic patch must be applied and qualified against the selected patched crate, not adopted as a corrective physical candidate.
