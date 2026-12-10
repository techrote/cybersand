# ADMISSION-003 — shader execution donor 006A

**Experimental / Draft / HOLD. A modest Water shader improvement is retained;
substantial gameplay performance and repeatable Main60 acceptance are unresolved.**

The owner redirected this mission to sustained rendering performance. Compiler
startup is secondary, and the original Main60 and separate full-history cold90
requirements remain unchanged. Exactly three specialists worked on compiler and
executable causality, shader architecture, and independent numerical/application
qualification; the parent implemented separate candidates, corrected the new
steady observer, reconciled original gates and reviewed integration boundaries.

The isolated donor is [PR972](https://github.com/techrote/cybersand/pull/972), branch
`renaissance/admission-003-shader-compiler-006a`. Principal
[PR966](https://github.com/techrote/cybersand/pull/966) stays Draft/HOLD. This donor
publishes no new native binary, renderer default or replacement canonical runtime.

## Selected implementation and causal result

The retained experimental shader-only implementation is
`097fff3b161694bce6f8ab658137e78035f8f13a`, tree
`739bb6d971ce08c05b27f8a64db7e477d6bc2c76`. It descends from published B
`cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`, tree
`907bb921f42375afae6b2b909019b5682c7a3ecc`.

Original oriented Water coverage already reads four immutable neighbour material
IDs. The candidate captures their raw IDs before Water filtering and carries them
into the current material finish. That finish can avoid repeating the same four
texture reads. The carrier becomes valid only after all four original reads have
completed. Zero/full coverage, other sampling modes and other materials retain
the original gather; previous-history evaluation has its own carrier and retains
its original semantics. No floating-point expression is reassociated.

Actual ANGLE-generated DXBC retains a real conditional region around the original
27-instruction gather, including four `sample_l` operations. Valid reuse bypasses
that region. The complete program still has25 temporary registers,17 switches,
124 cases and all original authored material bodies. Static instruction count
rises from19,386 to19,400; the benefit is conditional work avoided, not shorter
bytecode. Independent emitted-program analyses are in
[WATER-NEIGHBOUR-REUSE.md](compiler/WATER-NEIGHBOUR-REUSE.md) and the compiler
review receipts.

Canonical candidate SHA256 is
`93194f3295545a718a388636c09044c3ce2061b188d8f28f0a11f1dde1cb2b0c`.
Actual complete HLSL is
`5328a3215673c5eeb1e92971a305db7d5007a6c7281beecb91d0435e84a50b5f`;
whole pixel DXBC is
`efb33771359cba1e0f449505e3ca41aed2b4670c7f6e8e5d45348a431f476a1a`.
The actual standalone screen, corrected steady runs and original Main diagnostic
join to those same complete programs. Native ordinary and full-history
preprocessor domains retain B's token stream; the actual historical atlas is
independently checked as a separate gate.

## Corrected sustained component measurements

All measurements below use original Godot4.7, actual ANGLE/D3D11, displayed
1920×1080 output, fixed original inputs and Microsoft Basic Render Driver
software rendering. They do not measure the owner's TITAN RTX, active physics,
GPU utilisation or ordinary Workbench interaction. GPU timestamps are unavailable
on this observed route and are not reported as zero.

Each comparison retains B/C/C/B order,24 warm frames and128 measured natural
post-draw intervals per block:256 intervals per arm, without trimming. All four
raw HDR snapshots per comparison are finite, stable and byte-exact. The corrected
clock starts and ends on equivalent post-draw boundaries, after binding inventory
and all warm frames. The reader rejects the earlier defective registration.

| Candidate and original component | B median ms | Candidate median ms | Median change | Mean change | Interpretation |
|---|---:|---:|---:|---:|---|
| Water neighbour reuse; Water |958.3485|937.5655|−2.1686%|−2.1783%|Modest retained component improvement |
| Same reuse; mixed material catalogue |706.6330|703.1280|−0.4960%|−0.3981%|No material sampled regression; no gameplay gain established |
| Same reuse; large botanical scene |72.0745|71.9515|−0.1707%|−0.000335%|Mean effectively unchanged; p95 is0.5039% higher |
| Separate exact byte-shift candidate; Water |857.5375|863.6500|+0.7128%|+0.7751%|Rejected execution direction |
| Separate oriented-rank candidate; Water |925.1230|915.1935|−1.0733%|−1.0853%|Modest isolated alternative; not combined |

The Water alternatives ran on separate hosts. Their percentages are not a
head-to-head ranking and must not be pooled. Reuse is retained because it has
actual conditional work removal, a matched-host improvement and the more complete
original numerical/application qualification. Rank remains recoverable for a
future direct comparison, not a claimed inferior or composable implementation.

For selected Water reuse, p95 improves972.657→953.591ms and p99
977.975→965.433ms; the worst observed interval increases984.839→986.107ms.
Only three observations occupy the upper1% tail, so the p99 sample is not a
precision estimate. Both candidate blocks beat both baseline blocks in the
selected Water cohort. Effective component throughput is1.042→1.065FPS on this
software host. No substantial active-gameplay improvement is established.

[Water experiment48604079488](https://github.com/techrote/cybersand/actions/runs/48604079488)
and [selected control48609302079](https://github.com/techrote/cybersand/actions/runs/48609302079)
retain all intervals, input hashes, raw frames, host identity and emitted programs.
The [distribution figure](compiler/figures/corrected-water-distributions.svg)
uses every measured interval and separates hosts.

## Original qualification status

The source-admission companion is
`e6e1b07202814ded3ceeed15f8175c5a57425201`, tree
`a6bb58b9e13f65215d005821daeee7009ffabaf0`. It updates only legitimate source
identities in eight admission/audit files, retaining original predicates and Q/B
records. That published commit also registers targeted qualification; its whole
13-file delta is not described as a shader-only change. All three specialists
independently reviewed the exact source/seal transition and its negative controls.

| Original population | Current evidence |
|---|---|
| Eight original palette jobs, six actual-backend cohorts,19 cases | Independent complete scientific replay PASS at48609302391; all six recovered cohorts and19 natural cases verified |
|16 historical native GL atlas frames | Independent raw-framebuffer and PNG byte equality PASS; original historical baseline retained |
|Three original cross-backend outgoing comparisons | Independent original bounded-semantics-v3 raw replay PASS at unchanged2/255, zero exceeding pixels |
|Sampling4/24 | Independent unchanged-reader/source/cache replay PASS at48609301722 |
|Prepass3/18, history3/12, emission8/44 | Independent unchanged-reader/source/cache replay PASS at48612785233 |
|Original palette2/14 | Independent unchanged-reader/raw-frame/source/cache replay PASS at48612785233 |
|Original source group including34/12/139/32 and domain/regional source contracts | Independent original-reader PASS at48613160948:34/12/139/32/20/686/54, eight natural processes including import |
|Original regional standalone controls | Independent original-reader PASS at48616076289:86 source checks and34/12/16 graphical rows; explicit fixture masks preserved |
|Original domain/mask/side controls | Independent original-reader PASS at48616076289:59 domain rows plus2 retained R8/RG8 controls,26 masks,5127 alpha words and26 RGB expectations |
|Full-history natural companion | Independent original reader PASS: smoke2/full6,172.835s/296.130s, original600s/1200s limits |
|Full-history visual106rows/212comparisons | Independent original-reader PASS at48612375926;106 adverse controls and14 corrupted-evidence refusals, original tolerances unchanged |
|Original Main60 repetition1 | PASS:125 checks, two1920×1080 captures; first requested-world interval57.037s |
|Original Main60 repetition2 | FAIL: original authored-start predicate,14 checks, no captures; interval66.267s |
|Separate original full-history cold90 | PASS:77.052s natural process, four original rows |
|Original B active/paused Main1080 context | FAILED at48597037356: cacheOFF paused window stopped at324/600 samples under original120s limit; no complete gameplay FPS baseline |

The Main repetitions and cold component used source
`940db7732a02a7b31c18a55df2344d192b325fc5` at
[run48609518687](https://github.com/techrote/cybersand/actions/runs/48609518687).
Main's whole-process times73.664s and77.241s differ from the original requested-world
intervals above. Neither is relabelled as D3DCompile duration. The failed repetition
returned naturally; no watchdog or readiness definition was changed. Cold90 is a
separate component and cannot substitute for Main60 or106/212 visual qualification.
Fresh owned profiles/cache roots are observed; global driver-cache coldness remains
unverified. Repeatable startup remains unresolved.

The regional wrapper requested domain-OFF, while the owner batch used default.
These standalone SceneTree fixtures never instantiate Main, the sole reader of
that environment variable; they bind explicit mask7/startup31/refusal policies
which the unchanged original readers require. Their scientific controls pass.
This does not claim a separate owner-default Main route was executed.

The original cross-backend finished-image diagnostic retains its historical failure;
the accepting v3 outgoing comparisons use their unchanged original contract.
There is no claim of universal byte-exact cross-backend finished images.

The machine-readable handoff binds the exact source and separate original gate
results; the final external delivery receipt binds the public commit and archives.
B's earlier55.242s
Main pass and original backend qualification remain B evidence, never candidate
credit. No duplicate109-job campaign was launched.

## Retained rejected and limited experiments

The four initial full-HD cohorts at source654144096 retained correct raw HDR
pixels but used a defective new diagnostic boundary: binding readback followed
warmup and caused a partial first interval plus queue refill transient. Their
vectors remain untrimmed; no stationary FPS acceptance is granted. The correction
is confined to the new component observer, with original application clocks and
watchdogs unchanged.

All four provider archives are independently verified in recovery volume2:
overlay20 captures, neighbour16, cellular-owner16 and corrosion16, all exact and
finite. Overlay's large apparent benefit belongs to an enlarged-body control,
not ordinary gameplay. Neighbour eligibility added real predicate cost. Cellular
owner extraction really removed eight hash evaluations from its loop but raised
temporary-register use25→26 and had adverse target timing. Corrosion preserved
real run-noise gates while its deep-noise work remained unconditional; its target
panel showed adverse descriptive timing. These mechanisms remain isolated.

The byte-shift Water candidate preserves exact byte mathematics, but actual FXC
retains both divisions unconditionally and adds selection work. Its corrected
steady result is adverse. Oriented rank removes mask work but hoists a formerly
conditional hash into other sampling modes; its matched-host improvement remains
a separate, more narrowly qualified alternative. No unsupported combination is
included in the selected shader.

Compiler-only private-case work remains recoverable: its actual-input balanced
mean improves5.827%, but one repetition is adverse and original Main is again
one pass/one fail. Synthetic-source gains do not transfer automatically to actual
ANGLE input. RGB/alpha representations regressed16–17%; indexed results lost
flair switches and are suspected miscompilation. Guarded complementary draws
preserved screen pixels but worsened short synchronized-draw diagnostics3.8–12.0%
(three draws per row, not sustained-frame qualification). These candidates are
not promoted for startup savings. Full specimens, all80 direct compiler calls,
profiles, actual HLSL/DXBC and original failures are indexed in
[EXPERIMENT-LEDGER.json](compiler/EXPERIMENT-LEDGER.json) and recovery volume1.
Historical report snapshots retain their original conclusions and limitations.

## Merge boundaries and concrete remaining work

006A owns shader evaluation only.006C owns presentation, texture transfers and
rendering resources;006B owns cadence. Coordination and exact source hashes are
recorded in [006C comment7595723880](https://github.com/techrote/cybersand/pull/973#issuecomment-7595723880).
The shared `vapour_source_certificate.gd` changes here are source hash literals
only. Preserve006C's certificate/resource logic when reconciling those literals;
never replace that entire file from one donor. Convergence007 must derive seals
for its actual combined source and rerun affected original gates.

The production delta changes only the palette and source-admission literals.
It retains complete domain-OFF, explicit domain-ON/default masks31/7, eight-ID
ANGLE dispatch, both histories, authored HDR/material effects, regional cache
OFF, immutable completed-image ownership and existing invalidation contracts.
Native simulation authority,8-byte Cell, main-thread Godot/Rapier ownership,
32768 rectangles,60Hz cadence, all Water solvers/settings and Workbench controls
remain B's source and binaries. Godot4.7 and Rapier pins are unchanged.

All targeted original numerical/backend readers are now closed at their original
scopes and tolerances. Final source/archive verification is bound by the external
delivery receipts. Retain HOLD for the failed Main60 repeat and absent physical-GPU
active-gameplay qualification. The next performance step is a source-pinned physical-GPU
comparison on the owner's1920×1080 platform, with large active Water, botanical
and mechanical scenes, interaction latency, complete frame distributions and
rendering resource/transfer work coordinated with006C. A future rank/reuse or
combined candidate needs its own matched-host comparison and original numerical
gates. No result here authorises a merge, Ready transition or runtime replacement.

## Recovery and exact delivery binding

Three completed evidence volumes have independent saved-file readback. Volume1
retains earlier compiler and architecture experiments; volume2 preserves all four
initial full-HD raw archives including their timing defect; volume3 preserves the
corrected Water experiments and completed original application/backend gates.
The final source volume supplies the complete B-relative binary patch, a Git
bundle containing every advertised mission/specialist tip, actual B/S HLSL and
DXBC, and the late strict visual/domain/regional originals.

`006A-HANDOFF.json` in this repository is the exact source/scientific snapshot.
The external final handoff and `SOURCE-IDENTITY.json` bind the final public commit,
tree, complete recovery artifacts and independent verification after publication;
this avoids a self-referential commit or archive hash. Final links are recorded on
[donor PR972](https://github.com/techrote/cybersand/pull/972) and the principal
handoff comment. Recovery requires the authenticated B prerequisite; no archive
claims to replace B's native runtime or supply an unqualified canonical binary.
