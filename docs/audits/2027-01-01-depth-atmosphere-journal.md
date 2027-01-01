---
title: Depth and atmosphere working journal
status: Historical evidence
document-kind: audit
scope: Chronological record of the depth, light and air work on claude/depth-atmosphere-renaissance
canonical-for: [depth-atmosphere-journal]
last-reviewed: 2027-01-01
related-documents: [../architecture/depth-and-air.md, ../architecture/material-light-and-texture.md]
---

# Depth and atmosphere working journal

Branch `claude/depth-atmosphere-renaissance` from admitted main `30d35dc3366890ac9268015b05ebb283e0ff7f6f`. Draft, on hold for the owner. WaveFlow and #1098 are untouched. No native source changed.

## 1. What is really drawn

Read from source and confirmed in native Vulkan captures at 1600 x 900 on a TITAN RTX, driver 581.80.

| Part | In the default native evaluator |
| --- | --- |
| Compute light pass, `material_relief.compute.txt` | On. Surface, tiles, gas and final light, over the finished picture and under actors |
| Shadow rays of placed lights, `fixture_shadow.compute.txt` | On. Only changed rows are traced |
| Final picture, `picture_finish.gdshader` | On. Shafts, haze and bloom. It knew "behind Play" but not how far |
| Strata optical planes | Dormant unless a map turns optics on. Their caster mask listed 103 of 276 Solids |
| Falling and carried rear sections | On while Breakable tears walls. The light pass shaded them as the wall behind |
| Compatibility | None of the above. The plain picture |

Glowing tiles were round lamps: up to 169 a cell, each with a march of up to 20 steps. That is the cost the owner measured near 98 ms on a Xeon with a P400, and the cause of the puddles.

## 2. Collision and depth first

- `material_optics.gd` is generated from the catalogue: 276 Solids, 73 of them above 255, with 50 named or measured exceptions.
- `depth_field.gd` draws the rectangles the solver has installed, tile by tile, from either owner of the colliders.
- `test_depth_field.gd` asks the solver about 75,744 places in the laboratory: none differ. It covers twins, high numbers, loose matter, a one-way deck, a ladder, a falling slab and the change back to fixed supports.
