---
title: Native Workbench capture cancellation across F2 and reopening
status: Current
document-kind: evidence
scope: Test-only local follow-on to the frozen session qualification source
canonical-for: []
last-reviewed: 2026-12-03
related-documents: [native-active-capture-local.json, native-benchmark-local.json, specialist-b-review.md]
---

# Native Workbench capture cancellation across F2 and reopening

**Draft/HOLD.** The extended native fixture passes **41 checks with natural
exit 0** in one complete Linux headless execution. It preserves all original
27 headless assertions, including the uninterrupted production ten-second
benchmark. This is a test-only follow-on to frozen source
`a14873014fb5912e3749c46e8d7aa70a26a3ffb9`; that hosted campaign does not contain
the additional assertions. No production, engine or dependency code changed.

## Added ordinary application coverage

After the original uninterrupted benchmark, the fixture starts another manual
measurement in the first actual native Workbench. It uses the ordinary F2
navigation route while that request is active. The supported
[`Node.tree_exiting` callback](https://docs.godotengine.org/en/stable/classes/class_node.html#class-node-signal-tree-exiting)
copies the Lab's values after its `_exit_tree` callback, while the node remains
valid. The observation contains the cancelled request and owner, the reason,
empty request counters and owner, absence of an active Timer and stopped polling.
One weak reference verifies the normally retired Timer is destroyed; the
retained evidence contains no old Workbench or Lab object.

The launcher then opens a second actual native Workbench. It begins a new manual
measurement under its own host identity and lets the unchanged production Timer
complete naturally. That full interval crosses the old request's original
deadline. An ordinary timeout-signal observer records zero completion deliveries
from the retired Timer. The new saved report identifies only the new request and
owner, contains native progress, and retains the inherited clock settings.
Neither timer is manually fired, shortened or delayed by the fixture.

The retained passing run records first-session request **5** cancelled once,
then successor request **1** under a different host. Both Worlds happen to have
native generation 2, so the observation also makes clear that a World generation
alone is not session identity. The first completed benchmark lasts 9.997095
seconds and observes 596 native ticks; the successor lasts 9.985160 seconds and
observes 593 native ticks. Both satisfy the original frame-quantization allowance
for a production ten-second Timer. There are zero Rapier steps on these ordinary
blank canvases; this evidence makes no mechanical-workload claim.

## All local attempts remain visible

| Attempt | Outcome | Interpretation |
| --- | --- | --- |
| First extension | 40 checks, 2 failures, natural exit 1 | The two new successor assertions read the abbreviated UI result instead of the saved report. The active-F2 cancellation checks passed. The failed fixture and original records are retained. |
| Corrected fixture, incomplete | No terminal result or process-exit receipt | The command session became unavailable. Its partial log contains the unchanged compound Pause assertion failure, without operand observations. This is incomplete negative evidence; neither its exit nor cause is inferred. |
| Complete retained rerun | 41 checks, 0 failures, natural exit 0 | The fixture reads the declared successor report, checks that it exists and records bounded Pause values before the unchanged assertion. All inputs remain stable through completion. |

The final fixture adds 99 lines and removes none from the original native test.
The two complete attempts authenticate 1,474 project inputs and differ only in
this fixture. Their production bytes and runtime identities match. The final
run uses an isolated profile, the existing 90-second internal waits and a
1,200-second external allowance. The local runner writes its identity before
the final execution. Total observed process duration is 28.640 seconds; this is
not a performance comparison or a shutdown-reliability estimate.

Root's later action-status feedback correction was intentionally not imported.
The incomplete compound Pause failure cannot be attributed to that separate
mechanism without the missing observations. The final passing run does not
erase that limitation. A fresh cumulative source must run through the committed
session qualification apparatus before broader admission.

## Evidence and admission

The [machine-readable record](native-active-capture-local.json) binds the source,
fixture, actual runtimes, every retained attempt, original logs, complete input
manifests, reports and observer values. Full logs remain outside Git, as required
by repository policy. The final fixture is the existing
`test_workbench_engine_lab_session_native.gd`, so its registered session case
continues to select it without adding or replacing corpus entries.

Only the new coverage is being proposed here. Native and graphical cumulative
execution, Windows, any newly built evaluator and physical owner acceptance are
separate. Existing source ownership, persistence, simulation, configuration,
capacity and renderer contracts are unchanged; no schema or architectural
decision changes are required by this fixture extension.
