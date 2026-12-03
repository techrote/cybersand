# Independent AMD ordinary-material tail interpretation

**The affected final-source group still requires HOLD.** Independent reduction
of the two actual archives reproduces p99 ratios **1.1119136211877647** for
historical `6571e79c` and **1.11289273209581** for final `5818657`, both above
the unchanged 1.10 trigger. Median semantic throughput retention for this group
is respectively **96.1327925681%** and **97.7099363674%**, above the separate
95% floor. The tail requirement has not been resolved by the newer campaign.

## Sources, intervals and independent checks

The sole condition in this comparison is active liquids, 512×512, four
requested and observed workers, seed 807, 32 warmup ticks and 128 measured
ticks. Both jobs report AMD EPYC 7763, four hardware threads, the same Linux
kernel/platform string and the same GCC 13 apparatus configuration. Those
fields identify equivalent recorded processor/platform conditions; they do
not establish the same physical host, controlled frequency or absence of
external scheduling effects.

The historical original ZIP comes from retained commit
`f61556f05881d45bf77b1080b2c68396f1ff3510`, artifact 15672553848, run
[47004333542](https://github.com/techrote/cybersand/actions/runs/47004333542).
It is 184,311 bytes with SHA-256
`f5b587879908fd479c8ddd5738770a34a2ff70c008af3ec6b54fb93b24e13105`.
The final original ZIP is artifact 15701189590 in run
[47066389080](https://github.com/techrote/cybersand/actions/runs/47066389080),
185,210 bytes with SHA-256
`10e47639604e2c402538a7dd70ef4e86c394d69d6e758d85842f35fe61828027`.
Both use registered ordinary control
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`.

The independent reader rehashes all seven members of each actual ZIP, reads
all 1,536 original tick intervals for these twelve native processes and
recomputes every percentile, summed native duration and semantic throughput.
The original producer order is preserved in each campaign:
baseline 0, candidate 0, candidate 1, baseline 1, baseline 2, candidate 2.
No timing is rerun and no other world, worker or processor population is pooled.

All twelve processes preserve the same setup and final tuple digests and
counted work: 7,571,256 visited cells, 4,404,848 moved cells, 8,192 scheduled
cores and 7,050,240 Water quantity. All have 256 maximum/mean active blocks,
28 resident chunks, zero botanical/nano cells and no zero-work tick. The
completed tick index advances from 32 to 160, covering ticks 33–160. No
epoch-wrap tick lies in that interval. These are equal aggregate work/state
observations, without a claim of instruction-level or phase-time equality.

The complete candidate native input inventory is identical between historical
`6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b` and frozen final
`58186571629d0eba0cd9616b14b04b60921c77a5`. Both artifacts also record the
same probe source and the same baseline/candidate executable SHA-256 values.
The candidate is recorded as
`f08445866d069a82b159a0768279da5d0db7bec42344f9e8490c3153bc20dd38`.
The actual executable bytes are not members of these two timing ZIPs, so this
cross-campaign statement concerns their authenticated producer identity
receipts. It does not claim a new raw executable comparison from these ZIPs.

## Every original repeat

All latency figures are milliseconds. The original p50 is rank 64 of 128,
p95 rank 122, and p99 rank 127. Thus each per-repeat p99 is the second-largest
tick observation in its short semantic window.

| Campaign | Role/repeat | Semantic ticks/s | p50 | p95 | p99 | Worst |
|---|---|---:|---:|---:|---:|---:|
| Historical | Baseline 0 | 173.027813 | 5.796162 | 6.104884 | 6.357525 | 6.359379 |
| Historical | Candidate 0 | 165.061978 | 5.933136 | 6.703557 | 7.075867 | 7.216202 |
| Historical | Candidate 1 | 167.702020 | 5.977871 | 6.281262 | 7.121700 | 7.468334 |
| Historical | Baseline 1 | 170.570673 | 5.893853 | 6.297655 | 6.404904 | 6.434625 |
| Historical | Baseline 2 | 171.702053 | 5.818521 | 6.154573 | 6.907891 | 7.584472 |
| Historical | Candidate 2 | 161.407865 | 5.997527 | 8.162390 | 9.177832 | 9.198534 |
| Final | Baseline 0 | 173.347152 | 5.748616 | 6.172425 | 6.491606 | 7.257103 |
| Final | Candidate 0 | 167.352289 | 5.976750 | 6.400321 | 7.396363 | 7.766210 |
| Final | Candidate 1 | 160.904249 | 6.102525 | 7.080344 | 7.589791 | 7.704220 |
| Final | Baseline 1 | 171.274586 | 5.815742 | 6.287494 | 6.646070 | 7.437238 |
| Final | Baseline 2 | 169.017095 | 5.830654 | 6.831041 | 8.104272 | 9.224478 |
| Final | Candidate 2 | 168.336131 | 5.966932 | 6.245899 | 6.455002 | 6.479426 |

## What the scatter establishes

The historical p99 samples are separated: every candidate p99 exceeds every
baseline p99. The final samples overlap. Final candidate repeat 2 is below
all three baselines, while final baseline repeat 2 exceeds all candidates.
Only four of nine cross-role p99 comparisons have the candidate above baseline
in the new campaign, versus nine of nine historically. These counts describe
the samples; they are neither a replacement admission metric nor independent
statistical trials. The registered median-of-repeat p99 ratio still exceeds
1.10 and must retain its original disposition.

The worst tick also changes sides: historical candidate maximum 9.198534 ms
exceeds baseline 7.584472 ms; final baseline maximum 9.224478 ms exceeds
candidate 7.766210 ms. Selecting the most favourable repeat or replacing the
registered median ratio with those maxima would change the question.

The p50 separation is more stable. Within each campaign every candidate p50
is greater than every baseline p50, and the ratio of their per-role medians
is 1.027386685 historically and 1.027684859 finally. Both campaigns retain
lower candidate median semantic throughput. These observations are consistent
with a small steady per-tick cost accompanied by variable latency tails.
They do not isolate extra rule computation, cache locality, dispatch-frame
cost, worker coordination or host scheduling as the cause. No native phase,
hardware-counter or scheduling trace in these archives resolves that choice.
An explanation based solely on periodic epoch clearing is inconsistent with
the unchanged interval's lack of an epoch rollover.

The evidence warrants continued corrective engineering and the existing tail
HOLD. It supports neither a causal attribution to host noise alone nor a
claim that the remaining tail difference has been eliminated. Three short
repeats per source, dependent simulation tick timings and uncontrolled host
effects do not justify a strong population-level significance claim.

The executable reader and complete machine-readable reductions are
`review-ordinary-tail-repeats.py` and
`ordinary-tail-independent-repeat-review.json` in this directory. A's full
final-source ordinary review remains separately retained at hosted source
`881177d0248fb5ef806f235e447bb0c97255849c`; this independent review adds the
bounded historical comparison rather than replacing it.
