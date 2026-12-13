# Post-976 failure-safe storage qualification

**Dated engineering evidence: 2026-12-13. Implementation candidate / Draft / HOLD.**
This record covers the recovered recorder, MicroScenario capture and Tower
observation transactions. It grants no mainline merge or unrelated product
acceptance. The knowledge-tooling increment is independently reviewable and is
not a dependency of this storage increment.

The executable product tested here is published at
[`947d8fe5b095e6704432335bcefe52ec7c846972`](https://github.com/techrote/cybersand/commit/947d8fe5b095e6704432335bcefe52ec7c846972),
tree `ff78b442a92d6f9a2cf7a7484067320c5d90a4ee`. The Linux checkout used local
commit `11443eb06e0be91258de64d2571b0f6867c45d71` with that identical tree. Raw
receipts retain their actual execution commit; they have not been relabelled.
This documentation-only record is appended after qualification and does not
claim that its own later commit was executed.

## What changed and why

All three consumers now use the stronger current transaction helper. Binary
recorder frames use its new `write_bytes` entry point; text uses the same
write/close/readback/replace path. A verified complete sibling stage is the only
file passed to the existing native replacement endpoint. Failure preserves the
old target, reports refusal and retires only this operation's stage when cleanup
is possible. A cleanup failure identifies the retained uncommitted path.

Recorder session creation refuses existing sessions and unsafe explicit names.
Its written-frame counter advances only after the required files commit. Capture
acknowledgement and Tower's visible export result follow the actual file outcome.
The CLI preserves its output-path and success/error exit contracts. The Web
override preserves the parent's boolean return type; browser persistence has not
been qualified by these desktop runs.

The native replacement implementation is unchanged, including its identity,
directory and link checks. All **228** current native compiled inputs match the
retained runtime provenance. The helper's Windows retry section is byte-identical
to the launch foundation: only exact atomic-move errors 5, 32 and 33 are retried,
with waits of **5, 10, 20 and 40 ms**, for at most five attempts against the same
verified stage. There is no target-delete fallback and no native rebuild in this
increment. Exact identities are in [qualification.json](qualification.json).

## Observed failure and original-target preservation

The independent causal control used launch main
`521cf16d94e16e49811fd4707556b96fcc642c36` with the pinned engine and retained
native runtime. After a valid recorder manifest existed, the parent imposed
Linux `RLIMIT_FSIZE=128` and ignored `SIGXFSZ` so the application had to handle
the storage refusal.

| Observation | Launch main | Qualified recovered consumer |
| --- | --- | --- |
| Existing manifest | 5,824 valid bytes became 128 invalid bytes | All 5,829 original bytes and their SHA-256 remained unchanged |
| Frame payload | A truncated 128-byte final `.ids` file remained | No final frame was published |
| Written-frame count | Incorrectly reported 1 | Reported 0 with explicit failure |
| Recovery control | Ordinary baseline operation succeeded before injection | Fresh-session retry completed with one readable frame and a complete manifest |

The different initial manifest lengths reflect separately executed disposable
sessions and their recorded paths/timing. The preservation assertion compares
the exact before/after bytes within each run, not byte equality across sessions.

The final Linux population contains **ten** exact original-target preservation
witnesses: recorder short write and interrupted final publication, then buffered
write and directory-permission refusals for controller capture, CLI capture,
ordinary Tower and Water/blind Tower. Each witness records matching full SHA-256
and length, valid old JSON, and the applicable recovery result. Process
interruption deliberately leaves one complete uncommitted manifest stage; a
fresh session succeeds without changing that retained stage. The detailed
witnesses and original report digests are in [qualification.json](qualification.json).

## Qualified populations and evidence boundaries

| Population | Recorded source | Result | Evidence class |
| --- | --- | --- | --- |
| Final Linux recorder runner | Local `11443eb06…`, published-equivalent tree `ff78b442…` | **7/7 passed** | Real recorder writer, OS write refusal and direct process termination |
| Final Linux capture runner | Same frozen tree | **6/6 passed** | Real controller method and native CLI, OS refusals and retry |
| Final Linux Tower runner | Same frozen tree | **6/6 passed** | Real public method/button callback, ordinary and Water/blind formats |
| Earlier Linux authored-save runner | `6e2bbe1037cd773dcd17c319513eb7ad95f12665` | **13/13 passed** | Existing consumers, real OS faults and separately labelled injected boundaries |
| Earlier Linux transaction assertions | Same `6e2bbe103…` receipt | **227/227 passed** | Injected byte/operation/retry boundaries plus real native replacement |
| Earlier Linux recorder assertions | See source qualification in `qualification.json` | **203/203 passed** | Current recorder controls plus added failure/recovery cases |
| Earlier Water/MicroScenario scene controls | `44cd93e8e9f8274bbc5995d8359ceacc07763ede` | Both exited 0 without engine errors | Actual scene integration, separately retained source |

The final Linux rerun is limited to the three recovered consumer runners. It
does not re-date the earlier unit, authored-save or scene populations. Initial
sparse-checkout preparation failures remain retained: missing native source
prevented initial receipt construction; missing `main.tscn` caused a scene-load
refusal and a timed-out scene control. Those attempts were rejected. Exact source
hydration, without test or timeout changes, enabled the subsequent clean runs.

### Hosted Windows result

The separate GitHub-hosted Windows carrier completed successfully in run
[49070635778, job 150943144417](https://github.com/techrote/cybersand/actions/runs/49070635778/job/150943144417).
It checked out published product `947d8fe5…` and executed the pinned official
Godot 4.7 GUI engine directly, with verified source-matched Windows native and
Rapier DLLs. The principal downloaded and independently authenticated
[artifact 16658062912](https://github.com/techrote/cybersand/actions/runs/49070635778/artifacts/16658062912):
441,143 ZIP bytes, 121 files, SHA-256
`45366c7ba5e42a0bcdefb872f37ac75ac76a356ad43a64d7765fcb56d8f5bc15`.

| Windows population | Result |
| --- | --- |
| Recorder: normal, locked final manifest, interrupted final publication and recovery | **5/5 passed** |
| Controller/CLI capture: normal replacement and locked-target refusal/retry | **4/4 passed** |
| Ordinary/Water-blind Tower: normal replacement and locked-target refusal/retry | **4/4 passed** |
| Focused transaction assertions | **218/218 passed** |
| Focused recorder assertions | **203/203 passed** |

These are actual Windows filesystem tests. Target handles withheld delete
sharing; independent DELETE-access probes returned Windows error 32, the native
replacement reported its actual error 5 refusal, old file hashes and lengths
remained unchanged, and unlocked operations subsequently succeeded. The
interruption case terminated the directly launched engine before final manifest
replacement. Six exact preservation witnesses and 25 verified raw log hashes
are bound by the downloaded receipts. Transient lock-release timing remains an
injected-test claim, not an actual Windows timing observation.

All **2,840** source inputs matched committed Git content and declared checkout
rules: **2,835** were exact raw bytes; five existing PowerShell files used the
CRLF checkout required by committed `.gitattributes`. Their raw hashes are not
claimed identical to LF Git blobs. The five paths and both hashes are recorded
explicitly in `qualification.json`. Native **228** and Rapier **17** compiled
inputs matched their retained runtime provenance. Windows and Linux assertion
totals describe their original platform populations; the Windows helper total
is 218, not the earlier Linux total of 227.

## Donor disposition

The principal donor is [#783](https://github.com/techrote/cybersand/pull/783) at
`e38e8f3025dd9d37007450af9928af68f092345b`. Supporting #774, #778, #781 and #786
were compared at the exact supplied commits. The complete path/blob matrix and
per-path decisions are in [donor-disposition.json](donor-disposition.json).

| Donor path or family | Disposition |
| --- | --- |
| `godot/scripts/gameplay_recorder.gd` | Adapted the missing safety into current main; retained current extent/camera/queue contracts and strengthened every frame payload with transactional staging |
| `godot/scripts/main.gd` | Recovered only the capture writer and Tower observation result behavior; retained the surrounding current implementation |
| `godot/scripts/tower_panel.gd` | Recovered the scoped observation button/status result behavior |
| `godot/scripts/web_demo_controller.gd` | Applied the narrow compatible boolean return contract |
| `godot/tests/run_microscenario.gd` | Recovered the transactional CLI writer; final whole-file blob matches the principal donor |
| `godot/scripts/workbench_file_transaction.gd` | **Historical helper rejected**; extended current main's stronger helper with `write_bytes` and retained subsequent Windows retries |
| Three `tools/ci/run_*_qualification.py` storage runners | Recovered and adapted to current source/runtime identities, stricter error detection, explicit platform gaps and original-target readback |
| Three consumer fault children | Recovered capture/Tower fixtures; extended recorder fixture for initial-write refusal and closed-stage process interruption |
| Existing recorder/helper tests | Preserved current regressions and Windows retry tests; added meaningful binary, refusal, cleanup and subsequent-operation cases |

Supporting #774 and #778 have identical blobs for these six reviewed consumer
paths and no shared helper. #781 and #786 share an earlier helper and Main
variant. None was wholesale imported. No archived evidence originals, save-format
change, native simulation/renderer change, launcher work or global CI registry
change is part of this increment.

## Reproduction and remaining limits

Use the [operational guide](../../failure-safe-storage.md) with the exact pinned
Godot engine and source-matched native and Rapier runtimes. Run each recovered
runner with a new disposable `--evidence` directory, then the focused
`test_workbench_file_transaction.gd` and `test_gameplay_recorder.gd` scripts.
The reports record commands, source and executable hashes, platform-specific
cases, original file identities and logs. The committed JSON records below are
compact custody indexes; they do not replace the original evidence archive.

- Transactions protect each file. They do not commit an entire frame or
  recording as one atomic group. If a later frame payload fails, an earlier
  complete payload can remain in the incomplete session. A retained manifest
  marked `recording` is not a completed recording.
- Closed-byte validation and atomic naming do not establish fsync/hardware-cache
  or power-loss durability, hostile multiwriter isolation, session resumption or
  automatic recovery of an abruptly interrupted stage.
- Actual Windows persistent sharing refusal is distinct from retry-policy
  injection. Real transient lock release inside the retry window was not tested;
  exact attempt/delay limits were tested through injected operations.
- Headless public-method, callback, native CLI and scene controls do not establish
  rendered owner acceptance or physical simulation acceptance. Clipboard success
  is claimed only where the host exposes that capability and readback verifies it.
- Browser IDBFS synchronization and browser download/export transport were not
  exercised. No desktop success is promoted to browser acceptance.
- The direct Windows engine binding removes launcher/image ambiguity; no
  observed console-wrapper orphan defect is claimed.
