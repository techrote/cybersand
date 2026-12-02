---
title: Material Renaissance performance registration
status: Current
document-kind: contract
canonical-for: [material-renaissance-performance-registration]
scope: Prospective unchanged-workload regression gate and separately measured new-material workload matrix
last-reviewed: 2026-11-30
related-documents: [../../systems/materials-and-rule-kernels.md, ../../operations/testing-validation-and-replay.md]
---

# Material Renaissance performance registration

This registration is committed before the integrated paired campaign. It does
not report performance results. Retain unsuccessful executions and use a fresh
output name for each later source or measurement attempt.

## Frozen comparison

Baseline is accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Candidate is
the exact integrated MATERIAL-RENAISSANCE-001 source selected in the receipt.
Compile the identical [native apparatus](../../../native/bench/material_renaissance.cpp)
against each source with the same compiler, optimization and execution options.
The apparatus uses numerical IDs for candidate-only specimens so it compiles
against the older baseline without backporting new production source.

Run the [paired driver](../../../tools/material_renaissance/benchmark.py) on one
machine. Baseline/candidate order alternates by repeat. Do not time them in
parallel. Record CPU, OS, compiler command, executable SHA-256, source commits,
scenario seed and original per-tick intervals. Other concurrent host activity
must be disclosed when interpreting noisy measurements.

## Mandatory matrix and gates

| Arm | Sizes | Workers | Untimed maturation | Measured ticks per repeat | Repeats |
|---|---|---|---:|---:|---:|
| Unchanged sparse rest | 512, 1024, 2048 | 1, 4 | 32 | 4,096 | At least 3 |
| Unchanged active liquids | 512, 1024, 2048 | 1, 4 | 32 | At least 128 | At least 3 |
| New heavy growth | 512, 1024, 2048 | 1, 4 | 32 | At least 128 | At least 3 |
| New mature ecology | 512, 1024, 2048 | 1, 4 | At least 1,024 | At least 128 | At least 3 |

For **each unchanged arm/size/worker combination**, median run throughput must
retain **at least 95%** of baseline. This is the proposed at-most-5% regression
gate; it is not relaxed after observing results. Both setup and final
row-major material/state/temperature tuples must match by SHA-256. Compare
candidate one/four-worker tuple digests and deterministic repeat digests too.
Different catalogue/policy identity is expected and is not misreported as a
physical-state difference.

Report p50, p95, p99 and maximum actual native tick intervals. A p95 or p99
median-run ratio above **1.10** raises an explicit tail-review requirement. This
review trigger is not permission to discard outliers or call an unresolved tail
qualified. The reducer's `HOLD_FOR_TAIL_REVIEW` is distinct from a complete pass.
`--enforce` fails for mandatory throughput/identity/coverage failures; its zero
exit alone does not close a separately recorded tail review.

New workloads are separately characterized; they have no invented unchanged-main
performance comparator. Report actual semantic ticks/s, active block mean/peak,
scheduled cores, cells visited/moved, zero-work ticks, resident chunks, process
peak RSS and terminal living/nanomaterial populations. The mature arm is an actual
pre-roll of the same initial ecology, so finite organisms may have died while
mature plants/residues remain. Report the resulting population rather than
claiming every organism remains alive.

## Limits and command

This native apparatus does not measure rendering frames, GPU behavior, Workbench
input latency or owner hardware feel. Linux RSS is the process peak including
construction and maturation. A zero RSS value on another platform means the
measurement is unavailable. Configured workers and observed workers are separate;
a resting World can legitimately observe no active pool workers.

```sh
python3 tools/material_renaissance/benchmark.py \
  --baseline /absolute/path/baseline_probe \
  --candidate /absolute/path/candidate_probe \
  --candidate-source FULL_CANDIDATE_COMMIT \
  --compiler-description 'same compiler and O3 options; see build receipts' \
  --output /absolute/path/performance-attempt1.json --enforce
```

The JSON report is checkpointed after every completed group. The companion
`.runs.jsonl` retains all original measurements, command lines, repeat order and
interval arrays. Smaller development smoke runs are useful but cannot satisfy
registered coverage. Record failures and missing coverage without relabeling
them as a full matrix pass.
