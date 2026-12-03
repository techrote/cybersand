# Optional NetGraph hosted model qualification

**Disposition: HOLD — PERFORMANCE QUALIFICATION.** The optional successor has now passed its isolated exact-source control/model population on hosted Linux and Windows. These executions load no native World or Rapier runtime and make no production observer-budget, application frame-interval, native-throughput, graphical or continuous-use claim.

## Source and original evidence

[Draft PR #882](https://github.com/techrote/cybersand/pull/882) targets the independently held #849 branch. [Run 47002734954, attempt 1](https://github.com/techrote/cybersand/actions/runs/47002734954) executed server source `0e69a96eacba834e88196567b1e07d388afd3275`, exact tree `91e6a63eae130bc16057096cdf9750d3eac44e8f`. The tree is identical to local checkpoint `4b3597921dee6d1159e97eb3b14c6ed55d77703b`; the six tree-preserving connector-publication mappings are retained in the [machine-readable report](netgraph-model-hosted-qualification.json). Earlier local receipts remain bound to their original local source IDs.

Both original artifact ZIPs were independently downloaded through the authenticated GitHub artifact endpoint, matched against the original API size and SHA256 digest, and extracted for read-only replay. No engine was executed during this recovery.

| Platform | Original job | Artifact ID | ZIP bytes | ZIP SHA256 |
| --- | --- | --- | ---: | --- |
| Linux | [143899484233](https://github.com/techrote/cybersand/actions/runs/47002734954/job/143899484233) | `15670991621` | 16,047 | `4d3a1192ee6b8b591d33953ba2ec67e942d660be5382969f0063ad3401782a58` |
| Windows | [143899484849](https://github.com/techrote/cybersand/actions/runs/47002734954/job/143899484849) | `15671175358` | 16,390 | `9ef392b2ad61d9fb9e46d9e1503654c1cb500b958c896aba6e2c4b476fc42457` |

## Actual control and identity results

| Population | Linux | Windows |
| --- | ---: | ---: |
| Existing control fixture | 50 / 0 failures | 50 / 0 failures |
| Mode, scheduling, freeze/export and independent scalar statistics fixture | 467 / 0 failures | 466 / 0 failures |
| Python observer-tool tests, as recorded in original job logs | 52 tests passed | 52 tests passed |

The one-check platform difference is the existing Linux-only `/dev/full` export-refusal assertion. Both runs preserve all other assertions. The earlier 465-check local fixture omitted the two evidence-output assertions; the hosted population does not weaken or substitute for it.

Recovery re-executed the unchanged strict report reader against the downloaded logs and JSON, including original exit status, absence of engine errors, exact counts, pinned reported engine, headless display and empty screenshot inventory. All six input SHA256 values match the committed files in the published tree, source status is clean, and each case log/report/export hash matches its original receipt. Before/after hashes of all fixture inputs and executable payloads match.

Both platforms used `4.7.stable.official.5b4e0cb0f`. The pinned Linux engine is SHA256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`. Windows binds both the graphical executable `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` and its console wrapper `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`; the independently authenticated archive receipt is retained. These engine identities do not imply that a native application runtime was loaded.

## Separate model elapsed-wall measurements

Each host executed six fixed saturated 512-entry callback rings, four balanced baseline/candidate pairs per population, 100 warmups, and 2,000 repeated refreshes per arm. Baseline is the original #849 model and candidate is the bounded newer-to-older statistics scan. Every paired result has exactly equal eligible statistics. The units below are microseconds per model statistics refresh, not observer time per engine callback.

| Callback spacing | Eligible entries | Linux original → candidate µs | Windows original → candidate µs |
| --- | ---: | ---: | ---: |
| 1,000 µs | 512 | 58.11825 → 58.50125 | 97.70450 → 96.90725 |
| 16,667 µs | 512 | 57.94900 → 58.40675 | 97.52150 → 96.71925 |
| 33,333 µs | 300 | 44.05150 → 34.92750 | 73.06950 → 58.31300 |
| 100,000 µs | 100 | 31.61900 → 13.68350 | 50.07725 → 22.94625 |
| 225,000 µs | 45 | 27.59925 → 7.23250 | 43.99200 → 12.05150 |
| 1,000,000 µs | 10 | 25.21450 → 3.12550 | 38.31325 → 5.15050 |

The expired-history populations show the intended bounded scan reduction on both hosts. All-eligible populations retain their actual results: small increases on hosted Linux and small decreases on hosted Windows. No stable general benefit is claimed for those full ten-second populations. All four ratios and absolute times per population are retained; no outlier is removed, and results are not pooled across hosts or earlier local attempts.

## Admission boundary

The original [production numerical disposition](netgraph-performance.md) remains binding, including #796 adverse observations, #849 Windows budget exceedances, missing Windows Micro measurement, incomplete Laboratory actor cohort, frame-interval tails and the original precondition-refused twenty-minute attempt. This focused qualification demonstrates exact model/control behavior and a model-only computational reduction. It does not resolve production costs dominated by separate acquisition, presentation or drawing regions.

The ordinary A+B+C Workbench excludes this optional code and remains independently admissible. Later, separately sourced Windows Micro/Laboratory execution and full contemporary continuous use completed; their exact sources, original artifacts and remaining performance HOLD are recorded in [Windows results](netgraph-windows-results-table.md) and [continuous qualification](netgraph-continuous-qualification.md). Those later runs do not relabel this isolated model campaign or its source. Physical Windows/NVIDIA acceptance remains outside hosted execution.
