---
title: Collapse Theatre
status: Experimental
document-kind: guide
scope: Draft branch claude/collapse-theatre; scripted runs only, owner viewing still outstanding
canonical-for: [collapse-theatre]
last-reviewed: 2026-12-24
related-documents: [demolition-shift.md, ../architecture/objectshard-under-collapse.md]
---

# Collapse Theatre

A 14-storey tower of real material comes down while its acid, water, oil and lava
keep running. You watch; nobody plays. It is an ordinary editable Structures
World the whole time: pause it and paint, cut or inspect as usual.

Open it from **Commands · Collapse Theatre**, or launch with `--collapse-theatre`
(`--theatre-show=west|crown|control`, `--theatre-tier=show|stress`, and `--theatre-play` to begin at once).

## How do I watch it?

| Control | Does |
|---|---|
| Space or P | Play, pause |
| Step | One turn |
| Backspace or Restart | The same tower from the start |
| First list | Twist, Pancake or Control |
| Second list | Show, or the harder Stress |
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
- **Stress** (second list). Both acid rooms at once, a flooded metro and a full
  roof pool. Harder on purpose, and slower.

## What is decided, and by what?

| | |
|---|---|
| Authored | The drawing, joint ratings from the drawn weights, crack and crush lines, camera shots |
| Load model (`workbench_structure_model.gd`) | Which joint gives next, from the weight on it and the blows it takes. An approximation, and it says so |
| World | Acid, fire, lava, water, rubble. The first failure is acid eating a column |
| Physics | Every loose piece, from the moment it is cut free |

Nothing is on a timer, no piece is moved by the show, and nothing is decoration.
A joint that fails becomes rubble cell for cell. A loose floor with too much on it
is cut under its top slab, and the rest of it is ground to rubble where it lies.
The same start gives the same collapse to a thousandth of a cell at any frame rate.

## What does it cost?

PERF

## How do I change the tower?

`tools/collapse/tower.py` draws it. Run it again after any change; it works out
the weights and ratings and refuses a floor that is too large to come loose, is in
two parts, or touches a column it does not stand on. `SHOWS` and `TIERS` at its
top name the material swaps, and how tough loose floors are.

`tools/collapse/watch.py` runs a show in a private profile and writes every
piece, every turn. `COLLAPSE_PLAYER` names the player folder.

## What is still open?

- Nobody has watched it but the test runs.
- Sixteen pieces is the engine's ceiling. When all are taken, a floor that has
  given way keeps its columns until one is free, so the east side can lag.
- Rubble is ordinary powder and stands in steep spires.
