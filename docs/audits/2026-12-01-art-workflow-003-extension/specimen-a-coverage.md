---
title: Relay Nine Art authoring specimen coverage
status: Historical
document-kind: audit
scope: Dated keyless Art source and extracted-package qualification for ART-WORKBENCH-WORKFLOW-003; owner acceptance pending
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../operations/art-workbench-collaborative-evaluation.md, ../../operations/art-architecture-workflow-003-evaluation.md, ../../systems/art-native-context-proposals.md, ../../systems/creative-workflow-modes.md]
---

# Specimen A — Relay Nine coverage

This crosswalk identifies the executable checks and original receipts for the
Relay Nine authoring specimen. It separates one explicitly authorised mocked
model response from later native construction, and keeps the original
per-stage route alongside the optional finite-plan route.

## Execution binding

Linux source, Windows source and the independently extracted Windows evaluator
all passed. This is a dated qualification record for [issue #789](https://github.com/techrote/cybersand/issues/789)
and [Draft/HOLD PR #798](https://github.com/techrote/cybersand/pull/798), not owner acceptance.

The selected application source is
`50374724d6deca8ddcefa7c1a3bd15d715286494`, tree
`651056ef4f3028b3d21b78fb8b0f6c993d294d4c`. Art production behavior is
unchanged from candidate six. The final fixture also repositions the existing
Art window for one verified-geometry screenshot and checks restoration without
changing the camera, authorization region or native source.

| Original evidence | Observed result | Immutable artifact |
|---|---|---|
| Linux source | 32 headless cases / 4,490 checks; 11 displayed cases / 1,834 checks; all passed | [Artifact 15455239468](https://github.com/techrote/cybersand/actions/runs/46582335518/artifacts/15455239468) |
| Windows source | 32 headless cases / 4,490 checks; 11 displayed cases / 1,834 checks; all passed | [Artifact 15457166192](https://github.com/techrote/cybersand/actions/runs/46582335518/artifacts/15457166192) |
| Independently extracted Windows evaluator | 32 headless cases / 4,490 checks; 11 displayed cases / 1,834 checks; all passed | [Artifact 15457752805](https://github.com/techrote/cybersand/actions/runs/46582335518/artifacts/15457752805) |

The Linux archive has 11,678,719 bytes and SHA-256
`16bf663858db9e2cdff759e6bad28644da0a1685b919720410bd3df6583601d5`.
The Windows source archive has 12,028,488 bytes and SHA-256
`0e7ec86e58992c6822be1eebb074efe710bce7fc993fcfb22c8dcda4d7571050`.
The independent extracted evidence archive has 12,020,646 bytes and SHA-256
`477ba72985fdefa881f2473e93debeeaf2a4f4dd11f4b618ce0e87ada2afcb58`.
All three originals identify the exact source/tree above. For each campaign,
the canonical evidence reader accepted all 43 case logs and 376 artifact hashes.
The Art review independently checked the selected original case logs, seven
extension PNGs and R/E native audit receipts in all three campaigns.
Earlier candidate-five and candidate-seven receipts remain bound to their own
sources; none are relabelled as this execution.

The [independent extracted job](https://github.com/techrote/cybersand/actions/runs/46582335518/job/142429280416)
ran the actual shipped CMD launcher from a fresh installation path containing
spaces, then the full headless and displayed campaigns. Its original launcher
result has `actual_launcher=true`, `automatic_model_requests=false`, a successful
exit and no timeout. Both summaries identify `kind=extracted-package` and
inventory SHA-256 `42fb16bdd46ff1d7c722d8a0b32b57b5987658a4a8e8be2070aa921cb691992c`.
The delivered inner ZIP is 97,325,131 bytes with SHA-256
`ec766ac76278ebfc9f4a0f4275a4785438d046eaab90e174c69a45e05e0f6d44`.
The [qualification index](qualification.json) retains the complete archive and
runtime custody; this crosswalk focuses on Art.

The following observed case counts are identical on Linux source, Windows
source and the independently extracted Windows evaluator.

| Art case | Headless checks per campaign | Displayed checks per campaign |
|---|---:|---:|
| R: Relay recovery | 101 | 104 |
| E: Notebook, finite plan and owner menu | 274 | 283 |
| I: Independent disclosure reentrancy | 35 | Not scheduled |
| S: Retained collaborative session | 184 | 204 |
| A: Native authority | 39 | Not scheduled |
| M: Actual mode comparison | 225 | 228 |

## Case and report key

All scripts are under `godot/tests/`. The focused runner retains each script's
`process.log`, parsed result under
`summary.json → cases[] → result.summaries[]`, and a SHA-256 inventory.

| Key | Script | Result marker |
|---|---|---|
| R | [test_art_workflow_recovery.gd](https://github.com/techrote/cybersand/blob/50374724d6deca8ddcefa7c1a3bd15d715286494/godot/tests/test_art_workflow_recovery.gd) | `ART_WORKFLOW_RECOVERY_RESULT` |
| E | [test_art_workflow_extension.gd](https://github.com/techrote/cybersand/blob/50374724d6deca8ddcefa7c1a3bd15d715286494/godot/tests/test_art_workflow_extension.gd) | `ART_WORKFLOW_EXTENSION_RESULT` |
| I | [test_art_workflow_reentrancy.gd](https://github.com/techrote/cybersand/blob/50374724d6deca8ddcefa7c1a3bd15d715286494/godot/tests/test_art_workflow_reentrancy.gd) | `ART_WORKFLOW_REENTRANCY_RESULT` |
| S | [test_art_collaboration_session.gd](https://github.com/techrote/cybersand/blob/50374724d6deca8ddcefa7c1a3bd15d715286494/godot/tests/test_art_collaboration_session.gd) | `ART_COLLABORATION_SESSION_RESULT` |
| A | [test_art_collaboration_authority.gd](https://github.com/techrote/cybersand/blob/50374724d6deca8ddcefa7c1a3bd15d715286494/godot/tests/test_art_collaboration_authority.gd) | `ART_COLLABORATION_AUTHORITY_RESULT` |
| M | [test_art_workflow_mode_comparison.gd](https://github.com/techrote/cybersand/blob/50374724d6deca8ddcefa7c1a3bd15d715286494/godot/tests/test_art_workflow_mode_comparison.gd) | `ART_WORKFLOW_MODE_COMPARISON_RESULT` |

The native fixtures print each assertion as an `ART_COLLAB_SESSION_CHECK`
line, except A, which uses `ART_COLLABORATION_AUTHORITY_CHECK`. The case report
must also have no failures, an accepted process exit and the recorded log hash.
An aggregate case count alone does not identify an individual scenario.

## Requirement crosswalk

| Requirement | Implemented assertion and original evidence |
|---|---|
| Observations enabled and omitted | R checks `wire_model.material_distribution` absent with native disclosure off and present after enabling it. S also checks omitted knowledge. Private native capture remains available. Inspect the named process checks; the result JSON does not expose separate option booleans. |
| Optional imagery | S's displayed route verifies a bounded selected-canvas image through actual authorised loopback transport and its original audit reference. A later image-free disclosure clears both transport bytes and the prior thumbnail. This does not establish the owner's visual preference for the existing brief capture hide/restore. |
| Context inspection and reinspection | R changes the future disclosure digest while retaining both admitted proposal digest and private proposal capture. E additionally retains the executable fingerprint when native/knowledge disclosure is omitted. Source equality proves no native write. |
| Exact-source digest refusal investigated | R deliberately configures a preview with the subsequent request context and requires `identity_differences.context`; refreshing through the proposal-bound capture then succeeds. This reproduces the obsolete coupling while retaining genuine source checks. |
| Cancelled and unauthorised dispatch | R checks missing authorisation, wrong reviewed digest, Context cancel and Stop during the disclosure audit against a real loopback listener. I independently checks no `request_started` callback, socket, active provider or pending turn after synchronous cancellation. |
| One authorised request; duplicate protection | R presses the actual send control twice and requires exactly one request and an exclusive proposal consumer. Its result reports `http_requests=1`, `model_calls=0`, `ordinary_completions=0`. I separately reports one authorised recovery exchange and `observed_dispatches=1`. |
| Harmless uncertainty and explicit owner decision | R requires `geometry_ok=true`, `ok=false`, zero conflicts before resolving the question. Explicit resolution retains actor traversal as an unevaluated assumption; it makes no model request or native write. |
| Hard native conflict | R's protected passage has 32 conflicts and `geometry_ok=false`; accepting assumptions cannot dismiss it, and approval leaves the source untouched. A independently exercises protected cells, destructive permission and stale native admission. |
| Invalid proposal and local correction | R injects material 999 into the piers stage, requires an actionable stage/material error and retention of the valid proposal, then recompiles a valid local correction without another request. S retains a valid proposal after malformed response JSON. |
| Proposal-bound source and executable identity | R reinspects after an actual native edit and requires the original capture to remain stale, with the pending 64-cell stage untouched. E also rejects first-admission and post-audit executable mutations; ordinary Refresh cannot bless edited commands. Explicit typed recompilation restores a new zero-write preview. |
| Three individually verified stages | R uses three separate approval-control activations and actual material readback after each. E's finite grant still produces three guarded admissions and readbacks. Inspect the three `collaboration_verified_result.data` records and M's admission/callback/readback counts. |
| Undo and Redo | R removes the final roof's 640 cells and restores the complete Relay material hash. E preserves historical receipt counts while retiring current-source verification and authority after history. M checks every intermediate plane through three Undo and three Redo actions. |
| Interrupted construction and recovery | S stops inside a 20,000-cell stage and explicitly replans from the acknowledged prefix. E stops a genuinely multi-chunk 19,200-cell first stage, checks independent readback against the partial receipt, keeps the next 64-cell dependency untouched and revokes the remaining grant. |

## Native receipts and truth boundaries

The Relay region is `[0, 0, 192, 160]`, with Hard Wall 58 and a protected lower
passage. Successful stages are ordered `foundation`, `piers`, `galleries`,
with 896, 768 and 2,176 actual changed cells respectively: 3,840 in total.
The completed material plane is
`dc5119ec36b2bd6a372e3f02802b1d189e98013d949e8c3170601cab93c11cf7`.

R and E record that hash in `final_material_sha256`; their
`final_material_scope` explicitly places it at Relay completion, before later
independent history, conflict and drift controls. Each native stage receipt
must have `status=completed`, `verified=true`, exact material hash and
`observed_source`, with the expected changed/checked counts and zero
excluded/refused cells.

Retained per-session audit JSONL files are under the case's isolated
`profile/.../art-traffic/` directory. The historical event name
`collaboration_verified_result` also carries acknowledged unverified
prefixes: inspect `data.verified` and `data.status`, not the event name alone.
Interrupted-stage evidence requires a positive changed count below the
predicted full stage, `verified=false`, an exact independent material count
and an untouched dependent stage. E's large-stage partial receipts vary with the native work acknowledged before
Stop. The actual values below are **changed / checked / unchanged** cells.

| Original campaign | Headless partial receipt | Displayed partial receipt |
|---|---:|---:|
| Linux source | 4,032 / 4,096 / 64 | 4,032 / 4,096 / 64 |
| Windows source | 4,032 / 4,096 / 64 | 2,248 / 2,304 / 56 |
| Independently extracted Windows | 4,032 / 4,096 / 64 | 2,816 / 2,880 / 64 |

All are unverified partial receipts with independently matching native material
counts and an untouched later stage. These are observations per run, not fixed
expected amounts.

Provider serials and audit request indices are not HTTP counters: cancellation
can advance them. Use the actual listener and callback assertions plus the
reported request counts. The one-request requirement belongs to R's complete
Relay recovery scenario, not the sum of unrelated isolated provider fixtures.

The separate actual-menu arcology specimen in E has different geometry and
counts; its `owner_first_use` record is not substituted for Relay Nine.
The extracted Windows review independently inspected the original compact
notebook, finite arcology confirmation and verified arcology frames. The final
verified frame exposes the complete installed geometry and labels the retained
prediction separately from 4,071 actual changes and verified readback. Its
SHA-256 is `21cc7cae95945d28f19dfce7f4a9590d02c010b04869c8acadac95444d1c1221`,
identical to the Windows source frame. The report records the fixture-only
window repositioning and restoration; it is not a new product window default.

All of these tests use deterministic proposals and mocked transport. Genuine
model quality, physical Windows usability and the owner's final visual and
physical acceptance remain pending.
