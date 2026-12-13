# Independent botanical residency, refusal and retirement

Mission: **MATERIAL-RENAISSANCE-CONVERGENCE-002**. Development evidence;
**Draft/HOLD**, no physical owner acceptance or release qualification.

The principal's representation-independent probe compares the eager v3 source
`ccfc0dac42e7d14ebc0644d18e1b44c5dd48ef6c`, reviewed lazy-byte source
`0da79b4716889bd4916ddf0c59b30c9d6f646a30`, and proposed packed/rest/contact
source `d504f3811456e3748bf76a4e4f85edca7b32de17` (equal-tree publication of
`5eb18cb3c217a26fe336eb7ccbedc5b1422faa50`). This receipt does not select an
architecture by itself. Full differential, ordinary-material, largest-world,
application and target-platform requirements remain separate.

## What was measured

The same `native/tests/test_botanical_cache_residency.cpp`, GCC 14.2 and O2
configuration measures requested C++ allocation bytes independently of World's
estimate. Each 8192×1024 specimen contains **512 resident 128×128 chunks,
8,388,608 resident entries**, and the registered **2,048 maximum chunks / 8,192
active-core capacity**. Sixteen relevant chunks receive identical supported,
zero-credit Broad Oak tissue. The smaller four-worker specimen has 64 resident
chunks. These are memory/lifetime fixtures, not registered forest throughput
windows. No tick target or timing acceptance threshold is changed.

| 8,388,608-entry specimen, bytes | Eager v3 | Lazy bytes | Packed/rest/contact |
| --- | ---: | ---: | ---: |
| Requested ordinary allocation | 163,932,072 | 155,543,464 | 155,547,560 |
| Requested allocation with 16 botanical chunks | 163,932,072 | 155,805,608 | 155,580,328 |
| Botanical payload added after ordinary residency | 0 (already eager) | 262,144 | 32,768 |
| Initial worst-case reservation estimate | 727,919,832 | 727,919,832 | 698,576,088 |
| Requested bytes surviving World destruction | 0 | 0 | 0 |

The packed candidate removes **8,384,512 requested bytes** from the ordinary
specimen versus eager v3: the 8 MiB eager array disappears, while chunk headers
increase by 4,096 bytes. Sixteen resident certificate arrays require 32 KiB,
one eighth of the lazy-byte payload. The 2,048-chunk admission reservation falls
by **29,343,744 bytes**. Persistent cell tuples remain eight bytes. The existing
cell/activity estimate is reported separately in every raw row; it is not
relabeled as total allocation or process memory.

Requested bytes exclude malloc overhead, thread stacks, allocator-retained
pages, and OS working set. `clear()` intentionally retains bounded World-owned
scratch capacity; subsequent destruction releases it. These observations do not
establish process RSS, a particular allocator's trimming behavior, or a leak
absence outside the exercised ownership paths.

## Allocation refusal and repeated replacement

For both lazy and packed candidates, the probe prewarms ordinary scheduling,
then denies **every new allocation** while running actual botanical ticks.
Each of serial, phased one-worker and phased four-worker execution exercises
16 real refused requests. The test compares complete native/physical hashes
and supported physical save bytes with an independently executing unrestricted
World after every tick. It then restores, edits and continues both Worlds.
All 48 refusals preserve health and exact observations. The refusal does not
assume a cache element size or patch the cache implementation.

Thirty-two independently scoped World construction, supported restoration and
retirement cycles (workers 1–4) return requested bytes to the same baseline.
Both successors pass **3,026 checks**. The historical eager source runs the same
memory-only route and passes 434 checks; its already-allocated arrays cannot
exercise lazy allocation refusal, and no such pass is claimed.

The initial probe correctly reported 608 surviving requested bytes on first
construction. Source inspection traced them to process-wide immutable
`LiquidPolicyBuild::running()` and `LiquidSolverPolicy::running_default()`
tables. The final probe explicitly initializes those tables once before
measuring World ownership, reports their bytes, and preserves the original
failed observation. It neither subtracts a guessed leak allowance nor ignores
repeat growth. Under ASan, allocation interception stays with the sanitizer;
requested-allocation/fault-injection claims are explicitly unavailable there.

## Custody and reproduction

`comparison.json` binds every raw log, exact native input ledger, source tree,
public/local commit mapping, common probe SHA-256, compiler flags and executed
binary hashes. Earlier developer object caches retain their original dirty
source receipts; equality with each immutable implementation was independently
checked before reuse. The probe itself was committed after these development
executions. Source-matched hosted runs must execute the committed probe again.

The cumulative `tools/megaflora002/qualify.py` roster includes this probe for
Linux and actual MSVC. For a standalone run, compile the probe with the exact
source's `world.cpp`, `material_rules.cpp`, `scheduler_geometry.cpp` and
`settled_world_discovery.cpp`; use the same source's native include directory.
Pass `--memory-only` only for the separately labeled eager-reference memory
comparison. No performance conclusion is drawn from instrumented allocation
runs.
