---
title: Original monumental woody preservation observations
status: Current
document-kind: guide
scope: Exact native captures and full physical state for original long-horizon woody fixtures
canonical-for: [megaflora-performance-woody-preservation]
last-reviewed: 2026-12-02
related-documents: [README.md, botanical-kernel.md, evidence/woody-preservation-hosted85/report.json]
---

# Original monumental woody preservation

**Draft/HOLD.** The original Oak, Giant Redwood, Banyan and Weeping Willow
specimens retain their complete captured physical state through 32,768 semantic
ticks in the first combined performance checkpoint. This is an exact native
state observation, not an inference from visual resemblance or final population.
It does not establish Windows application qualification or physical owner
acceptance, and its observer-bearing execution times are not speed claims.

## Source and apparatus

| Role | Exact source |
|---|---|
| Original botanical control | `867b31fcb3bee9a7b092e74641e30053fe1bb27a` |
| Combined A5 botanical kernel and B1 epoch clearing | `85fcad8363c90688d9049eb90000575bf8e6ecbc` |
| Original fixture | `native/bench/megaflora002_woody.cpp` from both commits, confirmed byte-identical |
| Original fixture SHA-256 | `fdd815afac1617b70231e438dd330fda9b6a55a5dbad32ec3c4c8e7ece2f7627` |
| Observer apparatus SHA-256 | `7c7266af7fd167f97704a39d1da6bd3ad218d5f306f43f46bde5e09367d3e522` |

The driver is `tools/megaflora_performance/woody_preservation.py`. It preserves
the original setup function, finite soil, seed, dimensions, material, worker
count and 32,768-tick horizon. The only insertion follows each original native
PPM capture: it writes `save_physical_state()` bytes and a complete canonical
material/state_a/state_b/temperature stream for every authored cell, including
Empty. It neither edits the World nor advances an extra tick. The original
fixture and exact generated observer source are retained alongside the data.

Both binaries use GCC 14.2, C++20, `-O2 -g0`, and one native worker on the shared
Linux AMD EPYC 9V74 host. Each source is staged from its exact Git commit before
building. The [report](evidence/woody-preservation-hosted85/report.json) includes
the source trees, every native input hash, compiler flags, exact commands,
apparatus/helper hashes and binary identities. No copied executable or toolchain
is required to review the retained state.

## Exact retained morphology

| Specimen | Width × height | Ground y | Botanical cells at tick 32,768 | Aerial height | Extent width | Bole width at height 12 | Native content hash |
|---|---:|---:|---:|---:|---:|---:|---|
| Broad Oak | 256 × 768 | 640 | 18,799 | 249 | 214 | 21 | `e9911f598cd384af` |
| Giant Redwood | 512 × 1024 | 880 | 58,323 | 744 | 190 | 31 | `31c6ad9487aefc4e` |
| Banyan | 512 × 1024 | 880 | 36,214 | 210 | 244 | 9 | `331536624df89839` |
| Weeping Willow | 512 × 1024 | 880 | 17,950 | 146 | 169 | 9 | `f18b9d15624793d4` |

Every original and candidate population and aerial height matches its
source-specific historical observation. The full original native renders,
physical snapshots and canonical streams also match at ticks **0, 128, 512,
2,048, 4,096, 8,192 and 32,768**. This is 21 paired files per specimen and **84
complete paired files** in total. The evidence verifier decodes actual gzip
payloads and compares the complete bytes after checking both compressed and
original hashes. It also compares all 24 non-timing observation records,
including energy, tissue-role counts, energy by role, development-related
metrics, active blocks and visitation at each reported checkpoint.

All four specimens finish with zero active blocks and zero visits on the last
tick. The Redwood still reaches 744 cells vertically and contains 58,323
botanical cells. The candidate has not obtained these results by shortening its
horizon, narrowing the trunk, dropping foliage or reducing finite resource work.
Equality is established at the listed checkpoints; this capture apparatus does
not claim to emit full state at every intervening tick. The separate small
trajectory apparatus supplies denser intermediate observations and worker parity.

## Evidence and reproduction

The [manifest](evidence/woody-preservation-hosted85/manifest.json) inventories
all retained files. Each specimen's `runs/<name>/control` and `candidate`
directories preserve the original PPM captures and both state representations
losslessly. Original stdout and compile receipts are retained separately from
derived presentation. Paths in old receipts describe the producer workspace;
the retention map records their portable repository locations.

Run the standalone evidence check without rebuilding the native engine:

```sh
python3 docs/operations/megaflora/performance-001/evidence/woody-preservation-hosted85/verify.py
```

Reproduce the complete native observation in a fresh output directory:

```sh
python3 tools/megaflora_performance/woody_preservation.py \
  --control-ref 867b31fcb3bee9a7b092e74641e30053fe1bb27a \
  --candidate-ref 85fcad8363c90688d9049eb90000575bf8e6ecbc \
  --candidate-root . --output build/woody-preservation-new --workers 1
```

The independent qualification specialist receives these same original captures
and snapshots for a separate decoded-byte recheck and the morphological atlas.
That review is recorded by its own receipt rather than inferred from the
producer driver's success. A later candidate with changed native inputs needs
its own source-bound preservation observation.
