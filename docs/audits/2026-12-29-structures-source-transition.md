---
status: Current
authority: Historical
scope: ObjectShard structural load sampling and catalogue source review on 29 December 2026
---

# STRUCTURES-33 source transition

All 57 protected inputs agree between the [cold surface checkpoint](2026-12-29-cold-surfaces-source-transition.md)
at `122e011916072f9d6ba2db3342da888a02a69f45` and merged main at
`99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`. The [Structures checkpoint](https://github.com/techrote/cybersand/commit/05ad7060709472944b0e85419b70ea253c3ea82e)
at `05ad7060709472944b0e85419b70ea253c3ea82e` changes two protected inputs.

| Protected input | Baseline LF SHA-256 | Successor LF SHA-256 |
| --- | --- | --- |
| `native/include/cybersand/world.hpp` | `d43a71b1b17621ef880893bff188d00f16f256d17fbed61d7829a08e062bb419` | `7eb4842a8c4f332d33a2f6ce3537a8aedbfac3f549eb1b74ee11ebabbb1eefa9` |
| `native/src/world.cpp` | `d1d319a52c951b4708d58dc0d9c850f094826b864d046e298db48bbc759146de` | `27978d9342f693b5350ac5890f47856605dbd046093d6d73c2048adc0db2ac1d` |

The complete diff in these two files changes the declaration and
implementation of `World::masked_blocks`. This read-only query now takes
the attachment bounds and caller-owned counts. It reports each occupied
8 × 8 block once. Each count stores the number of occupied cells and a
separate high bit for the previous wake condition, an occupied row or
column at a multiple of eight. When mask and attachment bounds differ,
coordinates are translated and clipped to the requested region.

The [ObjectShard coordinator](../../native/src/object_shard_coordinator.cpp)
compares current and previous counts to invalidate changed loads. It
uses the high bit to retain the legacy wake condition in worlds without
authored structures. The query does not write material cells or alter
the rule by which `World::strain_block` measures the actual load.

The [catalogue guard](../../tools/material_catalogue/reaction_successor.py)
checks ancestry, all 57 inputs at both commits, the committed review
record and the full working set. The 329 material slots, capabilities,
cell format, reaction rules, liquid assignments and Wave source retain
their prior hashes. The check establishes source identity only.
[Glasshouse](../operations/breakable-worlds.md#how-do-i-repeat-the-glasshouse-matched-drop)
covers the separate Workbench experiment.
