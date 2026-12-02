---
title: RR002 measured ordinary application findings
status: Current
document-kind: reference
scope: Fresh accepted-runtime Workbench throughput, scheduling controls, observer checks and public terrain lifecycle
canonical-for: [rr002-application-findings]
last-reviewed: 2026-11-30
related-documents: [application-protocol.md, workload-atlas.md, methodology.md, computational/cross-review.md, longitudinal-protocol.md]
---

# Ordinary application findings

## Main result

The accepted backend can complete the observed ordinary Workbench fixtures, but isolated Rapier step time does not explain whole-application throughput. In this shared Linux executor, the 24-body, 22-joint mixed workshop commonly advanced about 29–30 physical steps per second while an inclusive Rapier step took about half a millisecond and a native tick about 11–14 milliseconds at two requested native workers. Raising the Godot physics-callback cadence, while retaining the actual 1/60-second manual mechanical step, raised observed completion to about 33–37 steps/s. The retained 600-step mechanical trajectories and coupling actions were unchanged across those cadence runs.

This identifies a scheduling contribution in this environment. It does not prove that every unaccounted millisecond is idle, justify a production callback change, or establish owner-machine capacity. The hosted Windows and Linux controls had different hardware and completed most of the same simpler scenes at approximately 60 steps/s.

The evidence archive retains all configurations, source/runtime hashes, exact copied observer and runner, original output and failures. [Independent auditing](evidence/application-local-01/pacing-terrain-audit-01.json) checks the pacing/worker and corrected terrain experiments; the [callback audit](evidence/application-local-01/callback-cadence-audit-01.json) checks its six runs.

## Experimental controls

All runs in this record use accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`, stock Godot 4.7 and the unchanged accepted Linux or Windows Rapier/native binary hashes in [source-identities.json](source-identities.json). Research apparatus revisions are identified per process. They do not silently relabel a diagnostic rebuild as the accepted runtime.

The mixed workshop has six authored actors, 24 actual mechanical bodies, 24 actor shapes, 22 joints and 52 installed terrain shapes. The pacing and cadence campaigns each use a fresh process per case, 180 warm-up steps and 600 measured completed physical steps. The native-worker request is two except for the explicit worker sweep. Measurements are headless. The local executor reports an AMD EPYC 7763 and nine available logical CPUs; physical-core allocation, competing external workloads and owner-equivalent graphics are not established.

The observer is attached to the ordinary Main/Workbench execution. It does not call the physics step itself. Public Apply, Play, Pause and Step actions and direct immutable native snapshots establish completion. Every detailed response is associated with the observed native snapshot serial and body-owner epoch. Reported sample age is an ordinal property of that transaction; age zero does not establish zero wall-clock latency.

## Fresh hosted reference

The [first hosted campaign](https://github.com/techrote/cybersand/actions/runs/46444085870) produced five Linux fixtures and three Windows portable-launcher fixtures. Each has 180 warm-up and 300 measured steps. The Windows host reported Server 2022, an AMD EPYC 9V45 virtual processor with two cores/four logical processors and Hyper-V video. The Linux host exposed four logical CPUs. The [hosted audit](evidence/application-hosted-01-audit.json) verifies the retained eight run records.

| Host and fixture | Bodies / joints | Completed physical steps/s | Native tick median ms | Inclusive Rapier step median ms |
| --- | ---: | ---: | ---: | ---: |
| Linux, resting 16 barrels | 16 / 0 | 60.0018 | 2.6452 | 0.0450 |
| Linux, articulated runner | 6 / 5 | 60.0042 | 1.7458 | 0.0970 |
| Linux, four Water barrels | 4 / 0 | 60.0014 | 5.2234 | 0.0695 |
| Linux, mixed workshop | 24 / 22 | 58.8261 | 9.1580 | 0.1480 |
| Windows, articulated runner | 6 / 5 | 60.0015 | 0.8608 | 0.0950 |
| Windows, four Water barrels | 4 / 0 | 60.0028 | 3.2272 | 0.0540 |
| Windows, mixed workshop | 24 / 22 | 60.0028 | 5.3991 | 0.1420 |

The empty Linux fixture has no physical owner: it completed 300 native ticks in 5.000064 seconds with a 0.00682 ms native median. Assigning it a physical body rate or a solver cost would be incorrect.

These are single-process hosted reference observations, not repeated platform comparisons. Windows/Linux differences confound CPU, host scheduling, launcher and environment. They cannot support a causal operating-system speed claim. All reported response ages in the retained hosted observations were zero; the initial observer did not yet record the later explicit association Boolean, so the independent audit checks available identities rather than inventing missing observations.

## Second hosted campaign and contradictory timing

The [second hosted campaign](https://github.com/techrote/cybersand/actions/runs/46465351951), at research source `1f5322e865a41d1ca5da77a62586ccebf8c5e78a`, passed seven Linux controls and five runs through the actual Windows portable launcher. It adds the public terrain/save/reload procedure and the two-reset longitudinal smoke fixture. Its [independent audit](evidence/application-hosted-02-audit.json) verifies all twelve retained results. Windows raw configuration and diagnostic text preserve original CRLF bytes, with an explicit `-text` archive attribute rather than silently normalized evidence.

The second Windows host reported an EPYC 9V74 virtual CPU, whereas the first reported EPYC 9V45. The mixed workshop completed **30.0010 steps/s** with native median **11.1332 ms** and inclusive step median **0.2505 ms**, compared with approximately 60 steps/s and 5.3991/0.1420 ms in the first campaign. It observed 600 physics and 600 process callbacks for 300 completed steps. The second Linux mixed run completed **32.0875 steps/s**, with native median **9.8919 ms** and step median **0.2280 ms**. These are distinct hosts and observer revisions; they do not establish an OS effect or an observer regression.

The second Windows runner, four-Water-body, terrain and reset-smoke fixtures remained approximately 60 steps/s. They passed 16, 16, 28 and 64 checks respectively. The meaningful result is successful bounded application/launcher execution alongside substantial mixed-workload timing variability. Neither campaign establishes owner-machine capacity. Original records and package receipts are retained in [Linux evidence](evidence/application-hosted-linux-02) and [Windows evidence](evidence/application-hosted-windows-02).

## Main-loop cap and observer controls

The ordered main-loop cap experiment used 60, unlimited, 120, 120, unlimited, 60 FPS. The Godot physics-callback setting remained at 60 Hz.

| Main-loop FPS cap | First observed rate | Mirrored observed rate |
| --- | ---: | ---: |
| 60 | 29.2948 steps/s | 29.9009 steps/s |
| Unlimited | 29.7343 steps/s | 31.0459 steps/s |
| 120 | 29.1866 steps/s | 29.6758 steps/s |

Raising or removing this cap did not remove the approximate 30-step local limit. This is evidence against the simple explanation that a 60-FPS main-loop cap alone caused it.

The following full/reduced/reduced/full observer control measured 29.1713, 28.7436, 29.1960 and 29.3977 steps/s. Reduced observation removed detailed native/body/response records while retaining completion and lifecycle checks. It did not improve throughput in these mirrored pairs. That does not prove zero observer overhead: it bounds the claim to this coarse whole-application comparison, and missing detailed measurements in the reduced runs cannot be reused as if observed.

## Native-worker controls

At a 120-FPS cap and the original 60-Hz callback cadence, the requested native workers were 1, 2, 4, 6, 6, 4, 2, 1.

| Requested native workers | Steps/s, first / mirrored | Native median ms, first / mirrored | Whole-process average occupied CPU cores, first / mirrored |
| --- | ---: | ---: | ---: |
| 1 | 26.6887 / 28.1483 | 18.2638 / 17.8691 | 1.126 / 1.168 |
| 2 | 29.1346 / 27.8766 | 13.5647 / 12.1121 | 1.393 / 1.375 |
| 4 | 28.5596 / 31.8004 | 12.3658 / 8.5163 | 1.471 / 1.489 |
| 6 | 29.1252 / 28.5174 | 11.9196 / 12.3349 | 1.501 / 1.490 |

More than one native worker reduced the observed native median, but two/four/six workers have no stable whole-application winner in this screen. The largest native improvement did not translate proportionally into completed application work. This is compatible with serial transaction dependencies and callback opportunities occupying the critical path; it is not evidence that extra native workers are intrinsically useless.

CPU occupancy comes from a `RUSAGE_CHILDREN` delta around only the Godot subprocess and includes startup, warm-up, measurement and teardown. It is not a simultaneous utilization trace, a native-only measure or a GPU observation. An average near 1.5 cores cannot establish absence of brief oversubscription or cache contention.

The accepted Rapier addon creates its own physical/performance-core-sized explicit pool per live Space and does not expose the newer addon's assumed worker control. This campaign varies native workers only. Setting a generic Rayon environment variable would not make it a controlled Rapier-worker experiment; the [computational dossier](computational/README.md) establishes the actual source controls.

The independent computational reduction found equality of all retained mechanical state, native work/contact counters and response actions across the 16 detailed pacing/worker runs. These runs retained the first body state and every body's response action; they did not hash every native cell or observe every body's pose. There were 9,600 matched response batches and 230,400 recorded age-zero body actions.

## Physics-callback cadence

The next experiment changed the existing Engine Lab callback-cadence control in mirrored order 60, 120, 240, 240, 120, 60 Hz, at a 240-FPS main-loop cap. It retained a fixed manual physics integration step of 1/60 second and traced all 24 body states.

| Callback cadence | Steps/s, first / mirrored | Native median ms, first / mirrored | Inclusive Rapier step median ms, first / mirrored |
| --- | ---: | ---: | ---: |
| 60 Hz | 28.8744 / 29.8460 | 11.3389 / 11.5516 | 0.4825 / 0.5220 |
| 120 Hz | 37.1317 / 33.3282 | 11.2019 / 12.4429 | 0.4820 / 0.5085 |
| 240 Hz | 34.5242 / 35.7386 | 13.2110 / 13.5697 | 0.5060 / 0.4880 |

Both higher-cadence arms exceeded both 60-Hz controls. Increasing cadence from 120 to 240 Hz did not produce a consistent further gain. Whole-process CPU occupancy rose from about 1.35–1.37 to about 1.49–1.62 cores. This is a scheduling/throughput tradeoff, not a free solver improvement.

Independent reduction found identical selected 600-step traces across all six runs, including all 24 six-component body states and sleeping flags, coupling actions and retained material-work/contact counts. The selected-trace digest was `cadc3549c6359f9cb95a31ee684bb3a982038f5ec7e23ea3af76913f58a0add4`; the reducer's field selection is explicit. Every detailed run reported 600 matched batches and 14,400 age-zero body actions. These facts support preserved observed mechanics under this experiment, not full-world bitwise determinism.

The fixed 1/60-second integration step makes simulation progress faster in wall time when completed step rate rises. A production decision therefore needs input latency, time-policy and rendered pacing evaluation. It must not silently reinterpret the callback setting as a change in numerical timestep.

The native-completion-to-mechanical-completion interval includes feedback capture/application, the mechanical step, publication, other main-thread work and waiting. It is not a pure wait counter. Per-phase medians cannot be subtracted from an unrelated frame median to produce an exact residual. The follow-up is a causally joined timeline on owner hardware with rendered/headless and callback controls.

## Public terrain mutation, authored reload and an apparatus failure

The terrain fixture starts with one resting barrel and erases a radius-24 floor region centered at (48,420) through the ordinary paused brush path. It waits for native/installed terrain revision acknowledgement, advances 30 ordinary physical steps, saves the authored setup, reloads it and verifies one public Step.

The first attempt exposed an apparatus bug: GDScript rejected assigning an untyped empty Array to a typed array through a dynamically held Main object. Godot exited with code zero after the procedure aborted. The early runner incorrectly classified it as passing because it checked process exit and existing assertions without requiring the requested subprocedure to complete. The original failed data and the explicit [adjudication](evidence/application-local-01/terrain-edit-01/adjudication.json) remain. They are not backend-defect evidence.

The corrected probe resets arrays inside the typed subclass. Python and PowerShell runners reject runtime error lines and incomplete requested procedures. The corrected terrain run passed 28 checks:

- Native and installed terrain revision advanced from 7,168 to 7,546. The frame-polled installation upper bound was 16,784 microseconds; this is not CPU cost.
- The paused brush mutation caused no hidden manual physics step.
- The resting barrel moved from y=409.000366 to y=420.147522 after 30 steps, a downward displacement of 11.147156 pixels, and changed from reported sleeping to awake.
- Authored reload replaced owner epoch 1 with 2, took an observed 221,796 microseconds and restored the authored spawn (48,376) with zero observed spawn error.
- One subsequent public Step advanced the manual/physical counter from 300 to 301, native tick from 301 to 302 and explicit Workbench step serial from 0 to 1.

Reloading the authored spawn is expected authoring semantics. This experiment does not establish serialization of the moved live barrel. The example also shows why completion receipts and log diagnostics belong in research tools: process exit alone is an inadequate oracle.

## Reactive entry and a retained process interruption

The fresh `reactive-entry-02` variant observes four ordinary barrels entering the accepted Water/terrain fixture with authored lava, sodium, gunpowder and fire enabled. It uses 30 warm-up and 600 measured physical steps, two requested native workers, a 60 Hz callback target and 1/60-second numerical step. It completed **51.5048 steps/s**, native median **8.9912 ms**, inclusive Rapier-step median **0.1595 ms**, and all 17 checks. All 600 response batches matched their observed snapshot; all 2,400 body actions had ordinal sample age zero and no recorded refusal. [Original summary](evidence/application-local-01/reactive-entry-02/summary.json), [independent audit](evidence/application-local-01/reactive-completed-audit.json).

This is an active-material workload, not an equal-work comparison with an inert reservoir. The measured window scanned 1,059,546 cells in aggregate, with 16–40 material-phase jobs per step. Those job counts are not unique active blocks. Observed Wave Water quantity changed from 10,928,793 to 11,096,224 between measured steps 31 and 630. This single field is not a closed total-material ledger: reactions, phase changes and other native reservoirs are not exhaustively counted by this observer. It would be incorrect to diagnose conservation failure or infer a specific reaction from that change alone.

The first otherwise source/runtime/config-identical attempt ended with **SIGKILL (exit −9)** after 15.7422 seconds, without runner timeout or final result. No cause is established; no kernel/OOM diagnosis is available. Its 240 retained sample rows, steps 31–270, exactly match the completed repeat's selected body states, sleeping flags, coupling actions, native work/contact counters and Wave observations. Wall timings and publication serials are outside that equality projection. [Prefix review](evidence/application-local-01/reactive-prefix-review.json).

The original failure remains an incomplete experiment. The directory auditor now detects attempted-process metadata without a final result, so such a run cannot disappear silently from aggregate validation. The [expected rejection record](evidence/qualification/expected-rejected-reactive-interruption.json) records that behaviour. The successful repeat does not explain the signal or retroactively complete the first attempt.

## Limits and next evidence

The [longitudinal protocol](longitudinal-protocol.md) extends duration and repeated lifecycle coverage. It is separate from these short timing screens. Owner evaluation must still address rendered presentation, interactive actor/boat feel, latency, long-lived complex assemblies and the Ryzen 5 5600X's physical/SMT allocation.

The strongest established application conclusions are that completed-work accounting matters, native worker and callback controls have different effects, sampled mechanics can remain identical while wall throughput changes, and public authoring operations need acknowledged lifecycle oracles. None selects a new Rapier release or justifies a production scheduling redesign on its own.

