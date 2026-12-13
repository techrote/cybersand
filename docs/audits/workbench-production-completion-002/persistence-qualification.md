# Persistence qualification

Authority: mission evidence for WORKBENCH-PRODUCTION-COMPLETION-002. Historical
results retain their original source identities. The current Q5 source campaign
is `d22128df5ee785d6b08e5515467a26228d8b7da1`; its final disposition belongs in
the cumulative register. Earlier successful source populations remain useful
evidence even where a later packaging or additive-fixture gate failed.

The outstanding Windows failure was recovered before changing source. The
cumulative #874 application used the older persistence parent `40784e1b`, while
the independently passing #871 contained the later three-file correction
`a577739b`. The cumulative successor adopts that exact correction. Fresh Q2
Windows source execution passed the unchanged requirements, and its original
child logs, complete matrices and ordinary regressions were independently
replayed. The original failure remains recorded below; final execution belongs in
[`cumulative-qualification.json`](cumulative-qualification.json).

## Recovered failure and causal boundary

The original [Windows job 143800948342](https://github.com/techrote/cybersand/actions/runs/46975307055/job/143800948342)
executed source `14f9a907b267b761c0c6d16ab4e4fd5a8aad9e22`, tree
`008712b0d33157574132ec404091a1215051506e`. Its authored matrix stopped with
`Concurrent complete replacement refused`. The retained process evidence shows:

- Both concurrent children reached distinct staging paths.
- Child 5384 successfully committed the complete `first` document.
- Child 7692 reached the replacement boundary and truthfully refused with
  `Atomic material baseline replacement failed (Windows error 5)`.
- Both resulting reads were complete, valid `first` documents. The failing child
  reported `ok: false`, `committed: false`, phase `replace`.
- Nine authored rows and 75 helper assertions had completed. The profile matrix
  and nine subsequent ordinary authored-workflow regressions were not reached.

Thus the failed requirement was successful complete replacement by **both**
concurrent writers. This report did not demonstrate mixed bytes, false success,
or an ordinary Workbench `main.gd` interaction regression. The child fixture does
not load `main.gd`. The Windows error alone cannot identify the particular open
handle or operating-system actor that denied replacement.

The [independent passing Windows job 143807738374](https://github.com/techrote/cybersand/actions/runs/46977152361/job/143807738374)
used the same actual engine and native binary bytes as the failed cumulative
job. Comparing all declared authored-matrix inputs identifies only these three
differences:

| Input | Purpose of the already-qualified correction |
| --- | --- |
| `godot/scripts/workbench_file_transaction.gd` | Bounded retry of the same verified staging file for specific Windows atomic-move refusals |
| `godot/tests/test_workbench_file_transaction.gd` | Eight deterministic attempt-level fixtures, including persistent and non-retryable refusals |
| `tools/ci/run_workbench_save_qualification.py` | Preserve the concurrent result row before checking the unchanged assertions |

The source relationship is explicit: #874's first parent and `a577739b`'s parent
are both `40784e1bd2086651d312ffad5cf56c6351ec679b`. #874 was created before
the independently qualified correction. This is an omitted successor correction,
not evidence that combining two separately passing application components created
the reported replacement refusal.

## Adopted correction and preservation

[Commit a577739b](https://github.com/techrote/cybersand/commit/a577739b32bc8e0c2bd9d61e61c75b5a0dcb6516)
was adopted verbatim with `git cherry-pick -x` as the original local cumulative
commit `fb4c7e5bd7c029e66dc6fabc899081a4c04c4e3f`. Its published cumulative
equivalent is [`1e9d7f89ad38174ae9ac5db85e6ca43bdf824163`](https://github.com/techrote/cybersand/commit/1e9d7f89ad38174ae9ac5db85e6ca43bdf824163).
The local/published mapping is retained in [`source-custody.json`](source-custody.json).
The correction retries only the native atomic-move
refusal strings for Windows errors 5, 32 and 33. Four delays of 5, 10, 20 and
40 milliseconds permit at most five attempts and 75 milliseconds of scheduled
retry delay. This bounds the additional wait; it is not a bound on complete
operating-system call elapsed time.

Each attempt reenters the established native replacement endpoint and its
identity checks. It uses the same closed, byte-verified staging file. It does not
delete the existing target, re-stage different bytes, retry unrelated errors,
or report persistent refusal as success. The injected fixtures distinguish first
attempt success, transient errors 5/32/33, persistent error 5, unrelated error 17,
identity refusal and non-Windows execution. They retain staging identities and
bytes across attempts.

The runner still requires both concurrent transactions to succeed and the final
document to contain one complete writer outcome. Recording the failed row before
those assertions improves evidence retention without changing the requirement.

The seven production writers remain connected to the verified file transaction:

| Writer | Application source |
| --- | --- |
| Ordinary Setup saving | `godot/scripts/workbench_setup.gd` |
| Generated-map saving | `godot/scripts/workbench_generated_map.gd` |
| Architectural-project saving | `godot/scripts/architectural_generator_dialog.gd` |
| Generation-profile saving | `godot/scripts/worldgen_workbench.gd` |
| Material Lab test export | `godot/scripts/material_lab_panel.gd` |
| Transport profile copying | `godot/scripts/transport_profile_panel.gd` |
| Tower Water policy persistence | `godot/scripts/main.gd` |

This adoption changes no native source, public file format, naming rule, resource
bound, material identity, or Save-versus-Apply policy. The seven-writer source
projection remains independently reviewable in [#871](https://github.com/techrote/cybersand/pull/871).

## Authenticated original execution

The archives were independently downloaded during this mission. Their full ZIP
SHA-256 values match GitHub's artifact metadata. Original JSON receipts and their
recorded process log hashes were read and checked. The compact machine-readable
index includes exact source/tree, engine/native hashes, original failure
transactions, archive identity and report hashes:
[`evidence/persistence-intake.json`](evidence/persistence-intake.json).

| Original campaign | Source | Authored rows | Helper assertions | Profile rows | Ordinary regressions | Outcome |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| #874 Windows, [46975307055](https://github.com/techrote/cybersand/actions/runs/46975307055) | `14f9a907` | 9 completed before refusal | 75 | Not reached | Not reached | Failed concurrent replacement |
| #874 Linux, same run | `14f9a907` | 13 | 84 | 16 | 9 | Passed |
| #871 Windows, [46977152361](https://github.com/techrote/cybersand/actions/runs/46977152361) | `a577739b` | 10 | 153 | 12 | 9 | Passed |
| #871 Linux, same run | `a577739b` | 13 | 162 | 16 | 9 | Passed |

The original platform populations differ deliberately: actual OS denial/limit
mechanisms are platform-specific. Counts are not interchangeable. The Linux
campaign also reproduced the accepted-main negative control. Ordinary regressions
cover material baseline, architectural generator UI/discovery, paint history and
reopen, authored canvas and reopen, and generated Workbench and reopen. These are
source-bound original executions, not a numerical estimate of future reliability.

## Fresh cumulative source execution

The fresh Q2 source at `3f32af2215d275d7f2eaf871eefe35f6f0540d43`
completed both original persistence populations. Independent replay checked the
original child payloads and log hashes, natural process completion, exact
platform-specific cases, all eight retry fixtures, both concurrent commits, and
the nine ordinary regressions. This closes the recorded cumulative Windows
concurrent-replacement failure for that source. Its later evaluator assembly
failed a separate Git/LFS representation check, so that run did not qualify an
extracted cumulative evaluator.

| Campaign and source | Platform | Authored / helper / profiles / regressions | Original execution and independent replay |
| --- | --- | --- | --- |
| [Q2, 47002546392](https://github.com/techrote/cybersand/actions/runs/47002546392), `3f32af22` | Linux | 13 / 162 / 16 / 9 | Passed; complete original replay passed |
| Same Q2 source | Windows | 10 / 153 / 12 / 9 | Passed; complete original replay passed |
| [Q3, 47010605505](https://github.com/techrote/cybersand/actions/runs/47010605505), `5bff73ff` | Windows | 10 / 153 / 12 / 9 | Passed; complete original replay passed with authenticated GUI/console and retained runtime bytes. Later packaging failed. |
| Same Q3 source | Linux | Retained source population | The original A+B+C step passed; its original replay scope remains separately recorded. |
| [Q4, 47021301269](https://github.com/techrote/cybersand/actions/runs/47021301269), `368a9243` | Linux | 13 / 162 / 16 / 9 | Passed; complete original replay passed. The later additive retirement fixture failed. |
| Same Q4 source | Windows | 10 / 153 / 12 / 9 | Passed; complete original replay passed. The later old additive fixture failed; no evaluator was produced. |
| [Q5, 47023753750](https://github.com/techrote/cybersand/actions/runs/47023753750), `d22128df` | Linux | 13 / 162 / 16 / 9 | Passed; complete original replay passed on the exact final source and retained runtime bytes. |
| Same Q5 source | Windows source | 10 / 153 / 12 / 9 | Passed; the unchanged original reader passed again after independent artifact acquisition. |
| Actual Q5 Windows evaluator | Independently extracted Windows | 10 / 153 / 12 / 9 | Passed through the shipped package; the unchanged installed reader also passed independent original-artifact replay. |

The final Q5 campaign completed all three jobs successfully, including actual
Windows archive transfer, fresh extraction, the shipped launcher and complete
installed populations. The additional read-only
[audit 47035840630](https://github.com/techrote/cybersand/actions/runs/47035840630)
downloaded the exact source, evaluator and installed artifacts again, verified
their API identities, lengths, SHA-256 hashes, CRCs and extraction paths, and ran
the unchanged readers against the actual packaged engine/runtime bytes. Source
and installed A each passed all 10 authored cases, 153 helper assertions,
12 profile cases and nine ordinary regressions. The two reader processes used
their respective exact source/package roots. This audit launched no engine;
its evidence is a replay of the actual prior Windows executions.

The source and installed supplemental replay receipts are respectively
`cf420a909febf0031465fca5116d33b16904c04bff191d41d5d7dcc365e442f5`
and `011d3ff3e06f1e286bea8870e888bbe3697240b105660ed51859b16c963ce4c6`.
The complete audit artifact is [15686305597](https://github.com/techrote/cybersand/actions/runs/47035840630/artifacts/15686305597),
6,682,248 bytes, SHA-256
`42e7217494fcb34e85a9d7eac43a50bff63837980483407ae7083f1550697cae`.
Its four earlier preparation/activation attempts failed workflow validation
before any job was allocated; their IDs, exact commits and narrow context
correction are retained in the ledger. They are audit-tooling failures, not
application executions.

The Q4 and Q5 Linux replays also independently decoded all three accepted-main negative
control processes. The original 475-byte valid save became an unreadable
128-byte file under the registered file-size fault, and a distinct fresh process
confirmed that outcome. The accepted-main writer, fixture, native input set and
before/after bytes matched their retained identities. This remains a negative
control for accepted main, not a failure of the repaired candidate.

The separate Q5 Linux retirement witness passed its original strict reader with
117 assertions, natural process completion, confirmed cleanup and no error or
leaked-resource diagnostics. All five declared source inputs, both runtime
manifests and the pinned engine matched. Both Windows source and independently extracted execution passed the same
117-check gate, and their original strict readers passed the additional audit.
Source and independently extracted execution retain separate receipts.

Exact campaign/artifact identities and replay scope are in
[`evidence/ab-replay-ledger.json`](evidence/ab-replay-ledger.json). A source pass
is not substituted for independently downloaded package execution. Q3/Q4
failures and the corrected additive fixture retain their own identities in
[`response-retirement-qualification.md`](response-retirement-qualification.md)
and the cumulative register.

## Bounded adjacent review

The versioned interface preference writer in
[`workbench_workspace_preferences.gd`](../../../godot/scripts/workbench_workspace_preferences.gd)
already uses the same closed-byte helper and verifies the installed file with
the strict versioned reader. Its 8 KiB bound, explicit save, malformed-file
preservation and recoverable session defaults remain intact. Workspace and camera
settings are interface preferences, while camera history/bookmarks are current
World session state. The actual fresh-process preference evidence is summarized
in [`ergonomics-review.md`](ergonomics-review.md).

The geometry notebook already writes through the helper and verifies reload. Its
24-entry/2 MiB bounds and rejection of authority-bearing payload fields remain
owned by the creative workflow. The architectural-project writer remains in the
seven-writer population. Player/environment tuning remains validated application
state, propagated through the established native preparation/acknowledgement
interfaces; this mission adds no new persistent gameplay authority.

Existing Engineering Lab worker-setting persistence and cancellation/session
interfaces are owned by the adjacent session-reliability mission. Their direct
write paths were identified and left for that coordinated work. Existing
diagnostic-export and specialized native/RAMCACHE facilities are not silently
reclassified as covered by the seven-writer guarantee. Optional NetGraph exports
remain subject to their separate diagnostic candidate.

## Admission and remaining acceptance

**Independent persistence: READY FOR OWNER REVIEW** on the actual original
Linux and Windows results for `a577739b`. Retain that independently consumable
candidate even if optional diagnostics remain held.

**Cumulative persistence: READY FOR OWNER REVIEW.** The exact final Q5 source
passed fresh Linux and Windows qualification, and its actual independently
extracted Windows evaluator passed the same original functional requirements.
The overall ordinary evaluator is **ACCEPTABLE FOR PHYSICAL OWNER EVALUATION**;
that disposition is separate from the original #871 independent pass, any
mainline merge and physical acceptance. Exact outcomes are recorded in
[`cumulative-qualification.json`](cumulative-qualification.json) and
[`admission-register.md`](admission-register.md).

Saving is verified at the application/OS replacement boundary. These results do
not establish survival of power loss, faulty storage hardware, physical-media
durability, arbitrary filesystem semantics or physical owner acceptance. Ordinary
save/refusal/retry, fresh-process reopening and exact package execution remain
the applicable delivered scopes.
