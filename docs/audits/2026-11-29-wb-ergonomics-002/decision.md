---
title: Workbench 002 engineering disposition
status: Current
document-kind: audit
scope: Integrated application, source-bound qualification, retained failures, distribution and owner acceptance
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [README.md, interaction.md, observer-registration.md, cross-review.md, ../../operations/workbench-ergonomics-evaluation.md, ../../systems/workbench-netgraph.md]
---

# Workbench 002 engineering disposition

## Reading guide

- [Recommendation and identity](#recommendation-and-application-identity) — evaluated application, frozen baseline and REPAIR disposition.
- [Interaction improvements](#what-changed-for-the-person-using-the-workbench) — camera, commands, workspaces and precise authoring aids.
- [Original screenshots](#source-bound-visual-comparison) — matched predecessor views and current presentation variants.
- [Telemetry and protocol](#telemetry-architecture-and-meaning) — observation sources, bounded work and unchanged budgets.
- [Comparative results](#final-source-comparative-performance) — distinct Linux and Windows cohorts, failures, tails and limitations.
- [Graphical qualification](#graphical-and-interaction-qualification) — actual routes, restart chains and retained startup failures.
- [Windows distribution](#portable-windows-distribution) — download, exact hashes, fresh execution and portability limits.
- [Historical findings](#preserved-predecessor-and-development-findings) — prior candidates, draw investigations and unexecuted continuous work.
- [Compatibility and owner evaluation](#compatibility-and-integration-boundaries) — live programme seams and a practical physical assessment route.
- [Acceptance gates](#acceptance-disposition) — explicit pass, repair and unqualified boundaries.

## Recommendation and application identity

**REPAIR. Keep PR #796 Draft/HOLD pending explicit owner acceptance.** This mission substantially improves ordinary Workbench interaction, workspace presentation and diagnostic usefulness. Hosted Windows evidence still contains observer-budget failures, adverse tails and inconclusive throughput effects. Functional and distribution successes must be assessed separately from those numerical results.

The evaluated application is `421376abe3ce60b33368c9822f6b25c3d3765edd`, tree `4577e81c4f70967a423200d4f50436da92fb6b4d`, epoch 10. [Principal PR #796](https://github.com/techrote/cybersand/pull/796) remains open and Draft. Later archival commits contain evidence and documentation only; they do not redefine the application that produced the measurements or evaluator.

Accepted main was reconciled deliberately at `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. The original 001 predecessor, `38771d6935d2cd8ba87c9b55582e564a60e2ca98`, remains an ancestor and a frozen comparator. Its 2,886 graphical checks on each platform and independent extracted-package execution remain valid within their original scope. Its Windows Compact observer failures and adverse ordinary-Workbench tails remain failures.

Three concurrent specialists owned interaction, telemetry, and presentation/distribution, with explicit file boundaries. The principal agent integrated their work and reviewed their interfaces. The final production source remained frozen during archival replay and the finite Windows coverage replication. No unaccepted ObjectShard, collaborative-authoring or native-performance branch was imported.

## What changed for the person using the Workbench

### Camera and spatial work

The existing shared rendering and native-cell picking transform remains authoritative. Cursor-anchored zoom, middle-mouse panning, Free and Follow modes, Overview, and the one-shot Focus action are retained. New commands provide Fit World, Fit Selection, the previous camera view and five session-local bookmarks. History holds at most 32 views; bookmarks and history retire on World-generation change.

Home fits the World; Shift+Home frames the active selection; Alt+Left returns to the previous view. Ctrl+Alt+1–5 stores a bookmark and Alt+1–5 recalls it. Manual pan, zoom and view recall select Free and clear pending follow, so later actor updates do not unexpectedly restore the preceding following state. Fit World selects Overview. Follow tracks the selected published actor pose used by presentation.

Discrete zoom and 1× pan remain the defaults. Shift+wheel provides a one-off fine step using the configured zoom increment, 1.25× by default. Explicit preferences allow fine zoom, a 1.1–2.0 zoom step and 0.25–3.0 pan sensitivity. Integer view dimensions and continuous camera origin preserve the rendering/picking contract. Camera interpolation was deferred because precise painting and actor interaction during interpolated motion require their own proof.

### Commands, focus and cancellation

A single bounded registry exposes 59 actions through Ctrl+K, with shortcut labels and current unavailable reasons. It reuses existing control callbacks. After discovery closes, dispatch rechecks the host, World generation, request serial, modality and availability. The native owner still decides whether an operation is admitted; command dispatch is not a completion or approval receipt.

Core Workbench buttons and selectors participate in Tab focus. Exact modifier checks prevent unrelated modified chords from reaching ordinary camera, simulation and actor fallbacks. Both LineEdit and TextEdit retain native text editing. Palette Escape closes discovery; modal, pan, tool and existing pause behavior keep their established ownership. Native transaction, source and persistent-durability fences remain in force.

The route to Materials Lab from the Paint tab previously required two pointer clicks and one tab transition. The demonstrated command route uses Ctrl+K, the 13 characters of “materials lab”, and Enter: 15 keyboard invocations, zero pointer clicks and zero shelf transitions. This is a documented tradeoff in input modality. No human task-time reduction is inferred from script dispatch speed.

### Workspace and visual presentation

Classic remains the default. Creative, Engineering, Architecture, Play and Diagnostics present the same controls and owners for different tasks. Creative keeps the original tool, material and radius controls available when the shelf is folded. Restore and Stop remain accessible. The inherited 116-pixel collapse gain is credited to 001 rather than newly claimed here.

Compact grouping, stable numerical alignment and restrained state colors improve information density. Text scales of 100%, 115%, 130% and 150% are independent of World zoom and leave the root Window DPI policy unchanged. Physical DPI readability remains an owner check. Graphical views cover 1920×1080, 1280×720 and constrained 960-pixel width, including wrapped command access.

Interface settings save only through an explicit action. The version-1, bounded 8 KiB settings file is validated, written and read back, with a backup of the previous existing file and visible recovery behavior for corrupt or future-version input. A fresh process restores preferences automatically; the reader fixture makes no setter calls, while production restoration applies the settings through their normal controls. Restore Defaults changes the current session until preferences are explicitly saved. Presentation settings remain separate from authored World data.

### Precision guides and passive investigation

The optional Blueprint backdrop adds zoom-adaptive grid spacing, native-coordinate references, cursor and selection dimensions, World origin and boundary information. Grid spacing is selectable from 8, 16, 32, 64 and 128 native cells. Work is bounded to 256 lines and 32 labels. These are visual guides; enabling them does not quantize an edit. Active Strata presentation retains backdrop priority.

Engine Lab gains an explicitly initiated passive ten-second observation window, up to 8,192 actual intervals and 16 markers, frozen snapshots, two same-World comparison captures and verified compact JSON export. Input, configuration or source changes invalidate a controlled comparison. Cancelled observations remain disclosed. Starting a passive capture does not reset the current World or alter its simulation settings.

The friction ledger in [interaction.md](interaction.md) covers blank and loaded Worlds, painting, selection, materials, actors, native tools, simulation controls, saving, persistent travel, Art/Architecture, cancellation and multiple windows. It distinguishes source inspection, actual graphical event routes and outstanding human evaluation.

## Source-bound visual comparison

The [complete screenshot gallery](images/gallery.md) preserves original PNGs and an artifact-bound manifest. The matched Classic views use the same inherited 512² paused World fixture, with three actors, Sand, Water, walls and thin slots, and the same camera. The shared inherited World fixture is byte-identical between predecessor and current source; the current professional test adds its own layout routes. Capture time and pointer position are not presented as pixel-identical, and a preset change is identified explicitly.

| View | Predecessor 001 | Current 002 |
| --- | --- | --- |
| Classic at 1280×720 | ![Predecessor Classic at 1280×720](images/38771d69-classic-1280x720.png) | ![Current Classic at 1280×720](images/421376ab-attempt2-classic-1280x720.png) |
| Classic at constrained 960-pixel width | ![Predecessor Classic at 960×640](images/38771d69-classic-960x640.png) | ![Current Classic at 960×640](images/421376ab-attempt2-classic-960x640.png) |

The current [Creative view](images/421376ab-attempt2-creative-1440x900.png), [Architecture view](images/421376ab-attempt2-architecture-960x640.png) and [Diagnostics view](images/421376ab-attempt2-diagnostics-1440x900.png) show the alternative presentations of the same control ownership. The 960-pixel Architecture view retains wrapped command access. The paused Diagnostics screenshot shows AGE/UPAGE of 20.7 seconds; it does not display a STALE label or prove a running simulation has stalled.

The Compact and 150% Laboratory images are isolated control fixtures with fixture data, not live Workbench measurements or a physical Windows 150% DPI test. The Engine Lab screenshot shows a cancelled 0.33-second observation with three intervals, not a completed ten-second capture. These limits are included beside the images.

The gallery includes ten current images and three predecessor images. The presentation specialist inspected every current image, including the original 1920×1080 Architecture capture. The interaction specialist independently checked the first nine current byte identities, dimensions and Git blob addresses and visually reviewed four representative views, then independently verified and viewed the additional 1920×1080 original. The principal repeated the identity checks and inspected representative views, including that 1920×1080 original. This is an independent visual review of the retained population, not human certification of several-hour use. The original first-cohort gallery remains available with its failed-cohort label.

## Telemetry architecture and meaning

The observer has five explicit levels. Netgraph Off schedules no Netgraph collection, formatting or drawing. A separately initiated Engine Lab capture remains its own explicitly active observer. Micro shows essential figures without chart geometry. Compact adds principal rates, interval percentiles and health. Expanded and Laboratory expose additional trustworthy cached detail and histories.

All enabled modes retain up to 96 genuine timestamped owner observations, plus a separate 512-entry callback-interval ring. Scheduled owner collection runs at no more than 5 Hz; explicit refresh or capture operations may add an immediate observation. Detailed distributions use up to 512 retained callback intervals selected by a ten-second ending-timestamp cutoff, refresh at most once per second, and disclose their actual span and count. A retained long interval can begin before the cutoff, and a fast-filling ring can cover less than ten seconds. Micro marks percentile statistics unavailable. Scheduled Micro and Compact display runs at most once per second; Expanded and Laboratory display at most twice per second. The selected ceiling is visible. These are fixed presentation policies, not load-dependent filtering.

Explicit mode changes, captures, resets and freeze operations preserve their immediate semantics. A frozen view shows its capture time while the observer remains live. Slow callbacks and missing samples keep their actual timestamps and gaps. Unobserved detail becomes unavailable immediately; stale values are not carried forward as current measurements.

Sampling, distribution calculation, cached text preparation and draw submission have separate bounded responsibilities. Text is reused until its displayed value changes. Graph geometry uses three bounded indexed batches, with at most 95 segments per chart, exact invalid-sample gaps and flat one-local-pixel lines. This reduces retained canvas commands without asserting a GPU draw-call count.

| Displayed quantity | Actual observation | Interpretation boundary |
| --- | --- | --- |
| ENG | Godot's Engine.get_frames_per_second() | Engine cadence is not physical display refresh; callback intervals are observed separately. |
| DRAW | Deltas of Engine.get_frames_drawn() over the actual observation window | Godot's draw counter is not a GPU fence or monitor scanout timestamp. |
| Native progression | Completed semantic ticks from copied native-owner receipts | Requested ticks, busy callbacks and UI frame rate are not completed simulation. |
| Physics progression | Completed Main-owned Rapier steps | Kept distinct from native semantic ticks and actor count. |
| PUB | Material publication serial advancement | Publication rate is distinct from engine and simulation rate. |
| Frame p50, p95 and p99 | Retained callback intervals selected by the ten-second ending-timestamp cutoff, with actual count/span | A bounded recent sample is not an entire-session distribution; Micro does not compute these percentiles. |
| Freshness and age | Material byte, upload acceptance and publication-acknowledgement observations | None is presented as measured input-to-visible-change latency. |
| Actors, bodies and queues | Available copied owner counters and cached last-stage receipts | Missing sleeping-object or starvation sources remain unavailable. |
| Exchange, copy and upload timings | Existing elapsed stage observations | Overlapping stages must not be added as an exclusive frame breakdown. |
| Memory | Godot-reported static allocation where available | Native heap, GPU use and process RSS are unavailable in the live panel. External RSS is labeled whole-process observation. |

RUN, PAUSE, STEP, PREP and BLOCK are explicit owner states. STALE uses the documented age threshold; WAIT uses recent actual progression and the last observed tick duration. These labels do not claim an inferred deadlock. The observer takes no simulation, editing or queue ownership, enumerates no physics-server objects and never waits on authoritative workers.

A diagnostic snapshot is a pure copied-cache read. Explicit full captures may refresh additional detail outside timed benchmark windows. Essential, core and full observation profiles avoid collecting information that a selected presentation cannot show. Hidden idle Engine Lab avoids repeated status construction; inactive capture processing is disabled.

The complete definitions and visible units are in [the Netgraph contract](../../systems/workbench-netgraph.md). The available observations do not support claims of GPU utilization, physical monitor timing, native heap size or general input latency.

## Prospective measurement rules

The [observer registration](observer-registration.md) preceded successor measurements. No budget was relaxed after seeing a result.

| Mode | Mean observer elapsed wall region per callback | Paired frame-median overhead | Paired native-throughput loss |
| --- | ---: | ---: | ---: |
| Off | No scheduled observer work | Control | Control |
| Micro | ≤0.10 ms | ≤5% | ≤5% |
| Compact | ≤0.25 ms | ≤5% | ≤5% |
| Expanded | ≤0.50 ms | ≤5% | ≤5% |
| Laboratory | ≤0.75 ms | ≤5% | ≤5% |

Each primary mode campaign contains four balanced fresh-process Off/On pairs for ordinary Workbench and actor workshop, plus a separate cadence control: 17 arms. Each arm has at least 60 seconds of warmup and a 12-second measurement window. The registered driver requires all 96 owner-history entries in enabled arms. The separate callback ring has capacity 512; actual population is recorded and must not be inferred from that capacity. Off's absolute and differential observer counters must remain zero.

Observer cost includes scheduled processing and draw command submission. Sampling and presentation preparation are nested within processing and must not be added twice. These are elapsed wall regions, not measured operating-system CPU consumption; time outside those regions is assessed through callback intervals and native progression. The original JSON field name `observer_cpu_mean_ms_per_frame` is retained for continuity. Its denominator is the actual measured engine callback count, and its historical “CPU” label must not be interpreted as operating-system CPU utilization or physical display timing.

Four-pair descriptive bootstrap intervals crossing 5% are inconclusive. An interval within 5% describes this small observed sample; it does not establish statistical equivalence. Tails, stalls and maxima remain visible even if the median target is met. Two-pair breadth surveys and one-pair Blueprint pilots remain descriptive.

Hosted Linux uses software rendering. Hosted Windows reports Microsoft Basic Render Driver through ANGLE. Neither is physical Windows/NVIDIA or TITAN RTX qualification. A repeat on another hosted worker remains a separate cohort.

## Final-source comparative performance

### Linux original campaign

All four primary modes stay within their registered observer-region budgets in the observed Linux software-rendered campaigns. Off retains zero absolute and differential observer counters. Each enabled primary arm retains its actual full 96-entry history, with exact source/native closure and original-reader replay.

| Mode | Ordinary observer range, ms/callback | Actor observer range, ms/callback | Paired qualification boundary |
| --- | ---: | ---: | --- |
| Micro | 0.03210–0.03508 | 0.05635–0.06028 | Observed p50 and native intervals are within 5%. |
| Compact | 0.03187–0.03772 | 0.06529–0.07953 | Observed p50 and native intervals are within 5%. |
| Expanded | 0.10063–0.10614 | 0.20160–0.20982 | Observed p50 and native intervals are within 5%. |
| Laboratory | 0.09887–0.11238 | 0.20353–0.22186 | Ordinary p50 median +3.42%, actual pair range +2.42% to +5.32%, remains inconclusive. |

Linux has adverse tails despite these observer means. Expanded ordinary p95 effects range from +1.41% to +3.54% and p99 from +1.82% to +3.16%, all positive. Laboratory ordinary p95 effects range from +1.69% to +5.43% and p99 from +1.54% to +4.99%, also all positive. Other tails are retained in their complete source-specific records.

The Linux breadth survey observes 0.03977–0.04087 ms for paused small, 0.08256–0.08647 ms for 2048² and 0.05126–0.05406 ms for active publication. The 2048² p99 effects are +1.10% to +6.34%. The separate one-pair Blueprint observation is p50 +5.088%, p95 +4.327%, p99 −3.527%, native loss +0.0414%. These smaller populations remain descriptive.

Original artifacts: [Compact and Blueprint](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15321517243), [Micro](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15321545778), [Expanded](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15320792457), [Laboratory](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15321520987), and [breadth survey](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15321395943).

### Windows original primary campaigns, attempt one

The four original mode campaigns contain 68 complete arms, including four distinct cadence controls. Of the 32 primary enabled arms, **nine exceed their registered observer budgets**. All 32 Off arms retain zero observer boundary counters. The 68 arms' raw numerical reductions were independently replayed; the first Compact campaign and additional modes remain distinct from any repeated Compact campaign.

Original Compact callback-ring populations also remain explicit. Ordinary arms start at 424, 428, 419 and 427 entries and end at 510, 512, 505 and 512. Actor arms start at 272, 268, 273 and 275 and end at 325, 322, 327 and 329. Every enabled owner-history ring is 96→96; Off rings are 0→0. The registered 96-entry owner-history gate passes, but neither capacity nor a successful reader is evidence of a fully saturated 512-entry callback ring throughout the measured window. The separate continuous protocol would have exercised full-buffer operation; it did not execute.

The observer column is the range across four enabled arms. The paired columns show the median followed by the **actual per-pair range**, in percent. The full reports separately retain the descriptive bootstrap intervals.

| Mode / workload | Observer range / budget, ms | Observer failures | Paired p50 median [range], % | Native-loss median [range], % |
| --- | ---: | ---: | ---: | ---: |
| Micro / ordinary | 0.07752–0.08763 / 0.10 | 0/4 | -0.34 [-0.95 to +0.00] | -0.61 [-3.18 to +0.80] |
| Micro / actors | 0.08663–4.73237 / 0.10 | 1/4 | +0.12 [-0.64 to +1.02] | -0.71 [-3.27 to +3.00] |
| Compact / ordinary | 0.17487–0.19428 / 0.25 | 0/4 | +0.03 [-3.15 to +1.29] | -0.57 [-2.92 to +5.03] |
| Compact / actors | 0.26350–0.29702 / 0.25 | 4/4 | +0.52 [-0.32 to +1.56] | -3.37 [-3.94 to +1.46] |
| Expanded / ordinary | 0.34266–0.68234 / 0.50 | 1/4 | -0.71 [-4.08 to +0.64] | +2.17 [+1.88 to +3.98] |
| Expanded / actors | 0.46647–0.55135 / 0.50 | 3/4 | +1.88 [-0.12 to +7.33] | -2.66 [-13.49 to +2.97] |
| Laboratory / ordinary | 0.36540–0.38034 / 0.75 | 0/4 | -0.29 [-0.53 to +1.44] | +3.74 [+3.38 to +5.02] |
| Laboratory / actors | 0.48431–0.54507 / 0.75 | 0/4 | -1.15 [-3.06 to -0.24] | +9.18 [+3.99 to +10.58] |

Compact meets the ordinary observer budget, while **all four actor arms fail**. Ordinary native loss has an interval reaching +5.02997% and remains inconclusive. Expanded actor p50 remains inconclusive. Laboratory ordinary and actor native-throughput intervals also cross 5%; its actor loss median is 9.18%, with three of four observed losses above 5%.

The ordinary Compact observer means are lower than in the separate preceding-source campaign, but these are different hosted cohorts. No causal percentage speedup or platform-wide equivalence is inferred. The fixed 1 Hz policy targets demonstrated recurring presentation work and preserves all original measurement rules.

The ordinary and actor tail effects remain:

| Mode / workload | Actual p95 effect range, % | Actual p99 effect range, % |
| --- | ---: | ---: |
| Micro / ordinary | -0.96 to +70.33 | +1.48 to +75.95 |
| Micro / actors | -5.56 to +61.13 | +1.74 to +25.13 |
| Compact / ordinary | +20.80 to +68.10 | +10.24 to +49.17 |
| Compact / actors | -24.69 to +64.21 | -0.42 to +39.74 |
| Expanded / ordinary | +16.35 to +67.94 | +0.04 to +8.80 |
| Expanded / actors | -39.03 to +22.48 | -20.96 to +27.47 |
| Laboratory / ordinary | +7.77 to +64.47 | +0.22 to +9.21 |
| Laboratory / actors | -22.19 to -1.60 | -23.89 to +0.69 |

Ordinary Compact p95 and p99 worsen in every pair. Ordinary Expanded and Laboratory also have consistently adverse p95 and p99. Micro p99 worsens in every ordinary pair and every actor pair. A passing median sample target does not settle responsiveness.

The original Compact actor observer means comprise processing 213.5–238.1 µs per callback, including sampling 104.7–110.5 and presentation 98.6–116.6, plus draw submission 50.0–62.2. Sampling and presentation are already included in processing. Those original arms do not contain the hundreds-of-milliseconds cumulative draw seen in the separate adverse observations. A repair aimed only at rare text stalls cannot be presumed to solve them.

Full reports and independent closures: [original Compact](reviews/windows-compact-attempt1-b.md), [original additional modes](reviews/windows-extra-modes-b.md), [principal Compact replay](reviews/windows-compact-attempt1-root.json), and [decisive adverse-arm review](reviews/windows-adverse-root.json).

### Sole repeated Windows breadth survey, attempt two

The original survey failed its first startup and produced zero measurement windows. The registered repeat completed all twelve arms; both populations remain retained. The repeat is a two-pair-per-workload descriptive survey, not a four-pair acceptance campaign.

| Workload | Observer range, ms/callback | Actual p95 effect range | Actual p99 effect range | Native boundary |
| --- | ---: | ---: | ---: | --- |
| Paused small | 0.09014–0.09256 | −2.21% to −0.76% | −2.40% to −1.40% | Not applicable: zero measured native progression. |
| 2048² | 0.14036–0.16619 | +51.46% to +55.55% | +6.50% to +8.20% | Actual pair range −13.86% to +6.22%; descriptive interval reaches +5.47%, inconclusive. |
| Active publication | 0.08149–0.08495 | +17.50% to +17.91% | +54.64% to +78.25% | Actual loss range −0.0057% to +0.0379%. |

All six enabled observer means are within 0.25 ms. The large-World and active-publication tails remain adverse in both pairs. The actual pair range and two-pair bootstrap interval are different summaries and are not interchanged.

[Original repeated-survey artifact](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15323824189), SHA-256 `4d441a6ebcbe012d198cee4b37db9b4896734f289d4d62ebd7e6a07c3910383b`. Its read-only replay verifies the original twelve arms; it performs no new measurement.

### Sole repeated Windows Compact campaign, attempt two

The complete repeat contains its own seventeen arms. It is not pooled with the first campaign, selected in place of it or treated as an eight-pair experiment. All eight repeated Off arms retain zero absolute observer boundary counters. Independent B, A and principal arithmetic reviews agree with the original measurements.

| Workload | Observer range, ms/callback | Primary observer failures | p50 median [actual pair range], % | Native-loss median [actual pair range], % |
| --- | ---: | ---: | ---: | ---: |
| Ordinary | 0.10134–0.10888 | 0/4 | −8.10 [−10.69 to +14.13] | +0.51 [−0.97 to +1.73] |
| Actors | 0.12819–2.53716 | 1/4 | +1.32 [−1.95 to +8.37] | −3.26 [−25.03 to +10.89] |

Both p50 intervals cross 5%; actor native-throughput uncertainty also crosses 5%. Ordinary native loss is within the observed sample target. This repeated campaign still fails Compact observer acceptance.

Actor pair four accumulates 219,803 µs in twelve draw submissions, plus 11,079 µs in scheduled processing, across 91 callbacks. The mean is 2.537164835 ms per callback. There is no per-draw localization in this acceptance arm; the aggregate does not prove one particular 220 ms draw event. The other three actor means are 0.12819–0.15534 ms. The separate native-2 Hz cadence control also has an adverse observer mean of 1.050049689 ms, with 158,250 µs of cumulative draw across twelve submissions and 161 callbacks. That control is outside the eight primary enabled acceptance arms. Achieved native progression is 1.99968 ticks/s while callback cadence is 13.41449/s, preserving their semantic distinction.

| Workload | Actual p95 effect range | Actual p99 effect range |
| --- | ---: | ---: |
| Ordinary | +49.98% to +63.26% | +6.20% to +54.13% |
| Actors | −30.74% to +57.45% | +2.31% to +67.11% |

Ordinary p95 and p99 are adverse in every repeated pair; actor p99 is adverse in every pair. Different hosted workers produce materially different recurring means, but both complete cohorts retain failures and adverse tails. Neither a faster selected arm nor the repeat's lower ordinary mean resolves the original evidence.

All enabled owner-history rings are full at 96 entries. The four actor callback rings begin with 429, 466, 452 and 458 actual intervals and reach their 512-entry capacity during measurement. The committed driver requires the full 96-entry owner history; it does not require 512 callback entries before measurement. Thus these are valid original registered observations, but they do not establish a whole measurement window beginning with every history buffer saturated. The principal's stricter review assertion stopped on this distinction; the review was corrected to disclose actual population, with no application, evidence, budget or protocol change.

The separate Windows Blueprint pilot has one Off/On pair: p50 +1.6100%, p95 +65.2281%, p99 +15.2223%, and native loss −0.2623%. Its adverse tails remain a descriptive warning. It does not provide four-pair acceptance or sustained qualification.

[Original repeated producer evidence](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15326105655) is 11,030,795 bytes, SHA-256 `bb795f355f4ce956b91fbdc7c9d91b4bba9ca488fcc2591b8a53ee191da4b157`. Original Compact and Blueprint measurement files remain unchanged after independent replay. The graphical qualification copied into this artifact is byte-identical to the already authenticated complete repeated cohort.

The [full report for the separate repeat](reviews/windows-compact-blueprint-attempt2-b.md), [independent A reduction](reviews/windows-compact-attempt2-a.json), [history addendum](reviews/windows-compact-attempt2-history-a.json) and [principal arithmetic replay](reviews/windows-compact-attempt2-root.json) preserve exact values and review limits.

## Graphical and interaction qualification

The final application has a complete Linux graphical cohort and a complete Windows graphical cohort from the sole registered repeat. The original failed Windows cohort remains separate.

| Platform / cohort | Cases | Actual checks | Disposition |
| --- | ---: | ---: | --- |
| Linux, original run | 25/25 | 4,414 | Complete source-bound graphical PASS. |
| Windows, attempt one | 24/25 | 4,369 executed | Failed initial deferred-paint readiness; 4,367 checks belong to passing cases, plus two checks in the failed case. |
| Windows, sole registered repeat | 25/25 | 4,416 | Complete graphical PASS on the same source, scripts, runtime and bounds. |
| Independently extracted Windows evaluator | 25/25 plus seven shipped commands | 4,416 | Fresh downloaded-package execution; separate processes and receipt identity. |
| Separate Art, Linux | 12 groups / 82 cases | 1,835 | Original source-bound receipts replay. |
| Separate Art, Windows | 12 groups / 82 cases | 1,833 | All original groups, process/log identities and readiness witnesses replay. |

The graphical population exercises actual production controls and event routes. Camera qualification includes 1,728 checks, real native readbacks, draw witnesses, scaled/letterboxed layouts and selected-published-pose Follow behavior. Commands preserve text/modality and exact modifiers. Liquid tests cover 512² and 2048², fourteen real popup activations and 47 pressed-signal controls. Workspace, observer modes, Blueprint, persistence and cancellation retain their original assertions.

The restart witnesses use genuine separate writer and reader processes. The canvas reader reopens the writer's saved composition and proves native state, missing/corrupt refusal and unchanged saved bytes. The preference reader automatically restores the closed saved settings through production startup while the fixture invokes zero setters. Exact process, profile, file-hash and source identities accompany both chains.

Original Windows attempt one failed the unchanged deferred-paint initial ready predicate before the fixture's subsequent blank-World action or any of its six editing scenarios. The initial component state remains unknown. Its 104.484-second process exited 1 with no outer timeout. The exact component state and readiness-wait elapsed time were not captured, so the cause cannot be classified from that record. The fixture is byte-identical at final application `421376ab`, epoch 9, original 001 and accepted main.

The sole repeat uses that same fixture SHA-256, `045aebeb8f740d94d3bcdd9dd1da6e0185d5b8e8fbae7041149a719e9b8731ec`. It completes 49 checks and all six actual terminal outcomes: applied, refused, cancelled, invalidated, native-protected refusal and teardown cancellation. Its process exits cleanly after 41.422 seconds. This supplies the missing route coverage; it does not reconstruct or explain the original readiness failure.

The registration was sealed at 18:10:16 UTC, before original Compact result readback and before dispatch. After the original run became terminal, the exact failed set was verified as the Windows main and survey jobs only. One failed-jobs dispatch succeeded at 18:19:26 UTC. The complete repeated cohorts use new process profiles and attempt-specific artifacts. Successful original extra-mode campaigns were not remeasured. No case/arm stitching, pooling into a larger acceptance sample or selection of faster results is permitted.

The separate final-source Art Windows evidence contains twelve complete groups, 82 cases and 1,833 checks, with 60 original selected files reconstructed and hashed. All five displayed admissions remain within their unchanged 90-second bounds: 44,739, 78,571, 69,051, 66,818 and 64,445 ms. These startup predicates differ from the deferred-paint 60-second predicate; Art success does not explain that failure. A paused lifecycle legitimately retains zero native ticks while exercising draw, Undo/Redo, saving, reopening and refusal.

Original artifacts: [Linux graphical](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15320219041), [Windows failed attempt one](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15321558902), [Windows complete repeat](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15324685569), and [separate Art Windows](https://github.com/techrote/cybersand/actions/runs/46286486589/artifacts/15321931473). The [finite registration](qualification/windows-replication-registration.json), [dispatch record](qualification/windows-replication-dispatch.json) and independent reviews preserve their distinct identities.

Short graphical process exits and scripted routes do not certify several-hour usability, all physical DPI configurations or prolonged memory behavior. Those limits remain explicit.

## Portable Windows distribution

The exact-source evaluator is [uploaded artifact 15325528873](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15325528873). It contains application `421376abe3ce60b33368c9822f6b25c3d3765edd`, the pinned Godot GUI/console and native runtimes, portable authoring dependencies, complete declared source history, example launchers, workspace/Netgraph presets through the integrated controls, Blueprint inspection, benchmark and diagnostic export tools, reference documentation and integrity verification.

| Package identity | Value |
| --- | --- |
| Outer GitHub artifact ZIP | 1,490,360,045 bytes; SHA-256 `035f66e7c3cf54a952b14da1569da96ee2375bb14e62d02736b89f6509990b88` |
| Inner owner ZIP | `CyberSand-WB-Ergonomics-Windows-421376abe3ce.zip`; 1,490,358,806 bytes |
| Inner ZIP SHA-256 | `507f81079af3e273c731b8879d881e25d386fb342252a92a51fbc41e313cb746` |
| Immutable evaluator manifest SHA-256 | `02ba3f71f565b654759afec926dfff70444af77b104760a89e4c47b16eede225` |
| Original immutable payload | 25,910 indexed files; 2,520,795,202 expanded bytes |
| Original source index SHA-256 | `e85dc428442af8508f013c9ddbd31e28143e4d8299bf5485b458934aa6edc183` |
| Packaged source graphical receipt | `266b88e6f3cdba771cf64ec1972e35cb6f8a25401261a42327df6b3b4f698c81`, 25 cases and 4,416 checks |
| Portable tools | Python 3.12.10; Git 2.56.1.windows.1; MinGW g++ 14.2.0; verified LLD 23.1.0 and required notices/licenses |

The source-history bundle is 511,905,198 bytes with SHA-256 `300ca4349ad80bdaef4498474f4fb987182cece08b3726005641c542fb705c10`. The manifest declares four regenerated import-file omissions; these are explicit packaging choices, not post-execution exemptions from the original immutable inventory.

Independent Windows job **141464478043** completed successfully. It authenticated and downloaded the actual uploaded artifact, extracted the inner owner ZIP, ran all seven unchanged shipped commands, executed a fresh 25-case graphical cohort with **4,416 checks**, and completed the original full-payload verifier after use. The terminal source-bound verifier records seven shipped commands and 25 new graphical processes; its complete immutable inventory includes the original source index.

The [original extracted-execution evidence](https://github.com/techrote/cybersand/actions/runs/46286482159/artifacts/15326982704) is 8,326,318 bytes, SHA-256 `d9fdf6c262e511cab79778669ce177ea4876c4b477e89bab9f575673f339b73e`. The fresh graphical receipt is `31e833d959cc43d98a5bbfe5222f0eff436ee46d4267a6f5a7c350f40bc629e4`, distinct from the packaged source cohort. All 163 indexed extracted-evidence files and 109 graphical-index files match their originals; all 23 extra original launcher diagnostic files match their per-command evidence copies.

All seven commands exit successfully. The sixty held process identities exactly match the admitted resources sets, using exact Windows process-start integers. Three process-observation availability diagnostics remain in Water, Diagnostics and Blueprint. There is no admitted-identity mismatch, timeout or cleanup intervention in these receipts; they do not establish complete descendant enumeration at every instant. New native compilation is outside this population: portable tool payloads and version execution are authenticated.

One admitted child of the bundled Godot editor import is the runner's host Java `keytool.exe`, with a 2.863152-second natural lifetime and exit 0. The receipt does not record its arguments or purpose. [Pinned official Godot source](host-keytool-source.md) contains a conditional editor-startup Android debug-keystore path consistent with such an invocation, but it does not identify this child's actual call site or effects. This successful hosted execution therefore does not prove dependency isolation on a clean Windows machine without host-installed SDKs. The external-tool observation is retained; neither a required-Java conclusion nor an optional-Java conclusion is inferred from its name alone.

The ordinary launcher’s whole command lasts 96.344 seconds, including a recorded 12.687-second import stage and 67.250-second application stage. These are different scopes; the readiness receipt does not provide a readiness elapsed timestamp. The fresh camera test’s actual initial predicate wait is 53.626 seconds within its unchanged 600-second bound; twenty later waits have a maximum of 2.053 seconds within their unchanged 30-second bounds. Passing a readiness bound is not a responsiveness target or human task-time result.

The producer manifest intentionally retains its construction-time “pending separate Windows job” value. It must not be rewritten after use. The separate extracted-execution receipt supplies the final status while the original ZIP, manifest and source index stay immutable. Local review of the small producer/receipt archives is distinguished from the independent Windows worker's actual large-payload extraction and execution.

The [producer review](reviews/windows-producer-c.json), [independent producer cross-check](reviews/windows-producer-a.json), [final C distribution review](reviews/windows-extracted-c.json), [independent A extracted review](reviews/windows-extracted-a.json), [principal receipt-chain review](reviews/windows-extracted-root.json) and [evidence index](evidence-index.json) preserve package provenance. The separately qualified preceding-source `cbf0a878` evaluator remains historical evidence and is never relabeled as the final `421376ab` delivery.

## Pinned runtime and native provenance

The application uses Godot **4.7.stable.official.5b4e0cb0f**, source `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`. Runtime identity is recorded independently of the application commit.

| Runtime input | Bytes | SHA-256 |
| --- | ---: | --- |
| Godot Linux | 144,186,224 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Godot Windows GUI | 178,485,256 | `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` |
| Godot Windows console | Not separately tabulated here | `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c` |
| CyberSand native Linux | 5,633,848 | `c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d` |
| CyberSand native Windows | 6,901,760 | `0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8` |
| Rapier Linux | 117,275,416 | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Rapier Windows | 9,987,072 | `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7` |

CyberSand native provenance is build `b7c79f072d8d389fb3cc0e3ae0e933e9bc5a9d34`, with 115 source inputs. Rapier provenance is build `96dcb2ab6e35c9104726b2a541d1c2fbb298eecb`, with four source inputs. None of the observer changes authorizes replacing these binaries with another programme's artifacts.

Exact native/engine identities are bound in the [producer review](reviews/windows-producer-c.json), the source-matched package manifest and the original platform qualification artifacts. Source provenance records distinguish retained native build inputs from later application and archival commits.

## Preserved predecessor and development findings

The accepted-main comparison and every failed candidate remain source-specific. A later pass is additional evidence; it does not rewrite the original outcome.

| Source | Functional observation | Retained adverse finding |
| --- | --- | --- |
| Original 001, `38771d6935d2cd8ba87c9b55582e564a60e2ca98` | 14 cases and 2,886 checks on each platform; independent extracted Windows execution passed. | Every primary Windows Compact arm exceeded 0.25 ms. Ordinary p95 effects were adverse in all four pairs, with median +70.74%; ordinary p99 effects were also adverse in all four. |
| Epoch 7, `d641c62184bc6bc06285b4282bcfbc40a826f32c` | 19 of 20 graphical cases passed on each platform; the liquid fixture failed. | All primary Windows Micro and Compact arms exceeded their budgets. A paused survey arm retained a 2.5815 ms observer mean. No evaluator qualified. |
| Epoch 8, `7219ebc20cbcea983f720b9fb6a1081b70580fab` | Linux 25/25 and 4,278 checks; Windows 23/25 with retained cold-camera and popup-apparatus failures. | Three of eight Micro arms failed; ordinary Compact recurring cost improved, but actor arms and a 3.566 ms spike failed. Expanded/Laboratory also retained large spikes. |
| Epoch 9, `cbf0a87821aa68844930c201e1e846249c9b11aa` | Linux 25/25 and 4,403 checks; Windows 25/25 and 4,405. A genuine fresh downloaded/extracted evaluator subsequently passed all launchers, all 25 cases and complete payload rehash. | All eight Windows Compact arms failed: ordinary 0.27212–0.33302 ms and actors 0.39177–0.43198 ms. Ordinary p95 and p99 effects were adverse in every pair. All four Micro actor arms exceeded 0.10 ms. |
| Epoch 10, `421376abe3ce60b33368c9822f6b25c3d3765edd` | Results and finite replication are reported separately below. | The original Windows survey and graphical readiness failures, five additional-mode observer failures and adverse tails are retained. |

The epoch-9 Windows survey measured Compact at 0.35281–0.35704 ms in the 2048² World. Presentation and drawing dominated recurring observed cost. That evidence justified the final fixed Compact display ceiling of 1 Hz, with unchanged observation frequency, genuine history, percentiles and budgets. This is a measured-work reduction with a visible responsiveness tradeoff of approximately one second between ordinary panel updates; a stalled application can delay it further.

The primary accepted-main comparison used exact main `2e8d81d` and epoch-9 `cbf0a878`, eight fresh processes and two balanced pairs per workload, with 60-second warmup and 30-second windows. Ordinary paired p50 effects were −1.648% and +4.850%; actor effects were −3.130% and +3.871%. Native effects remained within 5% in this small sample; tails were mixed. This is a descriptive epoch-9 comparison, not equivalence for final application `421376ab`. There is no final-application-versus-accepted-main matched campaign. A two-pixel canvas difference and a captured Playing versus acknowledged-pause status discrepancy remain disclosed.

Other retained negative observations include the epoch-9 local 23/25 campaign, whose writer exited −9 without a registered outer timeout, and the resulting reader-input refusal. Later focused 199- and 37-check passes did not replace that failed full cohort. Epoch-9 Art network/lifecycle cold-start failures also remain in their own source-bound artifacts. Early command-palette signal races, invalid Micro investigation apparatus runs and superseded soak proposals are preserved in the development evidence rather than silently discarded.

## Investigation of draw-region stalls

The final-source Windows draw diagnostic is a separate ten-arm experiment, not an acceptance campaign. Original arrays and stored summaries were replayed independently.

A graph-only arm recorded a 319,157 µs draw region, including 318,674 µs in the first chart-label region of that draw. It occurred 10.13 seconds into measurement, inside a 327,235 µs callback gap. Another instrumented arm recorded a 315,773 µs draw region, including 315,184 µs in that label region, 18.52 seconds into measurement and inside a 324,832 µs gap. Both followed the full warmup. Trace coverage was complete with zero overwritten records.

“First chart-label region” means the first chart label within that particular draw, not the first-ever glyph use. The region contains cached label lookup, canvas handle access, cached ascent/baseline arithmetic and TextLine.draw. Ascent preparation was charged outside that draw timer. Text-only diagnostic maxima were 248 and 245 µs; body fallback shaping calls were zero.

The acceptance Micro actor pair-4 observation is independently important: Micro has no chart geometry, yet its cumulative draw region reached 330,430 µs across 11 submissions. There is no per-draw trace in that acceptance arm. It does not prove one 330 ms event or identify a particular text call.

Elapsed timers cannot distinguish executing work, operating-system preemption, waiting, font internals, driver behavior or GPU work. The evidence narrows where time was observed and proves that costly observations are not confined to chart geometry. It does not establish a single root cause. Further text/rendering investigation is justified; replacing a scheduler or introducing native telemetry code without stronger evidence is not.

## Long-duration and unavailable-environment boundary

One external 20-minute continuous lifecycle protocol was registered for the final source: Laboratory for 720 seconds, Off for 120 seconds and Compact for 360 seconds, using the real actor workshop, fully populated histories, bounded ten-second records, explicit source/native checks and clean shutdown. Its unchanged pre-copy 2 GiB MemAvailable guard refused the sole prepared attempt.

No copy, import, parse, engine process, phase or process-RSS sample occurred. The failed guard did not record its exact triggering MemAvailable value; a later 2,135,838,720-byte observation is separately timed and must not be substituted for it. There was no guard relaxation or repeated attempt. This is an unexecuted protocol and an open long-duration qualification gap, not a memory-leak or shutdown result.

The local execution environment subsequently became unavailable. Original local investigation archives saved before that point remain separate from later reviews. Later access recovered the small original producer and Compact archives, but did not restore the former application checkout. Some pre-outage review files are not locally recovered; their recorded hashes and original authoritative GitHub artifact identities remain explicit in the [prior-review inventory](reviews/linux-draw-prior-review-inventory.md). Continuing work used an isolated read-only hosted evidence relay: exact artifact metadata and ZIP SHA-256, bounded safe extraction, pinned source readers and independent raw-array reduction. It ran no engine and created no new performance window. Its original overlarge graphical log-record refusal was retained; a bounded chunked-export repair then completed the original receipt recovery.

The relay, archival branch and application have distinct commit identities. Original Windows JSON and PNG bytes are preserved byte for byte; Windows process-start integers must not be round-tripped through an imprecise numeric representation. Artifact extraction and original-reader checks do not become claims of a fresh runtime execution.

## Compatibility and integration boundaries

Accepted PUBPRES, stable actor presentation, RAMCACHE, Strata, Materials Lab, generation, painting, construction, history, save/restore and persistent-area ownership remain in the integrated application. The new presentation layer uses existing owners and native transaction fences. Native engine, CyberSand and Rapier binaries were retained with exact provenance; no new native implementation was introduced for telemetry.

| Programme | Integration treatment |
| --- | --- |
| PUBPRES #767 and Strata #785 | Already accepted; preserve publication identity, selected presented actor pose, backdrop priority and shared camera transform. |
| ObjectShard M4 #797 | Remains Draft. Future review must reconcile shared Workbench/Main navigation, source retirement, structural gesture and exit ownership. Its latest shared qualification helper adds an admitted-process-tree argument to `close_persistent_window`; our frozen evaluator deliberately uses its matching old API. Private-index and process-custody changes are not imported. |
| Collaborative Art #798 | Remains Draft. Workspace presentation presets do not substitute for Art authoring modes or proposal/apply authority. |
| Workbench performance #800 | Remains Draft and owns native-performance work. Its current main.gd preparation/adoption changes add worker_admission_diagnostics and a current preparation token to observe_worker_commit; these are separate hunks from this mission's input guard. Future integration must reconcile that API and admit its native binaries deliberately. The latest delta adds native hard-surface bit-copy boundary validation. No scheduler or new native binary is imported here. |
| Engineering Lab #599 | Passive observation, markers, comparison and export advance a bounded portion of the requirement. The full engineering programme is not declared complete. |
| Construction workflow #790 | A broader construction wizard is deferred. Existing precise selection, native tools and their admission owners remain authoritative. |
| WORKBENCH-UNIFICATION-001 | Deferred. This is an independently reviewable ergonomic and diagnostic change, not premature unification. |

The final live seam check at 20:00:53 UTC records accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`, Draft #797 `7c247eb927c474c33d4fb7fd9e16697e3b959f67`, Draft #798 `d7e4f15521ee0821361d787a7e2ae0dc13a749bf`, and Draft #800 `3ddb53cc7d9868450967289b59efb127d2c2ab13`. Their source remains outside this application. Any PID-reuse finding in another programme must be compared with the actual current process receipts; it does not establish a failure in this run. Passing legacy or successor functional routes supports the exercised contracts; it does not certify every combination of multiple tools, arbitrary Worlds or prolonged physical use.

## Practical owner evaluation

Use the source-specific evaluator linked in the distribution section. Extract the outer artifact ZIP, then fully extract its inner CyberSand evaluator ZIP into a short writable directory. Run Verify Evaluator.cmd before opening a World. The package includes the pinned Godot runtime, native libraries and provenance, portable authoring dependencies, source, examples, reference guide, benchmark scripts and six normal launchers.

Start with Open Workbench.cmd, then the Water 512 and Actor Workshop launchers. Check middle-mouse pan, ordinary and Shift+wheel zoom, Home and Shift+Home fitting, previous view and bookmarks. Paint near cell boundaries at several zoom levels, resize repeatedly, open Art/Architecture/Materials Lab beside the canvas and check that navigation, text input and native tools retain their expected ownership.

Try each workspace, recover the original controls, save interface preferences explicitly, close and reopen, and restore defaults. Check 960-, 1280- and 1920-pixel layouts at the owner's actual Windows scaling. Enable Blueprint and verify that guides do not change an edit's native coordinates. Use the Persistent Areas launcher to exercise travel, cancellation and recovery.

For diagnostics, compare Off, Micro, Compact, Expanded and Laboratory on the same running World. Observe completed native and physics progression as well as callback rate. Freeze, mark, capture a passive ten-second Engine Lab window and export it. A current-World passive observation leaves the existing simulation configuration intact; the separate reproducible command-line benchmark launches its documented fixtures in fresh processes.

Before a packaged benchmark, launch Open Workbench.cmd once, let its World initialize, and exit normally to populate the generated import/class caches. Close every CyberSand window before the timed fresh-process campaign. For physical measurements, use the packaged guide's matched PowerShell procedure with a fresh output directory for every campaign. Retain the exact application, engine, native provenance, adapter, Windows build and driver version. Keep worker count, renderer, resolution and power/thermal conditions fixed. Use the full registered warmup and complete pair order, run the original verifier, then run Verify Evaluator.cmd again.

The primary mode run has 17 fresh processes and may take 30–60 minutes depending on the machine. Survey and Blueprint observations use distinct outputs and their disclosed smaller sample counts. Keep failed attempts and all p50/p95/p99/max, native-progression and observer results. A zero exit status means the evidence population completed and verified; it does not mean every numerical target passed.

Physical TITAN RTX/NVIDIA behavior, monitor cadence, input feel, preferred density, controller mappings and several-hour creative use still require owner evaluation. No hosted result is presented as that assessment.

## Ranked follow-on work

1. **Resolve recurring Compact actor cost and separate draw/tail failures.** The original Compact campaign's four actor arms exceed budget through their measured processing and draw totals, without the hundreds-of-milliseconds cumulative draw seen in separate adverse arms. Use a prospectively bounded processing-stage investigation for recurring collection/model cost, and the existing source-bound draw probe for the separate rare draw-region observations and ordinary tails. Reproduce on the owner's actual GPU and retain the graphless Micro failure as a distinct causal constraint.
2. **Qualify portable isolation and make readiness diagnosable.** Check the unchanged evaluator on a Windows environment without host-installed SDKs, and resolve the observed host-keytool boundary before claiming clean-host dependency isolation. Add bounded, test-only boundary witnesses to the unchanged deferred-paint and survey predicates before a future registered repair. Record which owner/component remained pending, actual elapsed time and any explicit failure; preserve all current failures and limits.
3. **Qualify sustained use.** Execute a prospectively registered continuous observer lifecycle on a machine meeting the existing preparation bound, including full callback-ring saturation before measurement, off-transition quiescence, stable memory observations, ordinary editing and clean shutdown.
4. **Measure remaining interaction-heavy workloads.** Extend representative performance coverage to the final application versus accepted main, Classic versus alternative workspace presentations, rapid painting, replacement, persistent travel, Strata construction and multiple open panels. Existing functional coverage does not supply those workload distributions.
5. **Refine daily navigation and recovery from owner feedback.** Assess shortcut discoverability, text scale, compact panel legibility and preferences on actual DPI settings. Correct the fine-zoom palette description, which currently says 1.25× even when the actual configured increment differs; the actual zoom behavior already uses the configuration. Add targeted improvements with the same shared camera and transaction contracts.
6. **Admit later programmes deliberately.** Reconcile ObjectShard, collaborative authoring and native-performance changes only after their own acceptance; then undertake Workbench Unification with explicit source and ownership boundaries.

Arbitrary docking, camera interpolation, controller remapping, a document-wide dirty-state model, a construction wizard and trustworthy native/GPU/input-latency metrics remain explicit deferrals. They should be introduced where evidence and ownership are sufficient, without jeopardizing the integrated Workbench.

## Acceptance disposition

| Gate | Disposition | Evidence and limit |
| --- | --- | --- |
| Interaction | Implemented; exercised graphical routes pass | Command access, focus, native authoring, cancellation and persistence routes are exercised. Human multi-hour usability remains unqualified; scripted action counts are not task-time certification. |
| Camera | Pass within exercised source and graphical scope | Shared pick/render transform, 1,728 camera checks per complete platform cohort, native readbacks, fractional/stretch views and presented-pose Follow. Physical DPI/input feel remains an owner check. |
| Workspace | Pass within exercised scope | Six presentations, restored controls, real separate-process preference save/reload, no World-data coupling. Arbitrary docking is deferred. |
| Netgraph accuracy/configuration | Pass within observed source scope | Distinct cadence/tick/publication sources, unavailable quantities labelled, bounded histories and explicit sampling/display rates. |
| Disabled observer | Pass in recorded windows | All recorded Off arms have zero scheduled observer counters and zero boundary deltas. This does not imply zero total application UI cost. |
| Compact observer | **Repair required** | Original Windows actor arms all exceed 0.25 ms; the separate repeat retains a 2.537 ms primary failure and a 1.050 ms cadence-control observation. No threshold is relaxed. |
| Tail latency | **Adverse findings retained** | Windows ordinary mode tails, large-World/publication survey tails and rare draw-region observations remain material. |
| Blueprint | Implemented; limited performance qualification | Optional visual-only guides and precise transforms pass functional checks. Linux and Windows one-pair pilots remain descriptive; Windows p95 +65.23% and p99 +15.22% are adverse. |
| Compatibility | Exercised accepted contracts preserved | No unaccepted parallel programme is imported. Full future integration remains separate. |
| Linux/Windows qualification | Complete current graphical cohorts pass; original failures retained | Linux 4,414 and repeated Windows 4,416 checks; separate Art Linux 1,835 and Windows 1,833. |
| Distribution | Pass within recorded independent Windows scope | Actual uploaded archive downloaded and extracted; seven shipped commands, fresh 25/4,416 graphical cohort and complete original-payload verification pass. Three sampler-availability diagnostics remain disclosed. |
| Portable dependency isolation | **Unqualified on a clean host** | Hosted import invokes the runner's Java keytool. Required tool payload/version checks pass, but the actual host is not SDK-free and fresh native compilation is outside scope. |
| Owner evaluation | Reproducible route supplied | Pinned portable tools, launchers and matched benchmark procedure. Physical Windows/NVIDIA results remain unmeasured here. |
| Sustained lifecycle | **Unqualified** | The sole prospective continuous-soak attempt was refused before execution. Some callback rings are not full at measured-window start; their actual populations are disclosed. |
| Independent review | Completed by all three specialties within stated scopes | Original-byte custody, raw numerical replay, graphical/visual review, source scope and distribution are kept distinct. |

The disposition remains **REPAIR / Draft / HOLD**. The owner can inspect and evaluate the integrated candidate, but it should not be admitted as a performance-qualified foundation until the observer and tail findings are resolved and the outstanding physical and sustained-use coverage is completed. No merge, auto-merge or experimental default activation is authorized.

## Archival source and documentation validation

The final archival revision changes documentation, original screenshots and review records only. Its production application, qualification scripts, runtime inputs and qualification-request epoch remain identical to the frozen application `421376ab` tree. The principal Workbench qualification workflow triggers only on its request file, which is unchanged. Existing unrelated PR workflows can run automatically on archival publication; their runs remain separate from the frozen application performance populations.

The separate documentation-validation workflow pins the exact archival commit and tree, verifies application ancestry and the documentation-only delta, and binds its own workflow checkout to a one-file workflow delta. It runs the existing documentation checker, retained M11 consistency checker, source/runtime-pointer provenance checker, frozen and challenge retrieval fixtures, the focused Workbench retrieval set and whitespace checks. It executes no application engine or performance window. The final PR checks and the exact validation artifact provide the result for that archival revision; runtime execution remains supported by the separate original application artifacts.

The [evidence index](evidence-index.json) distinguishes original artifacts, independent reviews, historical source roles and the finite repeated population. Original CI logs remain in their original Actions evidence rather than being committed as generated logs. The earlier PR description is retained as a dated textual record in [qualification/pr-description-before-final.md](qualification/pr-description-before-final.md), and the development ledger preserves previous failures and engineering decisions.

The first separate archival validation, [run 46307795893](https://github.com/techrote/cybersand/actions/runs/46307795893), passed its exact-source, ancestry, delta and provider-policy guards, then failed the application-to-archive whitespace check: one blank line at the end of this report and six trailing-space Markdown hard breaks in the historical PR description. Its later documentation, provenance and retrieval steps were skipped. The original failure is retained in [the independent review](reviews/archival-validation-first-a.json). The correction removes the extra blank line and normalizes the rendered historical hard breaks while preserving the exact prior public description in [an encoded original record](qualification/pr-description-before-final.json). It changes no application or qualification code. Subsequent validation is a new exact archival-source metadata check, not a repeated engine or performance measurement.
