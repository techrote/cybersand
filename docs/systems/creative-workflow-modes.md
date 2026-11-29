---
title: Creative workflow modes and approval boundaries
status: Current
document-kind: contract
scope: ART-WORKBENCH-WORKFLOW-003 presentation policy, recovery and qualification; Draft/HOLD
canonical-for: [creative-workflow-modes]
last-reviewed: 2026-11-29
related-documents: [art-native-context-proposals.md, art-owned-proposal-transport.md, native-curated-parts.md, ../operations/world-steer-collaborative-architecture.md]
---

# Creative workflow modes and approval boundaries

Art and Architecture offer four presentation modes over their existing native
owners. `creative_workflow_policy.gd` supplies a copied, bounded mode profile and
common lifecycle language. It owns no World, transport, credential, source capture,
stage grant, history or executor. Switching modes cannot send a request, construct
a cell, recover an old approval, or turn a historical receipt into current source.

This is a Draft/HOLD implementation. Automated fixtures establish the tested
interaction and authority boundaries; genuine-model acceptance, visual preference
and physical Windows evaluation remain separate owner gates. No creator/judge
provider or automatic paid inference is activated.

## Presentation modes

| Mode | Routine presentation | Approval and execution |
| --- | --- | --- |
| Rapid prototype | Intent and next useful construction action; compact details; defaults to Propose in Art | Review each disclosed request; explicitly approve each native stage |
| Guided | Whole-proposal summary and preview, with optional individual-stage inspection; defaults to Propose in Art | The same request and per-stage approvals |
| Structured collaborative | Discuss, Propose, Develop and Review; stage details visible | The same request and per-stage approvals |
| Advanced | Existing specialist controls and detailed stage inspection; preserves deliberate navigation | The same request and per-stage approvals |

Guided is the initial presentation choice. Rapid and Guided intentionally share
the same initial approval granularity. Their labels do not promise whole-plan
execution or fewer native checks. The policy allows explicit Boolean overrides
for stage details, advanced details and automatic proposal focus only. Unknown
mode identifiers fall back to Guided; unknown fields and authority-like settings
are ignored. Profiles are independent copies, so modifying a returned dictionary
cannot modify another workspace's profile.

Routine controls must remain discoverable when secondary details are collapsed.
Advanced details are an optional view over the same source, bounds and approvals.
Neither profile settings nor a hidden control constitutes an authorization.

## State and evidence

The presentation vocabulary is shared; Art and Architecture retain their distinct
native source, proposal compiler and session authority contracts.

| Phase | Visible meaning and next useful action | Evidence boundary |
| --- | --- | --- |
| Preparing context | Read bounded context; allow cancellation | Inspection alone authorizes no HTTP and writes no native cells |
| Review context | Show destination, model, region and exact selected disclosure; Approve and send or Cancel | One-shot external disclosure approval is separate from native approval |
| Awaiting response | Show request progress and allow scoped Stop | Actual dispatched status comes from the request owner, not the phase name |
| Validation | Check structured geometry, material policy, dependencies and host-computed bounds | A conversation response is not an admitted proposal |
| Preview | Compute a projection over copied native source | Preview changes zero native cells |
| Construction approval | Show the current stage and preview; offer explicit stage approval | Requires admitted proposal and ready preview; owner revalidates native freshness |
| Execution | Report incremental native work and Stop | Stop does not imply atomic rollback |
| Verification | Read actual stored material after execution | Predicted counts cannot substitute for readback |
| Verified | Show actual receipt; continue to the next appropriate action or Undo/Redo | Historical readback describes the completed operation, not future World state |
| Cancelled, refused or failed | Show the concrete reason, any acknowledged prefix and recovery route | Failure status must not erase previously verified work or imply no writes |

Every shared presentation record carries independent facts for actual dispatch,
proposal admission, preview readiness, native changed count and verified readback.
The view never derives these facts from a stage title or state string. A
`completed` label without native verification is displayed as awaiting verification.
A ready proposal without a preview cannot advertise construction approval.
Predicted counts and model-authored verification fields do not enter native
evidence. These facts are supplied by the owning session; the presentation helper
does not verify a World or grant execution.

## Request and construction approval contracts

The Art provider remains the exclusive owner of transport, credentials, bounded
preparation, cancellation and per-session traffic. An inspected context is not
permission to disclose it. A request approval is consumed for one reviewed request
with the captured destination, model, selected content, source identity and
applicable constraints. A duplicate click cannot create a second owned dispatch.
Changing disclosure invalidates that request approval without granting any new
permission.

An admitted proposal retains its own captured native source and policy. Preparing
or inspecting a later request must not replace that proposal-bound identity.
Reuse remains conditional on the actual World, source, material policy, protected
regions, dependencies and owner constraints. A changed disclosure is not itself a
changed World; changed source cannot be excused as a presentation preference.

Construction continues through the existing Art or Architecture session. Each
stage receives its own fresh native approval, bounded operation request and actual
material verification. A mode selection does not replace any of these gates.
Uncertainty resolution may record owner assumptions; it cannot certify actor
traversal, structural stability, protected-region access or valid native material.

**Whole-plan authorization is not implemented by these modes.** A future design
would have to bind an immutable ordered stage sequence, source/policy identities,
material and region limits, operation bounds and the expected post-stage source.
Each subsequent stage would revalidate against that expected state and stop on
drift, interruption or conflict. Execution would remain incremental. A plan grant
could never authorize provider disclosure or an unrestricted replan.

## Recovery and history

Recovery acts on the existing owner and currently selected proposal. Ordinary
context inspection, view refresh and switching modes are zero-write actions.
They do not discard reusable geometry or revive execution permission. A local
proposal correction creates newly validated content; any old approval is invalid.
Historical revisions remain inspection-only until separately admitted against
current native context.

Native cancellation preserves the actual acknowledged prefix. The next action is
to inspect its receipt, use ordinary native Undo where appropriate, or prepare a
freshly validated continuation. UI success cannot be inferred from an empty error
message, a model assertion, an installed-looking preview or the absence of a
native result panel. Existing native Undo/Redo remains the construction history
authority.

## Qualification and interaction measurements

`test_creative_workflow_policy.gd` challenges mode configuration and copied-profile
isolation, distinguishes model prediction from native evidence, and retains partial
results on cancellation. It uses no World
or network and is not a native execution qualification.

`test_architecture_workflow_003.gd` records a fixed three-part native construction
route through each requested mode. An interaction is one explicit control activation or committed
value change in the scripted route. Key presses within an edit, event-loop polls,
automatic navigation and completion callbacks are not additional interactions.
Consecutive duplicate phases do not add transitions. Disclosure approval,
construction approval and actual request dispatch are counted independently.
Recovery actions are separately counted. Native result entries preserve actual
status, changed count, verification and material digest supplied by the fixture.

The finite scripted route has no open-ended action loop. Only declared small
metric fields enter its comparison records, never request content, credentials
or raw traffic. A test must observe real request-start and native
receipt callbacks before claiming those events. A supplied expected route is not
a measured run. Zero request count for an offline route is distinct from a mocked
transport request and from genuine inference.

The same representative objective must be exercised through Rapid, Guided and
Structured modes, reporting interactions, transitions, both approval counts,
recoveries, actual requests and native readback. Equal counts are a valid outcome.
The first versions intentionally retain the same native safety and may differ
principally in navigation and detail exposure. Hosted graphical and extracted
Windows evidence belongs to the exact tested source and cannot establish physical
owner usability or subjective creative quality.

## Future simple wizards and experimental creator/judge

Issue #790 remains a separate programme. The shared vocabulary and profile API can
support its later conditional authoring steps, but this mission does not create a
parallel wizard, planner or construction engine.

A future creator/judge experiment must keep role configuration and disclosure
permissions independent. Each role would review its exact endpoint, model,
context/imagery and finite per-request bounds. A session budget would bound creator
turns, judge turns, elapsed time, tokens and spending; an unknown cost or usage
cannot be treated as zero. Exhaustion, cancellation, stale source or native
conflict ends the cycle. Repeating a response or retrying a transport must not
silently buy another request.

The creator would propose bounded geometry through the existing compiler. The
judge could compare proposal geometry, zero-write projection, user intent and
actual rendered/native evidence with explicit provenance. Scores and rationale
would remain advisory. A positive score cannot grant source ownership, alter
protected regions, approve material changes or claim verification. A revised
proposal would require new native validation and fresh construction approval.

Mock-only experiments can exercise finite role turns, cancellation, stale evidence,
duplicate replies, hostile judge recommendations and budget exhaustion without
credentials or external requests. Genuine artistic judgement, safe live spending
and autonomous refinement are unqualified and inactive. No automatic live cycle
is implied by the Rapid prototype name.
