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
