---
title: Extracted Windows process lifetime ownership review
status: Historical record
document-kind: audit
scope: Authentic sequence-14 evaluator failure and the bounded sequence-17 observer correction
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [README.md, extracted-index-integrity-review.md]
---

# Extracted Windows process lifetime ownership review

**Draft/HOLD. No merge, default activation or physical acceptance.** This record
separates executed application evidence from qualification-tool controls. Earlier
failures remain failures and must not be relabelled with the next source SHA.

## Original extracted failure

Application `1da0644b171cc303589d02e5719bd56e02febb6f`, tree
`f0a9d55c3f472f464e57822e6d64a4bf04c0efc7`, completed its prerequisite source,
native, M4, publication, actor and matched-performance campaign scopes. The
[dedicated delivery run](https://github.com/techrote/cybersand/actions/runs/46286591081)
nevertheless ended with 25 successful jobs, one failed fresh Windows evaluator
job and one skipped guarded publisher. Package creation is not evaluator
qualification.

The fresh Windows job downloaded and verified the exact uploaded evaluator,
then failed during persistent-area shortcut reopen with
`Missing or failed held-handle child lifetime`. Its original 35-member failure archive is artifact
`15324264617`, 835751 bytes, SHA-256
`bcc95d19023aa44b4dab5ee2b73495627e6306c1048d48a69da6ddf7dfe73300`.
No subsequent extracted M4/accepted-feature/module population or final payload
verifier completed. No timeout cleanup ran in these three launcher invocations.

Cold launch and the two persistent launches all exited naturally with code zero.
All twelve observed bundled Godot GUI/console lifetimes exited with code zero.
The failing reopen had 58 held query identities but only 57 admitted process-tree
identities. The extra row was `C:\Windows\System32\winlogon.exe`, PID 6356,
reported parent PID 6296, creation identity `134404505875929079`. It was older
than this launch's root by 1231.5830447 seconds and older than the current numeric
parent's creation identity by 1247.179923 seconds. The actual sampler recorded
`older_process_cannot_be_descendant:6356`; its admitted resource rows and samples
excluded the foreign identity.

The lifetime reader opened and retained its query handle before the sampler
applied its unchanged parent/creation checks. Its final export included every
held handle. This disagreement between query observation and admitted ownership
caused the strict exit validator to refuse an unrelated, still-running process.
The affected original functions were also present on accepted main. This is an
observer ownership defect; these witnesses do not demonstrate a simulation hang.

The failure-only census matched all 27015 declared payload entries and the two
captured source-index byte streams. That sequential census is neither an atomic
filesystem snapshot nor the uncompleted final payload-verifier result. The
original failed receipts, logs, raw index bytes, payload census and three
independent reviews remain retained.

## Preserved concurrent source corrections

The integration branch advanced during independent review. Commit
`f4b37fa1ecf44ee1f5b95670ba12083f3b69291f` preserves the source Git index's mtime
on its exact external byte copy and refuses timestamp precision loss. Commit
`3b81b0d101c34bd46ce5896dd04925ef70e38cf6` limits lifetime export, persistent
window close and per-child cleanup to exact identities in `ProcessTree.latest`.
Both commits and their independent campaign identities are preserved in ancestry;
their results are not inferred from the sequence-14 campaign.

Review found two remaining lifetime problems in the latter source: rejected
handles were still read before filtering and retained across samples, and the
live-root cleanup still used numeric `taskkill /T` traversal. Its updated close-
window API also left three existing RAMCACHE test calls with the earlier
signature. The actual original RAMCACHE suite ran 34 tests, produced one
`TypeError`, and retained its two declared Windows-only skips.

## Bounded ownership correction

The new wrapper applies the unchanged generic sampler and then retires query
handles whose exact `(pid, start_id)` identity was not admitted to `latest`.
Retirement also executes when sampling raises between query and admission.
Previously admitted identities keep their held exit handles. The existing
inventory and admitted-identity bounds are unchanged; rejected handles cannot
accumulate between completed samples. A separate diagnostic retains the total
rejection count and at most 32 identity observations, with no export, window-
close or termination authority.

Root timeout cleanup uses the launch's actual `Popen` process handle. Each
observed child still requires the original admitted identity and a fresh creation
identity check before termination. Reused numeric PIDs do not gain authority.
This covers observed owned identities and does not claim complete enumeration
of unobserved descendants. Handle closure failures remain explicit failures;
cleanup attempts continue for the other held handles. The change does not alter
the generic `ProcessTree`, success/exit requirements, launch deadlines, normal
close readiness, renderer, native simulation, payload inventory or package
source-identity validator.

Six controls combine the actual generic sampler, deterministic fake Win32 query
APIs and the unchanged strict lifetime validator: the original older-process chronology and an unreadable rejected handle;
640 rejected candidates across five bounded samples; PID reuse; an exception
after observation but before admission; live-root cleanup; and strict refusal
of admitted live or nonzero-exit children. The exact same six control bodies
against `3b81b0d` produced one pass, four failures and one error. Against the
correction the full cold-launcher suite passed all 30 tests. The adapted existing
RAMCACHE suite passed 32 tests with its two original Linux-side Windows skips.
These are unit/reader controls, not Windows API, Godot or native execution.

Both complete suites are now registered in the Linux source gate and Windows
package-admission step. The Windows job must execute the two PowerShell-specific
controls on that OS. No Godot scenario is removed or replaced by these tests.

## Real Git provenance counterfactual

Independent real-Git execution reproduced a separate subtlety in the private-
index reader: a newly created copy can have a newer mtime than the source index,
allowing Git to miss a same-size, same-mtime source edit. In a disposable fixture
with `core.trustctime=false`, `core.checkstat=minimal` and an aged cached clean
file timestamp, the direct original query detected the edit, the sequence-14
reader incorrectly reported clean, and the preserved `f4b37fa` reader detected
the edit while retaining all original Git and source bytes.

The original committed regression happened to pass against the old reader under
default Git settings; the two fixture-local settings alone also failed to expose
the defect in the observed fast timestamp cohort. Those authentic controls and
the initial reviewer expectation refusal remain retained. The regression now
ages the clean file timestamp and stages that unchanged file before recording
its index and metadata, then performs the same-size edit. This removes the
ctime/inode shortcut and the fresh timestamp coincidence without sleeping or
changing production Git configuration. The identical strengthened test fails
the old reader and passes the timestamp-preserving reader. The exact raw indices,
query output and all 124 review commands are retained with the counterfactual.

## Required next-source disposition

Request sequence 17 reruns delivery on its own committed source. All earlier
source identities, failed/censored/skipped observations and independent reviews
remain separate. Fresh native, Linux, Windows, graphical and package gates are
still required by the existing campaign. Only a new independent Windows job
that downloads, extracts and executes that exact uploaded archive, followed by
the unchanged complete verifier, can qualify the new evaluator. Physical owner
acceptance and any decision to merge or enable Structures remain outside this
software qualification.
