---
title: Depth and darkness evaluation
status: Current
document-kind: guide
scope: Windows evaluation of the depth, light, lamp and surface work on claude/depth-atmosphere-renaissance
canonical-for: [depth-evaluation]
last-reviewed: 2027-01-01
related-documents: [../architecture/depth-and-air.md, ../architecture/lamps-and-surfaces.md, pressure.md, deckwalker.md]
---

# Depth and darkness evaluation

## What to open

Extract the folder to a writable place on Windows x64 with Vulkan. Keep **Profile** for saves and settings. **Views** has comparison pictures. The first start compiles shaders and is slow once.

| Launcher | What it is for |
| --- | --- |
| 01 Rainworks | A flooded pumping station on a wet night. Starts with the torch lit |
| 02 Lumen Hollow | A cave that lives, lit by what grows in it |
| 03 Light Bench | Five lamps of different shape, and forty surfaces between two lamps |
| 04 Night Works, 05 Night Garden | One building, two nights |
| 06 Pressure District | An older authored map in the new light |
| 07 Depth Laboratory | Things that look alike and are not |
| 08 Rainworks Coarse | The same start at the cheapest setting |
| 09 Workbench | Any other map |
| 10 Plain picture | Compatibility, without any of this |

Wait for **Breakable · live**, then **P** to play.

| Control | Does |
| --- | --- |
| A, D, Space, W, S | Run, jump, climb |
| Mouse | Aims, and points the torch |
| L, or click the right stick | Torch on and off, while playing |
| P | Pause. Paused, L is the editor's Line tool |

The lighting panel is **View → Full controls → Tools & settings → Display → Lighting**. Find also opens it: type Lighting.

## What to try

1. **Rainworks.** Walk right through the puddles with the torch. Concrete, brick, rust and the polished drum each take it their own way. Pause, set the blast to 5 cells, click the amber pin above the shutter at 706,372 and play. The shutter drops and the lit room crosses the hall and the water. Walk into that light and look at the wall behind you.
2. **Light Bench**, left room. The same bar hangs under a point, a cone, a tube, a panel and a slanted tube. In the panel, page **Sources**, switch **Lamps shine from their real shape** off: the panel falls back into three fans.
3. **Light Bench**, right room. Enamel, glass and brushed metal mirror the two tubes, brick and thatch do not. Water runs down one half of the first concrete square. On page **Surfaces** press **Pick in World**, click a swatch and move its sliders. **Lights and backdrops…** has a lamp called **One to move**: switch it on and drag it over them.
4. **Lumen Hollow.** Look into the pools from both sides, then put the torch on.
5. **Atmosphere** off on its page takes all haze, mist, beams and dust away and leaves every light. The rows say **off** and keep their values. On again brings them back.
6. Under **Look**, **As before · legacy** is the picture from before any of this. **The map's own** returns.
7. In the last list beside Look, **What shines by itself** and **What is left without light ×12** show what is lit by nothing. Names and lit visors are all there should be once **Far view** and **Actors in the dark** are 0.

Each row with a tick can be switched off alone, to compare.

## What is not settled

How strong highlights and reflections should be by default, how long a surface stays wet, and how dark an actor may get.
