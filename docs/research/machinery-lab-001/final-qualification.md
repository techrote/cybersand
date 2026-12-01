---
title: Machinery final cloud qualification
status: Current
document-kind: reference
scope: Final exact-source MACHINERY-LAB-001 cloud campaign, evidence custody and acceptance boundaries
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [README.md, comparative-evaluator.md, ../../operations/machinery-lab.md, ../../systems/machinery-lab.md]
---

# Final cloud qualification

**Research / Draft-HOLD.** The tested implementation is
[`b5c04e0796bda6ee32e15f26280cb69f90a448b4`](https://github.com/techrote/cybersand/commit/b5c04e0796bda6ee32e15f26280cb69f90a448b4).
The final campaign is [GitHub Actions run 46567223558, attempt 1](https://github.com/techrote/cybersand/actions/runs/46567223558).
The branch targets the PixelTanks integration owner through
[draft PR #831](https://github.com/techrote/cybersand/pull/831). Subsequent handoff
commits preserve documentation and evidence; they do not relabel themselves as
the executed source. Physical owner Windows evaluation was unavailable.

**All six workflow jobs completed successfully.** The four qualification lanes
preserve their separate scopes:

| Lane | Completed scope | Assertion checks | Result |
| --- | --- | ---: | --- |
| [Linux](evidence/final/linux-qualification.json) | Twelve core suites, lifecycle/fleet soak and actual graphics | 12,633 | Pass |
| [Windows](evidence/final/windows-qualification.json) | Twelve core suites; hosted headless Windows | 11,629 | Pass |
| [Native O2](evidence/final/native-o2-qualification.json) | Native excavation/conservation, optimized build | 10,683 | Pass |
| [Native ASan/UBSan](evidence/final/native-sanitize-qualification.json) | Same native corpus, instrumented build | 10,683 | Pass |

The Linux lane completed in 261.344 seconds and Windows in 113.778 seconds,
excluding their preceding native builds. Counts are assertions within each
lane; repeated platform/build executions are not distinct test cases. All four
original receipts identify the same 2,908 normalized source-input hashes and
source tree `881163c11eec6cf14d4c21e8fde8e021c05578e6`.

| Core suite | Linux checks | Windows checks |
| --- | ---: | ---: |
| Controls/contracts | 34 | 34 |
| Runtime and ownership | 886 | 886 |
| Excavation | 9,875 | 9,875 |
| Crane/tools | 289 | 289 |
| Recovery | 273 | 273 |
| Recovery scenarios | 52 | 52 |
| Coupled custody | 17 | 17 |
| Ballast/stability/loaded-tool soak | 50 | 50 |
| Bucket collision | 39 | 39 |
| Inherited support | 47 | 47 |
| Inherited native terrain | 53 | 53 |
| Inherited excavation | 14 | 14 |

The Linux-only additions are 747 soak assertions and 257 graphical assertions
across nine specimens and eighteen 1280 × 720 captures. The graphical report
explicitly records `headless: false`. See the
[artifact and verification receipt](evidence/final/linux-artifact-receipt.json),
[visual review](evidence/final/linux-graphical-review.json), and
[four-lane campaign summary](evidence/final/campaign-summary.json).

The original Windows JSON contains CRLF line endings. Its exact-file Git
attribute disables text conversion so the retained authenticated bytes survive
checkout. This evidence-preservation rule changes no implementation input.

## What the campaign establishes

The runner imports the real Godot project and uses the repaired Rapier 0.35.2
backend and a native extension freshly built from the checked-out source. The
Windows candidate is independently cross-built from that same source and then
executed on a hosted Windows runner. The Linux graphical lane uses an actual
Xvfb/software-OpenGL display. Headless work tests are not substituted for rendered
captures. Original qualification JSONs, archive identities and per-file hashes
remain separate from the principal's derived summaries.

The runner requires a unique complete terminal report, exact emitted-report
agreement where applicable, the declared corpus, natural process completion and
finite results. It refuses script errors, leaks reported by the process, skipped
cases, missing output, duplicate JSON keys, timeouts and nonzero exits. Source,
native, engine and Rapier identities are checked before and after execution.
An expected rejection or failed mechanical objective can be a successful test
of the specified failure behavior; it is not promoted to a successful machine.

The three inherited fixtures are executed through narrow wrappers, retaining
their original terminal markers and assertions. They cover physical support,
the native terrain interface and the original full bucket cycle. The new bucket
collision witness uses the production implement and bridge against a named rigid
stop, keeps driving the actuator under contact, then removes only the obstacle
and checks that the same mechanism resumes travel. Its unchanged penetration,
joint-limit and pin-gap bounds remain explicit.
That collision apparatus fixes the chassis as a reaction frame and sets gravity
to zero; the inherited coupled excavation witness separately covers loaded
articulation in an evolving native World. The rigid-stop witness does not
establish soil cutting resistance or whole-vehicle tipping under contact.

## Final mechanical and timing observations

The final coupled bucket witness collected fifteen cells, saved and reopened
the loaded native state with all fifteen carried cells, then raised their real
implement by approximately 12.078 cells and deposited all fifteen. Sand remained
1,250 → 1,250 and cargo ended at zero. The inherited witness independently
repeated that cycle in 545 actual native/Rapier ticks.

The bucket-stop witness recorded 567 named-contact ticks while the motor
continued to demand motion. Maximum corner penetration was 0.005417 cells
against the unchanged 0.75-cell limit. Removing the obstacle permitted another
18.300 cells of travel; the endpoint finished within 0.055 cells of the matched
free run. Windows independently reproduced those bounds. These are controlled
fixture results, not universal collision or excavation-force guarantees.

The graphical work report records 29 cells captured and 29 deposited, 48
bulldozer and 87 engineering-vehicle push transfers, 780 loaded-tether frames,
and 420 crane-hook frames with a 15.163-cell lift. Push transfers can include
repeated movement of a cell. The recovery image demonstrates loaded tether
operation and release; successful recovery objectives are established by the
separate scenario suite. Each specimen saves, continues operation, refuses
malformed reconstruction, adopts a valid fresh owner, continues and retires.

The final Linux host was an AMD EPYC 9V45 runner with four logical CPUs,
Ubuntu 24, Godot 4.7 and Rapier 0.35.2. The coupled soak completed 120,000 fixed
ticks across twenty lifetimes and sixty reconstructions, then 2,400 fleet ticks.
It verified 115 retired body identities. Tracked Godot static memory peaked at
59,169,046 bytes; that is not process RSS or a complete native allocation-leak
proof.

| Final Linux apparatus | Bodies / joints | Rapier p95 / p99, ms | Coupled p95 / p99, ms |
| --- | ---: | ---: | ---: |
| Excavator, maximum per-lifetime quantiles | 6 / 7 | 1.175 / 3.696 | 3.401 / 5.845 |
| Blade vehicle, maximum per-lifetime quantiles | 2 / 1 | 1.073 / 3.673 | 2.708 / 5.027 |
| Crane, maximum per-lifetime quantiles | 6 / 7 | 1.099 / 3.491 | 3.452 / 5.636 |
| Recovery vehicle, maximum per-lifetime quantiles | 1 / 0 | 1.102 / 4.046 | 2.925 / 5.237 |
| Four cranes + sixteen independent payloads | 40 / 28 | 0.335 / 1.356 | 9.402 / 11.854 |

Each single-apparatus entry is the maximum of five per-lifetime quantiles,
each from the last 4,096 of 6,000 steps; it is not a pooled percentile. The fleet
row uses all 2,400 steps and peaked at 141 reported contacts. Its p99 falls below
an illustrative 16.667 ms coupled-step budget on this host, while rendering and
target-hardware budgets remain open.

The optimized native transfer-only p95/p99 was 1.475/6.165 microseconds on an
Intel Xeon 6975P-C runner. The sanitized result was 20.819/95.849 microseconds
on a separate AMD EPYC 7763 runner. Each executed 2,122 native commands and
10,960 transfers. Different hosts and instrumentation prevent attributing their
ratio solely to sanitizer overhead.

Timing windows are declared in the original reports. A Rapier space-step
percentile excludes native cellular work, and a control-plus-bridge percentile
does not include a rendered frame. Contacts are sums of each body's capped
contact monitor, not every solver contact. Percentiles from different scopes,
hosts or instrumented builds are not pooled or subtracted.

The earlier shared-executor fleet p99 of 24.809 ms and first full hosted fleet
p99 of 9.016 ms remain distinct cohorts. A different host and execution context
do not establish an algorithmic speedup. See the
[comparative evaluator](comparative-evaluator.md) for the earlier experiments and
their preserved limitations. An illustrative 16.667 ms budget at 60 Hz is not a
whole-frame performance guarantee or target-hardware acceptance.

## Coverage against the mandate

| Requested outcome | Concrete evidence and remaining boundary |
| --- | --- |
| Articulated machinery through the selected architecture | Limited hinges and groove-guided sliders use the existing per-space bridge; components do not step it. |
| Meaningful excavator arm | Real boom/stick/bucket, reach/limits, loaded motion, rigid-stop collision and resumed motion after removal. |
| Serious material capture | Existing native cargo remains authoritative through collect, carry, lift, reconstruction and deposit. |
| Accounted excavated matter | Exact material/state/temperature tuples and `initial carried + collected = carried + deposited`; blocked deposition retains cargo. |
| Blade and cellular grading | Reach-limited native pushes, level/ramp/trench profiles and conserved berms; later slumping remains measured. |
| Stability benefit from legs | Matched real support/contact/load-transfer cases, including removal of the front footing. |
| Honest anchors | Actual surface or explicitly admitted rigid target; empty space, stale ownership and invalid World/space are refused. |
| Real winch recovery | Loaded ditch, slope and resistance-proxy objectives compared with unpowered controls; tested partial rollover does not meet its upright objective. |
| Crane and payload manipulation | Independent bodies with varied mass, dimensions and COM; lift/hold/release and explicit overload failures. |
| Ballast and unusual manoeuvres | Prepared versus cold-loaded ballast, real reciprocal Pump/Kick/Unweight actions and identity-preserving Drop Weight. Their general recovery benefit is unqualified. |
| Solver cost | Bounded timing histories, body/joint/contact populations, sleep/wake observations and a forty-body fleet. |
| Preserved failures | Overload, footing loss, cold-loaded tipping, unsuccessful rollover, blocked deposit and malformed reconstruction; development failures retain their own source scope. |
| Narrow terrain coupling | Existing support/dig/push/anchor/deposit semantics, with no soil architecture or native material-identity fork. |
| Natural reuse | Small actuator, attachment, anchor, winch and ballast interfaces; hosts still supply admission, terrain semantics and their existing World owner. |
| Experimentally justified components | Explicit production-candidate, experimental, reference and rejected dispositions in the decision packet. |
| Continuous delivery | Independent crane, excavation, recovery, integration, ownership and collision checkpoints preserved on the research branch. |
| Cloud versus owner acceptance | Hosted Linux/Windows and rendered evidence are labelled; no physical machinery feel or owner hardware qualification is claimed. |

## Repairs and retained negative outcomes

Two final ownership regressions close a concrete force-admission gap. A legal
fleet can expose more than the winch's 32-target admission budget. Refusal now
releases the tether and clears the previous allowlist. Admissions also refresh
immediately before each equipment owner advances in the existing serial fleet
order. A load claimed by an earlier crane cannot receive a later winch impulse
under the pre-claim list. The tests use actual bodies, contacts and pins. They do
not add a second scheduler or undo a legitimate earlier impulse retroactively.

Earlier failures drove bounded corrections: longitudinal slider guide anchors
replaced the weak transverse geometry; material-receipt validation moved before
clock advancement; typed reconstruction handoff arrays retained their ownership;
the blade demo now reaches its requested cut; held Unweight and context help
match the actual controls. The final HUD labels peak counts, identifies the
correct timing scope, reports push transfers and restores the active grade
selection. The collision fixture's premature impact failed its unchanged
precondition; the preserved follow-up allows the mechanism to settle before the
same bounded impact. No acceptance threshold was relaxed.

The following remain negative mechanical results: 12/40-unit crane controlled
holding, forty-unit hook integrity, cold-loaded ballast peak stability, removed
front footing and the single-cable partial-rollover upright strategy. Segmented
rope remains a reference with extra solver bodies/joints and no demonstrated
rated-reel or wrapping advantage. Durable soil strength, deformable support and
material-dependent anchor strength remain with Terramechanics.

## Documentation and repository gates

The green machinery campaign does not make every repository-wide gate green.
The [handoff gate receipt](evidence/documentation/handoff-gates.json) retains the
exact commands, timeouts, natural exit results, report hashes and residual errors.
The [retained baseline proof](evidence/documentation/preexisting-failures.json)
compares unchanged fixtures/checkers/native inputs and published provenance
against frozen source `170a962f5f89a31f16fed8eb39b0db1f69643926`.

The documentation checker retains six unresolved historical expected-fact
references: Q01 `SOURCE-PROVENANCE.json`, Q04 `WEB_THREADING.md`, Q28 `tools/dev.py`
and `LOCAL_DEVELOPMENT.md`, Q29 `tools/dev.py`, and Q30
`validation/browser-results.json`. Their frozen paths escape the documentation
root and their intended suffixes are absent in the frozen revision. The broader
repository gate additionally reports twelve stale native-source provenance
entries across the two published platform manifests. The local inventory also
sees two deliberate materialized-development-runtime differences. This mission
does not rewrite those frozen fixtures or promote replacement published manifests.

The final M11 integrity check passed eighteen records and twenty-eight historical
source hashes; the sixteen historical-retrieval unit tests also passed. The
lexical retrieval evaluation retained baseline 19/33 canonical hits at rank one
and 31/33 within five; the challenge corpus returned 126/165 and 162/165. The
unchanged fifteen-question machinery fixture returned 13/15 and 15/15, MRR 0.9333,
after the final substantive documentation update. Canonical hits do not establish
answer correctness. The earlier fourteen-at-rank-one snapshot remains separately
preserved as [focused-followup.json](evidence/documentation/focused-followup.json);
its corpus is not relabelled as this final one.

This source-bound evidence appendix has an explicit excluded entry in the
retrieval manifest and is directly linked from the indexed decision packet and
operator guide. It does not compete with their canonical current ownership.
The [implementation equality review](evidence/final/source-input-equality.json)
confirms that the handoff's 2,908 implementation inputs still match the tested
source; documentation/evidence and the exact Windows-receipt text attribute are
outside that implementation-input set.

Final integration belongs to PIXELTANKS-GENESIS-001 or its explicit successor.
The physics owner retains Rapier ownership and scheduling; Terramechanics retains
deformable-ground behavior. This handoff does not merge, promote a runtime binary,
claim a general real-machine load rating or satisfy owner physical acceptance.
