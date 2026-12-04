# Original Windows Micro and Laboratory successor qualification

**Disposition: HOLD — PERFORMANCE QUALIFICATION. No diagnostic application code is admitted to the ordinary Workbench.**

This report records the separately executed original Windows populations on optional #882. A successful Actions job establishes complete execution and valid evidence; the numerical budgets and other admission requirements remain separately assessed. Historical #796/#849 adverse results remain in `netgraph-performance.md` and `netgraph-measurements.json`.

## Source, original protocol and archive custody

- Executed source: `2ea6f12fd5fd6b80a9a3a36192e53ddaedcc09c7`; tree `58440adbcb5d52c6c2b6c471b1c88d2d0ac48726`.
- [Source-bound run 47004034640, attempt 1](https://github.com/techrote/cybersand/actions/runs/47004034640).
- The original `benchmark.py`, measurement driver, `common.py`, engine helper and stock/safe environment remain byte-equal to #849 `8f44c4fda235bdf9b845cc4792b37e524d078694`. The accepted exact LFS materializer replaces the failed Micro input-preparation route without altering a workload or performance assertion.
- Each mode registers 17 fresh-process arms: four balanced Off/On pairs in each of the ordinary water and actor workshops, plus one separate native-2-Hz cadence control. Every measured arm retains the original 60-second warmup and 12-second window, two native worker request, 96-entry required owner history, fixed Worlds, settings, viewport, camera and Blueprint Off.
- Original observer budgets are Micro 0.10 ms and Laboratory 0.75 ms per actual engine callback. Primary frame-p50 overhead and native-throughput loss targets remain 5%. Four-pair bootstrap intervals are descriptive; they are not a population-level guarantee.
- The original denominator includes every measured engine callback, including zero observer-cost callbacks. Historical `cpu`-named counters are elapsed-wall regions. Nested acquisition/model/sampling/presentation regions must not be added together; draw submission is separate. These are not operating-system CPU, physical GPU, scanout or input-to-display timings.

## Micro completed population

[Windows Micro job 143904145294](https://github.com/techrote/cybersand/actions/runs/47004034640/job/143904145294) completed all **17 of 17 arms**, with no functional evidence errors. Its downloaded original archive is artifact `15671534560`, 2,486,654 bytes, SHA-256 `1c6ca4125c7f86bec61d8c14bd4af78cfe580e4a42749a40481f876826c2baff`. Original-reader replay reproduces the summary without rewriting it; summary SHA-256 is `93a02923bb85429d3ef453312ee73f388fd4ef66dd0d42c4a806df5a8377f7fc`.

All **eight primary enabled arms meet the 0.10 ms observer budget**. The separate cadence control is 0.055056338 ms/callback and remains outside that eight-arm denominator. Both ordinary and actor primary p50/native targets are within the original in-sample diagnostic target.

| Workload | Observer mean range, ms/callback | Paired p50 overhead, median [descriptive 95%] | Native-throughput loss, median [descriptive 95%] |
| --- | ---: | ---: | ---: |
| Ordinary | 0.077009–0.081500 | -0.667% [-1.264, +0.354] | +1.419% [-0.367, +2.257] |
| Actors | 0.084972–0.089629 | -0.601% [-1.555, +0.572] | -1.032% [-2.061, +0.781] |

**Adverse tails remain.** Ordinary p95 overhead has a +29.615% median, with individual pairs +59.187%, +62.953%, −0.108% and +0.043%. Ordinary p99 overhead has a +7.042% median and reaches +75.513% in one pair. Actor p95 overhead has a +2.856% median and reaches +31.998%; actor p99 median is +0.998%. The intervals, all individual pairs and every absolute distribution are retained in the accompanying original summary. These results do not establish that the model change caused or resolved those tails.

| Enabled arm | Observer mean, ms/callback | Callback p50, ms | p95, ms | p99, ms | Worst, ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| ordinary-pair1-on | 0.077991 | 111.740 | 180.827 | 200.170 | 200.889 |
| actors-pair1-on | 0.087139 | 171.202 | 310.408 | 324.478 | 325.078 |
| ordinary-pair2-on | 0.077009 | 110.673 | 185.480 | 200.128 | 201.865 |
| actors-pair2-on | 0.089629 | 172.798 | 321.480 | 381.126 | 488.667 |
| ordinary-pair3-on | 0.077509 | 110.675 | 113.852 | 175.328 | 200.284 |
| actors-pair3-on | 0.086268 | 171.346 | 321.062 | 324.229 | 325.805 |
| ordinary-pair4-on | 0.081500 | 110.505 | 113.955 | 193.326 | 198.233 |
| actors-pair4-on | 0.084972 | 168.132 | 298.419 | 314.875 | 319.126 |

Every enabled Micro arm preserved its required 96-entry owner history. Ordinary callback rings were full at 512 entries. Actor rings were **not saturated**: starts 337/340/341/349 and ends 409/410/412/421. The original 60-second warmup requirement did not require a full 512-entry callback ring, so this population is not relabeled as saturated-history or continuous-use qualification.

## Laboratory completed population

[Windows Laboratory job 143904145799](https://github.com/techrote/cybersand/actions/runs/47004034640/job/143904145799) completed all **17 of 17 arms**, including the fourth actor pair and separate cadence control missing from the original #849 attempt. Its downloaded original archive is artifact `15676350595`, 2,736,295 bytes, SHA-256 `a3ec26908e5ad2eb52d4f72c66df67c235deb35ae5d97da4dfefe74a67e6ce3d`. Original-reader replay is exact and leaves the original summary unchanged; summary SHA-256 is `12eabaed843bbb6c61c3534b80b41fc8a364474bc786e91981186f22378a5937`.

All **eight primary enabled arms meet the 0.75 ms observer budget**. The separate native-2-Hz cadence control is 0.276713043 ms/callback, outside that primary denominator. Both native-throughput targets and ordinary p50 meet the original in-sample criterion. **Actor p50 remains inconclusive against the 5% target:** its +2.728% median has a descriptive interval reaching +7.324%.

| Workload | Observer mean range, ms/callback | Paired p50 overhead, median [descriptive 95%] | Native-throughput loss, median [descriptive 95%] |
| --- | ---: | ---: | ---: |
| Ordinary | 0.360432–0.374011 | -0.135% [-1.097, +1.713] | -2.528% [-5.815, +4.909] |
| Actors | 0.414537–0.466259 | +2.728% [-0.452, +7.324] | -3.689% [-7.471, +0.563] |

**Ordinary frame-time tails remain adverse in every pair.** P95 overhead is +43.650% median, descriptive interval [+16.221%, +65.038%], with individual values +58.349%, +28.952%, +16.221% and +65.038%. P99 overhead is +10.119% median, interval [+2.422%, +38.054%]. Actor p95/p99 medians are −7.709%/−8.342%, but individual adverse pairs reach +22.504%/+63.421%; those results are retained rather than hidden by the medians.

| Enabled arm | Observer mean, ms/callback | Callback p50, ms | p95, ms | p99, ms | Worst, ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| ordinary-pair1-on | 0.365372 | 144.397 | 262.510 | 273.212 | 274.132 |
| actors-pair1-on | 0.466259 | 224.105 | 241.934 | 412.937 | 601.585 |
| ordinary-pair2-on | 0.360432 | 142.057 | 264.316 | 353.052 | 364.559 |
| actors-pair2-on | 0.414537 | 225.178 | 234.264 | 240.954 | 241.233 |
| ordinary-pair3-on | 0.374011 | 140.775 | 259.996 | 308.775 | 368.978 |
| actors-pair3-on | 0.452907 | 222.978 | 286.938 | 387.633 | 393.579 |
| ordinary-pair4-on | 0.372756 | 144.294 | 264.922 | 268.252 | 268.885 |
| actors-pair4-on | 0.415074 | 226.223 | 241.010 | 304.250 | 374.447 |

All enabled Laboratory owner histories remain full at 96 entries. Ordinary callback rings start at 426/426/425/429 and finish at 512. Actor rings start at 272/273/276/275 and finish at 326/327/330/329. Thus the required owner-history population is complete, but this original fixed-warmup campaign does not establish saturated callback histories throughout either workload.

## Admission scope

Both originally blocked Windows populations now execute completely on their exact successor source: **34 measured arms, including 16 primary enabled arms, all 16 within their original observer budgets**. The two separate cadence controls are not added to the primary budget denominator. This is a distinct contemporary population; it is not pooled with the historical #849 154-arm recovery or the historical #796 observations.

The optional successor remains **HOLD — PERFORMANCE QUALIFICATION**. Laboratory actor p50 remains inconclusive against 5%, and substantial adverse Micro/Laboratory frame-time tails remain. Historical Compact and Expanded failures were not rerun by this narrow recovery and remain unresolved. The original 20-minute historical attempt remains a resource-precondition refusal. The separately reviewed contemporary full-duration protocol subsequently completed 1,200.195157 seconds on distinct source `8855a059a47f44a8f74b2721f06e65240b4dd6fa` in [run 47015075067](https://github.com/techrote/cybersand/actions/runs/47015075067). Its [completed continuous-use result and independent unchanged-reader replay](netgraph-continuous-qualification.md) remain separate evidence; they do not replace this report's matched population, supply missing performance evidence or establish byte equivalence to the unavailable historical driver.

The ordinary Workbench remains independently reviewable with diagnostics excluded. These results establish neither a same-host causal speedup over a predecessor nor physical owner acceptance. All elapsed-region subtotals, per-arm native rates, process RSS, raw Off and On distributions, original registrations/acquisition receipts, engine identity and extracted-file hashes are retained in [netgraph-windows-successor-qualification.json](netgraph-windows-successor-qualification.json). The raw archives remain available from the linked source-bound run.
