---
title: Quick liquids and growth in mid-air
status: Current
document-kind: contract
scope: Native World settings and their Workbench switches; draft branch claude/collapse-theatre
canonical-for: [quick-liquids, head-flow, swift-fall, growth-anchor]
last-reviewed: 2026-12-24
related-documents: [liquid-solver-family-policy.md, wave-flow-v1.md, pressure-flow-v1.md, ../operations/collapse-theatre.md]
---

# Quick liquids and growth in mid-air

Three settings of a running World. With none of them made, a World is what it was,
to the last bit. None is hashed or saved, so whoever installs a World sets them again.

## Why did oil, acid and lava look slow?

Their rule moves a cell one step a tick and carries no pressure. They fell a third as
fast as the slabs around them, crept along a floor, and never rose in the other arm
of a pipe at all. Water has laws for that; they have none.

| Setting | What it does |
|---|---|
| `set_swift_fall(material, fall, level)` | A cell its own rule has just moved goes on, up to 8 cells down or along. Works for rubble too |
| `set_head_flow(material, readiness)` | A connected body finds its level. Its highest surface feeds its lowest opening, faster the greater the drop |

Head flow looks for bodies afresh each tick, from runs of cells joined row to row,
and only while part of one is awake. Within one liquid the parcels are
interchangeable, so a cell goes straight from the top to the opening. Cells that are
falling press on nothing and take no part. A wall, a piece or a different liquid ends
a body. It costs nothing when the body is level.

What it leaves out: a pinhole lets through as much as its own cells can hold in a
tick, whatever the liquid's thickness; air is not trapped, so a sunken bell fills; and a
liquid that keeps its own momentum (`InertialCellularV1`) refuses it.

## What does each law do?

`tools/collapse/liquids.cpp`, 384 x 256 cells, 24 December 2026, Ryzen 5 5600X, six
workers. *Fall*: a 60 x 40 block drops 110 cells. *Level*: a 90 x 120 column spreads
over the whole floor to within 3 cells. *U-tube*: two arms joined under a wall balance
to within 4. Ticks, and the middle tick's cost.

| Liquid and law | Fall | Level | U-tube | µs a tick, levelling |
|---|---|---|---|---|
| Oil, acid or lava, as before | 167 | not in 3,000 | not in 3,000 | 590 |
| The same, swift | 51 to 55 | not in 3,000 | not in 3,000 | 605 |
| Oil, swift with head | 45 | 201 | 74 | 745 |
| Acid, swift with head | 45 | 208 | 77 | 725 |
| Lava, swift with head | 50 | 326 | 148 | 855 |
| Water on Wave Flow | 75 | 2,343 | 1,723 | 850 |
| Water on Wave Flow with head | 71 | 339 | 246 | 1,130 |
| Water on PressureFlow, bulk | 58 | 162 | 197 | 1,600 |
| The same, with air | 58 | 162 | 197 | 1,515 |

Only PressureFlow with its gas on keeps air in a sunken bell (33% of it after 900
ticks). PressureFlow accepts Water alone; these figures for Water stand in for what
another liquid would do on it. Nobody has carried another liquid on it yet.

## Where is it used?

- The Workbench turns quick liquids on for lava, acid, oil, brine, sludge,
  quicksilver, molten glass and slush (`godot/scripts/quick_liquids.gd`). The switch is
  in the Water lab's advanced page. Water is left to its own law there, because head
  flow flattens waves and boats need them.
- Collapse Theatre turns it on for Water on Wave Flow as well.

## What does growth do when its room has gone?

Plants, fungi, moss and kelp that are not hard stay where they grew, even in the air.
`set_growth_fall(every_ticks)` looks at them that often. A patch that touches no wall,
floor, soil or piece, and rests on nothing, falls as one, new shoots included.
`set_growth_anchor(region, cells)` gives them something to hold in front of: any
nonzero cell of another layer.

In the **Strata** panel, *Growth in mid-air* offers **Stays**, **Falls**, or **Clings
to** the Background, Rear architecture or Atmosphere layer. Painting that layer
changes the hold at once. The choice is saved with the map as `presentation.growth`;
a map without it is written as before, and an older build refuses one that has it.
Structures still does not open on a Strata map, so the two meet only through the
theatre's own switch.

## Which tests hold this?

- `native/tests/test_quick_liquids.cpp`: arms balance, a closed tank and a moving gate
  hold, nothing is lost, one worker equals four, off is off, a level body rests.
- `native/tests/test_object_shard_coordinator.cpp`,
  `unattached_growth_falls_and_rooted_growth_stays`.
- `godot/tests/test_workbench_growth_rule.gd`: chosen, painted, rubbed out, saved and
  opened again in the mounted Workbench.
