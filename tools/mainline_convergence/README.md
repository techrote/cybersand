# MAINLINE-CONVERGENCE-002 native admission measurements

`admission_benchmark.cpp` measures fresh native `PreparedWorldBuilder`
construction. It uses the #800 Mixed2048 cell fixture in Current and Wave modes,
plus explicit Wave512 and dense Wave2048 controls. The fixture is generated
before timing. Each sample constructs a new World; repeated samples in one
process can reuse allocator capacity.

**These results are not complete Workbench Place/Reset/Restore latency.** The
owner's historical approximately 414 ms Mixed2048 admission includes application
phases absent here. This native benchmark cannot establish the owner's 250 ms
objective, graphical responsiveness, or drawn-frame cadence. The delivered
portable owner evaluator is the route for those observations; the owner need not
compile this engineering benchmark.

## Exact phase scopes

| JSON field | Timed work |
|---|---|
| `setup_us` | Policy/setup validation, canonical tuple copying/sorting, optional normalization, and setup/payload identity preparation. |
| `install_us` | Fresh World construction, repeated coherence validation, coordinate halo validation, full cell/thermal reservation, and ordered material/thermal installation. This is broader than the individual cell writes. |
| `capture_us` | Actual installed native payload capture. The donor scans once to count and again to hash; the prepared successor scans once, counts actual canonical cells, and checks that count against immutable setup. |
| `ledger_us` | The retained actual-payload digest comparison, actual Water quantity acquisition, construction seed assembly, and quantity-ledger initialization. |
| `total_us` | Wall time around the complete `PreparedWorldBuilder::prepare` call, including its return value construction and small overhead outside the internal lap boundaries. |
| `physical_hash`, `state_hash` | Exact observations acquired **after** the timed builder call. They are checked across every baseline/candidate observation. |

The caller's input preparation, owner sampling, retained World fingerprint,
final application commit guard, main terrain pacing/installation, occupancy
publication, snapshots/hand-offs, retired World release, rendering, and engine
callbacks are outside these timing scopes. Destruction of the newly constructed
sample World also happens after timing. Do not add native phase savings to
historical application numbers as though they were a fresh owner measurement.

## Building matched controls

Build the baseline and candidate from separate frozen checkouts using the same
compiler, flags, driver source, and native source list. The driver can be taken
from the cumulative candidate even when the baseline checkout predates this
tool. Build the entire native implementation for each configuration, rather than
linking the candidate driver to a predecessor native runtime.

This phase driver requires the #800 `PreparationTiming` interface. It is intended
for the frozen #815/#800 union and corrective successors. Earlier controls that
lack that interface need their existing source-bound native/application harness;
do not modify their production builder merely to make this driver compile.

For GCC, run the following from each frozen checkout, replacing the driver and
output paths. The source label must identify that checkout, not the common
driver's checkout:

```sh
benchmark_source_revision="$(git rev-parse HEAD)"
g++ -std=c++20 -O3 -DNDEBUG -pthread -Inative/include \
  "-DCYBERSAND_BENCH_SOURCE=\"${benchmark_source_revision}\"" \
  /absolute/path/to/common/admission_benchmark.cpp \
  native/src/world.cpp native/src/material_rules.cpp \
  native/src/scheduler_geometry.cpp native/src/settled_world_discovery.cpp \
  -o /absolute/path/to/output/admission-benchmark
```

Record compiler version, effective flags, source commit/tree and native input
hashes, executable SHA-256, operating system, CPU, available worker configuration,
and competing workload conditions. On a memory-constrained GCC host,
`--param ggc-min-expand=1 --param ggc-min-heapsize=4096` reduces compiler memory
without changing the requested optimization level; record those flags if used.
Do not relabel an `-O0`/`-O1` correctness executable as an optimized performance
control.

## Running the comparison

The executable arguments are sample count (1–101, default 7) and native worker
count (1–16, default 1). Every invocation must complete all four fixture families.
Keep the machine otherwise idle and alternate complete process runs. For
example, with the two source-bound executables already built:

```sh
./admission-baseline 7 1 > builder-b0.jsonl
./admission-candidate 7 1 > builder-c1.jsonl
./admission-candidate 7 1 > builder-c2.jsonl
./admission-baseline 7 1 > builder-b3.jsonl
python tools/mainline_convergence/compare_admission.py \
  --baseline builder-b0.jsonl builder-b3.jsonl \
  --candidate builder-c1.jsonl builder-c2.jsonl \
  --out builder-comparison.json
```

Repeat in distinct files for six workers when that configuration is relevant.
This provides 14 observations per arm/fixture/worker setting. It separates
source variants and alternates order; it does not establish a precise tail
latency distribution. First samples and subsequent samples must remain visible
in the raw files. Do not silently discard an interrupted or refused fixture.

`compare_admission.py` rejects empty campaigns, missing fixtures or sample
indices, duplicate sample identities, mismatched arm inventories/counts, and
any differing physical hash, state hash, or fixture cell count. It reports
median, nearest-rank p95/p99, and worst observations for every phase. Small
sample p95/p99 values are observations, not tail guarantees. Retain neutral and
adverse results alongside improvements.

## Ordinary simulation protection

Admission changes that share the authoritative cell writer also require live
simulation checks. Inspect optimized writer code for additional calls/argument
shuffles, and run the existing `tools/simulation_qualification/engine_bench.cpp`
reactive controls against the same baseline and candidate. Compare exact final
physical identities and complete requested semantic ticks as well as latency,
process CPU and memory observations. The `--hash` observation is acquired after
the measured tick window. Native throughput and process memory still do not
establish graphical FPS or full application memory equivalence.

The [admission audit](../../docs/audits/mainline-convergence-002/admission.md)
records actual implementation checkpoints, executed exactness, source-bound
measurements, and outstanding platform/owner gates.
