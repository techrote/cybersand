# Recorder storage integrity recovery

Disposition: independent Draft/HOLD successor. No automatic merge, #783 closure,
physical owner acceptance or other storage-consumer admission.

## Source boundary

Current-main parent is `521cf16d94e16e49811fd4707556b96fcc642c36`, tree
`d439bdd8d2e380bc6ef3feed17f3b437e688e8d8`.
The donor is [#783](https://github.com/techrote/cybersand/pull/783), frozen head
`e38e8f3025dd9d37007450af9928af68f092345b`. Its recorder blob is
`03376f1c8d96f556eec42090aee722cc8365db01`; the admitted main recorder blob was
`7e60e26d9fe4ad01a1603cdfbe605aa6d463cf74`.

Only recorder storage hunks are recovered: new-session admission, closed-byte
frame verification, and manifest publication through the existing transaction
owner. Current main's later camera ROI/world extent behavior, immutable
snapshot ownership, bounded queue, counters and asynchronous finalization remain.

The shared `workbench_file_transaction.gd` remains byte-identical to main,
blob `aa76b5b9e39365a5b7a8e545e61aefaa634783bc`, SHA-256
`a48d50fabde5287eaf24af38a524e73daba736a314734c0970b7d9912ebac30e`.
It includes newer bounded Windows retry handling that a whole donor file copy
would discard. Native source, runtime binaries and provenance are unchanged.

The original donor fault child and OS driver are recovered byte-for-byte:

| Path | Git blob |
| --- | --- |
| `godot/tests/gameplay_recorder_fault_child.gd` | `2fd87a100164594f5a5dfbbf22bde107907fa220` |
| `tools/ci/run_recorder_storage_qualification.py` | `b92d63336013cc7d7b1276ff463100275fd4f69a` |

Four donor fault methods and their injected I/O boundaries are appended to the
current original recorder fixture. None of its 165 current assertions is removed;
24 added assertions produce a 189-check population. The unchanged transaction
fixture has 162 Linux or 153 Windows assertions; the difference is its original
nine real Linux symlink assertions, including fixture write checks.

## Reproduced failure and current correction

[Original local reports and logs](recorder-storage-local.json) preserve both
the failed baseline and successful development control. Each records actual
engine/source hashes and natural process outcomes. The development result is
explicitly an uncommitted patch, not a claim that main passed the correction.
The later exact published head receives a fresh committed-source qualification.

At pinned Godot `4.7.stable.official.5b4e0cb0f`, main passed its original 165
assertions and the normal OS storage control. After a valid initial manifest,
the real Linux subprocess file-size limit was reduced to 128 bytes. Main counted
the 128-byte truncated frame as written and truncated its prior 5,836-byte
manifest to 128 invalid bytes. Final failure reporting did not recover the
destroyed previous manifest. This is actual discarded evidence, not merely a
missing source check.

The recovered consumer passed all 189 recorder assertions, all 162 unchanged
Linux transaction assertions, and both real OS cases. Under the same limit it
reported zero written frames and failure, retaining the entire earlier readable
manifest with its original hash and `recording` disposition. Normal completion
still wrote the full 1,024-byte test frame and a completed manifest.

Persisted session names intentionally allow ASCII letters, digits, underscores
and hyphens; existing session directories or frame files are refused. In-memory
recording retains its independence from the native replacement capability.
There is no implicit resume, cross-process edit-lock or power-loss guarantee.

## Independent qualification route

`tools/ci/qualify_recorder_storage_salvage.py` binds exact HEAD/tree and clean
source, all recorded native inputs, actual native/Rapier bytes and pinned Godot.
It executes import, complete registered recorder/transaction fixtures with their
original watchdogs, and the unchanged two-case OS driver. Linux exercises a real
short write; Windows exercises a real sharing lock after initial publication.
No platform case is replaced by an injected equivalent or silently skipped.

The branch-only workflow uses literal GitHub-hosted Linux and Windows jobs,
full provenance ancestry, exact text and long paths. It retains all receipts and
runs existing repository/provider checks. Full repository docs qualification is
separate. The aggregate workflow deadlines exceed the original component
budgets; no old watchdog or substantive acceptance predicate is weakened.

Current-source cross-platform claims require those exact hosted receipts. GUI
presentation, portable delivery, performance overhead and physical owner
acceptance remain separate. Microscenario capture, Tower exports and the larger
#783 retrieval/knowledge programme remain unresolved independent candidates.
