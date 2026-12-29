---
title: Collapse Theatre
status: Current
document-kind: guide
scope: Draft branch claude/collapse-theatre; scripted runs only, owner viewing still outstanding
canonical-for: [collapse-theatre]
last-reviewed: 2026-12-24
related-documents: [demolition-shift.md, ../architecture/objectshard-under-collapse.md]
---

# Collapse Theatre

Extreme reuses the live piece count and occupied rectangle area observed
before the turn's edit. The joint reader visits the same sixteenth of the
joint list in the same order. See [the two Extreme windows](destruction-at-scale.md)
for the distinction between the early crushes and the later pile.

A 14-storey tower of real material comes down while its acid, water, oil and lava
keep running. You watch; nobody plays. It is an ordinary editable Structures
World the whole time: pause it and paint, cut or inspect as usual.

Open it from **Commands · Collapse Theatre**, or launch with `--collapse-theatre`
(`--theatre-show=west|crown|control`, `--theatre-tier=show|crew|stress|extreme`,
`--theatre-water=wave|pressure`, `--theatre-bodies=16..64`, and `--theatre-play` to begin at once).

## How do I watch it?

| Control | Does |
|---|---|
| Space or P | Play, pause |
| Step | One turn |
| Backspace or Restart | The same tower from the start |
| First list | Twist, Pancake or Control |
| Second list | Show, Crew, Stress or Extreme |
| Loose pieces | 16 to 64 at once. 48 unless you choose |
| Another fall | The same tower, a little stronger here and weaker there, so it falls another way. Each number is always the same fall |
| Growth clings | Extreme only. On: plants keep hanging where the building stood. Off: what has lost its floor falls |
| Full speed list | Half, quarter, tenth. Every turn is still 1/60 s |
| Wheel, middle drag | Take the camera. **Director** gives it back |
| The strip, bottom left | Click any moment to see it again, or to wind forward |

The strip shows loose and moving pieces, and how much rubble, water, acid, fire
and smoke there is. Marks along its top are joints that gave, floors that were
crushed and pieces that came to rest.

## What are the shows?

- **Twist.** Acid eats two west columns near the ground. The west side drops, its
  ties pull the east side over, and floor after floor is crushed.
- **Pancake.** Acid takes a column under the top floors. They land on the block
  below and break it from the top down. The upper storeys fold out over the plaza.
- **Control.** The same drawing with water where the acid was. Nothing happens.

And in the second list:

- **Crew.** Four machines push back at the wreck. A Scout goes down with the plaza and
  tries to drive out, a Gyrocrate grinds against the jam under the skybridge, a heavy
  Wisp rams the heap, and a Surveyor is swatted off its post by the hung plant room.
  A driver only holds the controls a player would. The wreck mostly wins: it stops,
  shoves and buries them.
- **Stress.** Both acid rooms at once, a flooded metro and a full roof pool.
- **Extreme.** Acid, lava, oil, gunpowder, sodium, coal and gas in fourteen rooms,
  things growing in the rest, and four hard species rooted beside the annex.

## What is decided, and by what?

| | |
|---|---|
| Authored | The drawing, joint ratings from the drawn weights, crack and crush lines, camera shots |
| Load model (`workbench_structure_model.gd`) | Which joint gives next, from the weight on it and the blows it takes. An approximation, and it says so |
| World | Acid, fire, lava, water, rubble. The first failure is acid eating a column |
| Physics | Every loose piece, from the moment it is cut free |

Nothing is on a timer, no piece is moved by the show, and nothing is decoration.
A loose floor with too much on it is cut under its top slab, and the rest of it is
ground to rubble where it lies. Of every hundred cells that break, 40 are left as
rubble if they were crushed or cut and 30 if they came off as crumbs. The rest is
destroyed and booked as destroyed (`rubble_lost`); left whole, it buried the wreck.
The same start gives the same collapse to a thousandth of a cell at any frame rate.

## What does it cost?

Measured on a TITAN RTX and a Ryzen 5 5600X, lit Vulkan, v-sync on, from the first
break to turn 700. Same seed, same camera, one run each.

| Twist, loose pieces allowed | fps | p95 ms | p99 ms | worst ms | floors that never got a slot |
|---|---|---|---|---|---|
| 16, before this work | 59.3 | | 42 | 66 | 4 |
| 16 | 60.0 | 18 | 21 | 24 | 4 |
| 24 | 60.0 | 20 | 26 | 32 | 0, after waits of up to 56 turns |
| 32 | 58.6 | 24 | 29 | 36 | 0 |
| **48** | 57.0 | 26 | 31 | 35 | 0 |
| 64 | 57.9 | 25 | 29 | 33 | 0 |

48 is the default: nothing waits, and it leaves room for another fall. At 64 this
fall is the same fall.

| At 48 | fps | p95 ms | p99 ms | worst ms |
|---|---|---|---|---|
| Pancake | 54.5 | 27 | 37 | 51 |
| Stress | 55.7 | 27 | 32 | 39 |
| Stress on PressureFlow | 53.3 | 30 | 37 | 40 |
| Extreme | 45.7 | 36 | 44 | 64 |
| Crew | 43.6 | 32 | 38 | 40 |

**None of the full falls holds a clean 60.** Without v-sync, a frame of Twist's
break-up, two to five seconds in, takes 15 ms in the middle and 28 at the 95th
percentile; the long ones are turns in which a floor cracks, is cut or is crushed.
After that it takes 8. The same code measured 12 and 27 earlier the same day, so
allow for the machine. Nothing here was measured on a smaller one.

## How do I change the tower?

`tools/collapse/tower.py` draws it. Run it again after any change; it works out
the weights and ratings and refuses a floor that is too large to come loose, is in
two parts, or touches a column it does not stand on. `SHOWS` and `TIERS` at its
top name the material swaps, and how tough loose floors are.

`tools/collapse/watch.py` runs a show in a private profile and writes every
piece, every turn. `COLLAPSE_PLAYER` names the player folder.

## What is still open?

- The break-up misses 60 Hz at 48 pieces, and Extreme misses it throughout.
- When every slot is taken, a floor that has given way stands until one is free.
  64 is the engine's ceiling.
- Rubble that lands on a moving piece rides on it as powder, not as weight on it.
- Water on PressureFlow costs about 2 fps more than Wave Flow here.
