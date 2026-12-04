---
title: Material Renaissance exotic consumer ledger
status: Current
document-kind: reference
canonical-for: [material-renaissance-exotic-consumers]
scope: Native positive and negative witnesses for eighteen new exotic material identities and four Materials Lab viscosity consumers
last-reviewed: 2026-11-30
related-documents: [exotic-materials.md, performance-registration.md]
---

# Exotic consumer ledger

This ledger maps each new identity to a real native behavior and an adversarial
control in [the executable contract suite](../../../native/tests/test_material_renaissance_exotic.cpp).
The source of the behavior is the [exotic kernel](../../../native/src/material_renaissance_exotic.inc)
or the existing kernel named below. A row describes what the test executes; it
does not replace a successful, source-matched test receipt. These remain
Draft/HOLD material candidates until the integrated mission gates and physical
owner evaluation are complete.

## Material witnesses

| ID and identity | Positive witness | Negative or bounded control |
|---|---|---|
| 132 Fuel Gas | A free cell rises; hot contact produces Fire. | A sealed cold cell remains Fuel Gas for 2,048 ticks. |
| 133 Flammable Vapour | A free cell falls; hot contact produces Fire. | A blocked cell expires; moving cells expire by the admitted lifetime budget, including zero budget and last-visit hot contact. |
| 134 Ash | One cell falls through the existing powder transport; Aerogel produces Ash under heat. | A closed cold cell neither multiplies nor disappears over 128 ticks. |
| 135 Resin | A blocked cell cures; a Cured Resin neighbor accelerates an equal-budget sample. | The equal-budget sample without that neighbor remains liquid at the accelerator's completion point; zero/last-visit budgets cannot linger. |
| 136 Cured Resin | Resin conversion creates the hard product; that product accelerates adjacent Resin. | The solid does not spend adjacent Feed or grow autonomously. |
| 137 Aerogel | One Oil contact becomes Resin and consumes exactly that Oil cell; heat produces Ash. | A masked Oil contact remains intact for 128 ticks; removing the mask admits the contact. Fractional Water is never sorbed. |
| 138 Conductive Granules | Powder transport works; charged granules excite Synaptech. | Uncharged granules do not manufacture charge; moving unpowered charge reaches zero within its travelling decay budget. |
| 139 Nano Feed | The powder falls; Seed, gel and depleted Pulse Cell each consume their actual resource. | Closed Feed remains one cell; inert products cannot consume it. |
| 140 Nano Waste | The powder falls and is the declared residue of resource payments. | Waste beside Nano Seed is not accepted as fresh Feed after 512 ticks. |
| 141 Nano Seed | One held Feed creates Branchite and one Waste cell. | A seed without Feed remains dormant for 512 ticks; Waste does not substitute for Feed. |
| 142 Morph Gel | Supported gel consumes Feed and creates Branchite. | Starved or inhibited gel cannot fabricate structure; moving lifetime cannot chase coordinate phases. |
| 143 Branchite | A fed seed creates a useful branch; unblocking a tip after 4,096 ticks wakes growth. | `sum(energy) + population` never increases without Feed; one initial activation produces at most 49 cells; a body mask prevents hidden growth. |
| 144 Repair Gel | Feed plus opposing supports produces Scar Tissue. | Starved or inhibited gel spends no Feed; a lone floor cannot satisfy a bridged crack. |
| 145 Scar Tissue | A paid repair conversion creates the stable product. | The product remains stable beside Feed and does not repair further cells autonomously. |
| 146 Synaptech | An actual excitation reaches the far end of a 21-cell wire and leaves refractory state. | An inhibitory break blocks transmission; the unpowered straight wire settles. A closed loop is explicitly allowed to circulate until broken. |
| 147 Pulse Cell | One unit launches a pulse; Feed refills a depleted source and becomes Waste. | The one-unit source reaches zero fuel and closes its active phase; a late circulating wave does not imply continued source fuel. |
| 148 Inhibitor Cell | Stops circuit transmission and gel conversion; contains Goo and extinguishes a circulating ring. | It remains a fixed cell and does not consume neighboring Feed or scan the world. |
| 149 Grey Goo | Actual Wood consumption produces more than one Goo cell. | Aggregate life does not increase; population remains bounded and reaches zero; inhibited Wood survives; Water never becomes food. |

All eighteen identities also pass through the shared test cases for exact save
and restore identity, descriptor/write-radius boundaries, and fractional Water
contacts. Each Water fixture starts with quantity 7, runs 512 ticks, and checks
both total quantity and the source/sink ledger. Contacts are tested horizontally
and in both vertical orientations. These are conservation witnesses, not an
assertion that Water occupancy can never move.

## Materials Lab controls

Only Resin, Morph Gel, Repair Gel and Grey Goo add an actual viscosity consumer.
Their CellularYield flow calls the existing native effective-viscosity lookup
after vertical and diagonal fall attempts. The Materials Lab profile updates
that lookup at the serialized owner boundary. The tests verify the consumer,
its scope and atomic rejection:

| Experiment | Required observation | Purpose |
|---|---|---|
| Ninety-six enclosed horizontal bays, one measured tick, viscosity 0 / 128 / 255 | Strictly decreasing numbers of moved cells at all four new liquid IDs. | Demonstrates actual native movement changes rather than only a descriptor or UI change. |
| Identical horizontal fixtures with one and four requested workers | Identical movement counts for every viscosity. | Checks deterministic control behavior across scheduler configurations. |
| Sixteen unobstructed vertical shafts, viscosity 0 versus 255, twelve ticks | Every material/state/temperature tuple matches and cells have actually fallen twelve rows. | Confirms this control governs lateral yielding, rather than altering gravity or lifecycle counters. |
| Viscosity 256 after a valid apply | `InvalidValue`, unchanged revision and unchanged physical-state hash. | Checks refusal before partial profile publication. |
| All eighteen new IDs queried for viscosity support | Exactly the four liquid identities are supported. | Prevents a capability being advertised without a native consumer. |
| Valid apply to an existing World | Same World identity and completed tick index. | Prevents a reset or replacement being mistaken for a successful live experiment. |

The source-local execution at test commit `ee717ae183180e18a14ba1ec9ebb863a269bea54`
measured the following numbers of moved cells out of 96 bays. The values matched
with one and four workers; all four twelve-tick vertical controls had identical
material, state and temperature tuples at viscosity 0 and 255.

| Material | Viscosity 0 | Viscosity 128 | Viscosity 255 |
|---|---:|---:|---:|
| Resin | 96 | 54 | 0 |
| Morph Gel | 96 | 42 | 0 |
| Repair Gel | 96 | 42 | 0 |
| Grey Goo | 96 | 50 | 0 |

The local tests use native profiles directly. Workbench Materials Lab controls,
Undo/Redo, capture and extracted Windows execution require their own integrated
receipts. No density, reaction-rate or viscosity changes to existing materials
are proposed by this ledger.

## Lifecycle and signal interpretation

The mobile-life tests use one and four workers, save after the travelling age
has evolved, and compare every subsequent physical state through expiry. A
last-visit hazard contact is checked at four coordinate phases. This closes the
failure where a moving cell, or a pending contact branch, could repeatedly miss
a coordinate-based decrement. Paused/masked cells remain paused under existing
simulation ownership.

The signal ring is a 96-cell perimeter from coordinates 5 through 29. One source
pulse and one initially refractory neighbor launch a direction. All 256 sampled
late ticks can contain excitation while source fuel is already zero. Adding an
Inhibitor at `(30, 17)` extinguishes the ring within the subsequent 512 ticks.
This is bounded, fixed-population excitable dynamics, not conserved electrical
energy and not a promise that every circuit dies when its source is exhausted.

## Execution evidence boundaries

The expanded exotic suite at test commit
`ee717ae183180e18a14ba1ec9ebb863a269bea54` passed twelve groups and 5,683 assertions
on Linux/GCC 14.2 with C++20 and `-O1`, over integrated native source
`40cdf8e5fa12a57cd729460798ee4f44710a6c00`. The native executable SHA256 was
`7a0a11d58ae3d1afa13690b1e6a9619daafdbb03cf7a4e780b89a5c28a29d9ea`; the retained
test-log SHA256 was `256df3930b7aa8292b3828b13f4a77411dc5ef7b51a793fa8181b3fd1cd79411`.
These Materials Lab and inert-product controls are tests-only additions. They
do not change production native inputs or the paired performance candidate.
The earlier ten-group, 5,466-assertion pass at lane commit
`12063b9e8f38695a03fe39e3e51a4621ca853cfe` remains a separate retained checkpoint.

The paired benchmark records exact compiled-input hashes, completed semantic
ticks, raw intervals, source identities, setup/final tuple digests, requested and
observed workers, active blocks, resident chunks and process memory. Local
shared-host timing is disclosed separately from the isolated CI campaign. A
failed or noisy group remains in the original report and cannot be erased by
selecting a better-looking subset.
