# Independent native and ordinary review

All results bind frozen native source `a4c76d2b780c73363845674ff4fe8f8e96f9f733`. Historical failures remain retained; these reviews authorize no publication, merge, Ready status or physical owner acceptance.

## Exact native evidence

The separately versioned `exact_artifact_review_008.py` reads ZIP members through the original exact reader. It rehashes staged native inputs, compiler logs and retained actual binaries, verifies commands and populations, decompresses and rehashes all checkpoints, and reproduces every source and worker comparison. Two negative controls preserve the original compressed-byte mutation rejection. No native execution is repeated.

| Population | Native processes | Source comparisons | Worker comparisons | Result |
|---|---:|---:|---:|---|
| GCC 13 Linux complete matrix, original certificate assertions | 80 | 40 | 60 | PASS |
| GCC 13 Linux original quick ASan/UBSan population | 32 | 16 | 16 | PASS |
| MSVC 19.44 Windows original quick population | 32 | 16 | 16 | PASS |

Linux artifact 15977029076 has SHA256 `7919886a1b53325462bfb4314c50f2dd7f0cfc4282a41def104d40ae5e9826e9`. Windows artifact 15977206637 has SHA256 `3e7379512edbc2463140f776e748c40e2532eb9311b8d4f250d83a434a243f27`. Both are from run 47623368733. The three exact JSON reviews retain every comparison and original report hash.

The separate MSVC native review authenticates 19 test executions, 44 compile/link/execution receipts, 305 source-input hashes and every recorded native PNG. Two gallery/scale programs were build-only. The producer records 21 executable identities, but those unit-test executable bytes are absent from the artifact and are explicitly not claimed as independently rehashed. The retained exact and mutation executables were rehashed. The mutation log independently reproduces 33,179 checks, 3,190,392 cache hits and 1,783,481 certificates across every original geometry/backend/worker case. Configured six-worker cases observed four participating workers; configured and actual counts remain distinct.

## Original ordinary population

Artifact 15977227266, SHA256 `17dc061e7ff13a0b6f1ebb7d9a913b097e121d25c4e68afb49a01418a1e9fe06`, compares legacy `2e8d81dd9510657e537e52a6e9e493e9576bf89c` on Intel Xeon 6975P-C. All 108 processes and 156,672 intervals were independently reduced, including order, arguments, warmups, percentiles, repeat digests and worker parity. All 12 ordinary groups pass: minimum retention **1.0036667914470239**, largest p99 ratio **0.9970426493497136**. This artifact records executable hashes but lacks executable bytes; the review states that limitation. Supported AMD renewal is separate.

## Selected-baseline ordinary failure

Artifact 15977139971 from run 47624191452 has SHA256 `a996f35d4bdb6cfdadf4f2222177bac51e22d74bf8915dc5d42f4799c9f06657`. Its AMD EPYC 9V74 comparison against selected source `5e8e6b2f80a40c41bad7323a9f3a13754389f167` completed all 108 processes and 156,672 intervals. Every staged source, actual executable, build log, controller identity and interval was independently checked. The producer failure reproduces exactly.

| Adverse group | Median retention | p95 ratio | p99 ratio |
|---|---:|---:|---:|
| Sparse rest, 2048 square, four configured workers | 0.9077442138429695 | 1.108957415565345 | 1.1405135520684737 |

The other 11 ordinary groups pass the unchanged thresholds. All six executions in the adverse group measured 4,096 genuine zero-work ticks, zero visited/moved cells, zero scheduled cores and zero observed workers. This identifies the population but does not erase its failure or establish its cause. Every raw measurement and reduced group remains in the independent JSON.

`reduce-selected-ordinary008.py` and `reduce-msvc-native008.py` reproduce the additional reviews using explicit `--repository`, `--archive` and fresh `--output` arguments. Original legacy, supported AMD and selected-baseline causal results remain separate.
