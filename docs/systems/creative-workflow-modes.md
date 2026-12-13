---
title: Creative workflow modes and approval boundaries
status: Current
document-kind: contract
scope: ART-WORKBENCH-WORKFLOW-003 modes, immutable plan review, recovery and qualification; Draft/HOLD
canonical-for: [creative-workflow-modes]
last-reviewed: 2026-12-01
related-documents: [art-native-context-proposals.md, art-owned-proposal-transport.md, native-curated-parts.md, ../operations/world-steer-collaborative-architecture.md]
---

# Creative workflow modes and approval boundaries

Art and Architecture offer four workflow modes over their existing native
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
| Rapid prototype | Intent and next useful construction action; compact details; defaults to Propose in Art | Review each disclosed request. Art additionally offers explicit review and approval of the finite remaining plan; individual stages remain available. |
| Guided | Whole-proposal summary and preview, with optional individual-stage inspection; defaults to Propose in Art | The same explicit Art construction choices, with a complete ordered review. Architecture retains per-stage native approval. |
| Structured collaborative | Discuss, Propose, Develop and Review; stage details visible | Review each disclosed request and approve each native stage individually. |
| Advanced | Existing specialist controls and detailed stage inspection; preserves deliberate navigation | Individual native stage approval and the same source, policy and readback gates. |

Guided is the initial presentation choice. Every profile still defaults to
individual stage approval. The separate `construction_capabilities` query reports
whether the current workspace and mode can offer an explicit finite-plan review;
it never returns an active grant. Only Art in Rapid or Guided supports that route.
Architecture has no complete ordered projection of future native connector and
dependency evidence, so its whole-plan capability remains false. The policy allows explicit Boolean overrides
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
| Construction approval | Show the current stage and preview; offer stage approval or the supported explicit finite-plan review | Requires an admitted proposal and ready preview; the session revalidates native freshness |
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
stage still passes fresh native admission, a bounded operation request and actual
material verification. Human authorization is either a separate stage decision or,
for the supported Art route, one explicit decision covering an immutable finite
ordered suffix. A mode selection cannot authorize either route.
Uncertainty resolution may record owner assumptions; it cannot certify actor
traversal, structural stability, protected-region access or valid native material.

## Finite Art plan review and approval

`creative_plan_review.gd` is a copied-data review and ephemeral grant helper. It
contains no World, capture callback, provider, executor, native write or persistence
operation. It reuses the existing pure Art operation expansion to retain exact
primitive counts, including polylines. It does not implement another construction
engine or rasterizer.

The owner chooses **Review remaining plan**, reads the finite-plan dialog, then
explicitly approves the stated remaining stages. Opening or cancelling the review
submits no native work. The original **Approve next stage** route remains available.
The review reports ordered stages, dependencies, actual expanded operations,
conservative raster candidates, requested cells, predicted changes, permitted
materials, protected rectangles, destructive permission and the exact construction
scope. A proposal may narrow that scope inside the larger native observation;
the review records both without expanding either.

The approved suffix has at most eight stages and remains inside the existing
64-operation, 262,144-candidate-per-stage and 1,048,576-candidate-total Art bounds.
Its execution deadline is 120 seconds measured with the host's monotonic clock.
The deadline does not extend after each stage. An expired grant retires the
remainder and asks the owning session to Stop any active native work. Actual
acknowledged material remains governed by the existing executor and history.

Before a finite review can exist, the complete zero-write preview must match a
fingerprint of its actual compiled executable input. The existing preview owner
retains that fingerprint from its private command copy. The session also pins
its compiler-produced admission identity before observable admission events.
Refreshing a preview cannot mint a replacement identity over edited compiled
commands or host bounds; correction re-enters the ordinary proposal compiler.
The fingerprint covers
the ordered stages and geometry, bounds, guards, palette, budgets, destructive
permission, proposal identity and original capture/policy data. It excludes
subsequent request disclosure and incidental timing metadata. Editing a command
dictionary without changing its public proposal ID cannot reuse that old
projection, acquire a new review, show it as a current stage lens or pass native
stage admission. Recovery requires normal revalidation and a new matching
zero-write preview, followed by fresh explicit approval.

The review has two identities. The stable plan fingerprint binds every ordered
compiled stage, its operations, scope, guards, palette, dependencies and budgets,
the proposal and original capture identities, and the complete preview's ordered
before/after material hashes and accounting. The displayed review fingerprint
additionally binds the current remaining suffix, current native source and
material identity, readable bounds and the finite execution-time limit. Unrelated next-request
disclosure metadata does not replace the proposal-bound construction identity.

| Grant state | Permitted operation | Required evidence |
| --- | --- | --- |
| Idle | Prepare a review | A complete admitted plan and conflict-free zero-write projection |
| Reviewed | Explicitly authorize the displayed review | The current review fingerprint still equals the displayed fingerprint |
| Authorized | Consume the next stage once | Same session, immutable plan, exact cursor, policy, expected source/materials and unexpired clock |
| Executing | Record verified readback | Completed status; no refusal/exclusion; exact checked/changed/unchanged counts and expected after-material hash |
| Completed | Inspect result or start a fresh review | Every approved stage was independently verified; no remaining authorization |
| Revoked | Inspect/recover through the native owner | Stop, changed data, timeout, drift, partial work or failed verification ended the grant |

The grant is private to one session instance. Published status and review values
are detached copies. Serialized status is not a loadable grant; a new process has
no review or approval. Duplicate authorization, duplicate admission, foreign
session use and replayed receipts cannot authorize another stage.

After each actual native stage, the owning session performs its existing readback.
Only a completed, verified receipt matching the expected material plane and
accounting advances the expected source. The World generation and paused tick
must remain continuous, with no revision or authoring-generation regression.
Before the next stage, the session compares the current native source with that
specific verified post-stage source, rechecks dependencies and policy, and repeats
the ordinary executor's guarded admission. Matching geometry alone cannot excuse
source drift. Continuation is scheduled for a later poll, never executed
recursively inside a receipt or audit callback.

The stage admission consumes its permit before observable audit callbacks, and
the session repeats its immutable-plan and native-source checks immediately before
submission. Cancellation, a changed brief/region, a different request, native
history changes, an invalidated proposal and a switch to a mode without sequence
approval retire the prior grant. Failed or partial native work never authorizes
the next stage. The user's actual receipts and native history retain their
acknowledged prefix; sequence approval is incremental and does not imply rollback,
atomic construction or a merged Undo transaction.

Architecture deliberately remains at per-stage approval. Its current dependency
and connector admission checks require actual completed native receipts and
inspected native contact. A future whole-plan feature must separately qualify
prediction of that sequence without placing predicted connectors into the native
completed-dependency store. Art's capability cannot grant Architecture authority.

A native sequence approval never authorizes external disclosure, provider retries,
another model turn, an unrestricted replan or automatic creator/judge activity.

## Recovery and history

Recovery acts on the existing owner and currently selected proposal. Ordinary
context inspection, view refresh and switching modes are zero-write actions.
They do not discard reusable geometry or revive execution permission. A local
proposal correction creates newly validated content; any old approval is invalid.
Historical revisions remain inspection-only until separately admitted against
current native context.

Art can inspect the complete original prediction or one selected stage's predicted
change after its ordered predecessors. The selected lens does not select a native
execution target or grant approval. A valid current capture, owning proposal
generation and matching executable input are required. Earlier revisions and
changed native source cannot supply a current overlay. The stage-lens cache holds at most
nine copied region planes (9 MiB at the maximum capture size). This is additional
cache storage, not total Art working memory; the existing capture, projection and
overlay copies have separate bounds. The cache returns detached before/after arrays and excludes those planes from provider disclosure, preview
result dictionaries, receipts and saved proposals. Stop clears the visible overlay;
a refused or cancelled projection retires its stage-lens cache. These views reuse the existing
overlay and exact projection; they are not a second rasterizer or native result.

The local Art proposal notebook stores bounded typed geometry and descriptive
metadata, with at most 24 entries and 2 MiB through the existing atomic file
transaction boundary. It excludes captures, credentials, current native receipts,
request permissions and construction grants. Reuse at original coordinates or an
explicit region alignment performs a fresh native capture, normal compilation and
zero-write preview. Native material, palette, protection or source conflicts still
refuse. Reopening saved geometry never resumes work or restores a prior approval.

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

`test_creative_plan_review.gd` uses the real proposal compiler and zero-write
projection over synthetic copied material captures to challenge immutable stage
order, bounds, palette, protection, policy and capture identities; foreign or
persisted authority; duplicate admission and receipts; exact native accounting;
source-only drift; clock reversal and deadline expiry; partial/failed readback;
and finite completion. It also refuses fresh review preparation after an executable
mutation while the public IDs and old projection remain unchanged, then exercises
recovery through the actual compiler and a fresh zero-write projection. Narrowed scopes and native-expanded polylines are positive
controls. These pure receipt inputs are not evidence of native execution.
The Art session's separate native sequence/notebook regression supplies actual
World execution, frame-driven cancellation, readback and history evidence. Its
source-drift fixture waits for both native edit completion and the subsequent Art
poll to retire the former source. Native settlement alone does not establish that
the presentation owner has processed that completion. The same bounded wait,
stale-source assertions, retained-prefix checks and independent native readbacks
still apply; a timeout remains a failed functional requirement.

**Parallel portfolio candidate, 6 December 2026 — Draft/HOLD:** finite-plan
continuation also retires its current-source projection when native admission
refuses because human authoring is already pending. The copied refusal includes
`human_authoring_busy`; waiting for the completed native revision would leave a
stale preview during the admitted human transaction. This does not admit another
Art batch or change native cells. The verified prefix stays in historical
receipts, while further construction requires fresh context and approval. The
original `test_art_workflow_extension.gd` retains its source-drift checks and adds
exact one-batch/preserved-prefix assertions. These checks remain part of both
the headless and displayed creative populations; package identity and a
headless pass alone do not qualify graphical execution or physical input.

`test_art_workflow_mode_comparison.gd` starts each mode from byte-identical native
materials and the same admitted three-stage Relay Nine proposal. Its measured
construction route uses the shipped button signals: plan review and its actual
confirmation button in Rapid/Guided, and the three separate stage approval controls
in Structured. Mode selection and common fixture preparation are reported
separately. Each route links its three ordered verified stage receipts to actual
native receipt callbacks, compares the final native material hash, then separately
checks all three native Undo operations and all three Redo operations against
their intermediate predicted planes. Provider-start and external-approval signals
remain counted independently.

The comparison's transition count is an observed frame/control-sampled trace of
the owning session phase, stage cursor and sequence state, with consecutive
duplicates removed. A phase that starts and ends within one callback may not
appear. The count is therefore not a claim about every internal transition or
a timing-independent minimum. Its approval fields count the corresponding
scripted owner-approval controls; they do not claim that a human performed the
fixture or establish a minimum human click count. No metric converts a prediction
or a phase name into native evidence.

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
The initial 29 November candidate reported equal counts because the modes differed
principally in navigation and detail. The continuation must measure the explicit
finite-plan Art option separately from individual stage approval, including the
review dialog and its confirmation. It must count one human finite-plan decision
separately from the multiple native stage admissions and actual readbacks. A lower
human approval count never implies fewer native safety checks. Retain the original
per-stage measurements as historical evidence rather than rewriting them. Hosted graphical and extracted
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

The first experiment must bind an explicitly injected mock transport with no
fallback to a configured live provider or credential lookup. Missing mock
responses, an unknown role, or an unexpected endpoint fail closed. Mock successes
remain labelled simulated model output; they never establish native execution,
billing, human preference or genuine artistic judgement.

The creator/judge handoff needs a host-owned envelope containing session and role,
request and attempt IDs, proposal revision, capture and policy identities, and the
exact preview or image identity supplied to that turn. These identities come from
the request owner, not from identifiers echoed in model text. A duplicate, late,
cross-session or wrong-role reply may be retained for inspection but cannot replace
the active proposal, reopen a cancelled operation or judge a newer revision using
older evidence. Findings from another World state are historical observations.

A role configuration, session budget or positive judge score is not disclosure
permission. Every external turn would still require its own reviewed, one-shot
owner authorization for that exact destination and content under the existing
request owner. Neither model may authorize the other model's request. A future
proposal to authorize a broader external cycle would need a separately activated
contract and qualification; this mission supplies no such permission. Reserve the
bounded request attempt and maximum allowed usage before dispatch. Cancellation,
timeout or unknown final usage cannot imply a refund, a free retry or available
spending capacity; retain that uncertainty and stop the cycle.

A suggested revision remains a draft until the existing proposal owner admits it.
It cannot edit the commands, capture, bounds or projection of an approved sequence
in place, overwrite a newer owner correction, or insert work between its stages.
Accepting a revision requires ending any active operation through its ordinary
Stop/acknowledgement boundary, then fresh compilation, complete preview and new
construction approval. Judge findings distinguish aesthetic advice, an owner
decision and a hard native conflict. None can certify protected access, physical
stability or actor traversal.

For the later #790 wizard, persist only descriptive intent and reusable typed
drafts. On reopening, derive current capabilities and next actions from the owning
session and actual source; never reload a pending request permit, native grant,
verified-state label or automatic continuation. Preserve the separate Review
context/Approve and send and construction-review boundaries even when the wizard
reduces navigation. Architecture's per-stage capability remains explicit. A wizard
must not silently expand a selected region, change protection or replace a refusal
with automatic repair.

Mock-only qualification should cover wrong-role and stale-revision replies,
duplicate attempts, cancellation followed by a late response, mismatched image or
capture provenance, hostile judge recommendations, missing mocks without live
fallback, exhausted or uncertain usage, and owner edits while a judge is pending.
The existing native proposal/compiler/executor tests remain separate evidence.
These are handoff requirements, not implemented creator/judge behavior. Genuine
artistic judgement, safe live spending and autonomous refinement remain unqualified
and inactive; the Rapid prototype mode does not activate a live cycle.
