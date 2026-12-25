---
title: Demolition Shift
status: Experimental
document-kind: guide
scope: Draft pull request 1069; scripted play only, owner play still outstanding
canonical-for: [demolition-shift]
last-reviewed: 2026-12-23
related-documents: [../architecture/workbench-mechanical-material.md, ../architecture/cumulative-workbench-mechanics.md]
---

# Demolition Shift

Three jobs on one editable Structures start. Cut supports, use the rubble, ride
the cage down and clock out before the roof does. Everything that moves is the
ordinary shared World: one native tick, one Rapier space, real pieces.

Open it from **Commands · Demolition Shift · choose a job**, or launch with
`--demolition`.

## Play

| Control | Does |
|---|---|
| Click, or Enter for the nearest marked post | Cut straight through a beam, slab or loose piece in reach |
| Backspace | Restart: the uncut site, new pieces, new machine, new physics space |
| P | Pause |
| Hold the drive key | Crawl, then cruise, then a hard shove when the bar turns red |
| V | Scout: throw the winch line at the pointer, or let go |
| A or D, on its roof | Buggy and bike: flip back onto the wheels (C also works) |
| Torch switch | Off gives the mouse back to painting |

- **Core run** (Scout). Drop the deck, load the core, carry it over the sump.
  The low lift is safe. The high lift, up the ramp, pays more.
- **Clear the road** (Loose Cannon). Drop the plug and the step, then get out fast.
- **Jammed road** (Trials Rat). The plug was cut high. Trim its stump, drop the step.

A loose piece of 240 cells or fewer burns away whole. The site's steel and
concrete can be cut; its rock cannot.

## Runs that win

Scripted key presses, 23 December 2026, headless. Nobody has played these yet.

| Job | Machine | Route | Result |
|---|---|---|---|
| Core run | Scout | Low lift | Silver, 69.3 s |
| Core run | Scout | Plank ramp, high lift | Gold, 77.0 s |
| Clear the road | Loose Cannon | Plug and step cut | Gold, 36.2 s |
| Clear the road | Scout | Plug and step cut, D and A held flat | Gold, 31.8 s |
| Jammed road | Trials Rat | Stump trimmed, step cut | Gold, 45.1 s |

The clock starts with the first cut that goes through, or the first drive key. A
refused click does not start it. A charge counts only what its cut really removed:
if the post is already gone the job says *cleared*, and a charge that is refused
for a moment tries again. While towing, the job says when the line has caught, when
the core sits in the low lift, and when it is credited.

Leaving the step up counts as a road not opened. A Scout that crawls along the
long wall gets pinned under a roof slab. It can cut the slab apart and climb out.

## Overpowered machines

`"tune":"hot"` in an actor's saved options swaps in the setup from
`workbench_power_tune.gd`. Without that key a machine is stock. The job card has
a switch for it. Weight, bite, engine, brake and deck hold are separate numbers.

| Machine | Excess | How it goes wrong |
|---|---|---|
| Scout | Shove to 130 cells/s, 2 g of bite, winch on V | Wheelies and sheds its load |
| Centipede | Two driven hulls on a hinge | The back half keeps coming |
| Loose Cannon | Tyres climb walls, A/D pitch | Arrives faster than it can stop |
| Trials Rat | Charged hop, best climber | The last of the charge flips it |
| Gyrocrate | Flywheel shoves a 672 cell slab | Keeps shoving after you let go |

## Machine roster

All 47 articulated machines were placed on loose planks and slabs in stock form,
driven with key presses and restarted. None raised a fault or a hold, and every
restart gave new bodies. `tools/demolition/evidence/roster.json` has each row.

| Verdict | Machines |
|---|---|
| Drives on loose pieces | 46 of 47 |
| Rests on them, does not roll | Gemini. It moves only on its thrusters, Space and Shift, and is the same on plain floor |
| Leaves the ground at once, so contact is brief | Luna, Rocketblade, Tricopter, Needlejet, Heavylift, Skimmer |
| Offered in the shift, overpowered | 11 of these, plus the Scout and Centipede tanks |
| Holds a loose piece but cannot drag it far | Winchbug |

The tanks were checked separately. Scout and Centipede cannot climb the 14-cell
spill or the 28-cell block. Loose Cannon and Trials Rat clear both.

## How it is built

- `tools/demolition/site.py` draws the site as one packed Play sheet, with looks.
  Run it again after any change. Sizes in it follow measured limits.
- `workbench_demolition.gd` turns clicks into cuts, burns the fuse and measures
  the result by casting rays through the shared space.
- `workbench_mechanical_material.gd` owns `cut`. One cut is one witnessed native
  batch and one geometry rebuild. Split uses the same path.
- A cut never enters the authored start, so Restore always returns the full site.
- `workbench_mechanical_overlay.gd` has an optional `appearance` callable, and
  each row carries `authored_origin`: the start's cell for local cell (0,0).
  Mechanics work the same with neither.

## Structures behaviour that changed

- A cut member now comes loose while a machine stands on it. Before, a wheel's
  square mask kept it fixed until the machine drove away.
- Winch and clamp can hold a loose piece in shared Structures, with an equal and
  opposite pull. Ordinary maps are unchanged.
- An unmoved piece keeps its raster and its accepted plan while the World revision
  and composition receipt prove nothing changed.
- Loose pieces are drawn with the World's own finish and light, also on the faces a
  cut opens. Deep liquid and jams no longer stop the World; see
  [ObjectShard under collapse](../architecture/objectshard-under-collapse.md).

## Cost

Matched runs on 23 December 2026, before the last site and fuse changes, headless at a fixed 60 Hz, one at a time on a
Windows desktop that other work was also using. Both builds share source, compiler, seed, start and
key presses. The control has only the reuse switched off. Each figure pools two
runs, ordered control, new, new, control. Every pose matched on every turn.

| Scene | Loose pieces, most | Median turn, ms | 99th percentile, ms | Turns over 16.7 ms |
|---|---|---|---|---|
| Scout over one slab | 1 | 6.6 → 6.1 | 12.7 → 14.2 | 0% → 1% |
| Twelve slabs at rest | 12 | 13.9 → 10.3 | 21.6 → 24.1 | 6% → 9% |
| Twelve slabs tumbling | 12 | 16.0 → 16.6 | 24.5 → 24.6 | 33% → 48% |
| Core run, repeated cuts | 6 | 12.5 → 10.0 | 23.8 → 20.2 | 7% → 3% |
| Buggy route, roof chain and return | 12 | 22.7 → 17.8 | 45.7 → 37.9 | 98% → 57% |

**Tumbling costs more.** When every piece moves every segment there is nothing to
reuse, and keeping the lists costs about 0.6 ms. The slowest single turns, up to
180 ms, are cuts that free large pieces. They did not improve in the chain.

Rapier itself takes about 1 ms of a heavy turn. Moving live rubble into native
cells would therefore not address the main cost, so it was not attempted. The
raw figures are in `tools/demolition/evidence/matched-cost.json`.

## Limits

- Sixteen loose pieces at once. A cut beyond that waits for room and says so.
- A piece's bounding box may cover 16,384 cells at most.
- Automatic hold recovery does not apply to Structures. A hold needs Restart.
- Loose pieces are drawn in flat colour until a presentation sets `appearance`.

## Checks

```sh
godot --headless --fixed-fps 60 --path godot --script res://tests/test_workbench_demolition.gd -- --pilot-by-instance
godot --headless --fixed-fps 60 --path godot --script res://tests/test_workbench_power_tune.gd -- --pilot-by-instance
```

`tools/demolition/probe.gd` records a run turn by turn: poses, loose pieces,
which piece each track station stands on, contacts, holds and the cost ledger.
`bench.py` runs it in a private profile.
