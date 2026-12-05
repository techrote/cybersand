# Independent compilation candidate review

Specialist C reviewed the opt-in compiler-pool candidate independently of its author. The first source, `95e372bf88be57a17198c6a4f264599dc06e448f`, contained a demonstrated descendant-retirement defect. The corrected source, `bc35c19ca50ac645f99f2e28f89aa82d0cf4e977`, resolves that witness and passes the expanded focused controls. This review does not establish a hosted performance benefit or enable the option by default.

The [machine-readable review](compilation-independent-review.json) hashes the original evidence files. Retain the [initial failing witness](compilation-review-evidence/descendant-retirement.json), [corrected replay](compilation-review-evidence/repaired-descendant-retirement.json), [exact executed replay apparatus](compilation-review-evidence/replay_descendant_witness.py), [snapshot input hashes](compilation-review-evidence/snapshot-identity.json). The initial and corrected raw suite logs are retained in the separate original-evidence bundle, with their hashes in the machine review; repository policy excludes raw logs from source. The replay apparatus retains its original local snapshot paths; it is original experimental evidence, not an installed repository test driver.

## Original defect and sensitivity

The initial cleanup sent SIGTERM to each compiler process group, waited for its driver, and escalated only if that driver failed to exit. An independently constructed driver spawned a child that ignored SIGTERM. Two drivers exited, while both children remained alive after the helper returned 143. Exact Linux creation identities were recorded; the reviewer then retired only those children. The original failed receipt and output are retained unchanged in the adjacent review evidence.

The original nine-test suite passed in 1.715 seconds. Its ordinary sleeping child accepted SIGTERM, so that suite did not detect the defect. A successful compiler or linker leaving a surviving descendant was another uncovered false-success path. Neither mechanism was admitted on the strength of the initial tests.

## Corrected ownership

The corrected helper creates one Linux child-subreaper for the complete bounded pool. It reuses the accepted native watchdog's namespace check, descendant observation and process creation identities. Cleanup retires the owned descendants independently of the compiler driver's exit. Live descendants after an apparently successful compiler or linker make qualification fail; the original driver error remains separately recorded. The helper's own process must begin without unrelated children, and signalling remains limited to observed owned creation identities.

An immutable ten-file snapshot of the corrected source was used for independent verification. All 13 tests passed in 3.759 seconds. They cover actual GNU compilation and execution, byte equality and constructor/link order, one/two-driver bounds, unsupported input refusal, original compiler/link errors, preservation of prior evidence, real builder atomic publication, cancellation, TERM-ignoring children, detached children after success, linker survivors, preservation of original exit 19 and preservation of an unrelated sibling.

The reviewer's original two-child witness was replayed independently against that snapshot. All seven checks passed: helper exit 143, both original child identities retired, unrelated sibling still alive, incomplete result, no successful runtime hash, no cleanup error and authentic final hashes for both original logs. The receipt and the independent replay apparatus are retained next to the original failed observation.

## Build semantics and scope

Static comparison against accepted main confirms that both builder command arrays retain their original compiler arguments, source order, static archive order, linker flags, deterministic environment, strict pinned dependency/compiler controls and output-hash enforcement. The new path only replaces the existing monolithic invocation when the explicit build variable selects two drivers. Default one remains the original command. Invalid bounds refuse before building. The source block is split into fresh, uniquely named object files; no persistent object cache or historical test result is introduced. Ambiguous driver modes, response files, language overrides and LTO refuse.

The original shell wrappers still build into a temporary output and rename only after successful completion and existing verification. The actual small GNU fixture checks executable behavior and binary-byte equality; it does not prove equality of every full extension or Windows build. The targeted builder control proves that a compiler failure preserves a prior runtime and that a subsequent successful build can publish its replacement. Native scientific workloads, sanitizer targets, ordinary case inventories, workflow contexts and scheduling caps are outside the changed files and were not reduced.

## Remaining qualification boundaries

- Full source-bound extension builds and exact binary/input comparisons remain the compilation lane's separate measurements. This review does not claim them.
- Windows output compilation is performed by the existing Linux cross-build route. These controls do not execute a Windows native runtime or establish target-platform behavior.
- The helper deliberately requires Linux process ownership. A mismatched PID namespace or unsupported host refuses rather than weakening supervision.
- A cleanup exception remains a non-successful result with no runtime success hash. A diagnostic follow-up was requested to make unsealed partial-log handling explicit if retirement itself cannot be proved; such logs must not be presented as immutable completed evidence.
- No hosted turnaround or runner-minute saving follows from the small control timings. Keep the candidate opt-in and Draft/HOLD pending the complete compilation/performance dossier.

Disposition for the repaired process-ownership mechanism: **SAFETY GO — PERFORMANCE BENEFIT INCONCLUSIVE**, limited to the source and controls above. This does not replace the principal's cumulative source review or authorise any merge, runtime publication or default concurrency increase.
