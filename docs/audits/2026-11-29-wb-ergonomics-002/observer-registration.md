---
title: WB-ERGONOMICS-NETGRAPH-002 prospective observer registration
status: Approved design
document-kind: evidence
scope: Prospective mode budgets and evidence boundaries before successor candidate measurement
last-reviewed: 2026-11-29
---

# Prospective observer registration

Registered before measuring the successor implementation on 29 November 2026.
Frozen predecessor application: `38771d6935d2cd8ba87c9b55582e564a60e2ca98`;
qualification run: <https://github.com/techrote/cybersand/actions/runs/46225885026>.
The original Windows failure and adverse tails are retained without amendment.

| Mode | Mean observer CPU-side elapsed wall region per measured callback | Paired median callback interval overhead | Paired native throughput loss |
| --- | --- | --- | --- |
| Off | No scheduled collection, formatting or draw work | Control | Control |
| Micro | <= 0.10 ms | <= 5% | <= 5% |
| Compact | <= 0.25 ms, unchanged | <= 5%, unchanged | <= 5%, unchanged |
| Expanded | <= 0.50 ms | <= 5% | <= 5% |
| Laboratory | <= 0.75 ms | <= 5% | <= 5% |

Observation stays at most 5 Hz with an actual 96-entry timestamped ring.
Callback intervals use a separate bounded 512-entry ring. Distribution refresh
is at most 1 Hz; text and graph presentation is at most 2 Hz. These ceilings
are disclosed, not treated as actual achieved cadence. Slow hosts retain the
real timestamps and gaps, and no data is selectively discarded for being slow.
Micro omits graphs; the other modes retain complete ring values.

Every full matched campaign retains four balanced fresh-process pairs per
registered workload, a 60-second warmup, full populated history witnesses and
12-second measurement windows. Paired descriptive 95% intervals that cross a
5% target remain inconclusive. The observer region includes scheduled sampling,
statistics, presentation-model preparation and draw command submission; sampling
is a subset and must not be added twice. Explicit snapshot/export actions occur
outside benchmark windows. GPU/system work outside these regions is excluded
and requires whole-frame/throughput inspection.

Report p50/p95/p99/max and stall counts for each arm. Investigate positive p95
or p99 changes even when the median gate passes; no tail threshold is invented
after seeing candidate results. A hosted Windows software-renderer result is
not a TITAN RTX result. Fresh owner-matched runs retain hardware/renderer and
source identities. Smaller pilot samples qualify their execution only, not all
four-pair acceptance targets.

No mode budget may be relaxed in response to its measured result. If a mode
fails, retain its result and repair or explicitly HOLD that mode.

## Evidence-driven detail-work repair

Epoch 7 application `d641c62184bc6bc06285b4282bcfbc40a826f32c` retains all
observations. Every Windows Micro primary arm exceeded its prospective
0.10-ms budget: ordinary 0.1580–0.1708 ms/callback and actors 0.2100–0.2366.
Actor sampling alone cost 0.1318–0.1488 ms/callback. These failures justify
removing detailed work which that presentation cannot show; they do not justify
changing the observation cadence, thresholds or original evidence.

The repair gives scheduled Micro/core/full observations explicit availability
profiles. Micro retains every callback interval and real 96-entry native and
publication history, while skipping unused percentile recomputation and
expanded-only collection/validation. Compact retains its shown percentiles
and core values; Expanded/Laboratory retain full detail. Unobserved fields
become unavailable, never stale values relabelled current. Pure diagnostic
snapshots remain pure; explicit full captures and detailed mode transitions
can refresh complete data outside scheduled measurement. All original budgets,
60-second warmup, actual full-history witnesses and four balanced pairs remain
unchanged. The next source-matched campaigns evaluate the repaired source.

## Evidence-driven presentation repair after epoch 8

Epoch 8 source `7219ebc20cbcea983f720b9fb6a1081b70580fab` retains the next
Windows failures. Micro ordinary observer means were 0.09224–0.10204 ms and
actor means 0.09462–0.10432 ms per callback: three of the eight enabled arms
exceeded the unchanged 0.10-ms budget. Its two-line presentation and draw
regions still made a material contribution. The 2048-square Compact breadth
arms cost 0.2662–0.3084 ms, and graph-bearing draw diagnostics retained large
frame tails and rare roughly 0.33-second first-chart-label regions.

Before measuring the next candidate, register this bounded implementation
change. Micro's scheduled **display** refresh is at most 1 Hz, explicitly shown
as `basic obs<=5Hz ui<=1Hz`; the other modes retain at-most-2-Hz presentation.
Every callback interval, actual sample timestamp and 96-entry history remains
observed as before, with the unchanged at-most-5-Hz data collection. Explicit
mode/capture/freeze operations retain their immediate refresh behavior. This
is a fixed, disclosed presentation policy, not load-dependent filtering or
slower sampling that can conceal an adverse interval. Its tradeoff is up to
one second between ordinary Micro text updates. The ordinary Workbench's
direct simulation and busy-state controls remain independently live.

For chart-bearing modes, prepare exact positive-width line quads and indices
at the existing presentation rate and submit one triangle array per chart.
The pinned engine's positive-width multiline implementation otherwise expands
each segment into its own retained canvas command. Preserve the existing
one-local-pixel flat-ended geometry, UI-scaled thickness, invalid-sample gaps,
colour and clipping. Cached text ascent may be prepared alongside text, but
that preparation remains in the same measured observer processing region;
moving lazy shaping out of `_draw` is not itself a cost reduction claim.

All original numeric budgets, four-pair schedules, actual full-history
witnesses, 60-second warmup and measured windows stay unchanged. Retain the
old results and evaluate total observer cost, paired frame/native effects and
tails again. A source-supported reduction in canvas commands does not prove
that a driver/atlas stall is eliminated. Pixel parity and enlarged-scale visual
checks are required before admitting the altered graph renderer.

## Compact presentation repair after epoch 9

Register the next Compact policy before any successor measurement. Application
`cbf0a87821aa68844930c201e1e846249c9b11aa` retains its original source-bound
results. In the Windows 2048-square survey, Compact observer means were
0.35281–0.35704 ms per callback, above 0.25 ms. Processing cost approximately
235–237 microseconds per callback, including 59–60 for sampling and 166–167
for presentation; drawing added 116–122. Actual display rates were
1.75–1.81 Hz, with callback rates 5.66–5.75 Hz. Scheduled presentation and
drawing therefore dominate this measured workload. These are elapsed wall
regions, not CPU execution time or additive independent native stages.

The successor fixes Compact's scheduled display ceiling at **1 Hz**, matching
Micro's existing presentation policy. Expanded and Laboratory retain **2 Hz**.
The visible Compact footer and diagnostic snapshot disclose the selected
ceiling. Every actual callback interval, at-most-5-Hz observation, 96-entry
sample history and Compact percentile remains unchanged. Explicit mode,
capture, reset and freeze operations retain their existing immediate semantics.
There is no automatic health-state redraw exception or load-dependent filtering.
The tradeoff is a nominal one-second text/graph display interval, with additional
delay possible when the application itself stalls; direct Workbench status and
busy controls remain independently live.

Keep all observer budgets, paired 5% targets, 60-second warmups, original
history witnesses, twelve-second primary windows and balanced schedules
unchanged. This change targets demonstrated recurring presentation work. It
does not claim to remove the rare draw-region stalls retained in the normal
diagnostic and Laboratory arms, or the separate Micro essential-sampling
failure. Those require their own investigation and final-source disposition.

## Frozen failure decomposition

The predecessor Windows Compact ordinary arms cost 0.276–0.299 ms per callback.
The usual actor arms cost 0.283–0.295 ms; one arm cost 2.555 ms. The usual draw
submission cost was approximately 0.37–0.42 ms per refresh, while collection
was approximately 0.19–0.21 ms per refresh. The actor outlier's draw region
averaged 4.893 ms per call. Original records cannot determine whether that
outlier was scheduling preemption or actual drawing work.

Ordinary Windows median paired p50 overhead was +0.0216%, native throughput
loss +0.3915%, but p95 overhead was +70.7436% (all four pairs positive). Median
success does not erase these adverse tails. The proposed engineering separates
observation from visible refresh, reduces copying/shaping/allocation and caches
bounded graph geometry. It does not change native pacing or authority.

## Prospective breadth survey

Before any successor breadth measurement, add a separate Compact Off/On survey:
two balanced pairs each for `paused_small`, `large2048` and `active_publication`.
The first is a blank paused 512² World; the second is an actor-free 2048² World
with a bounded falling-Water region and floor; the third is an actor-free 512²
World with the existing native continuous Sand-source control. The active
publication arm must show material serial advancement during measurement.
All use the same 60-second warmup, actual full 96-entry history, 12-second window,
fixed two native workers and source-bound graphical custody as the main campaign.

The paused arm must retain zero completed ticks during the measured window;
its native-throughput effect is **not applicable**, never a fabricated zero-loss
pass. It exercises Resume/Pause/single-step only after measurement. Two pairs
are descriptive survey evidence, not the four-pair registered acceptance test.
No distribution or negative outcome is silently removed. Native actor/UI/paint,
replacement, persistent and Strata functional tests do not qualify performance
for those interactions. The passive current-World capture provides an owner
route for those remaining performance cases; automatic timed interaction
campaigns are explicitly deferred.

The first development active-publication pilot failed its serial-advance witness:
the existing powder source deliberately stops after 600 native ticks, before the
60-second warmup ends. That original failure is retained. The corrected survey
explicitly re-arms through the unchanged existing control only when its copied
owner receipt reports an armed but inactive source, at most once per second and
64 times per process. Both arms use this same finite sequence policy. Receipts
must prove actual insertion and material publication during measurement; rearm
timestamps and the unchanged 600-tick cap are verified. This is an explicit
fixture apparatus correction, not a native implementation or budget change.
