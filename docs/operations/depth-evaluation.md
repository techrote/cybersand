---
title: Depth and darkness evaluation
status: Current
document-kind: guide
scope: Windows evaluation of the depth, light and air work on claude/depth-atmosphere-renaissance
canonical-for: [depth-evaluation]
last-reviewed: 2027-01-01
related-documents: [../architecture/depth-and-air.md, pressure.md, deckwalker.md]
---

# Depth and darkness evaluation

## What to open

Extract the folder to a writable place on Windows x64 with Vulkan. Keep **Profile** for saves and settings. The first start compiles shaders and is slow once.

| Launcher | What it is for |
| --- | --- |
| 01 Night Works | Oppressive dark. Almost nothing is lit |
| 02 Night Garden | The same building, cell for cell, in flower |
| 03 Depth Laboratory | Things that look alike and are not |
| 04 Pressure District | The authored map with its own air and four zones |
| 05 Night Works · Coarse | The same start at the cheapest setting |
| 06 Workbench | Any other map. One without a look of its own starts with Neutral industrial |
| 07 Plain picture | Compatibility, without any of this |

Wait for **Breakable · live**, then **P** to play. A and D run, Space jumps, W and S climb.

## What to try

1. **Night Works.** Run right from the lamp and watch your shadow run ahead. Jump and it jumps. Then look at the store above the corridor: it is black because no light gets there. Pause, set the blast to 5 cells and click the amber pin at the door, or press Lab and aim at 434,370. Play. The door drops into its slot, the corridor lamp crosses the hall, and what stands there throws its shadow over the pond.
2. Open the lighting panel: **View → Full controls → Tools & settings → Display → Lighting**, page **Light and atmosphere**. Under **Look** pick **Luminous night** in Night Works, or **Oppressive dark** in Night Garden. The picture fades across. **The map's own** returns, and the sliders return with it.
3. Switch **Atmosphere** off. Haze and dust go. Every light, shadow and bounce stays.
4. Still there, choose **Light alone, on grey**, **What shines by itself**, **Light in the air** and **What is left without light ×12** in the last list. Set **Far view** and **Actors in the dark** to 0 for the last one. It should be black but for names and lit visors.
5. **Depth Laboratory.** Three pillars look the same and only the left one stops you. Choose **Show the facts**: orange blocks, green is a one-way deck or ladder, yellow is loose, blue hangs behind. Then try **Mark what blocks** as haze, plasma or cold mist, and **Show the way through** during play.
6. Blast the orange hanger at 612,118 with radius 8. The slab turns from wall to loose body and stays orange. What falls from the wall behind stays blue.
7. **Lights and backdrops…** moves and turns lamps. Shadows, bounce and air follow at once.

Each row with a tick can be switched off alone. **Glowing surfaces** off brings back the round lamps of before.

## What is not settled

The night presets, the strength of the haze, and how dark an actor may get.
