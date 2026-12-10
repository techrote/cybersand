# 006B genuine production policy and deadline-wait comparison

Disposition: **Experimental / Draft / HOLD**. This report independently replays
the numerical results from the actual, genuinely rebuilt production candidate.
The recommended Windows donor configuration is the narrowly scoped owner
policy with the original `published_poll` helper path. The evidence does not
justify selecting remaining-deadline waiting globally or claiming universal
CPU, frame-time or completion improvements. Both mechanisms remain explicit
default-OFF choices; canonical runtime selection belongs to convergence.

## Exact source, actual work and admission

The actual application and compiled native source are
`02ee99eb882890301af2946c4566ab8b64e587eb`, tree
`8c3a5229c6ff6a66a7dc719cc52637f182871d10`. The genuine producer and targeted
qualification run is
[48586115226](https://github.com/techrote/cybersand/actions/runs/48586115226).
Its 157 native inputs produce the Windows native DLL
`f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad`
and Linux native SO
`f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314`.
The original helper remains the existing high-resolution timer implementation;
no new timer-resolution, process-priority, affinity, spin or backlog policy is
introduced by this comparison.

There are 112 actual application processes: 32 Windows headless, 32 Linux
headless and 48 Windows ANGLE. Each performs 120 warmup ticks followed by 600
measured, authoritative native ticks. Thus the retained population contains
67,200 measured ticks and 13,440 warmup ticks. Every one of the 28 ABBA groups
passes the immutable original numerical, physical-work and policy-scope
readers. This is an actual Main companion with deterministic Wall and
SandWater fixtures, at requested worker populations one and four. It is not
the original Mature or focused Megaflora fixture and does not replace those
qualifications.

The three experiments isolate their assigned changes:

| Experiment | A: reference | B: candidate | Scope |
| --- | --- | --- | --- |
| `owner_priority` | Original `published_poll`, normal owner policy | Original `published_poll`, scoped owner plus one | Windows and Linux controls |
| `owner_wait` | Original `published_poll`, scoped owner plus one | `interruptible_remaining_deadline`, scoped owner plus one | Windows ANGLE only |
| `owner_combined` | Original `published_poll`, normal owner policy | `interruptible_remaining_deadline`, scoped owner plus one | Windows and Linux controls |

The exact order is A1/B1/B2/A2 on one runner per cohort. The Windows owner
policy is verified through actual native API outcomes, read-only owner policy
accounting and conservative paired-clock containment of all measured work.
Restoration precedes normal retirement. Linux reports that the Windows
priority mechanism is unavailable and preserves its ordinary scheduling
policy. Physical identities agree within each group, including exact tick
counts and initial/final hashes. Different worker populations remain separate
groups; no participation differences are normalized away.

The numerical replay invokes the frozen `02ee` driver and readers, verifying
24 imported helper files against that Git source. Complete ZIP, genuine
producer, application-source, process-lifetime and command custody is an
independent qualification responsibility. That separate full outer replay
also passes all 112 processes and 28 groups, preserving the original comparison
values. Its receipt is
`evidence/qualification/production-02ee-all-independent.json`, SHA-256
`20b9e99fdd34888e4546b073f3d28e45fb929d2c501eee7833063e450117138d`.
The numerical replay itself does not claim that larger outer authority.

## Windows ANGLE: reliable native timing with the original helper

![All sixteen policy-only process observations: native timing, cycles and frames](timing-production-policy-angle.svg)

The figure preserves both actual observations per arm. Its
[data table](timing-production-policy-angle.csv) and
[reproduction script](timing_plot_production_policy.py) are retained; this is
visualization of the admitted values, not another statistical admission.

The following results are from **policy only**: the same original 250 us
helper path in all four arms. Paired entries always show both observations,
not a pooled percentile. Cadence uses the 599 native start-to-start intervals;
the separate fixed-work duration includes its original measured window edges.

| Fixture / workers | Native cadence A1 / A2, Hz | Native cadence B1 / B2, Hz | Start-gap p95 A1 / A2, ms | Start-gap p95 B1 / B2, ms |
| --- | ---: | ---: | ---: | ---: |
| Wall / 1 | 59.308 / 59.607 | 60.000 / 59.998 | 59.102 / 59.248 | 17.081 / 17.093 |
| Wall / 4 | 54.484 / 60.017 | 59.998 / 60.000 | 60.663 / 56.100 | 17.050 / 17.080 |
| SandWater / 1 | 57.516 / 57.874 | 59.997 / 59.998 | 51.959 / 52.875 | 17.164 / 17.218 |
| SandWater / 4 | 60.000 / 60.000 | 59.692 / 59.998 | 17.139 / 17.113 | 17.119 / 17.118 |

Wall demonstrates why average cadence alone is inadequate. Its one-worker
reference stays near 60 Hz through catch-up but retains approximately 59 ms
p95 gaps and 44 ms p95 deadline error. The scoped policy reduces those p95
gaps to approximately 17.09 ms and p95 deadline error to 0.773/0.833 ms.
For four-worker Wall, p95 deadline error falls from 42.344/41.050 ms to
0.885/0.782 ms. The opening reference's lower mean cadence is preserved as
host variability; it is not used to advertise a repeatable five-percent speedup.

SandWater with one worker supplies the clearest fixed-work completion gain in
this production cohort. Both references are slow, at 10.421876 and 10.361051 s,
and both candidates complete near the paced minimum, at 9.998715 and
9.997296 s. The mean reference/candidate duration ratio is 1.039353649,
equivalent to **3.94% more fixed-work throughput** within this group. Debt
resets change from 7/6 to 0/0. Gap p99 falls from 63.031/63.694 ms to
26.704/28.240 ms; the worst candidate gap is still 55.048 ms. This is useful
improvement, not a host-independent latency guarantee.

SandWater with four workers already maintains 60 Hz in both references.
One candidate reaches only 59.692 Hz, incurs one debt reset and has a 67.502 ms
worst start gap. This adverse result remains part of the recommendation.
Native computation and other runnable work can still constrain cadence.

These untraced production observations agree with the separate
[same-owner ETW reversal](timing-priority-reversal-report.md): recoverable
Ready-to-Running delay falls while the owner-only priority is applied and
returns when it is restored. This production campaign has no ETW recording
and makes no new per-helper timer-expiration or Ready-latency attribution.

## CPU, frames and retirement costs remain material

The policy-only CPU and frame observations below are not equivalent to a
power measurement. CPU milliseconds are the actual GetThreadTimes deltas;
cycles are the separately witnessed QueryThreadCycleTime deltas. Their
effective accounting resolution is unknown. The frame p95 values describe
the companion's recorded application-frame population, including warmup and
observation. That frame population is broader than the measured 600-tick
owner-accounting window and must not be treated as an identical interval.

| Fixture / workers | Owner CPU A1 / A2, ms | Owner CPU B1 / B2, ms | Owner cycles A1 / A2, billions | Owner cycles B1 / B2, billions | Frame p95 A1 / A2, ms | Frame p95 B1 / B2, ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Wall / 1 | 500.000 / 328.125 | 750.000 / 937.500 | 1.253 / 1.091 | 1.822 / 1.942 | 77.148 / 70.943 | 72.806 / 73.815 |
| Wall / 4 | 250.000 / 296.875 | 125.000 / 125.000 | 0.881 / 1.225 | 1.178 / 1.501 | 81.245 / 72.086 | 72.728 / 92.424 |
| SandWater / 1 | 5437.500 / 5593.750 | 5640.625 / 5703.125 | 14.251 / 13.931 | 15.007 / 15.372 | 96.553 / 96.771 | 97.747 / 97.585 |
| SandWater / 4 | 1390.625 / 1218.750 | 1500.000 / 1156.250 | 3.189 / 3.331 | 3.199 / 3.438 | 99.388 / 99.993 | 115.326 / 98.939 |

Wall's resumption improvement permits more of the original repeated short
polls to run. Its one-worker owner cycles rise about 60.6% across the two
observations, and reported CPU rises from 328–500 ms to 750–938 ms over the
measured interval. Its whole-process CPU observations rise from
73.000/73.547 s to 74.078/75.297 s. Those process counters cover startup and
observer work as well as the measured ticks, so they cannot be divided by the
ten-second tick window or relabelled as its CPU cost. No universal CPU saving
is supported.

The one-worker SandWater benefit costs approximately 7.8% more owner cycles
and 2.8% more reported owner CPU across the two observations. Frame p95 is
about one percent higher. Four-worker Wall and SandWater each retain a
candidate frame-tail regression (92.424 and 115.326 ms respectively). The
mechanism therefore improves native authority and timing without demonstrating
a general rendering or application-frame improvement.

Two policy-only candidate retirements take 46.994 ms (Wall / 1) and
46.901 ms (SandWater / 1); their other candidate retirements take 0.327 and
0.033 ms. All complete normally. These bounded adverse retirements remain
visible instead of being rounded into a general submillisecond shutdown claim.

The Windows accounting limitation is observable in genuine application runs:
an ANGLE remaining-wait Wall / 4 candidate reports **zero CPU milliseconds**
while recording 1,144,233,635 cycles and 600 actual native ticks; a combined
Wall / 4 candidate reports zero while recording 881,757,994 cycles. The
headless cohort has another zero delta with over 1.16 billion cycles. These
are under-resolution or accounting limitations. They establish neither zero
CPU nor a 100% saving. Cycle changes are reported only as cycle changes;
elapsed CPU time, frequency and energy cannot be inferred from them.

## Remaining-deadline waiting is an optional, mixed tradeoff

The ANGLE `owner_wait` experiment holds the scoped owner policy at plus one
in **both** arms. Its reference already runs close to 60 Hz. This is the
relevant incremental wait comparison; comparing the combined arm to normal
policy alone would confound the proven resumption correction with waiting.

| Fixture / workers | Original-poll p95 deadline A1 / A2, ms | Remaining-wait p95 deadline B1 / B2, ms | Mean cycle change, B versus A | Observation |
| --- | ---: | ---: | ---: | --- |
| Wall / 1 | 0.928 / 0.947 | 1.234 / 1.073 | +6.4% | No cadence gain; one candidate frame p95 rises to 87.267 ms |
| Wall / 4 | 0.869 / 0.959 | 1.143 / 1.120 | -6.1% | No cadence gain; zero CPU delta cannot support a saving claim |
| SandWater / 1 | 1.295 / 3.240 | 3.596 / 2.567 | +1.9% | No fixed-work gain; candidate worst gap reaches 61.108 ms |
| SandWater / 4 | 1.073 / 9.262 | 1.148 / 1.298 | -13.1% | Both configurations remain near 60 Hz; reported CPU moves oppositely to cycles |

Windows headless also preserves 60 Hz but generally moves Wall p95 deadline
error from roughly 0.75 ms to 1.1–1.24 ms in the combined arm. That is a
precision regression, even where the cycles decrease. The earlier actual-helper
specimens additionally showed severe full-remaining regressions under
contention and nonmonotonic capped-wait results; those rejected alternatives
remain applicable limits, not erased by this favorable production policy.

The combined ANGLE SandWater / 1 group completes at approximately 60 Hz in
both candidates, against 56.689/56.145 Hz references. Its mean duration ratio
is 1.062662972, but this group has different host observations from the
policy-only group. It does **not** prove that remaining waiting contributes
an extra 2.33 percentage points: the isolated `owner_wait` group shows no
such additional fixed-work gain. Combined Wall / 4 similarly contains an
opening 49.558 Hz reference and a closing 59.998 Hz reference, so its pooled
10.51% ratio is retained as data and not selected as a repeatable gain.

Linux headless supplies genuine owner-thread CPU evidence for the combined
waiting mechanism while both arms remain approximately 60 Hz. The mean CPU
reductions are about 12.2% for Wall / 1, 5.2% for Wall / 4, 1.5% for
SandWater / 1 and 11.5% for SandWater / 4. These are owner-only,
workload-specific observations, not total-process or energy savings. The
Linux priority-only arm is an explicit unsupported/no-op control. The
portable mechanism can remain available for further platform-specific
selection, but the evidence does not justify changing the universal default.

## Selection recommendation and remaining boundaries

For this donor, retain **Windows `owner_plus_one` with `published_poll`** as
the strongest causal, genuinely compiled configuration. It preserves the
original helper and deadline/debt/physical-work policy, has direct reversible
Ready-latency evidence in actual Main, and improves native precision and the
one-worker SandWater fixed-work throughput in the independently replayed
production group. Keep the flag default OFF and document the owner CPU,
frame-tail, heavy-work and shutdown observations above. Promotion remains the
parent/convergence decision after original-route and scientific admission.

Keep `interruptible_remaining_deadline` as a separately identified optional
experiment. Its bounded lifecycle and equal-work controls matter, but it is
not needed to explain the primary resumption mechanism and has no consistent
incremental Windows timing or CPU benefit in the isolated comparison.

The paused-Step path is separately measured in the
[actual Step report](timing-paused-step-policy-report.md). Its material-changing
ANGLE Water route spends 122–138 ms on average inside the original texture
upload call; the current scheduling result cannot be relabelled as a correction
of that separate acknowledgement cost. The subsequent GDS quiescence change
has its own application source and unchanged compiled-input reuse contract;
none of its future outcomes are inferred from this `02ee` campaign.

## Recovery receipts and exact replay

| Cohort | GitHub artifact | Original ZIP SHA-256 | Immutable numerical replay SHA-256 |
| --- | --- | --- | --- |
| Windows headless | `16426791676` | `9d0a4fd17b2b508e0cababbbf959a79d477df8fb44f51e2b547432cad95f40c1` | `396a114c02fb511ced6ec84030bb7a810a8114f58803a56155b89f9c5cf563cf` |
| Linux headless | `16424867862` | `e212fa469ab535b1305b9e41426ba536f1b2822958dc43cbc6debe442ba0bfeb` | `e33bdf334bf000f03eebae8afe55b034fa0bfceba2532a6dcb2889b00855e7d9` |
| Windows ANGLE | `16426648801` | `e92c18e778a3764d3cabe2bf806dd4592a69462dd420b7b6703f51bb92a0d759` | `523c52bdc5bf56611bdead5d40d6a5ada0b3214089fb3aabf2415447dc1ac564` |

Original artifacts and all-member SHA receipts are under
`evidence/hosted/production-48586115226/`. Frozen source helpers are under
`evidence/hosted/production-source-02ee/`; their extraction manifest SHA is
`97b6ea18b9572b3ee97bb206554ed2ac6fb4e2f5a19395900ead6b2a344e6736`.
Each cohort's final replay is under
`evidence/hosted/production-policy-independent-{headless,linux,angle}-final/`,
with complete per-arm p50/p95/p99/worst timing, CPU, cycles, backlog, shutdown
and physical-work data in `production-numerical-replay.json` and
`production-metrics.csv`.

Reproduce a cohort with the checked-in `timing_replay_production_policy.py`,
the immutable `02ee` application helper root, the repository object store,
the retained `cadence-fixed-work/fixed-work-campaign.json` and a new output
directory. The first local adapter erroneously expected the ANGLE-only
`owner_wait` group in headless/Linux; its failed receipts remain retained.
The corrected adapter uses each frozen workflow's actual experiment plan.
No original artifact or observed result was rewritten.
