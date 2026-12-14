---
title: CI consolidation measured qualification
status: Current
document-kind: evidence
scope: Source-bound baseline, actual hosted infrastructure qualification and limited comparative measurements for CI consolidation 001
canonical-for: []
last-reviewed: 2026-12-13
related-documents: [README.md, C-workflow-inventory.md, regression-planning.md, ../ci-execution-and-performance.md]
---

# CI consolidation measured qualification

**Draft / HOLD.** The initial measured implementation is
`82bfc9d64d3e001279e6636bce24a844b14c2507`, tree
`e16e40f075acd3acf88734408bd4481a83b644e9`, on
[PR #1009](https://github.com/techrote/cybersand/pull/1009).
The bounded [hosted campaign 49071838808](https://github.com/techrote/cybersand/actions/runs/49071838808)
passed all five jobs on 13 December 2026. The final code source is
`4aafffd8731956f86f09b82b702714821faf2340`, tree
`f4d19bdb94673fb6427b7fc2fda15c519c2a7fba`; its bounded
[transport campaign 49079555275](https://github.com/techrote/cybersand/actions/runs/49079555275)
passed all three executed jobs. Application and transport results remain bound
to their respective tested sources. All times in this report are UTC.

The complete plan preserves **4,170 original case contracts** while reducing
regression producers from **262 to 133**. Actual measurements demonstrate a
**68.2% elapsed reduction in the matched nine-artifact transfer experiment**.
The Windows scheduling pair observed a **19.7% shorter probe**, with the limits
below. Linux application execution passed, but different CPU models prevent a
matched Linux performance claim. A new complete 4,170-case campaign was not
dispatched for this infrastructure increment.

## Baseline and measurement method

The baseline is the actual merged #976 source and two completed Godot Actions
campaigns, including every job/artifact API page. This is the cost of those
Godot workflows, not the combined cost of every workflow used for admission.

| Observation | Published 49055298608 | Frozen 49049202788 |
|---|---:|---:|
| Run created to last update | 104.45 min | 129.00 min |
| First actual job start to last completion | 44.57 min | 126.42 min |
| Aggregate runner execution | 1,030.93 min | 1,055.55 min |
| Linux runner execution | 437.80 min | 454.72 min |
| Windows runner execution | 593.13 min | 600.83 min |
| Listed / executed jobs | 271 / 269 | 271 / 269 |
| Regression producers | 132 Linux + 130 Windows | 132 Linux + 130 Windows |
| Peak observed active jobs | 39 | 17 |
| Stored artifact archives | 271 | 274 |
| Stored archive bytes | 702,184,502 | 790,764,424 |

Sources: [published campaign](https://github.com/techrote/cybersand/actions/runs/49055298608),
[frozen campaign](https://github.com/techrote/cybersand/actions/runs/49049202788),
and the retained [machine baseline](evidence/baseline-summary.json).
The completed post-merge run separately consumed **1,041.97 runner-minutes**
(443.15 Linux and 598.82 Windows), took 69.75 minutes created-to-updated,
and retained 272 artifacts totaling 795,224,056 bytes. Its peak was 35 active
jobs. This third observation uses all final job/artifact API pages; it does not
replace or rewrite the earlier incomplete snapshot.
Runner consumption sums actual job intervals, without applying billing price
multipliers. Stored archive bytes do not measure repeated downloads, Git traffic,
HTTP overhead or peak runner disk use. The two campaigns had different observed
concurrency and are not a matched speed comparison.

The published run waited **59.87 minutes before its first job started**. Regression
checkout alone consumed **211.38 runner-minutes**: 5,905 seconds on Linux and
6,778 seconds on Windows, with platform medians of 39 and 47 seconds. Engine
download medians were about two seconds, so engine caching was a lower immediate
priority than checkout/setup amortization.

The two failed published producers executed no case. Their five-minute checkout
failures caused three downstream aggregate failures. The five unsuccessful jobs
consumed 750 seconds, or 12.5 runner-minutes. The first failed job completed about
32.6 minutes after the first job started; case-level actionable-failure latency
is not inferred from those job timestamps. Complete native rebuild counts and
engine process launches across all historical qualification routes were not
reconstructed from metadata alone. The cited Godot workflow had one Linux runtime
build and one Windows cross-build, both on Linux runners.

The [current-main snapshot](evidence/baseline-and-adverse-index.json) at
05:15:07–05:15:34 also records Windows shard 55 failing the same all-branch/all-tag
checkout after 300 seconds in [run 49066336252](https://github.com/techrote/cybersand/actions/runs/49066336252).
That campaign remained incomplete at capture and was not cancelled, restarted
or modified by this mission. Its partial counts are not presented as a final
performance baseline or as proof that intermittent Gallery behavior is resolved.

A later read-only observation confirms that the campaign finished unsuccessfully
at 05:32:58: **265 successful, two skipped and four failed jobs**. All 132 Linux
regression producers passed; 129 of 130 Windows producers passed. Windows shard
55's checkout failure prevented Windows aggregation. Independently, the Linux
collector rejected an oversized artifact member after producer execution, so this
resource problem is active on admitted main. Original results remain failed and
the final observation is retained separately from the earlier incomplete snapshot.

## Full-plan preservation and projected saving

The hosted control job compared its newly discovered plan with the immutable
published plan artifact `16653606374`. The historical API head
`5e974afa9631dfd48d84cf657226230af219c56d` is distinct from the actual tested PR
merge checkout `2098e050f3222287516aea546788e7e70efbaed4`. That checkout's tree is
the admitted main tree `d439bdd8d2e380bc6ef3feed17f3b437e688e8d8`.

| Platform | Original cases | Original producers | Candidate producers | Original critical estimate | Candidate critical estimate |
|---|---:|---:|---:|---:|---:|
| Linux | 2,103 | 132 | 67 | 1,140.75 s | 1,125 s |
| Windows | 2,067 | 130 | 66 | 1,128.75 s | 1,125 s |

The 129 fewer producers represent a **49.24% reduction in planned producer
jobs**, not a 49.24% campaign speedup. The case capacity increases from 16 to 32;
longest indivisible fixtures receive reserved capacity. Each case retains its
separate engine process, private profile, command, watchdog, display requirement,
independent readback and terminal predicate. Dependency groups remain intact.
Failure recovery can now encompass up to 32 assigned cases per producer; that
coarser producer granularity is an explicit tradeoff for less repeated setup.

Applying only the original platform checkout medians to the removed producer
counts gives **92.38 runner-minutes of projected checkout avoidance**:
`(65 × 39 + 64 × 47) / 60`. Applying preparation-phase medians instead gives
109.57 minutes; this includes checkout and must not be added to it. These models
hold per-producer costs constant. They do not include newly measured history-proof
overhead, changes in runner availability, transport variation or the remaining
long-fixture critical path. No complete-campaign wall-time saving is claimed.

The [case mapping](regression-coverage-preservation.json) retains all 4,170
individual identity mappings, bound to the successful hosted source. It is
formatted with one complete mapping per line; its JSON values are identical to
the original hosted mapping. [Independent source review](evidence/coverage-source-review.json)
also proves unchanged Git objects for the complete `godot`, `native`, `materials`
and `third_party` trees, original execution policy and complete platform reducers.
This combines source preservation with actual targeted execution; it does not
claim that source inspection executed the remaining original cases.

## Actual matched application probes

Both capacities executed the same explicit 32 original, independently isolatable
cases on actual Linux and Windows. The workloads cover actor/session, cells and
materials, native mechanics/presentation/modules and world generation. Every
case kept its original substantive contract. Capacity 16 used two groups in one
job; capacity 32 used one. This directly observes import/group amortization,
not two complete hosted checkouts versus one.

Seconds:

| Measurement | Linux 16 | Linux 32 | Windows 16 | Windows 32 |
|---|---:|---:|---:|---:|
| Passed cases | 32 | 32 | 32 | 32 |
| Fresh imports | 2 | 1 | 2 | 1 |
| Import process time | 17.250 | 9.655 | 27.469 | 15.563 |
| Case process time | 90.696 | 112.520 | 132.207 | 108.926 |
| Other probe time | 4.278 | 4.415 | 19.746 | 19.621 |
| Probe elapsed | 112.224 | 126.590 | 179.422 | 144.110 |
| Complete job elapsed | 177 | 163 | 227 | 190 |
| Case + import + version launches | 35 | 34 | 35 | 34 |

**Windows:** the pair matches every recorded hardware-cohort field. The observed
probe reduction is 35.312 seconds, or **19.681%**. Of this, 11.906 seconds is less
import time, 23.281 seconds is less case time, and 0.125 seconds is other time.
Every case was faster in the 32-capacity arm. The case-time difference cannot be
assigned solely to capacity: these were separate physical runners and one paired
observation, with execution order, cache state and ordinary variation still
possible contributors. The supported claim is the observed result and successful
elimination of one fresh import/engine launch for the identical workload.

**Linux:** capacity 16 used AMD EPYC 9V74; capacity 32 used AMD EPYC 7763. The strict
comparator retained both measurements and rejected a matched speedup/regression
claim. Twenty-nine case times increased and three were equal at recorded precision.
The larger arm's complete job nevertheless finished 14 seconds sooner because
checkout was 41→25 seconds and history/runtime hydration was 14→6 seconds, with
smaller acquisition/artifact/gap differences. Those setup operations were identical
between arms; their variation is not credited to the capacity change.

All 128 case instances passed. Source/runtime inputs were unchanged during each
execution, and each original log, command, result and case assignment passed the
terminal reader. The measured campaign consumed **908 runner-seconds / 15.13
runner-minutes** over five jobs, with a peak of four concurrent jobs and 6.70
minutes created-to-updated elapsed time. These scoped costs are not compared as
a percentage saving against the complete 4,170-case campaign.

## Actual artifact-transfer experiment

The same nine immutable provider artifacts were acquired in worker order
**1, 4, 4, 1**. Every round independently rechecked artifact IDs, original run/API
head, provider SHA-256, archive byte count, ZIP integrity and safe extraction.
All four receipt arrays are exactly equal. Each round transferred 4,550,801
archive bytes and extracted 84,579,637 bytes. The order reduces simple first-round
warmup bias; two observations per mode do not establish a universal speedup.

| Round | Workers | Elapsed |
|---|---:|---:|
| A1 | 1 | 10.443796 s |
| B1 | 4 | 3.280875 s |
| B2 | 4 | 3.273498 s |
| A2 | 1 | 10.171495 s |
| Serial mean | 1 | 10.3076455 s |
| Parallel mean | 4 | 3.2771865 s |

The observed reduction is **7.030459 seconds / 68.2%**, with a serial-to-parallel
ratio of **3.145×**. The shared absolute acquisition deadline, original predicates,
deterministic receipt ordering and atomic whole-set publication remain intact.
The original published reducers failed before shard download, so their skipped
steps cannot supply a measured historical serial-download baseline.

The final implementation also repeated this same immutable selection while the
log-transport controls were renewed. Every completed transfer observation is
retained, including observations in workflows that subsequently failed a different
Windows step:

| Run | Serial mean | Four-reader mean | Elapsed reduction |
|---|---:|---:|---:|
| 49071838808 | 10.308 s | 3.277 s | 68.2% |
| 49076808788 | 4.537 s | 1.604 s | 64.6% |
| 49077654838 | 4.657 s | 1.493 s | 67.9% |
| 49078685551 | 13.598 s | 5.169 s | 62.0% |
| 49079555275 | 10.480 s | 3.452 s | 67.1% |

These are five within-run comparisons across evolving infrastructure checkpoints,
not twenty samples from one frozen implementation or a full-suite saving. The
last row is source `4aafffd8731956f86f09b82b702714821faf2340`. Its absolute saving
is 7.028 seconds for these nine artifacts. All five experiments have the same
selection digest and exact four-round receipt equality. Network and host effects
change absolute timings, so this report retains the whole observed range.

Separately, the unused `native-candidate-linux` upload was retired. Both original
uploads consumed the same unchanged `build/linux-runtime/` directory, each storing
23,827,277 bytes; the duplicate step took four seconds. Active consumers use the
retained canonical `linux-runtime` artifact. One upload and its stored payload are
removed prospectively; historical artifacts and canonical custody remain intact.

## Lossless transport for the confirmed oversized logs

The completed main campaign's Linux collector failed on two actual ObjectShard
logs, not on the largest compressed archive. The retained central-directory
investigation distinguishes the culprit raw logs from the innocent rendering
artifact, whose largest member was only about 3.66 MB.

| Original producer | Provider artifact | Original log bytes | Complete expanded artifact bytes |
|---|---:|---:|---:|
| Linux shard 68, original motion | 16657536108 | 619,221,862 | 626,460,800 |
| Linux shard 69, original native | 16657298724 | 720,699,647 | 731,347,166 |

Both original producers succeeded naturally on admitted source
`521cf16d94e16e49811fd4707556b96fcc642c36`; the overall campaign remains failed.
The transport probe authenticates provider IDs, original run and source, producer
jobs, archive SHA-256 and byte counts, original case receipts and original log
seals before using those bytes. It first demonstrates the canonical extractor's
refusal of the original unsegmented oversized member. A narrowly pinned research importer then permits only
the two known raw members, within the unchanged one-GiB total limit, to prepare
the replay. That importer is not an admission route for arbitrary archives.

The production implementation splits only oversized visible `.log` files into
64-MiB parts. A strict manifest seals their names, order, lengths and SHA-256
values plus the complete original log digest. The collector streams these parts
back into their exact original logical files and the unchanged qualification
reducers inspect the reconstructed logs. Original logs and failed receipts are
left intact. Ordinary archives continue through the same canonical downloader.

The **256-MiB compressed-archive and physical-member limits** and the
**one-GiB physical-expanded and logical-reconstructed limits** remain enforced.
Packaging has 110 seconds inside a two-minute step. Its time is reserved from
the existing artifact phase: two minutes of packaging plus three minutes of
Windows upload or eight minutes of Linux upload, preserving the original
five-/ten-minute combined budgets. These are orchestration limits; no original
case watchdog, completion predicate or product deadline was extended.

The Windows renewal exposed two independent issues that are retained as failures.
A real Python 3.12 Windows observation showed that `Path.lstat()` and `os.fstat()`
reported different meanings for `ctime` on the same stable file. The implementation
now keeps complete separate six-field path and handle snapshots and compares each
against the same API later. Regular-file and device/inode binding still connect
the two views. No timestamp field was discarded, rounded or given extra tolerance.
The associated diagnostic attempt also lacked the Windows long-path setup and
failed checkout; its always-run observation is retained as diagnostic evidence,
not as a successful checked-out qualification.

The next Windows adverse control revealed that its replacement hook could miss
an unresolved temporary path after production canonicalized the root. A local
`source/../source` reproduction performed no replacement and reproduced the old
failure. The test correction binds the hook to the canonical path, then requires
proof that replacement occurred and changed file identity before demanding the
unchanged rejection. Production code was unchanged by that test correction.
The exact historical Windows alias cannot be inferred from a log that did not
record the hook paths. The successful renewal does explicitly show Windows
`RUNNER~1` temporary paths canonicalized to `runneradmin`: the old raw-path
comparison is false in both variants, actual replacement occurs, and the original
identity-change refusal is raised. All 24 chunk controls and nine original-receipt
replay controls passed on the genuine Windows host.

The final replay ran on Ubuntu 24.04 with Python 3.12.16 and Windows Server 2022
with Python 3.12.10. Each platform restored every original file and both complete
log SHA-256 values exactly:

| Platform / original log | Package | Build transport ZIP | Restore | Artifact replay total |
|---|---:|---:|---:|---:|
| Linux / motion | 1.124 s | 5.322 s | 1.768 s | 10.585 s |
| Linux / native | 1.293 s | 6.976 s | 2.048 s | 12.845 s |
| Windows / motion | 1.125 s | 6.000 s | 1.640 s | 11.719 s |
| Windows / native | 1.250 s | 7.719 s | 1.969 s | 14.140 s |

Including common provider/run authentication, the two-artifact probes took
**27.147 seconds on Linux and 32.234 seconds on Windows**. These are transport
measurements, not a Linux-versus-Windows performance comparison. The lossless
ZIPs contain 26,529,495 and 40,824,605 bytes: slightly larger than the original
archives because of independent part compression and manifest metadata.
This fixes the confirmed collection failure while preserving evidence; it does
not claim byte reduction. Direct reconstruction avoids retaining a second
expanded tree of extracted part files. Peak process/disk use was not measured.

The entire final bounded run used **278 runner-seconds / 4.63 runner-minutes**
and 228 seconds / 3.80 minutes created-to-updated. All three executed jobs passed;
the three jobs belonging to other explicitly selected modes were skipped and
are not qualification passes. The shared controls ran 515 methods: **514 passed
and one existing Windows-only observation was inapplicable on Linux**. Complete
4,170-case contract preservation and the final matched transfer experiment also
passed.

The final source-bound platform measurements and raw receipts are recorded in
[the transport evidence summary](evidence/log-transport-qualification.json).
These replays exercise the real original log sizes on genuine hosted platforms;
they do not re-execute the historical ObjectShard cases or qualify Windows case
results using Linux receipts. A future 133-producer campaign still needs to
confirm all of its resulting artifact totals, although the two known large cases
remain assigned to separate producers on both platforms.

## Qualification, adverse evidence and reproducibility

At source `82bfc9d64d3e001279e6636bce24a844b14c2507`, the initial successful
hosted control job ran **482 test methods: 481 passed and one
existing Windows-only process-observation method was platform-inapplicable on
Linux**. It also passed provider and scheduling audits and the complete 4,170-case
contract comparison. The real Windows application probes are separate evidence;
the Linux unit results do not impersonate Windows process execution.

That same initial source also passed the full
[Documentation and provenance workflow 49071842892](https://github.com/techrote/cybersand/actions/runs/49071842892),
including current-document validation, pinned Actions syntax, scheduling and
scope controls, native material compatibility, retrieval checks and original
build/process contracts. Its job ran for **32m14s**. The material-catalogue step
ran from 05:31:27 to 06:01:07, **29m40s**. The source-scope advisory, synthetic
custody-control and Art collaborative workflows also passed. Draft policy skipped
the comprehensive Native, Godot and Palette workflows; those skips are not passes.

The controls reject missing/duplicated cases, wrong source/runtime identities,
changed commands/deadlines/display requirements, incompatible runtime reuse,
missing/corrupt artifacts and logs, failed/unnatural/skipped receipts, incorrect
platform substitutions, unjustified scope reductions, incomplete/replaced/grafted
history and live descendants. The real Linux CPU mismatch additionally demonstrates
that the performance comparator withholds an unsupported ratio.

The four initial application-probe history proofs identify the same complete,
nonshallow graph:
**5,266 commits and 672 merge commits**. Independent review rehashed all five
provider ZIPs and all 194 extracted files. It independently reconstructed all
**299 compiled/build and 52 definition input SHA-256 entries** from admitted and
qualified Git objects, including the ordered definition hash, and matched them
to all four authenticated hosted runtime-reuse records. Original native/backend
producers, manifests, LFS pointers, ABI and licensed dependency custody are retained.
This renews installed runtime verification for the scoped probe; it does not
renew the original package mapped-module witness.
The final independent source review reconstructed the same 299 compiled/build
and 52 definition inputs from all three Git sources: admitted main, initial
application-qualified source and final transport-qualified source. It also
regenerated the final complete plan in a clean isolated checkout and recomputed
the hosted preservation mapping independently. All platform contracts and
assignments remain identical; only source/run telemetry changes. These reviews
are retained in the final evidence archive.

The original mission failures remain explicit. The first local LFS adverse control caught
a descendant-retirement race; the correction waits for actual terminal process
states within the original cleanup deadline. Its original assertion remains.
The first hosted [run 49071436864](https://github.com/techrote/cybersand/actions/runs/49071436864)
passed the preceding 18 suites, then failed because a shallow controls checkout
lacked the admitted reference objects. No application case ran. The successor
corrected history acquisition and executed the unchanged comparison requirements.
Neither original failure is relabelled successful. The later transport
renewals likewise retain these separate, source-bound failures:

| Run | Failed job | Retained disposition |
|---|---:|---|
| [49076808788](https://github.com/techrote/cybersand/actions/runs/49076808788) | 150962986182 | Windows cross-API timestamp mismatch; Linux full-size replay passed |
| [49077654838](https://github.com/techrote/cybersand/actions/runs/49077654838) | 150965656995 | Diagnostic checkout long-path failure; always-run metadata observation is diagnosis only |
| [49078685551](https://github.com/techrote/cybersand/actions/runs/49078685551) | 150969046249 | Replacement control could miss its injection; corrected test proves the mutation before checking refusal |

 A successful successor does not
change their conclusions.

The [baseline/adverse archive](evidence/baseline-and-adverse-evidence.tar.gz) and
its [SHA-256 index](evidence/baseline-and-adverse-index.json) retain original API
pages, logs, local controls and the incomplete current-main snapshot. The
[hosted evidence archive](evidence/hosted-qualification.tar.gz) and
[index](evidence/hosted-qualification-index.json) retain original provider ZIPs,
API metadata, measurements and independent reviews. The additional
[transport and final-observation archive](evidence/transport-and-final-evidence.tar.gz)
and [index](evidence/transport-and-final-index.json) preserve the completed
main-campaign observation, each transport renewal, original diagnostic failures
and final independent reviews without duplicating the giant historical log ZIPs.
Reproduce historical timing
reduction with `tools/ci/ci_run_metrics.py --offline` against the retained raw
directories. Reproduce contract comparison and probe-result comparison using
the commands in [the regression guide](regression-planning.md).

## Maintenance disposition and remaining work

The intake inventory covers all 233 workflows and all 2,186 `tools/` paths.
One explicit bounded experiment workflow is added. No entire historical workflow
was deleted without proof that its substantive population is obsolete. The
[retirement register](workflow-retirement-register.json) records the two duplicated
scope implementations and unused duplicate upload; unknown applicability stays
visible. Source selection preserves existing exemptions and adds no new exemption
for product changes. Unknown or incomplete applicability requests broad checks.

The [mission runbook](README.md) defines fast feedback, scoped admission,
comprehensive qualification and explicit scientific/stress campaigns. All original
mandatory populations remain available. Bounded recovery advice selects exact
original populations after witnessed checkout failures; it does not dispatch,
relabel failures or admit arbitrary cross-run composites.

Further opportunities are full-campaign confirmation of the 133-producer plan,
safe native object/build reuse where complete generated inputs match, deduplication
of repeated immutable report data, and separately reviewed dependency-aware
admission policy. General native caching and broad cached qualification were not
introduced. Archive-member limits remain unchanged; the subsequent lossless
log transport addresses the two confirmed oversized raw logs. Other oversized
file types remain explicit failures. Historical Gallery intermittency is not
declared resolved. The documented Megaflora 1,200-second parent versus 1,800-second
growth-operation inconsistency remains a separate explicit contract correction.

A bounded investigation of the slow documentation material step found a concrete
next build increment. Ten original native World tests request **20 fresh builds
and 120 translation-unit compilations**, but their actual staged inputs form only
**nine distinct groups**. All ten reference inputs match; three unchanged
candidate requests also match. Other candidates genuinely change generated
catalogue/effect headers and staged native sources. Suite-local authenticated
reuse could therefore remove 11 fresh builds while retaining all **20 original
native scenario executions**. This is a 55% build-count opportunity, not a measured
speedup. The current extension compiler helper rejects these real World commands:
their `-O0`, warning/include/sanitizer flags and cross-platform process ownership
require an explicit reviewed mode. No flag was removed or native test mocked to
force the existing helper to fit. Full staged-input findings are retained in the
hosted evidence archive. The investigation's original snapshot observed at least
21m49s. The separately retained final workflow result confirms **29m40s** for the
whole material step; neither duration is a compiler-only measurement.

No Water, mechanical, material, rendering, Workbench or other product behavior
was changed. Main remains under the owner's existing admission process. This PR
remains Draft/HOLD for independent admission review.
