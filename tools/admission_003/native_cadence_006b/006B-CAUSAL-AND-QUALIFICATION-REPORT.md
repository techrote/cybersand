# CyberSand 006B — native cadence, owner scheduling and paused-Step authority

**Mission:** ADMISSION-003-NATIVE-CADENCE-RENAISSANCE-006B  
**Date:** 10 December 2026, UTC  
**Disposition:** Experimental donor / Draft / HOLD. Final runtime selection belongs to convergence 007.

## Outcome and selected engineering direction

The mission established a real scheduling contribution to CyberSand's observed native cadence loss and implemented a narrowly scoped, reversible correction. The existing Windows high-resolution timer was present and working in the recorded application. A reversible experiment on the actual native owner showed that substantial delay occurred after the owner became ready to run. Changing only that owner's relative scheduling priority removed most of the measured ready-to-running tail; restoring its original policy brought the delay back.

Freshly built production binaries then demonstrated improved native timing on actual Windows ANGLE application work. In the one-worker Wall fixture, p95 native-start gaps fell from approximately 59 ms to approximately 17 ms. In one-worker Sand/Water, both candidate runs reached approximately 60 Hz instead of 57.5–57.9 Hz, with the same physical work. This is a production benefit beyond a favorable diagnostic-run duration.

The recommended Windows donor configuration is `CYBERSAND_NATIVE_OWNER_POLICY=owner_plus_one` with `CYBERSAND_NATIVE_CADENCE_MODE=published_poll`. It retains the original timer and 250 µs polling path. The new remaining-deadline wait is available as an independent experiment; its incremental CPU and precision results do not justify a global selection. All new choices remain opt-in in the donor. There is no claim of a universal CPU, frame-time, power or host-independent 60 Hz improvement.

A separate paused-Step investigation identified and corrected an owner-status publication gap. An image-complete Step could be acknowledged while the consumed ticking snapshot still correctly said `paused=false`, before the next ordinary paused status arrived. The optional quiescent successor publishes a separately fenced paused status for the same completed image and native work. It preserves the original ticking packet and old pause ACK. Actual Linux and Windows comparisons reproduce the original inconsistency and eliminate the candidate's false immediate gallery predicates. This is a correctness correction with a measured cost, not an asserted Step-speedup.

Both previously problematic original routes now complete twice with the selected owner-policy donor. Focused Megaflora finishes in 922.679 and 912.272 seconds; explicit domain OFF finishes in 1,064.272 and 1,062.496 seconds while both normal-policy references time out. The separate Step-status follow-up completes focused Megaflora in 918.481 seconds. Every successful execution retains the original 1,200-second watchdog and five captures. All original outcomes, including the two censored references, have independent source, binary, process, original-reader and capture custody.

## Exact source and binary identities

| Role | Commit / tree |
| --- | --- |
| Published B baseline | `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f` / `907bb921f42375afae6b2b909019b5682c7a3ecc` |
| Genuine baseline native source | `5feaf97c9bde0525b360bbb3f25a978d75aaddc6` |
| Retained Rapier source | `ec3755372b78ab6929c86492b8e2a9eeeb3cfe52` |
| Qualified cadence application and compiled native source | `02ee99eb882890301af2946c4566ab8b64e587eb` / `8c3a5229c6ff6a66a7dc719cc52637f182871d10` |
| Separate published Step-quiescence application | `33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1` / `34e51a3c188ea547bb4b67a899bc397b8092d175` |

The genuine targeted producer is [run 48586115226](https://github.com/techrote/cybersand/actions/runs/48586115226). Independent custody authenticates all 157 compiled source/header inputs, all 19 fresh translation-unit compilations and the final link on each platform. It reconstructs the actual compiler commands and validates the producer records against the resulting binary bytes.

| Binary | Actual SHA-256 |
| --- | --- |
| Windows native DLL | `f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad` |
| Linux native SO | `f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314` |
| Retained Windows Rapier | `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` |
| Retained Linux Rapier | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |

The Step follow-up does not claim another native build. Its Windows qualification uses three separate checkouts: the immutable observer, actual application 33617, and sealed producer source 02ee. The unchanged original strict runtime verifier runs against 02ee; a separate proof requires all 157 native inputs and the actual binaries to match in 33617. Application source and compiled source remain distinct in every record. The earlier local executions at `011fd93ae861f56dea075a405c91184202ea966c` and cost observer `8fb73be009113ebe4e40646659a8a6b7466afee3` are retained under their actual identities.

Only the assigned branch, `renaissance/admission-003-native-cadence-006b`, is published. The principal, sibling branches and canonical runtime pointers remain unchanged. The machine-readable handoff separates its exact evidence-assembly source from these actually executed applications; the final delivery receipt identifies the public evidence head and archived source basis.

Later evidence heads also retain readers, reports and two local quiescence-cost Godot observers. Their complete changed-file inventory is separate from the six production files and157 genuine compiled inputs. Those later heads are not relabeled as the Windows application that was tested.

## What caused the observed delay

### The timer path was already high resolution

The original helper uses a thread-local high-resolution waitable timer and the correct relative due-time conversion. The fresh API-path observation, [48559922878](https://github.com/techrote/cybersand/actions/runs/48559922878), recorded 884,537 helper calls, 884,537 successful timer arms and 884,537 successful waits. It observed one successful timer creation and close, with no creation, setup, wait or close failures and no fallback entries.

For sampled 250 µs requests, helper-body duration had a 557.8 µs median, 1,018.2 µs p99 and 102,005.8 µs maximum. The later settled application window sustained only 50.368 Hz despite a mean native call of 0.025344 ms. Approximately 98.687% of the duration of long native-start gaps lay within the outer delay boundary.

These measurements establish a healthy high-resolution path with excessive elapsed time inside it. They do not turn the helper's outer timestamp into a kernel timer-expiration timestamp. The native and Godot maxima in that apparatus were separate clock streams and must not be described as the same call.

The instrumented original exercise completed in 1,051.055 seconds with 1,884 checks and five captures. It was a diagnostic application and had a different damage-Step population from earlier observations. It is not an unmodified-B pass or an equal-work speed comparison.

### Actual ready-thread resumption was recoverable

Actual-application ETW separated Waiting→Ready from Ready→Running. The strongest causal intervention is [48582678820](https://github.com/techrote/cybersand/actions/runs/48582678820): the same authenticated owner thread remained in the same running application while its relative priority was changed from zero to one and then restored. Its retained handle was joined to PID, TID and thread-creation identity. The intervention did not write process priority, affinity or the dynamic-boost setting. Queried process class and the boost-enable setting remained unchanged; actual dynamic-priority outcomes need not have been constant. Timer requests, Main ownership and physical work were unchanged.

| Wall intervention phase | Ready→Running p99 | Ready fraction of elapsed band | Ready intervals at least 50 ms |
| --- | ---: | ---: | ---: |
| Before policy change | 58.3314 ms | 81.62% | 18 |
| Scoped owner +1 | 0.0348 ms | 2.53% | 0 |
| After restoration | 58.4104 ms | 81.05% | 18 |

The no-write reference retained approximately 58 ms ready-to-running p99 across its corresponding phases. Waiting→Ready median remained approximately 0.535 ms. During the active interval, approximately 85.5% of elapsed time remained in whole-owner ETW Waiting occupancy. This is not a per-helper timer interval. Pacing is independently preserved by the unchanged deadlines and work, while the trace confirms substantial waiting remains.

All four actual Wall/SandWater traces were independently replayed, including 16,500 complete scheduler chains. Ambiguous or boundary-crossing chains were excluded by the original guards. The heavy SandWater control did not improve overall completion; its approximately 17 ms native calls and substantial CPU use remained limiting. No native-tick cadence is assigned to an individual ETW band, and scheduled Running time is not relabeled as GetThreadTimes CPU time.

The conclusion is specific: ready-thread resumption is a large, recoverable contributor on the recorded hosted application. The evidence does not establish every historical stall's cause, the exact kernel timer-expiration instant, a unique competing renderer module, or a universal result on other machines.

### Rejected and limited alternatives remain visible

Naive full-remaining waits at normal priority performed badly under controlled contention: approximately 13–14 Hz versus approximately 56–57 Hz for short polling on the retained four-load-worker specimen. Intermediate wait caps were nonmonotonic and were not selected. Merely passing Godot's `Thread.PRIORITY_HIGH` did not invoke a native priority setter in the inspected pinned engine implementation. Timer-resolution changes, process-priority changes, unrestricted spinning and catch-up expansion were not introduced.

Earlier observer/schema failures, a failed compiler-quoting attempt, reference drift and inadequate scope claims are retained with explicit addenda. Corrected readers do not rewrite the original artifacts or relabel their original status.

## Production cadence, CPU and responsiveness

The genuine production companion executed 112 actual processes: 32 Windows headless, 32 Linux headless and 48 Windows ANGLE. Each completed 120 warmup and 600 measured authoritative ticks: 67,200 measured and 13,440 warmup ticks altogether. All 28 same-host ABBA groups pass exact physical-work, source, binary, process-lifetime and applicable policy guards. All 48 Windows owner-plus-one executions have verified coverage of their measured work and verified restoration. The 32 Windows normal executions apply no scope, and the 32 Linux executions report Windows policy inapplicable; neither population receives an applied-scope coverage claim. These deterministic Wall and SandWater Main fixtures are separate from original Mature and focused Megaflora qualification.

Three independent comparisons separate owner preference, remaining-deadline waiting with owner preference held constant, and their combination. The following table is policy-only: the original 250 µs helper runs in every arm. Both observations are shown; percentiles are not pooled.

| Fixture / workers | Reference cadence A1 / A2 | Candidate cadence B1 / B2 | Reference start-gap p95 | Candidate start-gap p95 |
| --- | ---: | ---: | ---: | ---: |
| Wall / 1 | 59.308 / 59.607 Hz | 60.000 / 59.998 Hz | 59.102 / 59.248 ms | 17.081 / 17.093 ms |
| Wall / 4 | 54.484 / 60.017 Hz | 59.998 / 60.000 Hz | 60.663 / 56.100 ms | 17.050 / 17.080 ms |
| SandWater / 1 | 57.516 / 57.874 Hz | 59.997 / 59.998 Hz | 51.959 / 52.875 ms | 17.164 / 17.218 ms |
| SandWater / 4 | 60.000 / 60.000 Hz | 59.692 / 59.998 Hz | 17.139 / 17.113 ms | 17.119 / 17.118 ms |

Wall illustrates why mean cadence alone is insufficient. The reference can approach 60 Hz through existing catch-up while still leaving approximately 59 ms p95 gaps. The candidate reduces its one-worker p95 deadline error from 43.731/44.726 ms to 0.773/0.833 ms. The improvement is more regular delivery of the intended work, not a new simulation rate.

SandWater with one worker provides a repeatable completion benefit in this group. The reference 600-tick windows take 10.421876 and 10.361051 seconds; candidates take 9.998715 and 9.997296 seconds. The reference/candidate mean-duration ratio is 1.039353649, or 3.94% greater fixed-work throughput. Debt resets fall from 7/6 to 0/0. Candidate worst gaps still reach 55.048 ms.

Material adverse results remain. Wall/1 owner cycles rise from 1.253/1.091 billion to 1.822/1.942 billion, and reported owner CPU rises from 500/328 ms to 750/938 ms. Wall/4 candidate frame p95 is 72.728/92.424 ms versus 81.245/72.086 ms in the references. One SandWater/4 candidate has 59.692 Hz cadence, one debt reset and 115.326 ms frame p95; both references are near 60 Hz with approximately 99–100 ms frame p95. Two policy-only shutdown observations reach approximately 47 ms, although retirement and restoration complete.

Headless Windows and Linux comparisons generally remain around their intended 60 Hz. Remaining-deadline waiting reduces some Linux owner CPU measurements and some Windows owner-cycle measurements, while widening some Windows deadline tails. Its incremental benefit is workload dependent. It is retained as an optional mechanism, not selected globally.

CPU time, CPU cycles, ETW scheduled-running intervals and whole-process sampled CPU have different meanings. Some Windows GetThreadTimes deltas are zero despite substantial nonzero cycle counts; that does not demonstrate zero CPU use. Cycle counts are not converted to elapsed time or energy. Whole-process sampling includes startup and retirement. Frame samples include warmup and observation, and are not the exact 600-tick owner-accounting window. No power measurement was made.

The qualified full production outer receipt is `production-02ee-all-independent.json`, SHA-256 `20b9e99fdd34888e4546b073f3d28e45fb929d2c501eee7833063e450117138d`. Full per-process p50/p95/p99/worst values, native computation, backlog, frame metrics, CPU/cycles and shutdown values are retained in the recovery material and production report.

## Original graphical completion and phase interpretation

The primary focused comparison uses actual application/native source 02ee, the same genuine DLL and original fixture, the original polling path, and normal/+1/+1/normal order on one host. Both arms retain the scope observer. All four original executions terminate naturally before the unchanged 1,200-second watchdog, pass their original semantic checks and produce five authenticated captures each.

| Arm | Owner policy | Natural duration | Original checks | Growth elapsed | Growth ticks after pause | Damage Steps |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| A1 | Normal | 1,080.829 s | 1,886 | 725.414500 s | 32,775 | 674 |
| B1 | Scoped +1 | 922.679 s | 1,934 | 568.052379 s | 32,768 | 722 |
| B2 | Scoped +1 | 912.272 s | 1,932 | 567.730152 s | 32,778 | 720 |
| A2 | Normal | 1,072.163 s | 1,934 | 703.868338 s | 32,768 | 722 |

The two candidate completions have 277.321 and 287.728 seconds of margin. This is repeatable original-route completion for this traced donor configuration. It is not an unmodified-B pass or an equal-work whole-fixture speedup: growth overshoot, damage-Step populations and some recovered physical populations differ. The original running window requests 32,768 ticks in every arm, records elapsed time before requesting pause, and reads completed ticks after pause acknowledgement. Their quotient is progress over that original observation window, not an exact start-to-start native-cadence measurement. The substantial growth-window reduction is consistent with the separately established resumption mechanism and exact fixed-work production results, but does not replace those stronger causal controls.

All four primary runs still execute 514 literal zero-work-counter rest Steps. Their acknowledgement observations total 104.384, 105.348, 104.795 and 103.757 seconds in execution order, while their reported native calls total only 20.645, 22.880, 19.508 and 20.734 milliseconds. The cadence correction does not eliminate this separate acknowledgement cost.

The actual application 33617 follow-up, with owner preference and the optional quiescent status enabled, also completes the unchanged focused route naturally in 918.481 seconds. It retains 1,884 checks, no reported failures, five authenticated 1600×900 captures and 281.519 seconds of watchdog margin. Its growth observation records 32,771 ticks over 564.012552 seconds, followed by 257 pre-cut rest Steps, 672 damage-response Steps and 257 post-cut rest Steps. Those 514 rest Steps still total 106.318558 seconds of acknowledgement observations versus 23.3281 milliseconds of reported native work. This single follow-up is qualification of that tested configuration; it provides no matched-host speedup or isolated causal credit for quiescence.

The explicit-domain-OFF comparison retains the same source, native binary, original polling path and balanced policy order in its own original graphical job. Its four outcomes are:

| Arm | Owner policy | Original outcome | Duration | Complete original checks | Watchdog margin |
| --- | --- | --- | ---: | ---: | ---: |
| A1 | Normal | Timeout | 1,200.096 s | Censored | None |
| B1 | Scoped +1 | Natural pass | 1,064.272 s | 1,935 | 135.728 s |
| B2 | Scoped +1 | Natural pass | 1,062.496 s | 1,932 | 137.504 s |
| A2 | Normal | Timeout | 1,200.063 s | Censored | None |

Both candidate arms retain their complete owner entry/finish/restoration proofs and five authenticated captures. Both reference arms retain the original timeout and unfinished-owner-scope refusals, without a complete terminal result. They were normal-priority observations, so their missing finish edges are incomplete normal retirement evidence; they do not demonstrate a failed +1 restoration. Their last retained progress records are in the post-cut rest phase. Those engine-clock rows can include the timeout diagnostic interval and are not treated as exact supervisor-deadline snapshots. No remaining duration or completed physical work is inferred for a censored reference.

The successful domain-OFF arms report 32,780/32,778 growth ticks over 611.826618/613.226175 seconds and 723/720 damage Steps. Their 514 rest Steps still take 133.834203/134.165736 seconds of acknowledgement observations against 28.8261/25.3962 milliseconds of reported native work. Thus this original route gains repeatable candidate completion with useful deadline margin, while its substantial separate acknowledgement cost remains. The fixture's adaptive work and censored references prevent an equal-work whole-route speedup ratio.

The primary workflow remains failed because it faithfully retains both reference timeouts. Its two original graphical populations contain six natural completions and two censored references; all four owner-policy candidate observations complete. Neither an unmodified-B pass nor a universal graphical admission is inferred. The final domain-OFF outer receipt is SHA-256 `5e9201a53185110bacac1891b7c011a0b29f925378ef6f64f6dbf91b146ef606`; it verifies all 55 original ZIP members and preserves the original scope/terminal refusals. Its separate controls reject 54 adverse mutations, accept three actual positives, and retain four exact original refusal observations. The final focused-policy and separate Step-application outer receipts are respectively `a74c67a8c73454e757f8e1a91db8291bf5dcaeaa17225800e1aad4e9fa837abb` and `2018b96c435f14935e3ee98ab860e9eca4adb29c5b14ea4b050893ed545462aa`.

Original graphical CPU accounting also retains its separate scopes. In focused A1/A2, complete-owner CPU is 174.422/186.563 seconds, versus 213.766/200.672 seconds in B1/B2. The broader supervised process-tree CPU is 3,911.344/3,875.813 seconds versus 3,296.375/3,283.109 seconds. Increased owner CPU and reduced whole-run process CPU can therefore coexist. Neither window is a per-phase energy measurement, and the adaptive work prevents a fixed-work CPU claim for these complete graphical routes.

## Paused-Step authority and the rendering boundary

Continuous-running cadence and paused-Step acknowledgement are distinct paths. The earlier original-Mature record contains 514 zero-native-work rest Steps whose acknowledgement observations total approximately 104.043 seconds while reported native computation totals approximately 15.546 milliseconds. That arithmetic does not establish that the continuous-running timer is responsible for those acknowledgements.

The dedicated primary Step policy campaign [48589240923](https://github.com/techrote/cybersand/actions/runs/48589240923) completed eight actual Windows headless/ANGLE processes and 1,024 Steps with equal work/image identity. Its original collectors retain a Boolean-schema refusal: the supervisor's successful `diagnostic_error=false` was incorrectly expected to be null. A narrowly pinned addendum, with 71 adverse rejections and independent outer custody, replays the actual successful processes. The collector statuses and original bytes remain unchanged.

For material-changing ANGLE Water Steps, mean native execution is approximately 6.5–6.9 ms, and completion→handoff approximately 1.1–1.6 ms. The existing Main `upload_texture_patches` call boundary averages 121.90–138.35 ms, with p95 approximately 149–159 ms. Uploads are joined to the completed generation, tick, revision and render serial before acknowledgement. This places a substantial cost inside the protected rendering call boundary; it is not a measurement of GPU-only execution. The broad UI acknowledgement brackets are upper/lower observations, not precise ACK instants. This is a concrete handoff to 006C, whose render resources and composition remain untouched.

Separately, 006C reported immediate gallery-state failures. Parent and specialist source review found nine relevant functions byte-identical between B and the cadence candidate. A healthy ticking completion packet deliberately remains `paused=false`. The image-complete owner claim can clear Step pending before the next ordinary paused status is published. This explains the 324 ticketed sibling observations; 11 unticketed observations remain separately unresolved. The incompletely observed original graphical failure is not claimed to have a fully authenticated identical cause.

The new `CYBERSAND_NATIVE_STEP_QUIESCENCE=1` path runs after the final native health/render-copy/completion decisions under the existing mailbox mutex. It checks the current completion proof, running/paused owner state, control token, generation, authoring/settings/paint identities, input queues, leases, replacement/reset state and current paint-error policy. It creates a distinct status snapshot with a new publication serial, the same completed image/native work and unchanged pause ACK. It retires the predecessor completion ticket and records the successor proof. It executes no native tick, command, physical publication or render exchange. Any failed fence preserves the original ticking completion path.

Two Linux ABBA cohorts contain 1,024 real Steps. The initial references show 109/115 false immediate gallery predicates per 128 Steps; both candidates show zero. Five candidate observations in that cohort had coalesced to ordinary paused status rather than directly witnessing the distinct successor. The separate cost cohort records all 256 candidate owner-side successor creations, while Main directly observes 248 and coalesces eight. These distinctions are preserved.

Windows follow-up [48596112930](https://github.com/techrote/cybersand/actions/runs/48596112930) uses actual application 33617 and the genuine 02ee DLL. Its headless and ANGLE ABBA observations total 1,024 real Steps with the same physical/image work across their respective arms. This quiescence probe requests a 1 Hz render cadence; the earlier primary Step policy campaign requests 60 Hz. Their latency populations are separate. Headless reference false-gallery counts are 125/124 per 128 Steps; candidates are 0/0. ANGLE references have 2/1 false predicates; candidates 0/0. ANGLE candidates directly expose 22/33 successors, with 106/95 ordinary-status coalescences. A direct successor observation is not fabricated for those coalesced cases.

The correction has costs. The separate Linux helper observer measures enabled median elapsed time of 0.530–0.742 ms, versus approximately 0.002 ms for the disabled branch, and a 12.536 ms mutex-held elapsed outlier. Owner CPU rises in that cost-observed cohort. Windows ANGLE falling-Water owner CPU is 1281.250/1265.625 ms OFF versus 1515.625/1531.250 ms ON, a 19.63% increase across those pairs. This is the original phase hash-boundary accounting window, wider than request-to-ACK, with unknown effective Windows counter resolution. It is not a precise energy measurement. Windows additionally retains a 75.746 ms partial predecessor-handoff→successor-stamp observation. That partial interval includes observer/trace/clone work, omits mutex release, and is not relabeled as complete clone cost. Elapsed outliers can include preemption; no kernel cause is invented.

## Correctness, scientific applicability and participation

Fresh cadence-candidate qualification executed the original affected population of 18 cases in two wait configurations on Windows and Linux: 72 original case executions. All pass independently reconstructed source, binary, command, unchanged-watchdog and complete-result guards. Forty-eight imports/added preflight processes are separate. The original 705-case registry is authenticated; this mission does not claim to have rerun all 705 cases or launched another complete campaign.

The affected originals retain Workbench Wave's 1,274 assertions and 35 native ticks, completed-image Step's 33 checks, paused-Step intent/adoption/completion admission, material publication, render acknowledgement, lifecycle, mechanical lease/coupling and liquid cases. The new Windows GDS follow-up also executes all 18 original cases under their literal descriptors and semantic readers, plus the separate 600-check owner-protocol probe. The seven local GDS original-body tests used a bounded local supervisor and are reported separately, without pretending that its 300-second limits were the original Windows case ceilings.

The final native owner-policy header passes 11,442 checks across portable and Win32 API-source harnesses built normally, with ASan/UBSan, and with TSan. This includes actual concurrent scope populations 1–32, retained-handle identity, apply/restore/close refusals, foreign finish, reuse and lifecycle controls. The actual final production deadline helper has a separate 687-check qualification: portable 124 plus Win32-source-stub 105 checks in each of normal, ASan/UBSan and TSan builds. A fresh applicability join rehashes all six retained binaries and logs and verifies the production header, retained polling helper, tests and shim are byte-identical at their executed source and 02ee/33617. It does not substitute earlier prototype-header tests or claim a new execution. Existing unchanged pool evidence is retained separately. These are native component/synchronization qualifications, not a claim of Windows kernel behavior from an API stub or a sanitizer-instrumented full Godot/Rapier application. The ASan runs use `detect_leaks=0`; LeakSanitizer acceptance is not claimed.

The original mathematical and physical inputs remain unchanged: 117 native core files and 85 direct scientific inputs are freshly joined to the retained original results. Historical B/Q process records are replayed under their original identities; they are not relabeled as new 33617 executions. The original failures and goldens remain intact. The authorized interpretation remains exactly the twelve-plus-four historical spill terminal pins, 24 dated default-OFF policy equalities and 72 dated checkpoint physical-hash equalities, with the catalogue-bound 32-byte liquid-policy identity explanation. The four historical observed-participation differences remain explicit.

The fresh actual World sweep [48590716573](https://github.com/techrote/cybersand/actions/runs/48590716573) covers requested capacities 1–32, with 64 real Windows processes and 32 within-width pairs. It executes 11,520 measured and 7,680 warmup ticks. Physical-state/native-work identity matches in every pair. Configured capacity is distinguished from the number of workers that actually claim tasks.

Seven new width pairs contain ten observed-participation counter inequalities:

| Requested width | Reference workers observed / maximum participants | Candidate workers observed / maximum participants |
| --- | ---: | ---: |
| 8 | 4 / 6 | 5 / 5 |
| 10 | 4 / 5 | 4 / 6 |
| 12 | 4 / 6 | 3 / 5 |
| 13 | 5 / 5 | 4 / 5 |
| 21 | 4 / 6 | 5 / 5 |
| 26 | 4 / 5 | 5 / 5 |
| 32 | 4 / 5 | 4 / 4 |

Accordingly, `all_protected_fields_equal=false`. These observations are not normalized, covered by the older four differences, or granted a new scientific exception. The sweep is a correctness pair design, not a balanced ABBA performance experiment; no cross-width equality is asserted. The final independent population receipt SHA-256 is `08375465c7b2cc431a61ba082d77eadb3dc4e20a9a93a4749ad816d540c139f6`.

## Integration boundary and unresolved conditions

Production changes are confined to the native deadline/owner-policy bindings, their registration, and the simulation worker's scheduling/lifetime/status path. Original Main rendering, shaders, texture resources, UI controls, persistent 8-byte Cell, native physical kernels, 32,768 rectangle cap, Water solvers and their accessible settings retain their original source contracts. The 60 Hz interval and original three-interval debt reset remain unchanged. No extra physical ticks, skipped work or synthetic time advance is used to report better cadence.

006A owns shader execution/startup and 006C owns render-resource reuse, texture updates, composition and presentation. This donor supplies the measured upload-call boundary and the separately qualified paused-status correction without editing those protected interfaces. Convergence must review the worker merge, preserve all source/result joins, choose and qualify its actual runtime, and adjudicate remaining conditions.

Those conditions include the seven new participation inequalities; the sibling's eleven unticketed observations; workload-specific CPU/frame/retirement regressions; the optional quiescence clone/lock cost; absence of a direct kernel timer-expiration measurement; and physical owner-platform evaluation. Hosted Windows ANGLE uses software rendering in the captured environment. It is not an actual TITAN RTX acceptance result, and CPU-saturated workloads do not acquire a universal 60 Hz guarantee.

The final archive retains original observations, actual sources, genuine binaries, strict readers, rejected approaches, adverse controls, numerical traces and independent receipts. Recovery uses an explicit published-B history prerequisite and a verified incremental source bundle; a complete offline clone of the repository's large historical documentation is not implied. The delivery receipt supplies final archive and verification hashes without creating circular self-hashes inside the archive.
