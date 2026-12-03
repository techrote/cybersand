---
title: Workbench production completion — optional NetGraph disposition
status: Current
document-kind: audit
scope: Recovered original NetGraph measurements, retained failures and isolated statistics successor evidence
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [netgraph-measurements.json]
---

# Optional NetGraph: HOLD — PERFORMANCE QUALIFICATION

Keep NetGraph and its Engineering Lab observer outside the ordinary A+B+C
Workbench candidate. The recovered #849 measurements do not meet the existing
performance requirements. The small optional statistics improvement below is
independently reviewable; it does not qualify any production mode or replace an
original failed result.

The complete recovered per-arm metrics, source/runtime identities, original
artifact links, elapsed-wall subtotals, interval distributions and failed-arm
records are in [netgraph-measurements.json](netgraph-measurements.json). This
report describes read-only recovery of old measurements separately from new
model/control executions.

## Authenticated original evidence

The original [#849 campaign](https://github.com/techrote/cybersand/actions/runs/46767083098)
executed source `8f44c4fda235bdf9b845cc4792b37e524d078694`, tree
`c62529bdf382bc23ceaf2f39f7815dea38ff8e24`. Its 13 jobs comprise eleven successful
jobs and two failed jobs. A successful matched-campaign job establishes completed
functional measurement, not acceptable numerical results.

Eleven original evidence ZIPs were downloaded and checked against the exact
GitHub byte counts and SHA-256 digests. The unchanged source-bound
`benchmark.verify` reader reproduced every arm metric and error in all eleven
benchmark summaries. The unchanged `draw_probe.verify` reader reproduced all
ten diagnostic arms and their subregion reductions. Neither replay runs an
engine, rewrites the original summary nor creates a new performance window.
The 1.49 GB engineering evaluator was not downloaded for this numerical review.

| Original failure | Recovered original cause and scope | Consequence |
| --- | --- | --- |
| [Windows Micro preparation](https://github.com/techrote/cybersand/actions/runs/46767083098/job/143071699654) | `git lfs pull` returned zero but its original log reports `Access is denied` while creating the native Windows DLL. The subsequent verifier correctly refused the absent object. | Zero measurement windows. This is an input-materialization failure, not a measured Micro regression. |
| [Windows Laboratory observation](https://github.com/techrote/cybersand/actions/runs/46767083098/job/143071699653) | `actors-pair4-off` failed `ordinary native Workbench startup` before its timed window. Its process exited 1. NetGraph was Off. | Fourteen measured arms preceded the failure; fifteen attempts were recorded out of seventeen registered arms. Actors retain only three complete pairs. Underlying startup cause remains unclassified. |

The Laboratory failure does not justify dropping its failed attempt, relaxing
readiness or adding the missing arm from another run. Ordinary Laboratory has
four complete pairs; actor Laboratory remains unqualified. The Micro failure
does not justify weakening exact runtime verification or retrying unrelated
permission failures as service timeouts.

## Distinct populations and unchanged requirements

| Recovered population | Measured arms | Interpretation |
| --- | ---: | --- |
| Primary modes including separate cadence controls | 116 | Six complete 17-arm campaigns plus fourteen measured Laboratory Windows arms. Windows Micro has none. |
| Linux and Windows workload surveys | 24 | Two pairs each for paused small, 2048² and active publication; descriptive only. |
| Separate Blueprint pilots | 4 | One fixed-order pair per platform; descriptive only. |
| Windows draw diagnostics | 10 | Forward/reverse instrumented and ablated observations; no acceptance substitution. |
| Total inventory | 154 | Distinct recorded windows; not a pooled statistical sample. |

The original budgets remain Micro 0.10, Compact 0.25, Expanded 0.50 and
Laboratory 0.75 ms per measured engine callback. The 5% paired median frame
interval overhead and native-throughput-loss targets are unchanged. The original
four-pair descriptive intervals crossing 5% remain inconclusive. No threshold,
denominator, workload, warmup or sample-coverage requirement was changed.

Windows has **four budget exceedances among 23 measured primary enabled arms**;
the absent Micro population and incomplete Laboratory population remain explicit.
Linux has zero budget exceedances among its 32 primary enabled arms, with other
uncertainties retained below. The separate Windows Expanded cadence control
exceeds its 0.50 ms budget at 0.737859 ms/callback; it is not added to the primary
23-arm denominator. The separate Windows paused survey also exceeds the Compact
budget at 2.760629 ms/callback.

## Windows numerical disposition

Observer values below are the median and minimum–maximum across the indicated
enabled arms. p95/p99 effects are medians across the corresponding OFF/ON pairs.
The full p50 and native-throughput descriptive intervals remain in the JSON.

| Mode and workload | Complete pairs | Observer mean ms/callback: median [range] | Paired p95 effect | Paired p99 effect | Retained finding |
| --- | ---: | --- | ---: | ---: | --- |
| Compact ordinary | 4 | 0.17877 [0.17666–0.24029] | +49.56% | +5.86% | Mean within budget; p95 worsens in every pair. |
| Compact actors | 4 | 0.24880 [0.24214–0.25525] | −13.23% | +12.73% | Pairs 1 and 4 exceed 0.25 ms; native-loss interval crosses 5%. |
| Expanded ordinary | 4 | 0.23839 [0.22538–1.01598] | +69.07% | +74.87% | Pair 4 exceeds 0.50 ms; p50 interval crosses 5%. |
| Expanded actors | 4 | 0.29677 [0.29607–4.59627] | −18.75% | +8.84% | Pair 4 exceeds 0.50 ms; native-loss interval crosses 5%. |
| Laboratory ordinary | 4 | 0.37129 [0.35483–0.43017] | +69.56% | +25.47% | Mean within budget; p95 and p99 worsen in every pair. |
| Laboratory actors | 3 | Individual means 0.45743, 0.43014, 0.43715 | Unqualified | Unqualified | Original actor pair 4 startup failed; no complete-cohort claim. |
| Micro | 0 | Unmeasured | Unmeasured | Unmeasured | Exact-input preparation failed before engine measurement. |

Compact actors' native-throughput loss is +2.04%, with descriptive interval
−2.25% to +5.49%. Expanded actors' median loss is −0.54%, with interval −4.41%
to +10.13%. These remain inconclusive despite their medians being below 5%.
Expanded ordinary p50 has median −0.55% but interval −0.78% to +9.54%.
No favorable median cancels an exceeded per-arm observer budget or an adverse
tail. Ordinary Compact's p95 effects range from +12.93% to +69.80%; ordinary
Laboratory p95 effects range from +27.17% to +74.76%.

Both Windows large-World survey pairs retain adverse p95/p99 effects; their
medians are +47.95%/+10.56%. Active-publication survey medians are
+79.68%/+7.28%. The Windows Blueprint pilot records p50 +1.63%, p95 +12.54%,
p99 +3.40% and native loss +0.32%. Its single pair supplies no general effect,
confidence interval or target pass.

## Linux numerical disposition

| Mode | Ordinary observer range, ms/callback | Actor observer range, ms/callback | Remaining primary issue |
| --- | --- | --- | --- |
| Micro | 0.03233–0.03569 | 0.05666–0.06884 | No original mean-budget or primary median-target exceedance in this sample. Physical and sustained coverage remain absent. |
| Compact | 0.03152–0.03403 | 0.06220–0.06746 | Ordinary p50 +5.57%, descriptive interval +0.82% to +9.50%: inconclusive. |
| Expanded | 0.06556–0.07171 | 0.13361–0.14639 | Original mean budgets and primary median targets within this sample; ordinary p95 remains adverse in every pair. |
| Laboratory | 0.07047–0.07524 | 0.15885–0.17650 | Ordinary p50 +4.36%, interval +2.86% to +8.17%: inconclusive; ordinary p95/p99 adverse in every pair. |

Linux Blueprint is another independent single-pair pilot: p50 +7.14%, p95
+6.62%, p99 +7.17% and native loss −0.11%. It is not an acceptance result.
All survey and pilot observations retain their original smaller populations.

The #796 predecessor remains a separate, adverse historical reference:
[its immutable numerical disposition](https://github.com/techrote/cybersand/blob/16ec87059af34637e33e438fa556a6f6792d2689/docs/audits/2026-11-29-wb-ergonomics-002/numerical-disposition.md)
retains 191 distinct arms, nine Windows primary budget failures among 32 enabled
arms, all four original Compact actor failures, the 4.73237 ms Micro observation,
the 2.53716 ms repeated Compact observation, adverse Blueprint tails and the
inconclusive 9.18% Laboratory actor native-loss observation. #849 was not a fresh
same-host comparison against #796 or accepted main. Comparing their two failure
counts cannot establish a controlled causal speedup.

## What the elapsed-wall regions establish

The recovery adds normalized original presentation, acquisition and model
subtotals without changing the registered total. Sampling and presentation are
inside scheduled processing; acquisition/model are inside sampling. They must
not all be summed. Draw-command submission is separate. The sum of scheduled
processing plus draw submission is still divided by actual measured callbacks,
including callbacks with zero observer work.

| Original exceeded primary arm | Processing ms/callback | Draw submission ms/callback | Original total |
| --- | ---: | ---: | ---: |
| Compact actors pair 1 | 0.201927 | 0.053327 | 0.255255 |
| Compact actors pair 4 | 0.202444 | 0.047741 | 0.250185 |
| Expanded ordinary pair 4 | 0.168259 | 0.847723 | 1.015982 |
| Expanded actors pair 4 | 0.229254 | 4.367014 | 4.596268 |

The original instrumented draw diagnostic still contains a 298,995 µs first
chart-label region. The corresponding reverse-order instrumented observation
has no comparable event. These wall regions cannot distinguish CPU execution,
preemption, waiting, font internals, driver behavior or physical GPU execution.
The primary graphless Micro historical failure also remains relevant. The data
do not establish a graph-only or font-only cause.

Label shaping and unchanged-text reuse, indexed chart geometry, packed history
copying and bounded phase deferral are already present in #849. This mission
does not claim their mere presence has solved the measured problem. Required
observations, explicit capture, freeze/export isolation and no scheduled work
while Off remain covered by the original verifier and the focused control tests.

## Independent optional statistics correction

Implementation checkpoint:
`3744e9b34f4df8704f0a41c56ecf4b80fbd4dbb4`, directly on #849. No shared
Workbench, native runtime, Rapier, material, renderer or ordinary A+B+C file is
changed. The production change is eight lines in
`workbench_netgraph_model.gd`; the other source changes supply its scalar
regression, reproducible development benchmark and original-evidence reader.

The existing statistics refresh visited every stored callback each second,
including hundreds already outside the ten-second window on slow hosts. The
corrective scan begins with the newest callback and stops at the first expired
timestamp. `observe_frame` records strictly increasing timestamps and resets
on rollback, so the eligible set is the same contiguous tail. Sorting, percentile
interpolation, inclusive cutoff, actual window duration, strictly-greater-than
50 ms stall count and retained history remain unchanged.

The exact pinned Godot 4.7 isolated mode/control fixture passed **465 checks with
zero failures**, including **346 new scalar-statistics and history-immutability
checks**. Cases cover empty, partial, saturated, wrapped, expired, exact-cutoff,
irregular, long-gap and rollback populations. The independent oracle scans all
entries oldest first and does not share the candidate's early exit. The fixture
uses five exact control/model files and the retained class cache; it loads no
native Workbench. Headless success does not establish graphical pixel parity,
actual Windows operation or native performance. The observer-tool Python
regressions passed **46 tests**.

The pinned Linux model benchmark used four balanced baseline/candidate pairs,
2,000 refreshes per arm and six fixed saturated 512-entry rings. The exact
candidate file hashes match the implementation checkpoint. Values below are
medians of each arm's mean refresh cost, in microseconds. This is a model
microbenchmark, not a per-engine-callback measurement or application gate.

| Synthetic callback spacing | Eligible entries | Original µs/refresh | Candidate µs/refresh | Paired candidate/original range |
| --- | ---: | ---: | ---: | --- |
| About 1 ms | 512 | 71.199 | 77.261 | 0.813–1.290 |
| About 16.667 ms | 512 | 73.629 | 73.059 | 0.920–1.086 |
| About 33.333 ms | 300 | 64.150 | 40.819 | 0.487–0.898 |
| About 100 ms | 100 | 46.912 | 24.122 | 0.471–0.526 |
| About 225 ms | 45 | 32.204 | 10.932 | 0.204–0.430 |
| About 1 s | 10 | 28.016 | 3.612 | 0.126–0.149 |

The expired-history fixtures support a reduction in this specific interpreted
scan. The all-eligible fixtures show no stable benefit and retain the adverse
1 ms median. The shared host was running other missions; these small model
measurements do not prove production frame pacing. Earlier 4.7.2 development
measurements and setup failures are separately recorded, never pooled or
substituted for the pinned result. This correction cannot resolve the separate
hundreds-of-milliseconds drawing observations by itself.

## Historical continuous preflight and remaining admission gates

The original 20-minute protocol remains Laboratory 720 seconds, Off 120 seconds
and Compact 360 seconds on the real actor workshop, with full required histories,
bounded ten-second records, exact source/runtime checks and normal completion.
Its original attempt never entered the engine because the unchanged 2 GiB
MemAvailable pre-copy guard refused it; its missing exact triggering value is
not reconstructed.

At this mission's recorded preflight, 2026-12-02 23:38:44 UTC, MemAvailable was
1,978,781,696 bytes, below 2,147,483,648. No contemporary soak engine or phase
was started. The shorter model/control executions are not a substitute. The
source fixture's initial missing-class-cache refusal, an editor import killed
with exit 137, and a generated development-driver indentation refusal are retained
as setup failures, separately from the later pinned control pass. The import's
termination cause is not established by its exit code alone.

Before any optional diagnostic admission, retain the independent ordinary
Workbench and preserve the unchanged original requirements. The subsequent
Windows Micro/Laboratory populations and full contemporary continuous campaign
are recorded separately below; those completed executions do not erase this
earlier preflight refusal. Remaining gates include exceeded Compact/Expanded
budgets, adverse tails and inconclusive matched intervals, a controlled
current-main/#873/#796/#849 comparison, full callback-ring saturation where
required, interaction-heavy/workspace performance and physical Windows/NVIDIA
owner evaluation. No diagnostic default should be activated meanwhile.

The local documentation, repository, historical M11 and both retrieval checks
reported absent inputs in the intentionally sparse checkout. M11 stopped at
the missing retained manifest, and both retrieval populations stopped at seven
missing current corpus documents. These are environment-limited gates, not
claimed passes; original log hashes and exit codes are retained in the JSON.
The complete-checkout hosted documentation and provenance checks remain required
for the optional branch. Only this report and its measurement JSON are intended
for adoption into the cumulative Workbench audit; diagnostic code stays on its
separate optional candidate.

## Hosted isolated model follow-up

[Run 47002734954](https://github.com/techrote/cybersand/actions/runs/47002734954)
subsequently passed exact-source control/model fixtures on Linux (50 + 467
checks) and Windows (50 + 466 checks), plus 52 Python tests on each. The
[downloaded and independently replayed hosted evidence](netgraph-model-hosted-qualification.md)
records the exact published source/tree, original artifact identities and all
model-only paired timings. This follow-up preserves every original adverse
result above and does not change the production performance HOLD.

## Contemporary original Windows Micro and Laboratory recovery

The frozen optional source `2ea6f12fd5fd6b80a9a3a36192e53ddaedcc09c7` completed both original Windows populations in [run 47004034640](https://github.com/techrote/cybersand/actions/runs/47004034640): 17 Micro and 17 Laboratory arms. Original-reader replay authenticates both complete summaries without rewriting them. All eight primary enabled Micro means meet 0.10 ms and all eight Laboratory means meet 0.75 ms. The two separate cadence controls retain their original scope and denominator.

**The optional candidate remains HOLD — PERFORMANCE QUALIFICATION.** Laboratory actor p50 overhead is +2.728% median with a descriptive interval [−0.452%, +7.324%], crossing the 5% target. Ordinary Laboratory p95 overhead is +43.650% median with all four pairs adverse; ordinary Micro p95 median is +29.615%. The corresponding p99 and all adverse actor pairs remain in the full report. Required owner histories are full, while actor callback rings are not saturated. Historical Compact/Expanded failures, broader interaction populations and physical owner acceptance remain separate unresolved gates. No causal predecessor speedup is inferred.

See [complete source-bound Windows successor report](netgraph-windows-successor-qualification.md) and [original measurements, custody and all per-arm metrics](netgraph-windows-successor-qualification.json). This distinct 34-arm population is never pooled into the original #849 154-arm recovery or the historical #796 population. The ordinary Workbench adopts this audit only, with diagnostic application code excluded.

## Completed contemporary continuous-use campaign

The exact optional source `8855a059a47f44a8f74b2721f06e65240b4dd6fa`
completed all 1,200 registered seconds in [run 47015075067](https://github.com/techrote/cybersand/actions/runs/47015075067).
The original fourteen-file archive was independently downloaded and hashed;
the unchanged committed reader reproduced its untouched summary and preserved
every original file. Actual timed duration was 1,200.195157 seconds: Laboratory
720.048660, Off 120.082456 and Compact 360.064041. All 521 checks and 123 scheduled
observations completed, with native/mechanical progression at every observation,
full enabled endpoint histories, zero Off observer work and normal teardown.

The single pre-copy memory reading was 15,345,065,984 bytes against the unchanged
2,147,483,648-byte threshold; real full-history warmup was 60.008589 seconds.
See [continuous qualification and limits](netgraph-continuous-qualification.md)
and [original source/receipt/inventory bindings](netgraph-continuous-qualification.json).
This newly registered driver does not claim byte equivalence to the unavailable
historical driver. Hosted software-rendered continuous execution is not a matched
performance campaign or physical owner acceptance. **Optional NetGraph remains
HOLD — PERFORMANCE QUALIFICATION**, with all adverse Windows tails, the
Laboratory actor 5% interval crossing and older failures retained.

## Remaining matched coverage

The [compact numerical table and exact per-arm derivation](netgraph-windows-results-table.md) cover 32 primary arms plus two separate cadence controls on the same optional source; its Off arms are not fresh matched accepted-main, #873, qualified #796-Off or #849 predecessor comparisons. All 34 registered arms use fixed Overview and Blueprint off. The ordinary cohort **does test the 512×512 Water dam/pool/U-tube setup with actors removed**; this exact fixed-warmup cohort does not by itself qualify separately registered active Water/Wave versus settled regimes. Remaining matched requirements include those cross-source baselines, fresh Compact/Expanded successor populations, saturated actor callback rings, camera movement, painting/editing, workspace transitions, Blueprint on/off, and explicit capture/freeze/export costs. Functional checks of those operations do not supply their matched performance evidence. The [completed continuous result and original receipt bindings](netgraph-continuous-qualification.json) also use fixed Overview, Blueprint off and no authoring loop; their serial 720-second Laboratory, 120-second Off and 360-second Compact sequence and full enabled endpoint histories do not fill the omitted matched conditions. Physical Windows/NVIDIA acceptance remains separate. These explicit coverage limits preserve **HOLD — PERFORMANCE QUALIFICATION** without delaying the ordinary Workbench.
