# Artifact custody and failure receipts, 2 December 2026

Disposition: **SAFETY GO — PERFORMANCE BENEFIT INCONCLUSIVE** for the bounded
receipt correction, subject to independent review and cumulative exact-source
qualification. The mission remains Draft/HOLD.

## Accepted custody recovered intact

Live GitHub metadata authenticated accepted main
`7b991938a2b66e3d82e062873eac654eada02282`, which merged
[#845](https://github.com/techrote/cybersand/pull/845) head
`2f8380cba228b0d5d131d605c25483ec49787a16` and closed
[#837](https://github.com/techrote/cybersand/issues/837). This candidate preserves
that implementation rather than introducing another attempt-selection model.

The original [synthetic failed-job-only retry](https://github.com/techrote/cybersand/actions/runs/46763740695/attempts/2)
was recovered from all twelve API job records, all seven artifact records, the
actual reducer log, and independently downloaded original
[receipt artifact 15552500132](https://github.com/techrote/cybersand/actions/runs/46763740695/artifacts/15552500132).
The ZIP is 889 bytes with SHA-256
`c6b891860b8ad0c89ea9b6992bb124cabe0a42b22af0d85a85edf990e92a3889`.

The actual receipt binds checkout source
`27f017d05ac48d8a915bb1ae66a6d3f4ba9aef9a` to API PR head `2f8380cb`.
Those distinct identities are intentional. It selected the original attempt-1
runtime `15546379390`, plan `15547848677`, and successful shards 0/2
`15549610637`/`15550335558`, alongside the rerun shard-1 artifact `15551725968`.
The original failed shard artifact `15548906070` remains retained. Successful
retained jobs appear under new attempt-2 job IDs while keeping their original
execution clocks; selecting maximum artifact or job ID would be incorrect.

Already accepted and unchanged: immutable attempt-specific uploads, exact
producer artifact IDs, actual-execution reconstruction, no fallback from a newer
failure, independent checkout/runtime/plan checks, complete platform coverage,
original log hashes and readbacks, and the existing retention obligations.
Neither test-success caching nor cross-source evidence reuse is introduced.

## Concrete remaining gaps

**Contradictory JSON fields:** a baseline replay of both real coverage-reader
fixtures inserted `"returncode": 19, "returncode": 0` in one original result.
Accepted-main Linux and Windows readers each returned `status: passed`, because
ordinary JSON decoding kept only the last field. The changed readers and plan
consumer reuse the existing strict decoder to reject duplicate fields and
nonfinite values. The positive, source-matched controls still pass.

**Missing failure receipts:** the original accepted-main
[Windows coverage artifact 15554623867](https://github.com/techrote/cybersand/actions/runs/46772438207/artifacts/15554623867)
contains only `windows-coverage-verification.log`. Its traceback reports missing
`build/windows-candidate/candidate-provenance.json`; no machine-readable coverage
JSON was written. Its original 701-byte ZIP has SHA-256
`1e02c0e40620779d78fd06c1ac44c2816b081699dfa50bdb0d2c36a99e844094`.
The later successful attempt is separate evidence and does not repair this
original failure record.

The custody resolver similarly wrote its receipt only after successful API
lookup and selection. A transport error, missing latest artifact, producer
failure or interruption therefore left no useful selection receipt.

## Candidate behavior

`godot_attempt_custody.py` now writes an atomic `incomplete` receipt before
remote work, updates its stage, and writes either `resolved` or `failed`.
`resolved` establishes artifact selection only; it is not behavioral
qualification. Consumer artifact IDs are exported only after complete successful
selection. The existing selected producer and artifact identities are unchanged.
The plan consumer rejects explicit failed/incomplete custody while remaining
compatible with original v1 receipts that predate the additive status field.

The Windows coverage CLI writes an initial source/run/attempt-bound incomplete
receipt before source admission. Successful verification still runs the full
existing independent source/runtime/command/coverage/log/readback checks.
Expected verification failures retain a failed JSON receipt, original exception
detail, a nonzero process exit, and the original traceback in the job log.
Interruption leaves a non-pass incomplete receipt. Atomic replacement avoids a
truncated or stale successful derived receipt if writing fails; source artifacts
are never edited.

Failure classes report observed conditions: missing evidence, unsuccessful
producer execution, artifact retrieval or identity failure, incomplete
qualification, invalid evidence, a source-admission refusal, a coverage refusal,
or an expired watchdog. The stage and actual diagnostic remain available.
The tool does not infer assertion, native crash or shutdown root cause from a
passing footer. Existing tests prove a zero/nonzero process result and natural
completion cannot be overridden by a claimed pass in the report or raw log.

Transport retries are the separate bounded correction described in
[retry and failure recovery](retry-and-failure-recovery.md). They never retry
behavioral test results or choose stale evidence.

## Independent replay and local controls

The changed selector was replayed over the complete recovered inventories from
accepted-main run `46772438207`, using each original reducer's actual attempt:

| Platform | Original consumer attempt | Shards | Original attempt-1 shards | Result |
|---|---:|---:|---:|---|
| Linux | 1 | 36 | 36 | Entire selected custody object identical |
| Windows | 2 | 34 | 33 | Entire selected custody object identical |

This includes unchanged runtime, plan and shard artifact IDs, actual producer
job IDs/clocks and API/checkout source identities. The original Windows retry
receipt is in artifact `15554423847` (ZIP SHA-256
`bc1ac94c474576fff297f68d8e39fc0e715607872bd91915fa6a82bb396034d8`);
Linux receipt artifact `15554192250` has ZIP SHA-256
`2a46079e7b01c63cd00bf5ff77cd29bfaaf4988662570474d63ff78de5795b1f`.
Replaying these selectors is not fresh execution of their historical cases.

Local tooling controls on Linux x86_64, Python 3.12.16:

| Command | Actual result |
|---|---|
| `python3 tools/ci/test_godot_attempt_custody.py` | 18 tests passed |
| `python3 tools/ci/test_verify_linux_godot_shards.py` | 17 tests passed |
| `python3 tools/ci/test_verify_windows_godot_shards.py` | 54 tests passed |
| `python3 tools/ci/test_performance_history.py` | 47 tests passed |
| `python3 tools/ci/test_job_performance.py` | 6 tests passed |
| `python3 tools/ci/check_ci_provider_policy.py` | Passed |
| `git diff --check` | Passed |

The receipt controls cover missing latest artifacts without fallback, foreign
source, failed producers, sanitized transport failure, invalid shard counts,
interruption, failed/duplicate custody, failed atomic writes, contradictory
process results, nonfinite JSON, successful unchanged selection, positive
coverage, missing Windows candidate, and a claimed pass followed by exit 19.
The 142 tests include all retained relevant controls, not 142 newly added tests.

The separate mandatory documentation/repository checks were attempted in this
sparse lane and **did not pass**: `check_docs.py` and `check_repository.py` each
reported 1,513 references to omitted historical/image/research files;
`check_m11_consistency.py` could not open the excluded `m11-retention.json`;
`retrieval_eval.py` could not load three excluded research documents. These are
recorded local checkout limitations, not waived gates. The principal must run
them on the fully populated cumulative source before admission. The compact
[qualification register](custody-qualification.json) binds the actual tested
tool bytes, command exit codes, log hashes and historical selector replays.

## Admission, limits and reversal

This receipt commit depends on the bounded transport commit for its sanitized
`read_retries` observations. Admit the transport first, then receipt strictness
and diagnostic retention, before any separately justified throughput change.
Reverting this focused receipt commit restores the earlier decoding and
failure-output behavior without modifying any original artifact or application.
The transport change can then be reverted independently if desired.

No case, required context, scientific input, watchdog, matrix cap, build flag,
runtime pointer, package extraction or publication lease changes here. No new
hosted campaign, native build, Windows execution, application test or owner
acceptance is claimed by this local apparatus qualification. Full applicable
source checks and hosted admission remain the principal's cumulative gate.
Sparse local worktrees intentionally leave runtime LFS payloads unmaterialized.

No hosted turnaround or runner-minute improvement is measured for this safety
correction. Better failure receipts can shorten diagnosis, and bounded read
recovery can avoid an infrastructure-only rerun, but their frequency and savings
remain unmeasured. Original negative evidence remains authoritative.
