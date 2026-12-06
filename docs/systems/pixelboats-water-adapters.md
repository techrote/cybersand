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
| IN | Whole-cell occupancy and quantity | Carrier Q16 x/y velocity divided by physical timestep |

Wave and PF horizontal proxies are bounded to two cells per physical step. PF
provides no vertical velocity. Invalid timesteps provide no flow observation.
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

## Admission and evidence

PF is an experimental reversible marine selection. The driver remains Wave-only.
Wave voyages remain the only admitted format pending separate-process PF voyage
qualification. Global defaults remain unchanged. PF bulk is unavailable: its
distinct operation, state, admission and checkpoint representation require
qualified donor adoption and marine-mask/reservoir qualification first.

`make marine-water-test` exercises four laws, three PF variants, actual pressure
overfill, opposed inlet flow, immutable refusals and 160 evolving ticks with
finite reservoirs. One/four-worker physical hashes match throughout, including
midpoint checkpoint restore. Native save independently censuses the quantity
ledger. The sanitizer target retains the population under ASan/UBSan. These
native contracts do not substitute for actual-engine vessel qualification.
