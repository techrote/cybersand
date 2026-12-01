# Stock submission command reconstruction, 2026-11-29

Status: Current narrow coverage-reader correction; original hosted aggregate failure retained.

The [Windows aggregate job](https://github.com/techrote/cybersand/actions/runs/46203380354/job/141168748821) failed despite all 34 Windows execution shards completing successfully. Its [original failure artifact](https://github.com/techrote/cybersand/actions/runs/46203380354/artifacts/15287761026), SHA256 2f2a6527c0667099b661620fd3a43297408632e088a61cb44f1b66b2713ce061, reports a source-derived command/watchdog mismatch at shard13. This was a verifier defect, not a hosted infrastructure failure or a RAMCACHE/staging workload failure.

The actual shard13 `test_workbench_presentation_submission` argv contains the producer's registered suffix: `-- --stock-held-limb-placement --submission-evidence=D:\a\cybersand\cybersand\build\godot-regressions\windows-13\test_workbench_presentation_submission-artifacts\receipt.json`. The shared independent command reconstructor omitted this suffix. Its exact argv equality correctly refused the incomplete expectation. The case's source-derived 1,200-second watchdog is unchanged.

The narrow repair reconstructs this one registered suffix from the source project, target OS and original shard index. Windows retains Windows path syntax even under the Linux aggregate. Linux retains its corresponding `shard-<index>` path. Equality remains over the entire command and watchdog: no arbitrary flag/path admission, prefix comparison or report-derived authority was added. Existing private-profile and ordinary-launcher reconstruction remains covered. No producer, simulation, runtime, workflow, case inventory or timeout was changed.

Independent replay authority is the actual workflow merge source **c6aa0d87b59479749646d136ad62843728261ff9**, tree **5a6988aafa031348cc988314e16f960aaf1c08d5**. The API's branch head **9e8bfa3de9775b3e06da92a18a21582d2fd1b984** is a distinct identity and is the repair branch base. All original shard reports and the same-run source-built candidate bind c6aa. A detached, clean skip-smudge c6aa checkout supplies the source inventory and verifies the actual archived Windows candidate. No artifact is relabelled to the repair source.

Using the original helper reproduces the exact shard13 failure. Using the corrected helper against the same unmodified artifacts verifies **533 unique applicable cases across all 34 original Windows shards, 567 original hash-verified logs and 1,621 source inputs**. Source/runtime identity, full planned case union, unique indices, full commands/watchdogs, raw diagnostics and required independent readbacks all remain enforced. The [machine-readable replay](2026-11-29-stock-submission-shard-reader.json) retains every case, shard/report hash, immutable artifact IDs/digests and source identity. This supplemental local coverage result does not change the original hosted job's failure conclusion or qualify a later source.

The analogous actual [Linux shard12 artifact](https://github.com/techrote/cybersand/actions/runs/46203380354/artifacts/15286973717) records the same stock flags with the exact source-derived Linux receipt path and a passed case. Its command differs from the original reconstruction and matches the correction exactly. This is a command-contract check only. Independent Linux workload failures and complete Linux coverage remain separately owned and unclaimed.

Focused validation:

- `python -m unittest discover -s tools/ci -p test_verify_windows_godot_shards.py`: 49 tests pass.
- `python -m unittest discover -s tools/ci -p test_verify_linux_godot_shards.py`: 15 tests pass.
- Both full coverage readers have a positive stock-submission control plus rejection of missing suffix, foreign mode, foreign root, wrong shard, wrong filename, extra flag and changed watchdog. Existing omission, duplication, foreign-source/runtime, log, private-profile and readback controls remain.
- Original replay imports the corrected `verify_windows_godot_shards`, calls `source_contract(clean_c6aa_checkout, c6aa, 34, original_same_run_candidate)`, then `verify(original_windows_artifact_directory, c6aa, "46203380354", "1", 34, expected=contract)`. Substituting the original Git-blob helper first reproduces the old refusal. Raw artifact directories are read without edits.

The isolated repair is on `codex/windows-shard-coverage-correction-20261129`, based on 9e8. No measurement artifacts, staging/RAMCACHE files or principal branch were changed. No hosted run or simulation was dispatched.

Python compilation and `git diff --check` pass. In the pinned companion layout,
`check_docs.py`, `check_m11_consistency.py`, `check_repository.py` and
`check_ci_provider_policy.py` pass. The source-only checkout intentionally leaves
LFS runtimes unmaterialized. `retrieval_eval.py` exits 0 with 31/33 canonical hits
at k (19 at rank 1), without claiming lexical retrieval establishes answer correctness.
