---
title: Machinery laboratory comparative evaluator
document-kind: research
status: Current
scope: MACHINERY-LAB-001 scoped mechanical comparisons and explicit timing boundaries
canonical-for: [machinery-lab-comparison]
last-reviewed: 2026-12-01
related-documents: [recovery.md, cranes-and-articulated-tools.md, excavation.md]
---

# Machinery comparative evaluator

**Draft/HOLD; recommendations for principal review.** Bounded endpoint tension,
physical supports, limited actuators and explicit payload custody are the useful
primitives inside their tested envelopes. Overload, rollover and preparation
failures establish the limits. Owner physical acceptance remains unavailable.

[comparison.json](comparison.json) contains the complete compact measurement
tables, acceptance predicates, exact evidence paths, hashes and row pointers.
Missing measurements remain null. Development observations retain their original
scope; this document does not promote them to final-source qualification.

## Timing boundaries

| Category | Included | Excluded |
|---|---|---|
| Native command | Native transfer command, with build instrumentation identified | Rapier and the complete coupled World step |
| Rapier space step | Internal bridge timer around `space_step` | Transform gathering, query flush, state refresh, controls and native material |
| Whole bridge step | External timer around all of `bridge.step()` | Machinery control and native material |
| Control + bridge | Component advance, optional boom advance and whole bridge step | Percentile summaries, native material and rendering |
| Coupled step | Runtime transaction through native material, coupling, terrain sync, Rapier and completion | Outer telemetry/rendering and history publication after the internal timer |

Native hosted runners are separate hardware/build cohorts. Local host identity
was not recorded across executor restarts. Different scopes, revisions, windows,
sanitizer and O2 builds must not be ranked together. Even the matched cable run
lacks randomized ordering and repeated benchmark distributions.

Recovery/runtime use nearest-rank percentiles. C uses
`sorted[min(n-1, floor(n*q))]`, refreshed every 60 ticks, so a short final
summary can lag the final operation by 59 ticks. Do not subtract percentiles to
infer phase cost or average independent quantiles into a pooled percentile.

## Cables, recovery and supports

The passive cable cases share endpoints and initial chassis impulse for 600
steps. This table measures the **whole bridge**, including transform gathering,
query flush and state refresh. Segmented cables add 0.16 model mass and different
pin compliance. Counts include the registered chassis, exclude the static
anchor, and report link contacts only.

| Cable | Bodies / joints | Bridge p95 / p99, ms | Peak link contacts | Maximum pin gap |
|---|---|---|---|---|
| direct | 1 / 0 | 0.081 / 0.182 | unmeasured | not applicable |
| line | 1 / 0 | 0.068 / 0.086 | unmeasured | not applicable |
| segmented_4 | 5 / 5 | 0.082 / 0.107 | 0 | 0.643 cell |
| segmented_8 | 9 / 9 | 0.142 / 0.324 | 0 | 0.665 cell |
| segmented_12 | 13 / 13 | 0.138 / 0.303 | 0 | 0.674 cell |

Direct and nine-point line cases also produced identical dynamic endpoints and
zero measured isolated linear-momentum residual. They use two registered bodies
and no joints in that separate towing test. Its direct whole-bridge p95/p99 was
0.097/0.193 ms; control-plus-bridge was separately measured at 0.139/0.234 ms.

Recommend direct tension and optional line as **PRODUCTION CANDIDATE within the
bounded envelope**. The 36,000-step loaded trial remained below 12,000 force and
60,000 positive-power ratings. A weak cable applied at most 1,000 and broke on
the third overload step. Segments remain **REFERENCE**: no rated powered reel
or routing advantage was established.

Four matched recovery objectives succeeded: ditch, slope and two bounded force
proxies. Partial rollover failed the unchanged upright objective: final absolute
tilt 1.570 rad versus the 0.7-rad maximum. **Reject that automatic self-righting
strategy in this fixture.** Force proxies do not implement mud or soil strength.

The freely moving loaded-support comparison uses seven registered bodies,
eight joints and the same six-mass payload. It records no percentile timing;
suite wall time cannot supply missing p95/p99.

| Supports | Mean absolute tilt, rad | Positive foot load | Wheel support estimate | Late contact ticks |
|---|---|---|---|---|
| retracted | 0.368124 | 1344.152 | 2201.322 | 120 / 120 |
| deployed | 0.034524 | 3314.397 | 202.431 | 120 / 120 |
| front_support_removed | 0.982624 | 0.000 | 6.509 | 0 / 120 |

Deployment reduced mean tilt by 90.62%, transferred load toward the physical
feet, and lost its benefit when the front footing was removed. Recommend
**PRODUCTION CANDIDATE on rigid footing**. Foot values are applied actuator
loads; wheel values are support estimates. Neither is a full solver reaction
measurement or a deformable-ground rating.

## Cranes, ballast and actuators

The fixed-frame crane matrix has five registered bodies, four attached joints
and three after release; contact peaks were not recorded. It runs 600 attached
plus 90 released ticks. The published timing summary contains 660 samples,
including the first 60 released ticks. **Timings include control plus bridge.**
Mass, dimensions and COM vary together; this does not isolate mass alone.

| Mass / dimensions / COM x | Lift, cells | Hook gap / hold error | Control + bridge p95 / p99, ms | Acceptance |
|---|---|---|---|---|
| 0.5 / 4.0×4.0 / 0 | 13.582 | 0.00175 cell / 0.01145 rad | 0.149 / 0.164 | Candidate envelope |
| 1 / 6.0×4.2 / 1.5 | 13.030 | 0.00108 cell / 0.02485 rad | 0.172 / 0.357 | Candidate envelope |
| 4 / 12.0×8.4 / -4 | 10.035 | 0.01638 cell / 0.07264 rad | 0.188 / 0.364 | Candidate envelope |
| 12 / 20.0×14.0 / 7 | 10.822 | 0.91344 cell / 0.97134 rad | 0.124 / 0.202 | REJECT holding |
| 40 / 28.0×19.6 / -10 | 0.751 | 2.43238 cell / 0.64188 rad | 0.161 / 0.216 | REJECT holding and hook |

Positive predicates are hook error below two cells, mean holding error below
0.15 rad, bounded torque and meaningful lift. Twelve-mass holding and forty-mass
holding/hook integrity remain **REJECT**, despite finite states. Forty-mass
actuation saturated for all 600 attached steps. Small tested combinations are
candidates; unrestricted crane capacity is unqualified.

Ballast uses four bodies, five joints, constant 17.75 model mass and a real
24-cell pedestal. Only counterweight direction differs in the prepared pair.
The cold-loaded case is a distinct retained negative protocol.

| Protocol | Peak / late mean tilt, rad | Pedestal contact ticks | Control + bridge p95 / p99, ms | Peak <0.15 rad |
|---|---|---|---|---|
| prepared_inward | 0.007743 / 0.000109 | 720 / 720 | 0.113 / 0.177 | Pass |
| prepared_outward | 3.141220 / 3.140116 | 93 / 720 | 0.148 / 0.223 | Fail |
| cold_loaded_inward | 0.214484 / 0.000108 | 720 / 720 | 0.119 / 0.230 | Fail |

Physical trim is **EXPERIMENTAL with preparation required**. A low final mean
does not erase an unacceptable peak. Reciprocal impulses preserved linear
momentum to the measured precision; angular residual was approximately
0.00001174 model units. Drop Weight preserves body identity, mass and momentum.

Two fixed-frame component cases each retained a two-mass payload for 30,000
steps. The table uses their final 3,600-sample control-plus-bridge windows.

| Loaded component | Bodies / joints | Ticks / timed window | Control + bridge p95 / p99, ms | Max hook / limit error |
|---|---|---|---|---|
| telescope | 3 / 3 | 30000 / 3600 | 0.126 / 0.301 | 0.12585 cell / 0.04218 cell |
| turret_elevation | 3 / 2 | 30000 / 3600 | 0.099 / 0.170 | 0.13923 cell / 0.00284 rad |

Both remained finite and attached with capped effort; maximum component contact
count was zero. Hook error must remain below two cells; limit error below one
cell for telescope or 0.12 rad for elevation. The JSON also records short
telescope, ballast and separate planar turret specimens. These are component
envelopes, not mobile-crane stability or simultaneous 3D yaw/pitch qualification.

## Native and coupled costs

The native hosted campaign binds exact source
`1cf8d060187bb120eb15c3d0c1abf02b0a605233`, build, host and binary identity.
It measures real transfer commands and tuple accounting with no Rapier bodies,
joints or contacts. Sanitizer and O2 variants remain separate observations;
neither is a coupled-step budget.

| Native build | Commands / transfers | Command p95 / p99, ms | Checks |
|---|---|---|---|
| o2 | 2122 / 10960 | 0.001022 / 0.004907 | 10683 |
| sanitize | 2122 / 10960 | 0.019409 / 0.076173 | 10683 |

The second local coupled soak completed 605 checks, twenty lifetimes, 120,000
ticks, sixty reconstructions and 2,400 additional fleet ticks. For each single
machine below, p95/p99 is the **maximum of five per-lifetime quantiles**, each
over the retained 4,096 of 6,000 samples. These are not pooled percentiles.
Fleet values use all 2,400 samples.

| Apparatus | Bodies / joints | Peak reported contacts | Rapier p95 / p99, ms | Coupled p95 / p99, ms |
|---|---|---|---|---|
| excavator | 6 / 7 | 6 | 0.182 / 0.682 | 2.184 / 3.817 |
| terraformer | 2 / 1 | 4 | 0.171 / 0.591 | 1.761 / 3.401 |
| atlas | 6 / 7 | 6 | 0.253 / 2.319 | 2.620 / 5.476 |
| proteus | 1 / 0 | 0 | 0.153 / 1.555 | 1.408 / 3.739 |
| Four cranes + sixteen payloads | 40 / 28 | 141 | 0.704 / 3.517 | 13.483 / 24.809 |

The fleet coupled p99 of 24.809 ms exceeds an illustrative 16.667 ms whole-step
60 Hz budget on this host; Rapier-only p99 is 3.517 ms. Percentile subtraction
cannot identify the remaining phase cost. Keep the forty-body case as an
**EXPERIMENTAL capacity reference**, with no target-hardware promise.

Peak tracked Godot static allocation was 59,165,662 bytes, not process RSS or
a complete native leak measurement. The final-lifetime retirement counter is
75 bodies; replacement-boundary identity assertions are additional checks.

## Final exact-source hosted cohort

[Final source b5c04e0](final-qualification.md) completed Linux full qualification,
Windows core smoke, native O2 and native ASan/UBSan in
[run 46567223558](https://github.com/techrote/cybersand/actions/runs/46567223558).
The original receipts agree on all 2,908 normalized source inputs. Linux and
Windows completed 12,633 and 11,629 assertions respectively; each native variant
completed 10,683. The JSON adds `final_hosted_coupled_lifetimes_and_fleet` and
`final_hosted_checks`, leaving every preceding table and negative result intact.

The final Linux AMD EPYC 9V45 runner had four logical CPUs. Its forty-body,
twenty-eight-joint fleet retained all 2,400 samples and reached 141 capped
reported contacts. Rapier space-step p95/p99 was **0.335/1.356 ms**; the coupled
transaction p95/p99 was **9.402/11.854 ms**. The final lifecycle soak completed
120,000 fixed ticks, twenty lifetimes and sixty reconstructions, with 115 retired
body identities. The [full record](final-qualification.md#final-mechanical-and-timing-observations)
also reports the maximum of five per-lifetime quantiles for each apparatus;
those maxima are not pooled percentiles.

The earlier shared-executor coupled p99 of 24.809 ms and first full hosted Intel
cohort's 9.016 ms remain different host/execution cohorts. Their variation does
not establish an algorithmic speedup. Final native O2 transfer p95/p99 was
1.475/6.165 microseconds; ASan/UBSan was 20.819/95.849 microseconds on a separate
host. Native transfer cost, Rapier cost and whole coupled cost are not comparable
measurements of one scope. No rendered-frame or physical-owner budget is qualified.

## Failures, provenance and review limits

The [retained first terminal report](evidence/integration/ui-work-first.json)
from `ui-work-first.log` is a failed headless work test. Its excavator carried and
deposited 29 cells; the bulldozer pushed zero. The positive material-work gate
correctly failed. Later diagnostic probes established the unreachable cutting
geometry: at tick 360 the unprepared chassis was at x=109.6741 and its blade tip
was at (138.0589, 356.5769), with no proposed grade commands. The old profile began
at x=148. Neither the initial y=345 request nor changing it to y=351 made that
unprepared blade reach the cut. The retained `blade-probe.log` and separate
raised-blade probe make the distinction explicit.

The corrected demo uses actual actuator input -0.35 for its first 90 ticks,
brakes through tick 119, then drives, cuts and returns. Its level profile begins
at x=110 and y=351. The [fourth terminal report](evidence/integration/ui-work-fourth.json)
from `ui-work-fourth.log` separately completed **179 checks and all
nine specimens**, with no failures. Excavator peak cargo and deposition were
29 cells each; bulldozer and engineering moved 50 and 105 cells. Recovery recorded
780 attached frames and peak tension 1,113.867; the crane retained its hook for
420 frames and lifted its independent load 15.1593 cells. All four bare actuators
moved. Every specimen refused malformed reconstruction without replacing its
current owner, then reconstructed a valid saved state and continued.

This later result is **headless development evidence**: zero image captures,
no physical owner acceptance, and no exact executed full-source/native-binary
receipt in that log. It supersedes the unresolved demo-work diagnosis while
preserving the first failure. It does not substitute for the final graphical
campaign. The JSON catalog keeps both logs, both diagnostic hashes and the nine
positive work rows separately; their different workloads are not a timing rank.

Recovery's [receipt](evidence/recovery/receipt.json) binds its source and runtime.
C's [crane](evidence/cranes/crane-recovered.json) and
[ballast](evidence/cranes/ballast-soak-final.json) observations precede later
fixture-persistence changes and lack per-run native-binary receipts. The coupled
local log is complete but does not itself bind its executed full source snapshot.
Native hosted qualification is available in
[workflow run 46555571829](https://github.com/techrote/cybersand/actions/runs/46555571829).
Exact artifact paths and identities are recorded in the JSON catalog. The
[development receipt](evidence/integration/development-receipt.json) separately
retains original raw-log hashes and extraction rules. The [hosted receipt](evidence/hosted-components/receipt.json)
identifies the unchanged native qualification JSON, workflow and artifact hashes.
The table below hashes the persisted JSON evidence; raw-log hashes remain in
those receipts.

| Evidence ID | SHA256 |
|---|---|
| `recovery` | `3e50c839890b355525962d07713284f80e4d91daaa58d12709e958018dd45793` |
| `scenarios` | `85e0eac6c7c2153c4095ced389038b3e3976eaf6d47bc4ca46c0fa510d59dc26` |
| `supports` | `888bb23f3a677e549ee2ee2b67775dfdd9500dbaaf2ad67afb646033079595d9` |
| `binding` | `1399ff6db1ab50203e6494256b8ded6479ade04bfd6077c9b3ddab9b230946d5` |
| `cranes` | `15751debc3e89691b72918cd0d27290c4103d9f9cc94a573fd7ae8be6ad5f90c` |
| `ballast` | `53bc813c0fb349cc7ff283c5afc2dc821e0862c646cd8d32aebfb12e4b01a3f7` |
| `soak` | `e9f9a08168ba60b425b62a00d8dca388d8d5f194397843dc7823a77de8a51604` |
| `ui_negative` | `878b520361324a65c89d4562306daa1df5c090993b43b39aa7564da9ec207f8d` |
| `ui_positive` | `5e91ca322282db0b8d0fdb2757dc88e380991968444f53448708f8a1d459b070` |
| `blade_probe` | `d170d19341855c225a6078b17eba6a983f5793afbf1b18de8e1e41da54bfdcf3` |
| `blade_probe_raised` | `9f13676933652053ad4344cdb54bea8b6ba561114524570c7f692472ab9f4526` |
| `native_o2` | `a18e7778544296e630e5964eb756d82cb907820bd8d4e785d3ef1295eda0bbf4` |
| `native_sanitize` | `57bd92eff9b51f446d014ddb2b8f1da021656d66f4c7c9bc5041c5e946199d5c` |

The earlier interrupted recovery attempts remain failures and contribute no
successful counts. Every recommendation keeps its positive and negative
predicate: a successful research suite can contain a rejected mechanism.

