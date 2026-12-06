---
title: Pixelboats Water adapters and reservoir exchanges
status: Current
document-kind: reference
scope: Native maritime observations and finite Water custody between ticks
canonical-for: [pixelboats-water-adapters]
last-reviewed: 2026-12-06
related-documents: [rigid-body-hydromechanics.md, pixelboats-flooding-lab.md, pixelboats-large-worlds.md]
---

# Pixelboats Water adapters

The adapter reads the authoritative native World between ticks. Rapier consumes
the completed wrench from its generation-fenced sample. Solids, body masks and
excluded coordinates obscure surface gauges; they do not constitute dry air.

| Solver | Occupancy and quantity | Velocity observation |
| --- | --- | --- |
| Wave | Visible mass / quantum, clamped to one; full visible quantity | Existing wet-conditioned retained horizontal face-flux proxy |
| Current | Partial-cell mass and occupancy | Explicit unavailable zero reference |
| PF | Visible fraction; visible plus authoritative overfill quantity | Retained horizontal flow / (1024 times physical timestep) |
| PF bulk B2 | Same visible/overfill custody; separate bulk transport law | PF horizontal carrier plus retained downward speed / (16 times physical timestep) |
| IN | Whole-cell occupancy and quantity | Carrier Q16 x/y velocity divided by physical timestep |

Wave and PF horizontal proxies are bounded to two cells per physical step. PF
provides no vertical velocity. B2 additionally observes its actual downward
carrier, bounded to six cells per native tick. Invalid timesteps provide no flow observation.
No pressure-head gradient becomes current or extra buoyancy. Receipts identify
adapter version, solver and semantics. This is not CFD or complete fluid-body
momentum conservation. Different solver trajectories are expected.

## Conservative reservoir custody

`withdraw_water_quantity` and `deposit_water_quantity` return actual exchanged
quantity. Compartments change custody by that return value. Masks, nonresident
or excluded coordinates, foreign materials and zero budgets refuse unchanged.
Discharge fills free capacity. IN accepts whole quanta only.

Wave, Current and IN preserve existing external-write semantics. PF withdrawal
consumes overfill first and preserves surviving flow/coherence. PF discharge
fills visible capacity only and quantity-weights incoming signed flow, charging
integer rounding to the existing flow ledger. One complete visible-plus-overfill
transition enters the World external quantity ledger before mutation. Dirty
publication, ordinary activity wakeups and pressure invalidation follow existing
World paths. Gas follows external-edit invalidation. The reservoir is the other
Water owner. No cache acquires physical authority.

Incoming machinery flow may use bounded `body_vx * dt * 1024`. This is explicit
actuation, not a claim of complete pump/hull momentum closure.

B2 withdrawal preserves the surviving downward carrier. Pump inflow has zero
vertical velocity and quantity-weights the receiving carrier; integer rounding
down loses less than one sixteenth of a cell per tick of velocity. This is
deliberate numerical damping, not exact fluid momentum conservation. Ordinary
cell relocation and density swaps carry the B2 velocity with the actual Water;
paint and reaction replacement retire it. Owned quantity remains exact.

## Admission and evidence

PF is an experimental reversible marine selection. The driver remains Wave-only.
Wave voyages remain the only admitted format pending separate-process PF voyage
qualification. Global defaults remain unchanged. Experimental PF bulk selectively
adopts the B2 transport from accepted #920 source
`05e8049054bc3b7ef8c87a809ffd1c57fcba972e`: pressure heads, gas pockets,
conservative strip passes, accelerating falling runs and surface drawdown. B1,
bulk inertia, ballistic pour and approximate gas cadence are unadmitted. Native
construction requires PF Water, no Wave, C1024 gas capacity and at most four by
four activity blocks per chunk. Changing the bulk law requires a fresh World.

B2 native checkpoints use explicit hash8/CYPS8, including every downward
carrier, with strict law/extension/velocity validation. A PF checkpoint cannot
silently become ordinary PF or Wave. As with ordinary PF, the mechanical owner
reinstalls its transient mask domain and body roster after native restoration.
This native format does not admit a new PixelBoats voyage format; complete
application voyages remain Wave-only.

`make marine-water-test` exercises four laws, three PF variants, actual pressure
overfill, opposed inlet flow, immutable refusals and 160 evolving ticks with
finite reservoirs. One/four-worker physical hashes match throughout, including
midpoint checkpoint restore. Native save independently censuses the quantity
ledger. The sanitizer target retains the population under ASan/UBSan. These
native contracts do not substitute for actual-engine vessel qualification.

`make marine-pressure-bulk-test` retains the donor's 400-tick pressure/diving-bell,
300-tick continuous Water body, 300-tick accelerating fall and 120-tick open-face
populations, their original thresholds and native continuation checks. It adds
180 ticks with moving masks, finite reservoirs, exact quantity/gas ledgers and
one/four-worker physical equality, including host mask reinstallation after
restore. Carrier sampling, pump mixing, actual relocation and explicit CYPS8
refusal/continuation are covered. The matching sanitizer target retains this
population. Local native success is not hosted runtime or owner acceptance.

Actual Godot 4.7/Rapier witnesses use these same native adapters. The B2 flooding
case runs the complete 1,381-tick metered fill, asymmetric trim, emergency return,
submerged breach, bilge and dry-breach refusal population, with external plus
internal Water and mass checked every tick. The B2 mechanics case uses the real
five-body vessel assembly and all 330 settled/powered ticks for each rescue,
hydrocraft and barge hull. It retains the inherited progress, speed, finite
dissipation and exact Water thresholds; different solver trajectories are valid.
Both cases are mandatory for source and independently extracted evaluators.

The principal consumer additionally installs ordinary PF and B2 through the
actual shared Workbench at 8192 by 1024, with the Archipelago's eleven physical
bodies. Each profile settles for 120 ticks and receives 180 real keyboard-driven
physical steps while the camera pans away. Completed observations check actual
solver admission, four-worker execution, Water custody, publication rectangles
and acknowledgements. Native and coupled p50/p95/p99 clocks remain separate;
headless execution never reports graphical FPS. This witness caught and closed
a MicroScenario forwarding gap that had discarded the explicit pressure flags.
