# Matched native performance at cumulative checkpoint 001

The cumulative native implementation retains the large cold-start and resting-world gains over accepted main. It also has repeatable Linux sparse-island and ordinary reactive costs relative to #815 alone. Those adverse measurements remain in the admission record.

This report covers application source `20f7486413eae49c62dc81b59a6f006b1daac6d9`, before later test, harness and publication corrections. Both native production subtrees remain separately authenticated during integration. A later source identity must not be substituted for this executed checkpoint.

## Complete source and measurement custody

The four controls are accepted main `7b991938a2b66e3d82e062873eac654eada02282`, native donor #815 `dcb3d450e14232cea143ff8b2227b9e9f2792c05`, admission donor #800 `485cb89e7e50bdddb7681abfc6b271ed430cfc84`, and cumulative source `20f7486413eae49c62dc81b59a6f006b1daac6d9`. Original build-input ledgers, executable identities and matching arguments are retained in the archives.

Linux completed 414 paired timing observations, 48 lifecycle observations and 96 worker-scaling observations. Windows completed 414, 72 and 96, respectively. Every timing group contains three complete repetitions. Reported p50/p95/p99 values are medians of run-level quantiles; they are not pooled tick percentiles. Individual maxima, all adverse groups and each worker/lifecycle repetition are preserved in [the complete numeric summary](matched-native-performance.json) and original artifacts.

- [Linux original execution](https://github.com/techrote/cybersand/actions/runs/47003623589/job/143906639407); [immutable observations](https://github.com/techrote/cybersand/actions/runs/47003623589/artifacts/15673732762).
- [Independent Linux archive analysis and bounded repetition](https://github.com/techrote/cybersand/actions/runs/47011050440); [analysis archive](https://github.com/techrote/cybersand/actions/runs/47011050440/artifacts/15674239153).
- [Windows completed execution](https://github.com/techrote/cybersand/actions/runs/47007575825/job/143916721572); [observations and executable owner comparison](https://github.com/techrote/cybersand/actions/runs/47007575825/artifacts/15674393956).

The original Windows comparison launcher failed to load a PowerShell hashing command. Its first repair reached another process-exit reporting failure. The second repair owns the actual process handle, reads both output streams, enforces the original finite timeout and verifies explicit process completion. All sixteen native executable bytes remained unchanged. The actual shipped comparison launcher then ran from a fresh extraction directory with spaces and an unrelated working directory. Neither failed attempt is relabelled as passing.

The Linux native timing host reported Intel Xeon6975P-C and four logical processors. Windows used a GitHub-hosted Windows2022 runner. No result in this report is an owner's Ryzen/TITAN observation. Six requested workers on a hosted runner do not establish scaling across six physical cores.

## Cold and settled simulation

Mixed2048, six requested workers, first120 measured ticks, no warmup. The conditions below are native transient masks, not physical actors. Values are milliseconds.

| Transient masks | Linux main p50 | Linux cumulative p50 | Windows main p50 | Windows cumulative p50 |
| ---: | ---: | ---: | ---: | ---: |
| 0 | 22.783 | 11.646 | 31.330 | 14.667 |
| 1 | 36.661 | 12.559 | 47.152 | 15.944 |
| 10 | 60.578 | 13.706 | 62.240 | 17.621 |
| 5 | 60.901 | 13.170 | 62.512 | 16.545 |

After250 warmup ticks, another120 ticks were measured under the same native conditions.

| Transient masks | Linux main p50 | Linux cumulative p50 | Windows main p50 | Windows cumulative p50 |
| ---: | ---: | ---: | ---: | ---: |
| 0 | 9.809 | 9.252 | 10.757 | 9.763 |
| 1 | 11.077 | 9.367 | 12.443 | 10.250 |
| 10 | 10.994 | 9.373 | 12.391 | 10.361 |
| 5 | 10.981 | 9.340 | 12.382 | 10.197 |

Wave512 with six requested workers measured Linux cold1.471→1.258ms and warm1.495→1.354ms, and Windows cold1.551→1.400ms and warm1.530→1.354ms. These native semantic tick measurements do not measure rendering, physics progression or drawn-frame cadence.

Against #815 in its own matched pairs, Linux Mixed cold p50 changes ranged approximately−0.04% to+2.10%, and warm−0.70% to+2.67%. Windows cold changes ranged+0.19% to+1.64%, and warm−0.81% to+1.57%. The numeric file includes the separate cumulative samples for each predecessor pair; a candidate observation from one pair is not reused as another pair's result.

Native resting-world improvements remain large. At8192² on Linux, the no-temperature sleeping specimen changed0.276780→0.011302ms p50. At16384² on Windows, it changed1.3282→0.0640ms. Windows temperature-enabled sleeping p50 changed1.2997→0.0641ms; the corresponding active-island specimen changed5.0658→3.5994ms. These are bounded native lifecycle specimens with32 observed ticks and explicit capacity, not claims about ordinary graphical Workbench capacity.

Windows16384² active teardown changed353.6995→131.2878ms without temperature storage and1171.9493→250.3565ms with it. Lifecycle allocation, reservation, temperature creation and destruction are reported separately.

## Regressions and architectural disposition

The first matched Linux campaign found sparse-island p50 costs of4.72–7.51% and CPU costs of4.78–7.25% versus #815. Ordinary reactive CPU costs ranged0.82–4.31%; p50 costs ranged0.94–4.51%. Cumulative performance was generally much closer to #800 on these specimens, which localizes the interaction without proving a cause.

A separate host repeated four sparse-island and six reactive groups using the exact archived binaries and original complete windows:60 observations, each source/executable/tick inventory verified. The island p50 penalties were7.41%,9.69%,8.06% and7.83%; process CPU costs were6.38–9.04%. Reactive p50 changes were+1.81% acid,+4.62% lava,+0.52% combustion,+4.66% layered,+2.78% compound and+8.14% blast. Its CPU costs ranged1.22–5.77%. This second population is retained separately, not pooled with the initial host.

Actual GCC-generated World function bodies differ between the two archived builds:436 shared function symbols,135 normalized instruction-text differences and37 size differences. The immutable object/disassembly evidence identifies a compiler-layout/code-generation interaction as an investigation hypothesis. Normalized disassembly similarity or difference is not semantic equality and does not establish performance causation.

The broad Linux island regression did not reproduce under the hosted Windows LLVM build: island p50 changes versus #815 ranged−0.69% to+0.25%. Windows reactive p50 changes ranged−0.60% to+2.11%; the combustion observation was+2.11%. Windows process CPU values are quantized and the raw records preserve that limitation.

The accepted-main combustion comparison still carries a cost: Linux CPU10.151673→10.344656s (+1.90%) and p5018.290→18.637ms (+1.90%); Windows p5018.874→19.201ms (+1.73%). This does not erase the predecessor's approximately1.5% combustion CPU observation. No combustion law was changed to recover a benchmark.

Optional removal of unused release-only serial fingerprint code was investigated on a separate branch. Its Linux experiment worsened island and reactive timings despite a smaller executable, so it is excluded from the principal foundation. Broad bulk-cell installation and derived activity-capacity alternatives also remain isolated; their local or partial evidence is not promoted to cumulative qualification.

## Worker scaling

Each cell below is the candidate's median p50 in milliseconds across three complete observations. Cold and warm windows remain separate. More requested workers can lower latency while consuming more process CPU.

| Workload and host | 1 worker | 2 workers | 4 workers | 6 workers |
| --- | ---: | ---: | ---: | ---: |
| linux Mixed2048 cold | 21.746 | 15.600 | 12.056 | 11.454 |
| linux Mixed2048 warm | 15.788 | 13.604 | 9.742 | 9.152 |
| linux Wave512 cold | 1.733 | 1.248 | 1.370 | 1.345 |
| linux Wave512 warm | 1.657 | 1.262 | 1.357 | 1.357 |
| windows Mixed2048 cold | 31.280 | 18.256 | 14.606 | 14.589 |
| windows Mixed2048 warm | 20.277 | 11.631 | 9.740 | 9.758 |
| windows Wave512 cold | 2.183 | 1.437 | 1.345 | 1.329 |
| windows Wave512 warm | 2.112 | 1.407 | 1.306 | 1.279 |

Linux Wave512 reached its best observed latency at two workers in this campaign. Windows Mixed2048 warm latency was effectively flat between four and six. The original worker records preserve actual participation, process CPU and full measured durations. These results support keeping worker adjustment available rather than declaring a universal best count.

## Native memory findings

Persistent cell storage remains eight bytes. The native lifecycle estimates show bounded metadata growth relative to accepted main:131,152 additional owned bytes at8192² and524,368 at16384², approximately0.016–0.023% in the applicable specimens. This is separate from process RSS, address-space reservation and allocator retention.

Linux8192² retired RSS above the pre-World sample increased by roughly4.4MiB in the matched lifecycle observations. Without temperature storage, the values were approximately66.2→70.8MB above process start; with temperature they were200.8→205.2MB. The completed World destruction and retained process allocation are different measures; this is not sufficient to diagnose a leak.

Windows16384² native owned estimates were approximately2.278GB without temperature and2.815GB with it; live process RSS was approximately2.283GB and2.821GB. Cumulative live RSS rose roughly0.65MB, while post-destruction RSS was0.2–1.1MB lower in those specimens. No cross-platform memory equivalence is claimed from these different allocator outcomes.

The separate [published Workbench observation](published-workbench-observations.md) reports actual Godot static memory, process working set/commit and graphical transitions. It explicitly lacks native live/peak allocation attribution. Those graphical observations and these equal-tick native lifecycle measurements must remain distinct.

## Admission scope and next checkpoint

The selected prepared-capture implementation independently preserved exact identities and reduced the measured capture pass, with complete local balanced observations and adverse total-builder tails retained in [admission evidence](admission.md). It does not itself establish complete owner Place/Reset/Restore latency.

The initial published cumulative Workbench exposed two expensive host-observation spans per admission and an incompatible test assumption about runtime-provenance format. That source-bound result is preserved in the separate observation audit. A corrective publication path requires its own exact source, complete build ledger, matching runtime qualification and complete admission measurements.

The250ms Mixed2048 owner objective remains unproven. The candidate stays Draft/HOLD; these completed native measurements support the foundation's computational benefit while preserving explicit Linux regressions, publication/admission work and physical owner acceptance as separate decisions.
