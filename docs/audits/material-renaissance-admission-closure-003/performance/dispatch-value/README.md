# Immutable dispatch-value experiment — unselected

Frozen principal: `58186571629d0eba0cd9616b14b04b60921c77a5`.
Tested native candidate: `eec95775ec44283f4aae5f31cf0c01913cc97fef`.
The existing kernel/material enums travel together in one private transient value.
All rule bodies, classifications, recursive Combustible redispatch, cache/literal
paths and native mutation authority remain unchanged. No persistent field is added.

## Actual original-apparatus comparison

Three fresh GCC 14/O2 builds use the exact ordinary control, frozen principal and
candidate with the same frozen benchmark. All 108 native processes and 13,824
intervals survive: 12 counterbalanced repeats per role/case, seed 807, 32 warmup and
128 measured ticks. Every exact work/state comparison passes. Host is shared
Intel Xeon Platinum 8573C, affinity 3–6; this is not AMD EPYC 7763 admission.

| Case | Candidate/frozen throughput | Candidate/frozen p99 | Candidate/control p99 |
| --- | ---: | ---: | ---: |
| 512 square, 4 workers | 1.017608119 | 1.092182908 | 1.123209032 |
| 1024 square, 4 workers | 1.012108568 | 0.841962570 | 0.966011811 |
| 512 square, 1 workers | 0.977314675 | 1.134380805 | 1.056645856 |

The 512/four-worker median improves modestly while its p99 worsens. The 1024/four-worker
tail improves; 512/one-worker throughput and tail worsen. No adverse sample is
excluded or pooled away. These mixed results do not justify selection or a search
for a favourable host outcome.

## Independent mechanism and exactness review

Actual GCC 14 update_cell grows 918→927 bytes with 168-byte reservation unchanged.
The rule kernel grows 73,205→73,278 bytes, while reservation shrinks 696→680 bytes.
Moving the cursor to R9 removes a push but introduces eight-byte alignment padding:
the ordinary call still adjusts its outgoing stack by 16 bytes. Nominal argument
count therefore establishes neither lower dispatch cost nor an AMD causal benefit.

Independent review rehashes all three binaries and 86/98/98 native inputs, rereads
all 108 stdout/process receipts, reproduces every percentile/median/worst tick,
and regenerates all six main symbol disassemblies. A separate specialist executed
32 original quick native processes: 16 source/16 worker comparisons, 864 literal
and 2,688 trace pairs pass with identical work. That complete raw witness is at
`ee8d0ab5f228d9027b58db1eca17f39b54fd8d63`, branch
`work/material-closure-003-dispatch-value-evidence`.

The prior full botanical update_cell helper and miss-only helper splits were
already tested and remain unselected. The independent timing review binds their
patches and original GCC 13/GCC 14 dispositions; this is not a relabelled repeat.

## Custody and limits

Concatenate ordered parts from raw-custody.json and verify the archive SHA-256
before extracting. Exact controllers, registration, native inputs, actual binaries,
disassemblies, raw process output and reductions are retained. Independent reader
scripts/receipts are adjacent. Git transport mappings are separate; tested native
source remains eec. No production runtime, Windows execution, botanical timing
admission, source promotion or physical owner acceptance is established.
