# Original AMD host-screen preregistration

Date: 2026-12-03. Protocol: `MATERIAL-CLOSURE-003-ORIGINAL-AMD-SCREEN-001`.
Disposition: **Draft/HOLD**. This is a bounded supplementary experiment.

The first hosted three-source comparison, run 47062397189, completed all 108
processes on AMD EPYC 9V74. It passed the unchanged numerical thresholds in its
three-condition subset, but frozen `6571` did not reproduce the old tail failure
there. The original adverse processor was **AMD EPYC 7763 64-Core Processor**.
The 9V74 result and all of its raw observations remain retained separately.

Before requesting another host, this protocol registers at most **four additional,
sequential standard GitHub-hosted `ubuntu-24.04` allocations**. There are no custom
labels, regions, providers, runner variables or hardware-specific routing. Every
allocation first records the exact reported processor and run/source identity.
All allocation receipts, including unsupported or incomplete outcomes, are kept.
There are no manual reruns; the job is eligible only on run attempt 1.

The first exact CPU-model match to the original 7763 runs the already reviewed,
unchanged three-source counterbalance. That ends the protocol regardless of a
favourable, adverse, failed or incomplete numerical result. A different or unknown
processor is recorded as `unsupported-host`; no timed workload is run on it.
After allocation four the protocol ends even if the target was never allocated.
A later allocation requires the exact bytes and digest of every preceding
unsupported-host receipt. A matching-host receipt, source/plan mismatch, omitted
receipt, wrong ordering, or fifth allocation is refused. The commander retains
the actual API run/job/artifact identities beside each original receipt before
requesting the next allocation.

The source and apparatus contract is frozen in
[`tail_host_screen_plan.json`](../../../../tools/material_convergence/tail_host_screen_plan.json).
It fixes the candidate at `c6ec40d9608d5dcac75b21d959b0288a495e746f`, the material
reference at `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`, and the original ordinary
control at `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. It also fixes both execution
helper hashes, GCC 13, seed 807, 32 warm-up ticks, 128 measured ticks, twelve
counterbalanced repeats, and cases 512/four workers, 1024/four workers and
512/one worker. The existing full 108-process driver is invoked unchanged.
Its median floor remains 0.95 and p99 review threshold remains 1.10.

Host screening has no performance acceptance status. A green unsupported-host
job means only that an allocation was recorded. The result keeps full registered
ordinary qualification, production admission and physical owner acceptance
false. Successful allocation or a favourable subset cannot waive the historical
requirement, replace the botanical population, authorize runtime publication or
select the experimental native architecture.
