---
title: Exact paid local clipping and root preservation
status: Current
document-kind: guide
scope: Separate small Oak injury with complete state and configured-worker parity
canonical-for: [megaflora-performance-local-clipping]
last-reviewed: 2026-12-02
related-documents: [README.md, damage-response.md, frontier-eligibility-review.md]
---

# Paid local clipping

**Draft/HOLD; separate diagnostic.** An established Broad Oak repairs a real
one-cell aerial wound while retaining its roots and spending finite nutrient
credit. Original source `867b31fcb3bee9a7b092e74641e30053fe1bb27a` and the v3
frontier source `ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7` produce identical full
state and response traces with one and four configured native workers. The
candidate executes the literal botanical kernel on every cache hit through
`CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE`.

This diagnostic complements the unchanged
[registered broad cutting campaign](damage-response.md). Its single-cell wound
does not establish recovery after a severe trunk cut, close the historical
8,192-tick pre-cut rest refusal, or replace a registered performance workload.

## Authored setup and complete observation

The World is 192 × 256 cells, with a 64-cell native chunk size, enclosing Walls,
finite PackedEarth at `x=20..171, y=221..254`, and one default BroadOak seed at
`(96, 220)`. There are no added nutrient sources during the response. Growth
runs for 32,768 semantic ticks and requires zero visits and zero active blocks
before removal. Continuous pre-cut rest begins at tick 7,363 in this specimen.

The ordinary `World::set` eraser removes the actual aerial stem cell at
`(96, 219)`. The anchor and every root remain present. The apparatus observes
all 4,096 subsequent ticks and captures complete physical CYPS state plus every
authored cell's material, state fields and temperature before removal, after
removal, and at response ticks 1, 2, 16, 64, 256, 1,024 and 4,096. Empty-cell
temperature is included. Nine physical snapshots, nine canonical cell streams
and the complete response CSV yield **19 exact file comparisons per pairing**.

The two source comparisons and both within-source worker comparisons all
match. Worker count four was exercised with process affinity restricted to one
host CPU to avoid disturbing another specialist's timing campaign. This tests
the configured native ownership and commitment route; it is not evidence of
parallel speedup or unrestricted hardware concurrency. Build and execution
times are observer-bearing and make no performance claim.

## Repair and finite-credit result

| Observation | Original and v3 frontier, both configured worker counts |
|---|---:|
| Cells actually removed | 1 |
| Credit carried away by erasure | 16 |
| First recolonisation of the exact wound | Response tick 1 |
| Start of continuous returned rest | Response tick 29 |
| Total native cell visits over all 4,096 response ticks | 47,615 |
| Total moved-cell count | 25 |
| Peak concurrent active blocks | 12 |
| Botanical credit before removal | 29,420 |
| Botanical credit after the complete response | 29,403 |
| Net credit spent after accounting for erased credit | **1** |
| Final native content hash | `416f9e2b8495ef3a` |

The independently decoded ledger is
`29,420 − 16 erased − 29,403 remaining = 1 spent`. It demonstrates a paid local
response rather than unlimited regeneration. At all nine captured checkpoints,
every root retains its position, species, directed support, role and
developmental state. Root credit is allowed
to move: the parent holds 96 credits before the clip, 79 after response tick 1,
and 96 again after tick 2 as finite upstream relay supplies it. Freezing root
credit would incorrectly reject that legitimate biological response.

Specialist C independently decoded all canonical cells, checked the actual
erasure and recolonisation, summed credit, verified root structure, read the
full response window and compared all four runs' 19 files. Its retained review
is separate from the producing apparatus.

## Reproduction and negative discovery

The source-bound driver snapshots each exact Git revision, compiles every
native translation unit with a consistent feature definition, records compiler,
flags and binary hashes, and refuses incomplete snapshots or response windows.
It retains compressed originals with both compressed and decompressed hashes.
The [complete evidence](evidence/local-clipping-frontier-v3/report.json) includes
the apparatus, raw response data, build/source receipts and independent review.

```sh
python3 tools/megaflora_performance/local_clipping.py \
  --control-ref 867b31fcb3bee9a7b092e74641e30053fe1bb27a \
  --candidate-ref ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7 \
  --workers 1 4 --output build/local-clipping-reproduction
python3 docs/operations/megaflora/performance-001/evidence/local-clipping-frontier-v3/verify.py
```

An earlier control-only discovery pass sought a funded terminal foliage cell
exactly at a 64-cell chunk seam in this small specimen. It found none and
refused before any mutation. Its original apparatus and refusal receipt are
retained under `negative-terminal-seam-discovery`. Selecting the later fixed
stem clip defines a separate diagnostic; it does not retrospectively turn that
failed search into a successful seam test. Broader cross-chunk mutation
qualification remains the independent frontier campaign's responsibility.
