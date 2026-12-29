---
status: Current
authority: Historical
scope: World source review for Destruction at Scale II on 29 December 2026
---

# DESTRUCTION-AT-SCALE-29 source transition

The [reaction stock checkpoint](2026-12-28-reaction-source-transition.md)
at `1b86e63cb6f4fe1278e17d024ed3e7fa47301675` and the reviewed PR #1083
baseline at `90865a18453dbf673bcbad8b73d8614c198dbb8f` have the same
57 protected inputs. [The successor](https://github.com/techrote/cybersand/commit/c52a8c5b285fb2e25c0f47cd4328d9da7e442c51)
at `c52a8c5b285fb2e25c0f47cd4328d9da7e442c51` changes two of them.

| Protected input | Baseline LF SHA-256 | Successor LF SHA-256 |
| --- | --- | --- |
| `native/include/cybersand/world.hpp` | `b3c5ee7269fd6ad3c9370857cde9cb4fd86a7843e2305bf9cf81c6cccaa41896` | `23806f0d873d3d14a1c059feb61eff704e0dcadac6c801910a1dddbe24a7f863` |
| `native/src/world.cpp` | `565291843ac2d5e024940bfbb6bb5c4a30a640d8c5b2ad402b1293a6fd319cd1` | `907318882968d5cf395a408e89842020b0e7e6d43cc2f138d0afd9842f07462e` |

The header adds an owner-only view of stored cells for displacement searches
and counters for material reads, wake causes and the three services that run
before the finish timer. The view expires before any World write.

The implementation narrows the scan of activity marks to touched row spans,
including spills merged from adjacent worker bands. A chunk whose size does
not divide into whole activity blocks uses the general composer. A strain
block crossing chunk boundaries reads its own cells from their actual
chunks. Head Flow skips occupied runs when looking for openings in the row
above and still examines gaps in the original order. Swift, Head Flow and
falling growth retain their order and cadence.

The [catalogue gate](../../tools/material_catalogue/reaction_successor.py)
checks all 57 paths at each checkpoint and requires the working tree to
match the last one. The original 329 slots, rules, capability readers, liquid
assignments, finish records and cell layout remain in force. The source
comparison is separate from the [Vulkan and gameplay measurements](../operations/destruction-at-scale.md).
