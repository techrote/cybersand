---
title: WaveFlow Renaissance II refinements of character
status: Current
document-kind: audit
scope: What causes the seam, the standing heap, the teeth, the slow vessels and the buried parcels of Gameplay Wave Water, which optional refinements cure them, and which ideas failed; draft branch only, no owner acceptance implied
last-reviewed: 2027-01-01
related-documents: [2026-12-31-waveflow-renaissance-2.md, 2026-12-31-waveflow-renaissance-2-witness.md, ../architecture/wave-flow-v1.md]
---

# WaveFlow Renaissance II: small cures that leave the character alone

These trials explain the Gameplay limits. The integrated draft keeps the stock transport and the head-flow witness. All three candidate laws stayed out.

## Why does each fault happen?

**The seam.** A round has three steps: settle each column, work out the flow
through each face, move the Water. Only the top 32 rows of a column flow. On a
slope the column uphill ends its 32 rows a little higher than the column
downhill, so the last row or two of each column give 64 units to the downhill
side and get none from uphill: 255 - 64 = 191. The next round's settle fills that
hole from the surface before anything else. A tick is shown after the third
step, so the hole is always in the picture. Teeth stand over upright streaks
for the same reason: a column that gives more than it gets is a little hollow in
all 32 rows.

**The heap.** Flow through a slope does not depend on the slope. Measured on the
shipped law, units a round through one column of faces:

| Place | Slope, rows a column | Water depth | Flow | Busiest row |
|---|---:|---:|---:|---:|
| ledge, tick 500, 2 to 24 columns behind the brink | 1 | 35 to 56 | 2,098 to 2,141 | 64 |
| `water-silly`, tick 300, left flank | 2 | 65 to 221 | 2,048 to 2,187 | 64 |
| `water-silly`, right flank | 1 to 1.4 | 92 to 237 | 2,071 to 2,179 | 64 |
| `water-silly`, plateau | 0 | 229 to 248 | 140 to 1,360 | 7 to 50 |
| neck 9, tick 200, more than 10 columns from the neck | 0.1 to 0.8 | 94 to 111 | 14 to 1,393 | 10 to 46 |

Every sloping column passes the same 33 or so rows at the limit of 64. What comes
in on one side leaves on the other, and the slope keeps its shape while the
plateau sinks. This also pins the brink: to pass 2,100 units at 64 a row it
needs about 32 rows, however deep the reservoir is. The funnels over narrow necks run
well below the limit, which is why changes to the limit hardly reach the glugging.

**The teeth** are the same thing in small. A bump on a slope at the limit passes on
as much as it takes in, so it stands there.

**The joined vessels do level.** The witness stopped watching at 1,500 ticks. The
difference falls by about 9 cells every 100 ticks, from 160 to 22 cells at tick 1,600,
and crosses zero near 1,800. After that both stay within 3 cells up to tick 6,000.
The channel is 8 rows high and passes 64 units a row and round, which is the
whole speed limit. Busy Worlds also uses `set_head_flow(Water, 16)`, which levels
joined Water by itself; an ordinary Workbench canvas does not.

**The buried parcels.** A parcel that Water closes over looks for room in the 64
rows above it. Below that it hangs until the Water sinks, and keeps its slot.

## Disposition of the prototypes

Bulk smoothing removed 13–21% of dense packets from the neck and funnel.
Rejoining buried parcels brought no visible improvement. Filling holes left
ripples behind moving hulls. The experimental controls, their private state and
the tests specific to those laws remain on the characterisation donor.
The retained witness can run `headflow=16 settling=180` inside a simulation
region to compare the Busy Worlds settings with ordinary Gameplay.

## What failed, and why?

All on the law of an ordinary canvas, one start each. "Edges" are distances from
the witness tolerance; 1 is its edge.

| Idea | Result | Why |
|---|---|---|
| Let the last 8 of the 32 rows carry less and less | Seam mostly gone, but ledge flow down from 16.6 to 14.6 cells a tick and the arriving wave from 7.0 to 5.9 cells | It takes flow and waves away |
| Let rows under the 32 follow, where the surface falls that way | Ledge flow down to 12.5, teeth up sixteenfold | At each bump the deep flow switches on and off: it makes the bumps |
| The same, following the flow whatever the surface does, 4 units less a row | Ledge flow up to 19.9 and the brink no longer pinned; necks still glug; but `water-silly` no faster, its teeth 1.11 against 0.64, and the arriving wave 3 edges too high | The best of the family, yet not a cure for the heap it was meant for |
| The same only for flow above 32 units, or growing with its square | Ledge flow 15.4 and 16.9, teeth 0.44 and 0.30 against 0.02 | Any bend in the law starts bumps, and bumps slow the flow |
| Raise the limit from 64 to 96 or 127, everywhere or on steep slopes only | Ledge flow down to between 12.4 and 13.9, teeth up 6 to 29 fold | The same |
| Deep Water moving under slopes steeper than 45 degrees, with its own inertia | `water-silly` tears into columns | Hundreds of rows push at once; too stiff for two rounds a tick |
| Add a little flow in proportion to the slope | No visible change | Too weak at any value that is stable |
| A curtain poured in step with the Water falling past it | Dashes instead of a line, and the ledge drains 30% slower | Reads as a dashed line, not as Water |

The heap is therefore a limit of this law at two rounds a tick and not a fault with a
small cure. Three existing settings do move it: more rounds a tick, Fast Lip and
a larger parcel pool. `water-silly` has its pool of 4,096 parcels full from tick 200
on. With 16,384 and nothing else changed, 69,300 cells are left after 900 ticks instead of
71,000, and teeth drop from 0.64 to 0.43.
