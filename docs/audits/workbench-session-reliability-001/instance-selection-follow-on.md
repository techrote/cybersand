---
title: Instance selection during ordinary Workbench replacement
status: Current
document-kind: evidence
scope: Separate application maintenance follow-on with a matched local Linux functional comparison
canonical-for: []
last-reviewed: 2026-12-03
related-documents: [../../systems/player-control-playground.md, instance-selection-follow-on-results.json]
---

# Instance selection during ordinary Workbench replacement

**Draft/HOLD — IMPROVED, FURTHER QUALIFICATION REQUIRED.** This compact follow-on
is separate from the hosted candidate
`abed743f898a41c9c7c912efae9bb38010bf3ffe`. The frozen hosted campaign contains
neither this correction nor this fixture; its results must not be attributed to
the follow-on. The original defect and intended correction are demonstrated by
one local Linux headless native application execution per arm. Windows,
graphical control interaction and the cumulative follow-on matrix remain open.

## Demonstrated application inconsistency

The mounted Instance `OptionButton` changes its displayed choice before emitting
`item_selected`. Its previous callback discarded the return from
`SharedWorkbench.select_instance`. That function correctly refuses a new
selection while an ordinary owner transaction is pending, preserving the
admitted setup and its selected actor. The control consequently displayed the
refused choice until replacement acknowledgement rebuilt the selector.

The new fixture starts an ordinary paused Workbench and places two reference
barrels through the existing application operations. It requests a real Reset,
then selects actor 1 through the actual connected Instance callback before
acknowledgement. The admitted selection remains actor 2 while the uncorrected
control displays actor 1. After Reset completes, selecting actor 1 succeeds.
The fixture then requests a real Restore and selects Observer while that request
is pending: the admitted actor remains 1 while the uncorrected control displays
Observer. Both original replacements complete normally, and the same Observer
selection succeeds after acknowledgement.

The fixture neither injects a busy flag nor constructs an invalid application
state. `select` followed by `item_selected.emit` models the control callback
ordering; this is an ordinary functional control test, not physical mouse-input
qualification. It preserves the existing transaction and its serial, the applied
setup, two admitted native actors, the paused state and retry status.

## Correction and focused qualification

The Instance callback now checks the existing selection result and restores the
control to `selected_id()` on refusal. `OptionButton.select` does not emit the
selection signal, so restoring the display does not submit another operation.
Successful selection, the refusal message, native admission and replacement
remain under the existing application methods. No engine, dependency, persistence
format or native behavior changes.

| Configuration | Complete processes | Assertions | Assertion failures | Natural exit |
| --- | ---: | ---: | ---: | --- |
| Frozen-candidate application source plus identical new fixture | 1 | 31 | 2 | 1, the two expected regression assertions |
| Same source with the Instance callback correction | 1 | 31 | 0 | 0 |

The two failed baseline assertions concern only the refused visible choice:
Reset shows 1 with admitted 2; Restore shows 0 with admitted 1. The candidate
shows 2 and 1 respectively. Each arm subsequently confirms both original
replacements and both successful selection retries. The candidate has no script
or engine error lines. Both arms finish naturally before the unchanged
1,200-second external execution allowance; the fixture uses the existing
`main_ack_seconds` policy. The complete comparison authenticates 1,474 project
inputs, of which only `godot/scripts/shared_workbench.gd` differs between arms.
The fixture and all three actual runtime identities match exactly.

These are functional assertion results, not estimates of intermittent process
failure probability. The observed 11.649-second baseline and 11.573-second
candidate elapsed times are custody observations; this single pair provides no
transition-performance claim. The original baseline errors and process outcome
are retained without filtering or reruns.

## Reproduction and integration

Run the existing pinned Godot 4.7 runtime against
`res://tests/test_workbench_instance_selection.gd`, with the ordinary exact-source
native and selected Rapier extensions, an isolated user profile and the existing
execution policy. The fixture is registered as the S04/S07
`test_workbench_instance_selection` case in `tools/ci/workbench_session_cases.json`
for a fresh follow-on matrix. It does not replace the wider Workbench corpus.

The [machine-readable comparison](instance-selection-follow-on-results.json)
records exact source, fixture, runtime and original-log hashes, complete terminal
receipts and limitations. Original stdout and the full per-input manifests remain
in the designated local evidence directory; they are not runtime artifacts and
are not committed as logs. A fresh hosted attempt must publish its own original
receipts and bind its actual tested follow-on source before admission.

This correction can be applied independently to the existing Instance callback.
Concurrent SharedWorkbench integration must preserve the same admission check
and current selector ownership; no feature branch is required. Reversing the
small callback hunk restores the previous displayed-choice inconsistency. Do not
change the frozen campaign or portable artifact identity to include this hunk.

## Documentation and qualification scope

The canonical player-control page states the visible-selection contract and
its present local qualification. Actor definitions, World ownership, generation,
worker policy, persistence, renderer, capacities and mechanical architecture are
unchanged; they need no revised schema or ADR. The test is discovered by the
existing complete Godot corpus and additionally registered in the session
matrix. Hosted and graphical follow-on qualification, package rebuilding if
adopted, and physical owner evaluation remain separate obligations.
