---
status: Current
authority: Historical
scope: Active Wave Flow source review for Busy Worlds on 29 December 2026
---

# ACTIVE-WATER-31 source transition

All 57 protected inputs agree between the [Busy Worlds implementation](2026-12-29-busy-worlds-source-transition.md)
at `95c608deea7308ab6745e7c029e50e959ca5b18d`, the archive selection at
`b5f3d23c25d2a7e8eaaecabeda6519cb5433b2d7` and the runtime receipts at
`98c070a980d5950445de7af10e5ea04156b5b797`. The [active water implementation](https://github.com/techrote/cybersand/commit/0385934c3c984ee6dd81476985c96ac4a74ce219)
at `0385934c3c984ee6dd81476985c96ac4a74ce219` changes one protected input.

| Protected input | Baseline LF SHA-256 | Successor LF SHA-256 |
| --- | --- | --- |
| `native/src/world_wave.inc` | `7d8747d829003fb79aa40944a4c71c280ec7811109408045422107985214e371` | `91b1129038b96806c28b8a7c9483ebf4fc4974e304b33b271ea38cf64506cf3d` |

Wave Flow finds an uninterrupted run of full Water cells resting on a
solid or the bottom of the solved region. It retains the whole responding
band and one extra full row in the ordinary vertical solve. Below that
point the cells cannot accept more mass. The solver writes the exact
head and saturation marks through the remaining depth, including across
chunks. Lateral flow still uses those heads on every substep.

Columns intersecting a body, partial groups, hybrid flow and pressure
pockets retain the existing path. Overfill that exhausts the shortened
window triggers the whole-column fallback. The
[Wave tests](../../native/tests/test_wave_flow.cpp) compare a live breach,
airborne spray, cross-chunk transfers and pressure on a moving slab with
the full solve. The optional counters record processed rows, faces,
transfers and body contacts.

The [catalogue guard](../../tools/material_catalogue/reaction_successor.py)
checks the full inventory at the receipt and implementation commits,
retains each earlier transition and requires the current tree to match
the final set. The 329 slots, material capabilities, reaction rules,
liquid assignments and cell layout remain unchanged.
[Operational evidence](../operations/destruction-at-scale.md) covers
gameplay and performance separately.
