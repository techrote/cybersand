---
title: Failure-safe recording and observation exports
status: Current
document-kind: guide
scope: Recorder, MicroScenario capture and Tower observation file transactions in the post-976 candidate
canonical-for: []
last-reviewed: 2026-12-13
related-documents: [../../docs/operations/gameplay-recording.md, ../../docs/operations/microscenarios.md, ../../docs/operations/experiment-tower.md, ../../docs/operations/current-and-historical-validation.md]
---

# Failure-safe recording and observation exports

**Implementation candidate / Draft / HOLD.** This guide describes the recovered
storage behavior on `reconcile/post976-failure-safe-tools-001`. It does not admit
the historical ULTIMA branch or qualify unrelated save formats, physics or Web
persistence. The donor is [#783 at e38e8f3025](https://github.com/techrote/cybersand/tree/e38e8f3025dd9d37007450af9928af68f092345b).

## Ordinary operation and outcomes

| Consumer | Destination | Successful acknowledgement | Refusal |
| --- | --- | --- | --- |
| Desktop gameplay recorder | A new directory beneath `user://recordings/`, containing `recording.json` and frame payloads | A frame counts as written only after all its required files commit; final manifest records completion | Admission stops, status identifies the failure, and the session remains incomplete |
| MicroScenario Capture | `user://microscenario-observation.json` | The retained comparison result and available clipboard update after the file commits | Previous capture remains; the caller reports `MicroScenario capture:` and does not acknowledge the requested result |
| Native MicroScenario CLI | The existing `--output=PATH` argument | `MICROSCENARIO_RESULT` after commit | `MICROSCENARIO_ERROR` and exit 2 for storage refusal |
| Tower Export observation | `user://tower-observation.json` | A visible export status reports file success and whether clipboard copying was available or confirmed | A visible refusal reports the file outcome and preserves the previous clipboard |

The existing output schemas and file names are unchanged. Relative CLI outputs
continue to resolve from the Godot project directory; their parent directory
must already exist. A later successful capture clears its own earlier capture
error without clearing unrelated diagnostics. Tower export status is separate
from Water policy save status.

Recordings are new sessions, never implicit resume. Explicit session names use
ASCII letters, digits, underscores and hyphens. An existing session directory is
refused, preserving its manifest and frames; select a new session name to retry.
Automatic names retain their existing timestamp form. The current world-extent
validation, bounded queue and immutable snapshot ownership remain in force.

## What the transaction guarantees

[`workbench_file_transaction.gd`](../../godot/scripts/workbench_file_transaction.gd)
owns both `write_text` and `write_bytes`. Format validation, document size policy
and destination selection remain in the consumer. The helper creates a random
sibling staging file, writes and closes it, then reopens it to compare its length
and exact bytes with the intended payload. An initial write, flush, closed-byte
verification or replacement failure cannot intentionally truncate the prior
target. Only the existing native same-directory replacement endpoint commits
the staged file. A missing safe-replacement capability causes an explicit
refusal before recorder session directories are created.

The current Windows retry policy remains unchanged: only the three exact native
atomic-move refusals for Windows errors 5, 32 and 33 are retried, with delays of
5, 10, 20 and 40 milliseconds. Each of at most five attempts repeats the native
endpoint checks against the same verified stage. Persistent refusal remains a
failure; there is no target-delete fallback. The native path also retains its
directory, link and same-file identity checks.

The helper retires its own temporary file on failure. If cleanup itself fails,
the error names the retained temporary path and `staging_retained` identifies it;
that file is not a committed result. Unrelated old `target.tmp` files are not
reused or removed. Recorder errors propagate this cleanup information.

Every recorder payload is staged, including binary `.ids` and `.bmp` files.
The frame JSON commits after the required payloads, and the written counter
advances only after the complete frame succeeds. These are per-file transactions,
not an atomic group spanning every frame or the whole recording. A failed later
payload can leave an earlier complete payload in the incomplete session. A failed
final manifest update preserves its previous valid bytes; a manifest still marked
`recording` is not a completed recording even if some frames are present.

## Focused qualification

Use the pinned Godot executable and the source-matched native runtime. Independent
qualification runners retain machine-readable reports, process logs and actual
before/refusal/retry file hashes in the chosen evidence directory:

```sh
python tools/ci/run_recorder_storage_qualification.py --godot /path/to/pinned/Godot --project godot --evidence /path/to/new/recorder-evidence
python tools/ci/run_microscenario_capture_qualification.py --godot /path/to/pinned/Godot --project godot --evidence /path/to/new/capture-evidence
python tools/ci/run_tower_observation_qualification.py --godot /path/to/pinned/Godot --project godot --evidence /path/to/new/tower-evidence
```

Run the focused `test_workbench_file_transaction.gd` and
`test_gameplay_recorder.gd` regression scripts as well. Deterministic injected
I/O refusals establish boundary coverage, including retry limits and retained
temporary-file reporting. The separate subprocess campaigns exercise the real
consumers with OS file-size or permission failures on Linux, and target locking
when executed on Windows. Preserve their platform labels: a simulated Windows
retry case on Linux is not Windows filesystem execution.

The Tower child exercises the actual method and export button with ordinary and
Water/blind report data. The capture child checks retained-result acknowledgement;
the CLI uses its actual native scenario runner. These are focused application
caller tests, not a complete graphical owner playthrough. A passing command is
evidence only for its recorded source, runtime, platform and original population.

## Boundaries

Closed-byte verification and atomic naming do not promise power-loss durability,
filesystem recovery after abrupt process termination, concurrent-edit conflict
resolution or complete simulation replay. Concurrent successful writes to a
replaceable observation target remain last-writer-wins. No native simulation,
renderer or persisted format changes are required by this increment.

The Web controller retains the parent method's boolean export result, but browser
IDBFS synchronization and downloadable export transport require their own
qualification. Copy-path and Open-folder controls remain owned by the separate
owner-playthrough programme. The shared helper retains the subsequent Windows
retry safeguards instead of restoring the older ULTIMA helper.
