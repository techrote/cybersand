# Original Windows shard failure and diagnostic recovery

Historical evidence review for CI-QUALIFICATION-RENAISSANCE-001, 2 December 2026.
Source of observed execution: `7b991938a2b66e3d82e062873eac654eada02282`.
This review establishes an observed process failure and a CI diagnostic cascade.
It does not identify or correct the native cause of the process failure.

## Original execution and fresh retry

The original [Windows shard 6 job](https://github.com/techrote/cybersand/actions/runs/46772438207/job/143091553216)
executed all 16 assigned cases. `test_liquid_desktop_default_host` printed
`LIQUID_DESKTOP_DEFAULT_HOST: 86 assertions; 0 failures`, then returned
`3221225477` (`0xC0000005`). Its original receipt correctly records `status: failed`.
The process ended after 14.178 seconds within its unchanged 3,940-second watchdog;
no timeout, launch failure or log-capture error was reported. In this collector,
`natural_completion: true` records an exit without watchdog termination; it does
not establish a successful return code. No dump or stack in these artifacts
identifies the failing instruction or native component.

The [fresh retry job](https://github.com/techrote/cybersand/actions/runs/46772438207/job/143105321654)
ran the same assigned cases and case plan against identical reported source and
runtime identities. This case printed the same assertion footer and exited zero
after 13.963 seconds. The retry is separate evidence; it does not erase or explain
the original nonzero exit. Neither timing is a controlled performance comparison.

| Original evidence | Attempt 1 | Attempt 2 |
|---|---|---|
| Shard artifact ID | `15553513443` | `15553973481` |
| Original ZIP bytes | 1,052,190 | 1,052,097 |
| ZIP SHA-256 | `c3d71c7162ed562049a839a66471e0b866cb9ec0b466eb00361da1a636e9de63` | `03a07cf5b09a1bc3912bb34a23b0e5fb168eb9f2ae6dedb51b39c0b499a7185d` |
| Case-log SHA-256 | `acbc382b2c19e0bdd57b09c36467fe49b3dc2938f99b7a1c89b0a4ddd663ed74` | `a8d81028bfdbd9561703cf061b46ea23eaaa6612998e291628bea25cac652c60` |
| Process return code | `3221225477` | `0` |
| Shard result | Failed | Passed |

Both ZIPs matched their provider artifact digests, passed ZIP CRC checks and
contained 65 members. Independent replay verified all 17 process-log hashes in
each artifact: 16 cases plus import, 34 original logs in total. The complete
source-derived Windows inventory was 533 cases across 34 shards. Source commit,
source tree, runtime build/source commits, native and Rapier runtime hashes,
Godot identities, source-input hashes, tested-input hashes, case plans, assigned
cases and scheduling metadata match across these two shard executions.

The successful retry coverage artifact `15554423847` binds 33 retained attempt-1
shards and the new attempt-2 shard 6. It retains the original attempt-1 runtime
artifact `15551894243` and execution-plan artifact `15552901575` under the accepted
[#845 custody contract](https://github.com/techrote/cybersand/pull/845). The original
failed shard artifact and failed reducer artifact were both still retrievable
and hash-verified during this review.

## Primary refusal and secondary diagnostic cascade

The [original Windows coverage job](https://github.com/techrote/cybersand/actions/runs/46772438207/job/143103054578)
first refused `Latest execution not successful: windows regression shard 6`.
That was the correct custody decision. Default success-conditioned download
steps then did not run. The always-run coverage verifier attempted runtime
source admission before reading custody and consequently raised a missing
`build/windows-candidate/candidate-provenance.json` error.

Artifact `15554623867` contains only the secondary traceback log, no machine
coverage or custody receipt. Its original ZIP is 701 bytes, SHA-256
`1e02c0e40620779d78fd06c1ac44c2816b081699dfa50bdb0d2c36a99e844094`.
The missing manifest is a consequence of the earlier refusal. These originals
do not support classifying it as an independent network or artifact-service
failure.

## Narrow CI correction

The earlier renaissance correction adds atomic incomplete/failed resolver and
Windows coverage receipts. This follow-up reads custody before loading a
downloaded Windows runtime. A failed resolver receipt is retained as an
`upstream_custody_failure` only after matching its schema, source, run, consumer
attempt, platform and integer shard count. Required failure details are checked;
malformed, duplicate-key, nonfinite or foreign receipts remain invalid evidence.
The coverage receipt includes the original failed receipt's exact byte SHA-256,
matched identity, original stage, failure class and error. These fields describe
the upstream refusal; they do not infer an application cause.

Successful paths still require source-derived execution-plan validation, exact
runtime/source admission and full command, exit-code, raw-log and coverage
verification. Historical resolved v1 receipts retain their accepted format.
No fallback, retry of behavioural success, gate suppression or test change was
introduced.

## Qualification and disposition

The focused command is:

```sh
cd tools/ci
python3 -m unittest test_verify_windows_godot_shards test_godot_attempt_custody test_verify_linux_godot_shards
```

All **92 tests passed** in 8.928 seconds. New controls establish primary refusal
before any missing runtime access; exact original receipt hashing; rejection of
13 identity/detail mutations plus malformed, duplicate and nonfinite JSON; and
successful plan, source and actual fixture coverage execution in order. A local
replay from the original attempt-1 API inventories regenerated the expected
failed custody selection and preserved it through the corrected reducer despite
absent plan/runtime directories. This is a diagnostic replay, not new Godot
execution or a replacement for the original missing machine receipt.

Two initial test invocations included incorrectly named nonexistent test modules;
each failed collection while the real selected tests passed. The corrected
explicit module inventory above passed. Both collection failures remain recorded
in the qualification record; the second original output is also retained outside
Git. Neither is relabelled as a passing run.

A follow-up also validates the requested full source hash, positive run/attempt,
platform and bounded integer shard count before accepting a matching failed
receipt. Seven malformed request controls and a whitespace-only error control
refuse. The final focused suite passes **93 tests** in 8.787 seconds; the earlier
92-test result remains retained separately. This validates the request's shape
and receipt agreement; successful checkout admission is still a separate check.

**SAFETY GO — PERFORMANCE BENEFIT INCONCLUSIVE.** No runner-minute or turnaround
improvement is claimed. Admission requires the cumulative exact-source gates.
Rollback reverts this follow-up commit; the preceding atomic failure receipts
and accepted exact-attempt selection remain available. The original application
failure remains owned by the [runtime lifecycle investigation](https://github.com/techrote/cybersand/issues/870).

The adjacent [machine-readable review](windows-original-failure-review.json)
retains all identities and verification counts. Original ZIPs, original process
logs and saved decoded provider job logs remain outside Git in the mission
evidence bundle. Runtime hashes are original receipt values; this review does
not claim a fresh runtime download, native execution or physical owner result.
