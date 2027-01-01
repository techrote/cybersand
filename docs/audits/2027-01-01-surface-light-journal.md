---
title: Lamps and surfaces working journal
status: Historical evidence
document-kind: audit
scope: Chronological record of the lamp, surface, torch and water work on claude/depth-atmosphere-renaissance
canonical-for: [surface-light-journal]
last-reviewed: 2027-01-01
related-documents: [../architecture/lamps-and-surfaces.md, ../architecture/depth-and-air.md, 2027-01-01-depth-atmosphere-journal.md]
---

# Lamps and surfaces working journal

Third round on `claude/depth-atmosphere-renaissance`, from `61d3a8f2e`. Draft, on hold for the owner. WaveFlow and techrote/cybersand#1098 are untouched. No native source changed.

## 1. Lamps of a real size

- A tube was three points, so it threw three fans. It is now one lamp cut into sections, each with a ray map, and the light is summed by the angle each section fills.
- **Evenness** 14 cells below a panel, darkest over brightest along its length: 0.81, against 0.09 with the three points.
- **Shade under a bar**, near and far: a point gives 0 and 0. A tube gives 0.00 at 11 cells and 0.87 at 163, where most of it looks past the bar.
- Rays that left a cone were stored as 0 and made speckle. They are stored as far away now.
- Rays that started behind a lamp counted as blockers. A section now knows its near side.
- Each block of cells settles once which sections it sees in full, so that most cells test no shadow at all.

## 2. Surfaces that answer

- One direction for the sum of all lamps puts a false highlight between two of them. Each lamp now makes its own. Between a warm and a cold tube on polished tiles, nothing shines that neither of them makes alone: 0.000.
- A shortcut for cells in full light first divided a highlight by a weight of 0.
- **Wet concrete** sends back 0.78 of what it does dry, and 0.98 with wet surfaces off.
- A break was first missed at the edge of a work group, where a neighbour had already been brought up to date. It now leaves a mark for one frame, which both sides read.

## 3. Torch, aim and trails

- F is the camera in the Workbench, so the torch took L. The editor's Line tool keeps L while paused.
- The fading copies behind a fast acrobat were drawn bodies. They are off, cleared when off, and never reached the shadow outlines.
- Headlamps now have rays of their own, which every actor but the wearer stops.
- The open witness of a walking shadow: the pilot walks with ordinary keys into the light of the opened room in Rainworks. The wall behind reads 0.004, and 0.065 with casting off.
- The open witness of a broken door: with the shutter whole the hall reads 0.000, then and later. With its pin blasted it reads 0.166, the water 0.052, and the wall over the opening stays at 0.000.
- **The torch stayed lit in the next map**, because its state was saved with the settings. The actor shadow test found it: a white cone where its shadow should be. The next map now starts as that map says.

## 4. Water

- Pools and wet floors show the lit picture above them. Lamps are laid in by the light pass, so a lamp off screen still glints.
- A small red lamp over a pool: the water below it reads 0.25 and 72 cells beside it 0.09. Moved by those 72 cells, the two change places. With a shelf between, it is gone.
- **The stripe where a body meets water was grey in every light**, as the owner saw in Rainworks. It was painted at a fixed brightness, and so was the tint of what stands below. The shape is kept. It is clear at its foot, white along its crest, and has only the light that falls on it: 0.000 in the dark, 0.155 under a lamp.

## 5. Atmosphere off means off

Screen mist and screen beams had switches of their own and stayed on. The one switch now holds them at 0 and keeps their values. Checked with both set high, off, on and after saving.

## 6. One name for two controls

The new contact shade was saved under the same name as the older contact shadow switch, so each overwrote the other on every restart. `test_workbench_breakable_switch.gd` caught it. The panel test now refuses any two controls with one name.

## 7. Less work for the same picture

The first measurement of this round cost 40 % more GPU time than the former build, and Coarse in a wide view more than Balanced had.

- **With every new feature off it cost nearly as much.** All stages were one large shader. Each is now built by itself: about a fifth off the small ones, nothing off the light stage.
- **This GPU hid the work.** Half the blocks took two thirds of the time. A large GPU seems to wait for the longest thread of so small a job. Repeating a stage side by side showed what it does: three times the former work.
- **Most blocks have nothing moving in them.** They now keep their light. The first version saved little, for three reasons found by counting: a lamp counted as changed when its rays were traced again and came out the same, as running water makes happen; gas near a block woke it; a torch moves by 0.003 cells with its bearer's breath.
- **One block in four, picked in a regular pattern, took an eighth longer** than scattered over the picture. Probably a pattern loads the same few processors.
- **Starting the large shader for a block that then does nothing is not free.** A small pass lists the blocks, and the light stage is started for those alone.
- A shortcut for highlights of glowing surfaces drew a faint contour on tiled walls. It is now gradual.
- `verify_rainworks_render.gd` freezes a moving scene, has everything worked out afresh and compares. It found lamps that left their light behind for three frames. Two faults put in by hand make it fail.
- `test_light_fixtures_render.gd` found that blocks cut off by the edge of the window were not on the list.

## 8. Cost

TITAN RTX, driver 581.80, Forward+, 1600 x 900, vsync off, simulation running, same scenes, cameras and lights. Former is `61d3a8f2e` itself, run in turn with this build, twice each. Mean and 99th percentile, ms of GPU time. Measured at `cb0c0466d`. Two small changes to the arithmetic came after it.

| Scene | | Light pass, former | Light pass, now | All GPU, former | All GPU, now | |
| --- | --- | --- | --- | --- | --- | --- |
| Pressure, 480 x 270 cells, 12 lamps | Coarse | 0.79 / 1.93 | 0.87 / 1.01 | 1.98 / 3.50 | 2.19 / 3.51 | +10 % |
| | Balanced | 0.98 / 2.55 | 1.10 / 2.45 | 2.19 / 3.77 | 2.43 / 3.71 | +11 % |
| | Fine | | 2.91 / 4.88 | | 4.25 / 6.11 | |
| Industry, 480 x 270, 12 lamps | Coarse | 0.70 / 2.45 | 0.70 / 2.41 | 1.81 / 3.87 | 1.98 / 4.54 | +9 % |
| | Balanced | 0.77 / 2.28 | 0.80 / 2.41 | 1.87 / 4.01 | 2.09 / 4.38 | +12 % |
| | Fine | | 1.75 / 3.50 | | 2.79 / 4.71 | |
| Acid cascade, 1460 x 882, 1 lamp | Coarse | 3.85 / 7.36 | 4.32 / 7.74 | 5.63 / 9.00 | 6.21 / 10.11 | +10 % |
| | Balanced | 4.02 / 6.99 | 4.64 / 8.01 | 5.75 / 8.78 | 6.54 / 10.35 | +14 % |
| | Fine | | 5.97 / 9.21 | | 7.85 / 11.02 | |
| Pressure, pilot running, view following | Coarse | 0.64 / 0.99 | 0.84 / 2.26 | 1.73 / 3.11 | 2.01 / 3.86 | +16 % |
| | Balanced | 0.75 / 1.55 | 0.96 / 1.94 | 1.82 / 3.35 | 2.13 / 3.41 | +17 % |

| New maps, all GPU | Coarse | Balanced | Fine |
| --- | --- | --- | --- |
| Rainworks, intake | 2.25 / 4.88 | 2.48 / 3.86 | 3.99 / 5.49 |
| Lumen Hollow, west | 1.57 / 2.29 | 1.75 / 2.63 | 3.36 / 4.27 |
| Light Bench, two tubes of 230 cells | 1.59 / 2.62 | 1.95 / 3.24 | 3.39 / 4.99 |

What one thing costs in Rainworks at Balanced, by switching it off: lamp shapes 0.33, highlights 0.23, actors casting 0.14, wet surfaces and reflections under 0.03. The pilot's torch, lit and running, 0.11. In Pressure lamp shapes save 0.24, since one tube is less work than three points.

- Running in Rainworks with the torch: 2.42 / 3.64, Coarse 2.05 / 2.97.
- When the view moves on by 16 cells every block is lit again. That is the peak of the light pass, and a moving view has more of them.
- Frame time is set by the simulation in all of these, and did not change beyond its own spread.
- No smaller card was available. Nothing here says what one would do.


## 9. Checks

At `c5b321d73`, the last change to code. What follows it is documents and pictures.

- `gate.py` on native Vulkan: 17 of 17. New in it: `verify_surface_light_render.gd`, 33 checks, and `verify_rainworks_render.gd`, 25.
- 31 affected suites from the repository's runner, each with a profile of its own: all pass.
- `dark.py`: 15 views with nothing left when every light is off, Rainworks and Lumen Hollow included.
- Points and cones draw the same picture with lamp shapes on and off, to 1 % of full brightness.
- `shading.py`, `optics.py`, `sync_surface.py` and `surfaces.py` with `--check`, `check_docs.py`, `check_repository.py`, `check_ci_provider_policy.py`, `git diff --check`.
- Retrieval evaluation: the same rank for all 33 and all 174 questions as before this round.
- Not done: no small graphics card, no playtest by another person, and the native library was not rebuilt, since none of its inputs changed.

## 10. Brought up to main

Main gained WaveFlow II, techrote/cybersand#1098, while this round was made. It is merged here at `e4af80863`. The one conflict was in `docs/README.md`, where both introductions stay. Nothing of WaveFlow was changed, and the native library is now the one main carries.

- On the merged tree: `gate.py` 17 of 17, 35 affected suites with the water ones included, and the repository checks. All pass.
- Costs and pictures above are from before the merge. The light does not read the native library, but water may run a little differently.

## 11. Pictures

Native Vulkan captures at 1600 x 900, cropped to the World. Nothing is retouched. "New values at 0" is this build with the new work switched off, for maps that did not exist before. "Former build" is `61d3a8f2e` itself.

Lamps, surfaces and the torch:

![Lamps](2027-01-01-surface-light/lamps.jpg)
![Surfaces](2027-01-01-surface-light/surfaces.jpg)
![Torch](2027-01-01-surface-light/torch.jpg)

Where a body meets water, before and now. Before is `aba026470`:

![Waterline](2027-01-01-surface-light/waterline.jpg)

Rainworks, its shutter, and Lumen Hollow:

![Rainworks](2027-01-01-surface-light/rainworks.jpg)
![Shutter](2027-01-01-surface-light/shutter.jpg)
![Lumen Hollow](2027-01-01-surface-light/lumen-hollow.jpg)

Old maps as they open, former build and now, then the atmosphere switch and the dark:

![Old maps](2027-01-01-surface-light/old-maps.jpg)
![Atmosphere](2027-01-01-surface-light/atmosphere.jpg)
![Darkness](2027-01-01-surface-light/darkness.jpg)

Comparing old maps side by side found two things that no test had: a dashed edge right at long lamps, from rounding, and white cabinets burnt out by highlights. Both are fixed.
