# Admission 007 botanical performance selection

6 December 2026 UTC. Experimental / Draft / HOLD. This is a cumulative evidence reduction, not a production performance pass.

## Decision

Retain the earlier #945 baseline dispatcher (`5e8e6b2f80a40c41bad7323a9f3a13754389f167`) for further qualification. The Admission 007 frozen implementation `023fd847a904a1e05d549acd3de6c7178445145a` restores that dispatcher. Do **not** select B1 or B2.

The decision is intentionally conservative: B1 has broad forest active gains but botanical rest/tail and earlier fungal regressions; B2 reduces the fungal regression but introduces an adverse forest tail. Ordinary-material gates are not the reason for rejection and remain unchanged.

## Hosted B1/L2 campaign — independently reduced

Run 47552595270, source `642c1e7d6ab7079338d4d3d4bc62993864257358`. Each row below is a retained matched control/candidate ABBA group. Ratios >1.0 are candidate/control throughput; tail ratios are candidate/control latency. Every listed group concluded its matched reducer successfully; this does not imply cumulative admission.

| Population | Workers | Active throughput | Active p95 | Active p99 | Rest throughput | Rest p95 | Rest p99 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Forest 512x512 | 1 | 1.057249 | 0.940821 | 0.937259 | 1.003387 | 0.997222 | 0.997429 |
| Forest 512x512 | 4 | 1.070602 | 0.931469 | 0.932203 | 0.988744 | 1.019391 | 1.031401 |
| Forest 1024x1024 | 1 | 1.041728 | 0.952701 | 0.932905 | 1.054013 | 0.930100 | 0.966705 |
| Forest 1024x1024 | 4 | 1.056838 | 0.938187 | 0.935032 | **0.909128** | 1.097324 | 1.086372 |
| Forest 2048x1024 | 1 | 1.033646 | 0.965260 | 0.960655 | 1.009595 | 0.987627 | 0.995462 |
| Forest 2048x1024 | 4 | 1.042072 | 0.951302 | 0.949517 | 0.993622 | 1.017241 | 1.001684 |
| Forest 4096x1024 | 1 | 1.028782 | 0.968797 | 0.962117 | 0.997480 | 1.009674 | **1.125408** |
| Forest 4096x1024 | 4 | 1.046345 | 0.953972 | 0.952572 | 1.004658 | 0.995777 | 0.944457 |
| Forest 8192x1024 | 1 | 1.021104 | 0.968670 | 0.970430 | 1.034004 | 0.963534 | 0.957759 |
| Forest 8192x1024 | 4 | 1.049822 | 0.940629 | 0.935937 | 0.989284 | 1.015537 | 1.013931 |
| Fungal 512x512 | 1 | 1.023180 | 0.966025 | 0.968255 | 1.002585 | 0.918495 | 0.933702 |
| Fungal 512x512 | 4 | 1.023004 | 0.968438 | 0.964151 | 0.996203 | 0.989510 | 1.044304 |
| Fungal 1024x1024 | 1 | 1.077141 | 0.920517 | 0.917593 | 0.956725 | 1.048662 | 1.047985 |
| Fungal 1024x1024 | 4 | 1.024080 | 0.973527 | 0.977032 | 1.019524 | 0.970194 | 0.913232 |
| Fungal 8192x1024 | 1 | **0.984655** | 1.002288 | 0.994874 | 1.046088 | 0.954005 | 0.954587 |
| Fungal 8192x1024 | 4 | 1.027752 | 0.967459 | 0.958672 | 1.000658 | 0.998378 | 1.019581 |
| Rested-cut recovery 2048x1024 | 1 | 1.055258 | 0.936191 | 0.939130 | 0.970523 | 1.035081 | 1.064321 |
| Rested-cut recovery 2048x1024 | 4 | 1.054957 | 0.937709 | 0.944416 | 0.970117 | 0.981651 | 0.967793 |

The completed hosted campaign therefore does not reproduce the earlier local four-worker fungal collapse, but it exposes different adverse botanical populations. Preserve both datasets rather than selecting whichever allocation is favourable.

The earlier retained local B1 fungal 8192x1024 w4 cohort recorded active throughput retention 0.909337146 and active p99 ratio 1.132223. This remains adverse evidence. It is not erased by the hosted B1 w4 fungal group above.

## Ordinary-material B1 matrix

The registered ordinary artifact in run 47552595270 remains healthy for B1: all tuple identity checks pass, minimum active-liquid throughput retention is **0.989057731** (512x512, four workers), and maximum active-liquid p99 ratio is **1.038674232**. These clear the existing 0.95 median-retention and 1.10 p99 limits. The historical adverse #887/closure populations remain retained and are not waived.

## B2 discrimination

B2 source `8825f6c9314ad5c772668dd1761018f9def6473b` restricts specialized dispatch to woody materials. Its retained local discrimination reports:

| Population | Active throughput vs #945 | Active p99 ratio | Rest throughput |
|---|---:|---:|---:|
| Forest 512x512 w1 | 1.041439 | **1.112472** | 0.975442 |
| Fungal 8192x1024 w4 | 0.954450 | 1.030176 | 1.063939 |

B2 reduces B1's earlier local fungal penalty, but it does so while retaining a fungal active regression and introducing an adverse forest tail. It is not cumulatively stronger than the baseline.

## Selected-baseline large-world population

The selected baseline's original run 47510979262 remains the principal large-world timing population, and is source-matched to frozen 023fd847 by the native tree identities above. The retained 8192x1024 groups all report equal visited work and qualified matched comparisons:

| Population | Workers | Active throughput | Rest throughput | Disposition |
|---|---:|---:|---:|---|
| Forest 8192x1024 | 1 | 1.051119 | 1.005226 | PASS |
| Forest 8192x1024 | 4 | 1.028169 | 0.998703 | PASS |
| Fungal 8192x1024 | 1 | 1.057422 | 1.095788 | PASS |
| Fungal 8192x1024 | 4 | **0.987615** | 1.032065 | PASS with adverse active observation retained |

For the largest forest, retained active latency ratios are approximately p50/p95/p99 0.960/0.945/0.945 at one worker and 0.964/0.980/0.980 at four workers. The fungal four-worker active retention below unity remains an adverse observation even though the matched group completed and exact work is preserved.

## Same-hardware ordinary tail adjudication

The historical Material Renaissance AMD EPYC 7763 failure remains immutable: active_liquids 512x512/four workers recorded p99 ratio **1.1119136211877647** above the 1.10 trigger, with all three candidate p99 repeats above all three controls. That observation remains historical FAIL.

A later selected-baseline run provides a genuinely matched same-hardware repeat rather than a favourable-hardware substitution. Run 47510979262, artifact 15929979341, allocation 4 reports **AMD EPYC 7763 64-Core Processor**, four logical CPUs/affinity 0..3, supported_host=true, source `5e8e6b2f80a40c41bad7323a9f3a13754389f167`, and unchanged ordinary registration (three repeats, 512/1024/2048, one/four workers). The repeated active_liquids 512x512/four-worker result is:

- throughput retention **0.9858388479018267**;
- p95 ratio **1.032684913432483**;
- p99 ratio **1.0068244090826448**;
- exact setup/final tuple identity;
- all three repeats deterministic.

Across that same AMD allocation the minimum ordinary throughput retention is **0.9858388479018267** and maximum p99 ratio is **1.0530537464919683**. The registered numeric/identity gates pass and no tail review is requested. This is current passing evidence for the selected baseline on the previously adverse processor class; it does not relabel the earlier 1.111913621 failure.

## Frozen-source native identity

The selected baseline `5e8e6b2f80a40c41bad7323a9f3a13754389f167` and frozen Admission 007 implementation `023fd847a904a1e05d549acd3de6c7178445145a` have identical native implementation trees:

- `native/include`: `d6c0d28bfcceec1ad2a049e1ba54b7387e7b802c`
- `native/src`: `31811d85ae53669f6b9dc0d0dfb637dd4e07cc78`

Their native bench trees differ only because Admission 007 adds qualification apparatus. Therefore the selected baseline's original ordinary, exactness and botanical timing populations are source-matched to the frozen native implementation rather than merely ancestry-adjacent.

## Remaining cost investigation

The retained instrumented forest prefix observed 31,964,754 no-op cache hits, 25,147,577 literal botanical visits, 15,691,314 planner calls, 30,706,493 blocked growth attempts and 29,774 growth writes. The dominant avoidable-looking work remains repeated blocked proposals/planning rather than successful mutation.

The baseline already retains conservative radius-one planned-read reuse, zero-credit/no-donor early exit, terminal-growth fast handling and disposable no-op certificates. A further planner/proposal-elision change is **not** selected in Admission 007 because proving a proposal redundant across woody, colony and fungal rules without changing RNG, dependency observations or future mutation requires a new exact-trajectory campaign. Closing the admission with an unqualified speculative optimization would be weaker than selecting the proven baseline.

## Selection

- B1: **NOT SELECTED** — mixed botanical regressions despite forest active gains.
- B2: **NOT SELECTED** — mitigates fungal penalty but retains fungal regression and adverse forest tail.
- Baseline #945 dispatcher: **SELECTED FOR FURTHER QUALIFICATION**, not production-qualified.
- Ordinary 0.95 retention / 1.10 p99 gates: unchanged.
- Historical botanical and ordinary adverse populations: retained.
- No material law, eight-byte Cell, catalogue identity, scheduler threshold or biological trajectory is changed by this selection.
