---
title: RR002 computational cross-review record
status: Current
document-kind: reference
canonical-for: [rr002-computational-cross-review]
scope: Independent review of other research lanes and the application qualification framework
related-documents: [README.md, measured-results.md, wrapper-mutation-source-review.md, ../backend-requirements.md, ../application-protocol.md]
last-reviewed: 2026-11-30
---

# Computational cross-review

Review distinguishes a demonstrated result, an interpretation that needs narrower
scope, and an apparatus robustness risk. A risk in an observer is not evidence
that a previously successful run exercised it. Reviewer: computational investigator.

## Structural mutation

The [source review](wrapper-mutation-source-review.md) independently traces the
accepted addon's repeated shape/filter/index bookkeeping and derives the work
count for a full replacement. The structural investigator independently checked
the same source and supplied timed install stages and reverse-index removal
controls. These are convergent causal evidence, not proof that the derived scan
accounts for every microsecond.

Retained shape RIDs do not establish retained contact manifolds. The install-only
gain at 64 shapes disappeared after including eight subsequent bridge steps;
the dossier must preserve that negative result. Body occupancy, mass properties,
wake policy and post-edit mechanical stability remain necessary controls.
Terrain normally remains present during ObjectShard fragment retirement, so the
computational empty-space transition is a separate lifecycle workload.

### Independent retained-trace reduction, 16:40 UTC

The reviewer independently reduced **132 fresh retained trials**: 84 resting
partition controls, 21 canonical perforated-mask controls and 27 free-spin
controls. [review_structural.py](../../../../tools/rapier_renaissance_002/computational/review_structural.py)
verifies compressed-trace hashes and every source-capsule member. It reconstructs
nonoverlapping unit-cell unions and mass/COM/inertia (including intrinsic cell
inertia 1/6), verifies the exact one-cell erasure, and sums installation plus
the first eight post-edit bridge timings. All 132 checks pass. The maximum
observed-versus-unit-cell mass-property relative difference is `3.69249e-8`;
this describes retained float readbacks, not an owner acceptance threshold.

The [independent reduction](evidence/structural-independent-review.json) confirms
these recovered medians:

| Resting partition | Original install + eight steps | Exact delta | Detached rebuild |
|---:|---:|---:|---:|
| 64 rectangles | 2.650 ms | 3.116 ms | 2.715 ms |
| 256 rectangles | 18.839 ms | 5.485 ms | 10.935 ms |
| 512 rectangles | 84.474 ms | 16.292 ms | 15.130 ms |

The natural connected 512-rectangle plate separately gives 77.802, 14.320 and
11.543 ms. Its size/mass differ from the artificial partition control. At 512
artificial partitions, staged original remove/add medians are 35.867/35.884 ms;
reverse-index removal gives 34.819/34.958 ms. This rejects front-vector shifts as
the sole explanation. It does not assign all cost to the named filter scan or
fit an asymptotic runtime law from three sizes.

The generated delta reserves only new rectangles, removes obsolete indices in
reverse, retains exact unchanged RIDs, and checks a multiset against the target
while maintaining actual server order separately. Ordered readback semantics
therefore change. Detachment also changes backend body ownership. Neither is a
qualified general-purpose operation. The eight-step timer includes the source
bridge's real step and flush but excludes the subsequent complete observer
readback; it is a stated transition window, not total application latency or
proof of settling. The 64-shape negative result and restore-sleep penetration
defect remain essential controls. Subsequent joint/COM countercontrols are
tracked in the structural lane and the [mutation source review](wrapper-mutation-source-review.md).

## Hydromechanical observation

The donor-adapter gauge-wall result was checked independently against its exact
quadrature. A 24-by-12 body represented by 72 midpoint nodes, with wet fraction
varying linearly from one exterior gauge to a dry gauge, yields wet area 144,
vertical impulse -7.488 and torque +27.456. These match the hydromechanical lane's
native response. Moving the same-volume wall one cell farther away restores wet
area 288 without a native tick or Rapier step. Pose, mask, quantity and source
identity controls matter more here than scheduling explanations.

The evidence locates this observation before the physics backend. It does not
qualify an alternative wetness sampler around real cavities/barriers. A generic
delayed-response model also must not assume ordinary Workbench under-support
from slow wall throughput: ordinary Workbench fences material and mechanical
progress to the prepared sample. Independent/asynchronous modes have separate
contracts. The principal application observer now records actual accepted sample
ages; sample ordinal age remains different from wall age.

## Application observer and backend requirements, 15:10 UTC review

The principal investigator's requirements correctly separate authored Save from
full live persistence; controlled stepping from cross-platform bitwise equality;
actual joint admission from successful API submission; and a 60 Hz arithmetic
budget from an owner acceptance threshold. No broader persistence or determinism
promise should be inferred from these reduced fixtures.

The following refinements were sent to the principal investigator and accepted
for tightening before the next formal application campaign:

| Area | Review concern | Required qualification |
|---|---|---|
| Response association | `last_application` can retain an earlier record when an application method exits before refreshing it | Record the observed native snapshot serial/epoch and compare the application snapshot before counting its body ages as current applications |
| Publication timer | Correct post-publication pairing can still be overwritten by a later same-tick no-op call unless guarded | Write the timer once for the intended completed-step row; retain scope/step association |
| Pause acknowledgement | Any newer paused publication can be weaker than the requested Step receipt | Match the new Workbench step serial and relevant owner identity, then verify one semantic tick and one actual manual Rapier step |
| Sleeping workload | Wrapper active batch and reported sleeping flags can diverge at admission | Retain both counts and their definitions; do not call either CPU utilization |
| Post-mutation work | A fixed observation window does not prove settling | Report the explicit window and actual settling outcome or unresolved motion |
| Teardown | Asynchronous cleanup needs time but an unbounded wait can conceal failure | Use a stated quiescence interval, bounded timeout and thread/resource trend |
| Rendering | CPU callbacks/upload and GPU completion are different measurements | State which is observed; headless data do not measure GPU presentation |

These are **instrumentation robustness risks and requirement clarifications**,
not demonstrated defects in the successful application runs reviewed. In
particular, the earlier initial Pause failure was an apparatus bypass of the
public suspension transaction; it was corrected by using public Pause and must
not be reported as a production lifecycle defect.

The observer's explicit maximum-render-FPS setting is also part of fixture
identity. An approximately 30 Hz completion rate under a 60 Hz callback cap could
reflect phase alignment and sample fences. The principal investigator is adding
0/60/120 cap and process-CPU controls. Until then it is not a default application
capacity result. Native sample start/completion timestamps are populated outside
the adjacent optional-independent-coupling block; an earlier indentation reading
that restricted those clocks to that mode was corrected against the source.

Documentation links in the research root need three parent traversals to reach
repository `godot` or `tools`; the specialist subdirectory needs four. This is a
navigability correction, unrelated to experimental validity.

### Follow-up source review of principal checkpoint 14d6cedb9

The updated observer stores snapshot serial/epoch, compares response snapshot and
owner epoch, preserves the first publication duration for each completed-step
row, retains reported sleeping state, and waits for the exact requested
Workbench Step serial before asserting one acknowledged native tick. These
changes address the reported robustness risks for newly captured runs. Historical
rows lacking association fields remain explicitly counted as unobserved; their
age summaries must not acquire an explicit-match claim retrospectively.

Process CPU accounting uses `RUSAGE_CHILDREN` deltas around only the Godot child
after source preflight. Its stated scope includes startup, admission, warm-up,
measurement and teardown, which is appropriate for that counter. It cannot be
substituted for measured-window CPU utilization. Whole-process CPU/wall is an
average occupied-core count, not a count of resident workers or GPU work.

### Independent reduction of the first pacing/worker campaign

The principal's `pacing-workers-01` retains 18 successful fresh processes. The
16 detailed runs each record the same 600 physical steps, numbered 181 through
780. A separate reducer compared completed-step/native/sample clocks, the one
retained body's full six-component state and reported sleep, native work/contact
counters, and **all 24 bodies' retained response actions at every step**. The
canonical selected trace is identical across all 16 detailed runs, including
native worker requests 1/2/4/6 and maximum-FPS settings 0/60/120. Its SHA-256 is
`cf0b14bb1ac05491796d25cd57cc0689e34f51052945e0cfe2e48883020367c4`.
All 9,600 detailed response batches explicitly match their observed snapshot;
all 230,400 retained body ages are zero. The two low-detail controls cannot prove
equality for fields that they intentionally omit.

This is strong **observed-trace agreement**, not a full native-state digest,
all-body pose comparison, replay guarantee or cross-platform determinism result.
The [machine-readable independent review](evidence/application-independent-review.json)
retains every input result hash, exact selected fields, run summaries and the
reduction scope. Reproduce it with `review_application_campaign.py CAMPAIGN_DIR
--output REVIEW.json`; the principal owns the corresponding raw campaign.

The reducer also retains an inclusive clock partition between adjacent completed
physical steps: previous physical completion to the next native call's start,
that native call's duration, and native completion to the next physical
completion. The three intervals algebraically sum to the physical interval;
their separate medians need not sum to its median. In accepted source,
[`_capture_workbench_result`](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/simulation_worker.gd#L4030-L4079)
runs after the native completion timestamp. Consequently the final interval
includes feedback computation/publication, ownership and callback delays, Main
work and the physics step. Calling the entire interval pure synchronization wait
would overstate what these clocks identify.

## Native mask invalidation and continuation review

The dry-clearance and reactivation standalone native probes were independently
reviewed against all 86 declared source-input hashes; all match accepted main.
The body mask lies 28 cells above settled Water. Both mask clearing and installing
call `wake_wave_chunk`, pressure invalidation and cellular activity/discovery
hooks. `wake_wave_chunk` clears clean/empty-derived state and sets dry-reset
flags. A retained-mask control correctly still clears contact/ballistic
observation counters.

The dry static-refresh arm performs four Wave chunks per tick and 5,760 tasks in
240 measured ticks, despite zero Water moves and contacts. Its large tick cost
therefore has a concrete native workload origin; it is not evidence of a Rapier
solver problem or merely worker synchronization. Column/flux work is substantial
even with one worker. The raw physical/continuation hashes already differ despite
equal visible content.

The subsequent same four-Water-cell event produces different final content while
quantities and contact histories remain equal. This rejects a claim of semantic
equivalence. The reviewed first continuation still uses different mask protocols
after that event, so it does not isolate idle-prefix hidden state from continued
clear/reinstall effects. A common suffix after different prefixes is the next
discriminating experiment. The hydromechanical investigator accepted this
qualification and owns the follow-up; no optimized default is proposed here.

### Common suffix and one-variable phase follow-up, 16:40 UTC

The hydromechanical lane resolved the confound with four prefix/suffix protocols
and a separately identified phase-accessor build. This reviewer independently
reduced all **52 successful raw runs**, including 312 recorded assertions, in
[review_wave_phase.py](../../../../tools/rapier_renaissance_002/computational/review_wave_phase.py).
The [independent output](evidence/wave-phase-independent-review.json) binds raw
and metadata hashes and compares complete changed-cell lists and retained sparse
face flux separately from hashes, including worker/repeat agreement.

With identical post-event handling, repeated versus retained prefixes have the
same visible cells before reactivation but 480 versus 180 executed Wave rounds.
The endpoint differs in 535 cells, including 61 material IDs; Water quantity L1
difference is 698, signed quantity difference zero, and 1,323 retained-flux faces
differ with L1 difference 264,729. The Water centre-of-mass shift is about
−0.000332 cells horizontally. Exact-state disagreement is demonstrated, but a
perceptible boat-force difference is not inferred from this small global moment.

The accessor-only build matches unchanged-source observations. Setting only
`wave_->round` before the common event to zero makes material/flux trajectories
equal across prefixes. Setting it to 480 reconstructs the original repeated-
prefix trajectory. With the same suffix, recorded full physical and quiescent
hashes agree too. These hashes are native digest observations, not a complete
serialized-state byte comparison. Diagnostic work counters are intentionally
not forced equal after changing the retained phase.

Source inspection confirms the patch writes only that phase field under a
research macro in a temporary copy. Invocation precedes the same four-cell Water
insertion and suffix mask operation. Accepted `advance_wave_flow` returns on no
tasks before incrementing `state.round`; fractional transfer rounding uses that
phase. The intervention identifies a specific work-dependent future state in
this bounded fixture. Generic worker interleaving or a consumed random stream
is unnecessary to explain it.

Visible cell equality and quantity conservation alone therefore cannot qualify
skipping idle native work. A successor must declare whether phase follows
executed rounds, native semantic time or a local fluid rule and qualify the
result. Phase alignment is not proposed as a production repair; moving
boundaries, contacts, reactive state and persistence can expose more requirements.

## Structural contacts, COM and joint countercontrols: independent reduction

`review_structural_contacts.py` independently checks 81 retained process runs
across six formal campaigns and the actual frozen native Cargo publication oracle.
The [result](evidence/structural-contacts-independent-review.json) verifies six
source capsules, every compressed trace hash, the exact accepted backend identity,
independent cell-plus-Cargo moments, sequential timing rows, unchanged installation
poses, final geometry boundaries and all observed pin-anchor errors. The reducer
does not import the structural timing/quality summaries as its oracle.

Two counterexamples survive that review. Detaching/recreating the backend body
loses the physical pin despite a retained Godot RID and nominal PIN type; the
reported maximum anchor error is 48.0267 cells. Reconstructing the simple pin
restores the bounded original behavior, without proving motor/limit setting
reconstruction. Separately, the unmodified donor bridge's mass-only Cargo path
retains 512 RIDs but develops a +0.594833-cell gap or −0.595276-cell penetration
when COM changes by ±0.595 cells. Correct boundary rays exclude displaced collider
geometry as the cause of those resting offsets.

The independent source chain and accepted-runtime hook/transform countercontrols
support stale COM-relative recycled contact data. A distant shapeless sentinel is
present in all hook-control arms; its exception excludes no actual floor/load
pair. Enabling the filter hook prevents recycling and removes the offset. Reissuing
unchanged local transforms also removes it at a substantial measured cost.
These are diagnostic controls, not a production workaround or repair qualification.

The native Registry oracle preserves exactly the same structural rectangle array
and mask digest while changing Cargo moments and the shape-publication digest.
Independent unit-cell integration reproduces mass 1,600 and both COM/inertia
states. The oracle constructs admitted active Cargo states, not a live material
transport history. The donor remains unmerged M4. Full source reasoning and
scope are recorded in the [wrapper review](wrapper-mutation-source-review.md).

## Principal synthesis review, 17:24 UTC

The reviewer inspected the computational/application claims in principal commit
`df497be87` without changing its files. Reviewed SHA-256 values were
`d8aff37b2e0a0889aee44bdc8837164c2ca26cc777cefabed87881a63c9f7dad`
for `executive-synthesis.md`,
`cdce0c86540d09c5e1b16dbbba152b1af70d15caf1a6c30eb7f30562f09f2549`
for `successor-missions.md`, and
`affcc596664a669c2aa3c863d7983b95b6b488027a7626db5e02650969b5b03f`
for `architecture-hypotheses.md`. The JSON register has twelve hypotheses, each
with all eleven declared assessment axes.

The principal numerical claims agree with retained evidence. In particular,
512 naturally sleeping bodies have run-median step/readback/packing aggregates
84/328.5/215 microseconds; these are separate scopes, not additive frame medians.
The exact 16-by-eight proxy packing control has a 54.5-microsecond median paired
difference, while the prospective 128-by-eight case has 406.5 microseconds.
Callback results preserve all selected 24-body/action/Wave traces at fixed
numerical dt, with a changed completed-step rate and whole-process CPU ratio.
The synthesis appropriately does not turn that result into a solver-capacity,
owner-hardware or input-latency claim. The constraint-energy statement retains
its declared reference-energy denominator and does not equate tighter anchors
with smaller energy drift.

Two precision improvements were initially recommended. Name the prospective
cache case as **128 bodies with eight proxies each (1,024 total proxies)**,
and distinguish real prepared mechanical spaces from native candidate and
inactive resident Worlds, and mention the actor-free domain of current native
persistence when discussing future live mechanical checkpoints. The
[resource ownership review](resource-ownership.md) provides exact source anchors.
Neither refinement overturns the principal conclusions. Existing controls still
do not establish worker oversubscription, GPU completion, practical boat feel,
or a universal rate/latency acceptance threshold.

**Principal correction, 17:30 UTC.** This review initially also claimed that
1,024 proxies exceeded a 128-proxy hard admission bound. That claim was wrong
and is withdrawn. The exact accepted capacity file defines default budgets of
eight logical actors, 64 bodies and 64 proxies, with independently authored
ceilings of 4,096. The native transient identity ceiling is 4,096 as well.
Neither packing scaffold performed full authored admission, but neither can be
called forbidden solely by its count. The revised interpretation preserves raw
timings and packet-equality results. Source anchors and the explicit correction
are retained in [advanced results](advanced-results.md).
