---
status: Current
authority: Historical
scope: Building envelope source review for Busy Worlds on 29 December 2026
---

# COLD-SURFACES-32 source transition

All 57 protected inputs agree between the [active water implementation](2026-12-29-active-water-source-transition.md)
at `0385934c3c984ee6dd81476985c96ac4a74ce219` and the predecessor
`ec751d464bb3d5a5ee25d2cf76c77e1e1d58015f`. The [building surface implementation](https://github.com/techrote/cybersand/commit/122e011916072f9d6ba2db3342da888a02a69f45)
at `122e011916072f9d6ba2db3342da888a02a69f45` changes one protected input.

| Protected input | Baseline LF SHA-256 | Successor LF SHA-256 |
| --- | --- | --- |
| `native/src/world.cpp` | `99fadfc95a0d2204ddcaf0f83897da4d0187d631b68cea827c51b501ac3b1141` | `d1d319a52c951b4708d58dc0d9c850f094826b864d046e298db48bbc759146de` |

The existing rest check reads all eight neighbours on each visit to
BlastLaminate, RetainedGlass, MeshConcrete, AblativeTile, CladdingPanel,
LaggedPipe and JacketCable. A cold cell with zero wear or charge can
skip the full kernel when no possible heat source, reacting pair or
body is present. Wet contact alone cannot shock a cold surface. Chunk
edges, nonzero wear, nearby combustible material and possible heat all
keep the ordinary checks. Physics event collection still visits the
full kernel. The [workshop test](../../native/tests/workshop.inc)
compares both paths after heat, salt water, an obstacle release and
a change across a chunk seam.

The [catalogue guard](../../tools/material_catalogue/reaction_successor.py)
checks all protected inputs at both commits, preserves the earlier
transitions and requires the current tree to match the successor.
The 329 slots, reaction definitions, cell layout and Wave implementation
are unchanged. [Operational evidence](../operations/destruction-at-scale.md)
covers gameplay and performance separately.
