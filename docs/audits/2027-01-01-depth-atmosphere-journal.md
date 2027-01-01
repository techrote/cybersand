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

## 3. Light as light

- The radiance cascade replaced the round lamps. A first version was too dim, then the medium was averaged for far rays, which halved its cost.
- That change left half of the medium's blocks never refreshed, because they shared a take-turns rule with the tiles. Wrong-coloured squares gave it away in the Arsenal. Fixed.
- Loose parts of rear layers were shaded as the wall they passed. They now have outlines of their own.

## 4. Darkness first

The owner asked for darkness as the measure: 0 to 20 % daylight, a true zero, no fake light.

- **Floors found and removed:** unlit haze, unlit smoke and steam, the tint of unlit air, a constant in the edge light, the far view at half brightness, 45 % on actors, and painted marks on decks and ladders. The first four fade out below 35 % daylight. The last three are named settings.
- **Colour bounce first made light.** It was multiplied by the display gain on each round and filled whole rooms with green. It is now divided by that gain and loses over a third each round at any setting.
- **A lit spot that would not hold still** near the door pin was an existing marker on supports, present with every new effect off.
- **A thick crystal went black at its core.** Panes counted as opaque bodies. Fixed.

`dark.py`, exposure fixed, bloom off, share of pixels at 2/255 or less:

| View | 0 % | 10 % | 60 % | Left without any light |
| --- | --- | --- | --- | --- |
| Night Works, door | 0.38 | 0.01 | 0 | 1.00 |
| Night Works, roof | 0.39 | 0.08 | 0 | 1.00 |
| Night Garden, hall | 0.01 | 0 | 0 | 1.00 |
| Pressure, decks | 0.06 | 0.00 | 0 | 0.98 |
| Pressure, mill | 0.71 | 0.01 | 0 | 1.00 |
| Industry, machines | 0.11 | 0.00 | 0 | 1.00 |

What remains on the Pressure decks is names, lit visors and a shadow tint of 2/255 under decks.

![Two moods](2027-01-01-depth-atmosphere/two-moods.jpg)
![Darkness](2027-01-01-depth-atmosphere/darkness.jpg)
![Legibility](2027-01-01-depth-atmosphere/legibility.jpg)
![Before and after](2027-01-01-depth-atmosphere/before-after.jpg)

## 5. Cost

TITAN RTX, 581.80, Forward+, 1600 x 900, vsync off, simulation running, same scene, camera and lights. Old means this build with the new light at 0. Mean and 99th percentile in ms of GPU time.

| Scene | Tier | Light pass, old | Light pass, new | All GPU, old | All GPU, new |
| --- | --- | --- | --- | --- | --- |
| Pressure, 480 x 270 cells, 12 lamps | Performance | 0.73 / 0.81 | 0.49 / 0.66 | 1.75 / 2.45 | 1.57 / 2.28 |
| | Balanced | 1.05 / 1.72 | 0.55 / 0.81 | 2.04 / 2.70 | 1.64 / 2.38 |
| | High | 1.00 / 1.02 | 1.93 / 2.53 | 1.99 / 2.01 | 3.02 / 3.63 |
| Acid cascade, 1460 x 882 cells, 1 lamp | Performance | 1.76 / 4.00 | 2.52 / 3.64 | 2.81 / 5.52 | 3.91 / 5.22 |
| | Balanced | 5.46 / 6.35 | 3.07 / 3.71 | 6.95 / 8.30 | 4.67 / 5.65 |
| | High | 5.44 / 6.12 | 4.12 / 4.67 | 6.92 / 7.65 | 5.70 / 6.56 |

The final lighting step alone went from 3.19 to 0.48 ms in the acid scene and from 0.51 to 0.13 in the district.

- High costs more than before in small views. It is not the default.
- The old Performance row in the acid scene ran first, before the collapse: its frames were 5 ms against 26 later, and its shadow work a third. Without the shadow step the means are 1.39 old and 1.60 new, so there the new light does cost slightly more.
- Frame time is set by the simulation in both scenes, near 18 and 38 ms, and did not change.
- No P400 was available. The owner's 98 ms is not remeasured.

## 6. Checks

- `gate.py` on native Vulkan: 14 of 14, two of them new.
- `test_depth_field.gd`: 736 checks. `test_strata_optical_renderer.gd`: 420, with all 329 materials in one picture.
- Passed: Deckwalker traversal, Pressure District, back walls, strata document, visual overhaul.
- `test_workbench_playbook.gd` fails in this local setup on the baseline too, with the same two messages.
- The native library is the committed one. Its source inputs did not change and its digest matches its record. It was not rebuilt here.

## 7. The former picture is kept

Maps without air of their own start with **As before**. Against the baseline build, out of the box, the Industry view is the same in every pixel. The Arsenal and Freight views differ in 0.09 % and 0.17 % of pixels, where things blink or move. The baseline differs from itself by the same share.

# Second renaissance

From `7f4ffd808`, same branch and pull request.

## 8. What the owner decided and found

- Neutral industrial is the default for maps without a look of their own. Section 7 above describes the state before this.
- **The map's own** brought the right picture back but left the sliders on the former choice. The panel read its own values. It now reads what the map asks for at the camera. Covered: changing moods, crossing a zone untouched, taking over by hand, saving and reopening.
- The guide named a button that the compact desk does not show. It now gives the real path.
- CI failed in five shards after the pull request was marked ready. All were three new tests of mine, started without the map they need, so they waited until the shard ran out. They are registered with their arguments, and the picture test is now `verify_depth_air_render.gd`, run by the Vulkan gate alone. The product did not fail.

## 9. Actors

- A viewport for the outlines was rejected: the compute pass runs before viewports are drawn, so a shadow would trail a runner by a frame and catch the body itself. The outline is laid out in compute from the frame's own sprites.
- Measured in Night Works: the beam behind the runner falls to under 45 % with casting and not without it. The body keeps over 80 % of its light. No terrain ray was traced again. With placed lamps out, light from the tube behind the runner falls from 0.100 to 0.067.
- The capture tool first held keys across a pause, which the game rightly ignores.

## 10. Rear lamps and light from off screen

- The first version let rear light through closed walls. It now passes behind Play only where the map has a wall running on there.
- The pond moved 15/255 between two held pictures. That is the palette's own water. It moves 0.03 now and 0.12 in the legacy picture.

## 11. Cost

Same machine and settings as section 5. Mean and 99th percentile, ms of GPU time. Legacy and first are arms of this build.

| Scene | | Light pass | All GPU |
| --- | --- | --- | --- |
| Pressure, 12 lamps, several actors in view | Legacy, Balanced | 1.06 / 1.50 | 2.06 / 2.92 |
| | First renaissance, Balanced | 0.67 / 0.97 | 1.76 / 2.57 |
| | Now, Coarse | 0.75 / 0.83 | 1.85 / 2.43 |
| | Now, Balanced | 0.85 / 1.03 | 1.96 / 2.63 |
| | Now, Balanced, no casting | 0.77 / 0.85 | 1.86 / 2.58 |
| | Now, Fine | 2.60 / 3.71 | 3.70 / 4.81 |
| Industry, old map on the new default | Legacy, Balanced | 0.94 / 1.58 | 1.70 / 2.66 |
| | Now, Balanced | 0.60 / 0.82 | 1.48 / 2.08 |
| Acid cascade, 1460 x 882 cells | Legacy, Balanced, run last | 5.45 / 6.66 | 6.94 / 8.13 |
| | Now, Balanced | 3.58 / 4.77 | 5.19 / 6.35 |
| | Now, Coarse | 3.37 / 4.51 | 4.97 / 6.13 |

- Outlines and actor rays take 0.04 ms. With what reading them costs, casting adds about 0.08 in the district.
- This build is dearer than the first renaissance by 0.18 in the district and stays under the legacy picture at Balanced.
- Fine costs 2.5 times legacy in the district. Its gain is in thin gaps and small lamps. It is a choice, not a default.
- In wide views Balanced and Coarse are nearly one, because Balanced steps down when a cell is hardly a pixel.
- In the acid scene the first arm of a run meets a lighter World. Legacy was therefore run last.
- No P400 or other small card was measured.

## 12. Pictures

![Casting](2027-01-01-depth-atmosphere/second-casting.jpg)
![Default and depth](2027-01-01-depth-atmosphere/second-default-and-depth.jpg)
![Marking](2027-01-01-depth-atmosphere/second-marking.jpg)

The corridor lamp of Night Works was moved to the floor in this round, so its views are compared by switching casting and not with the former build.
