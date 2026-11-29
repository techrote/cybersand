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
