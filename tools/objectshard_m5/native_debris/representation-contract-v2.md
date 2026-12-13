# ObjectShard representation contract v2

This is a selection and custody contract. Original fixture inputs, historical
comparators and the historical `0/405` exact three-representation result remain
unchanged. A representation refusal is not a completed trajectory.

## Compact clocks and the inert domain

Compact atoms retain their captured `incarnation`, `birth_tick` and
`next_due_tick` as custody evidence. Compact storage has no chemistry or thermal
scheduler. In the original zero-tick fixtures the retained due value is `1`.
The full-body `Coordinator::advance_chemistry` services the same dry ambient
RedBrick once, finds no material transition and sets its due value to
`UINT64_MAX`. That difference is intentional scheduler bookkeeping. It must
remain visible in exported payloads and historical comparisons.

This treatment is justified only by the existing admission boundary:

- Every compact atom is structural RedBrick, with zero `state_a` and `state_b`,
  temperature `200`, a live incarnation and valid local geometry.
- The authoritative World contains only Empty, Wall and RedBrick. The global
  material census is checked before a cached domain decision, including cells
  outside the watched rectangle. Watched nonempty payloads and other owned
  inventories must also be dry, ambient and stateless.
- Any newly introduced Water, Sand, Acid, Lava, Fire, Smoke, Wood, SteelPlate or
  changed state/temperature invalidates the compact domain. The owner refuses
  the next native material interval before ticking; complete compact custody
  remains retained. This is not permission to suppress a chemical transition.

The native coordinator regression now checks captured compact clocks and
payloads after actual World ticks at 1/2/4/8/16 mechanical observation counts,
and checks that the simultaneously owned full RedBrick bodies have due=Never.
These native tests use synthetic mechanical receipts; selected-engine physical
qualification is supplied separately. Direct capture controls reject both
state fields, temperature, wet/reactive/granular materials, invalid geometry
and existing capacity limits. Domain-cache controls separately exercise all
excluded material classes and mutation restoration.

## Selection boundaries

| Candidate | Admitted scope | Refusal retains |
| --- | --- | --- |
| Full coherent body | Existing material, chemistry, geometry and solver contracts | Existing full/held inventory |
| Compact coherent body | The restricted dry ambient RedBrick domain, exact canonical row-run geometry, at most 64 atoms and 16 rectangles, available one of four slots | Full representation when canonical capacity is exceeded |
| Native debris | Explicit native atom eligibility, lattice custody, qualified ballistic law and conservative native contact | Held transaction or existing source when placement or law eligibility fails |

Wood and SteelPlate do not become compact-eligible because their mass and
geometry can be represented. Wet/stateful payloads and granular environments
require lifecycle support before any eligibility expansion. Sixteen full
bodies, four compact slots and the existing global rectangle cap are unchanged.

Native debris consists of independent unit-cell carriers. It has no coherent
angular state or rigid atom scheduler. The selected ballistic law is exactly
60 cells/s², with per-particle rational residuals. Production owner gravity
must satisfy that law's separate eligibility gate; historical 24/156-gravity
diagnostic scenes cannot establish a shared acceleration contract. Historical
q9 and lane-global residual controls remain named diagnostic laws.

Native peer contact policy `unit_cell_integer_unilateral_v2` explicitly exposes
integer normal momentum, compressive impulses, discrete carrier projections
and bounded HOLD counters. Its qualification does not claim rigid angular
equivalence, a continuous coherent trajectory, or unexecuted compact admission.
