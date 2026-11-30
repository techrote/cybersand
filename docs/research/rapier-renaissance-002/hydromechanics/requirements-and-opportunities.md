---
title: Hydromechanical requirements, architecture hypotheses and successor work
status: Current
document-kind: reference
canonical-for: [rr002-hydromechanical-requirements-opportunities]
scope: Application-specific migration requirements and research hypotheses; no selected production architecture
last-reviewed: 2026-11-30
related-documents: [README.md, source-models.md, dynamics-and-quality.md, row-field-alternative.md, native-active-environments.md, quality-and-owner-procedures.md]
---

# Requirements and hydromechanical architecture opportunities

The strongest evidence places several important limitations above the rigid-body engine: external Water observation, force integration and native obstacle/continuation handling. A backend successor must execute the chosen mechanical model reliably, but an upgrade should not be expected to repair biased application-side forces. Requirements below distinguish engine capability, coupling correctness, physical quality and longer-term representation choices.

## Requirements catalogue

| ID | Class | Requirement and evidence | Qualification method |
|---|---|---|---|
| H-C01 | Mandatory coupling correctness | Native materials remain authoritative; body geometry is transient occupancy, and live rigid state remains owned by its accepted physics owner | Native cell/quantity ledger, geometry epoch, body/sample identity and transaction-order checks; see [authority trace](source-models.md) |
| H-C02 | Mandatory coupling correctness | A response is applied at most once to its intended owner/epoch, with explicit sample age and declared stepping semantics | Reset, pause, public single-step, stale/refused sample and mixed-load tests; ordinary Workbench and asynchronous desktop routes are separate contracts |
| H-C03 | Mandatory geometry correctness | Displacement, collision, native occupancy and mass properties have a declared relationship; equivalent-cover comparisons preserve the same solid and COM | Exact nonoverlapping union proof, occupied-cell hash, actual backend mass/I/COM readback and per-proxy sampling metadata |
| H-C04 | Mandatory observability | Preserve separate buoyancy, resistance, contact, correction, capacity and actuator contributions in research output | Component sum and first-step impulse/velocity checks; never credit saturation or omitted work as performance improvement |
| H-R01 | Reliability | Long-running Water/body interaction, reset and teardown retain bounded ownership and no stale body response | Accepted application cycles plus isolated body lifecycle controls; include active Water and idle-to-active transitions |
| H-R02 | Deterministic execution | The same declared initial/continuation state and semantic input sequence reproduce the selected deterministic contract across supported worker allocations | Cell/flux/body-state trajectories and exact source/runtime identity, with deliberately defined physical versus full-continuation projections |
| H-B01 | Mandatory backend capability | Apply linear/angular impulses about the correct COM, report actual mass/inertia/COM, support explicit manual stepping and declared sleeping policy | Accepted-Rapier causal trajectories and component readback controls; future candidates execute the same fixtures |
| H-Q01 | Mechanical quality | An unchanged physical solid should not acquire unintended buoyancy balance or local stiffness merely because collision packing changes | [Equivalent-cover static and dynamic corpus](dynamics-and-quality.md); owner decides acceptable numerical tolerance and any deliberate stylisation |
| H-Q02 | Mechanical quality | Noncontact geometry changes should alter support only through a physically declared change in fluid state/connectivity | Equal-quantity finite-wall distance controls, local wet boundary census, sealed-region controls and observation metadata |
| H-Q03 | Mechanical quality | Resistance should oppose relative motion under its declared approximation and retain understandable pitch/entry behaviour | Uniform-reservoir resistance-only energy check, motion reversals, rotating bodies, oblique entry and owner handling observations |
| H-Q04 | Mechanical quality | Changing cadence should retain intended support, damping and response latency, with saturation explicitly accounted for | Native/physical frequency, sample age, timestep and per-sample capacity controls; no wall-time/semantic-time conflation |
| H-P01 | Performance | Measure application latency and semantic throughput for active and resting Water/body mixtures, not isolated solver speed alone | Root mixed-application corpus plus phase-resolved native diagnostics; hosted results do not set owner-machine limits |
| H-P02 | Performance | Bounded sampling and geometry budgets expose refusal/saturation and avoid silent loss of later owners | Per-body/proxy counts, wake attempts, changed faces, capacity hits and owner-order permutations; measured capacity remains to be established |
| H-A01 | Authoring compatibility | Tuning names distinguish mass, inertia, gravity, density, resistance, entry response, actuator slew and numerical caps | Save exact authored setup, inspect resulting backend/native values, and evaluate one-variable controls before curated feel presets |
| H-F01 | Future capability | Sealed air, flooding, moving internal Water, pumps and gates require explicit connectivity, mass and energy ownership | A separate representation decision; existing empty cells and cockpit markings are not implicitly sealed compartments |
| H-F02 | Future capability | Persistent mechanical worlds need declared continuation of body state, fluid flux, material state, driver phase and topology ownership | Save/load and area-transfer replay against the selected state contract; an authored setup save is insufficient evidence |

H-Q requirements express engineering expectations whose acceptance tolerances need owner and application-level judgement. No arbitrary FPS, jitter or millimetre threshold is invented. H-F items are strategic opportunities rather than gates for a near-term backend upgrade.

## Architecture hypotheses with counterarguments

| Hypothesis | Evidence and strongest argument | Strongest counterargument / cost | Next discriminating experiment |
|---|---|---|---|
| Derive force integration geometry independently of collision packing | Equivalent-cover forces and floating height differ; exact flat and bilinear-field integrals are additive in the executed corpus | A second independently mutable geometry owner would create consistency/persistence risks; exact integration still preserves biased Water observations | One authoritative solid with two derived caches, common epoch and union proof; measure update cost and full active-Water quality |
| Integrate the reconstructed field exactly | [Row-field model](row-field-alternative.md) removes tested quadrature/cover variation without changing the field | More clipping/moment work; numerical robustness needs qualification; blocked-gauge torque becomes slightly worse, not better | Native bounded implementation with unchanged observation and all cap rules; compare per-body cost, moving fields and mutation |
| Improve Water observation with connectivity-aware evidence | A one-cell gauge obstruction halves support beside a noncontact finite wall | Extending samples through solids can invent support across sealed barriers; a full connectivity/pressure solve may be expensive | Finite obstacle, closed barrier, open cavity and disconnected chambers, with an explicit “unknown” observation state and bounded alternatives |
| Reuse unchanged body masks | Repeated clear/reinstall causes substantial idle Wave work; the retained active-Water control often has little tick-time benefit | Retained and repeated protocols can have different continuation state; contact/pressure/wake semantics cannot be inferred from current cell equality | [Common-suffix and phase intervention](continuation-experiment-protocol.md), then moving/reactive/teardown cases before any production proposal |
| Coordinate coupling cadence explicitly | Ordinary Workbench already fences its semantic transaction; delayed force and actuator response remain measurable at other routes | Extra synchronisation can harm throughput and presentation; interpolation does not repair an incorrect force model | Measure actual sample age first, then a narrowly declared cadence variant with identical semantic work and physical quality |
| Use a conservative reciprocal fluid/body exchange | Current wake is bounded horizontal relaxation and body resistance is not its equal-and-opposite pair | Cellular quantities/flux and authored rigid units lack a complete common momentum calibration; enforcing an ill-defined conservation equation can degrade useful behaviour | Define a one-dimensional closed-cell/body exchange with explicit units, then track combined momentum and energy before generalising |
| Improve floating-body sleep/activation | Generic backend sleeping results cannot be transferred directly to bodies receiving nonzero support impulses | Sleeping may freeze waves or ignore genuine forces; the accepted bridge explicitly wakes for nonzero coupling | Quiescent float with recorded support/force variance and wake count; event-driven activation only after a declared error criterion |
| Expose better Workbench mechanical observability | Owner “feel” complaints map to multiple independent mechanisms | Broad telemetry can perturb scheduling and overwhelm the author | Small component/age/COM/geometry overlay with an instrumentation-off control and deterministic export |

The derived-cache hypothesis must preserve single authority: the source solid is owned once, and force/collision representations are derived from the same committed geometry transaction. It does not authorise two independent mutable hulls. Source-specific maximum rectangles, exact-cover and bounded-work contracts remain intact until a separately justified successor changes them.

## Forecast workload families

| Prospective workload | New mechanical demand | Existing assumption likely challenged | Useful bounded precursor |
|---|---|---|---|
| Hundreds of floating fragments | Many active bodies, contact pairs, repeated occupancy, small wet surfaces and creation/retirement | Per-owner fixed work and wake budget can dominate before solver arithmetic | Same total solid area divided into declared fragment counts; include sleep, creation and active material controls |
| Large solid or multi-part ship | Larger surface/volume, multiple components, joints and long-lived force exchange | Current compound hull admission is at most eight rectangles with bounded 128-cell dimensions; a larger assembly is not one admitted hull | Parameterised multi-body barge with fixed waterline and known force/torque references |
| Damaged hull or eroding floating structure | Geometry replacement, changing COM/inertia and waterline, removed material and new fragments | Present Pixelboats native roster/geometry is fixed; ObjectShard mutation is a distinct path | One controlled cut with explicit material transfer and pre/post momentum accounting |
| Flooded or variable-displacement vessel | Internal fluid mass, connectivity, trapped gas, changing total COM and inertia | Solid-volume model does not represent sealed air or carried Water | Two-chamber static instrument with declared open/closed valve and measured mass/quantity transfer |
| Paddle, turbine or articulated mechanism | Tangential/vertical relative flow, torque, constraints, work extraction | Wave-derived body sampling supplies horizontal flow only, and wake is horizontal relaxation | Single constrained paddle in a known driven channel; independent actuator/work ledger |
| Gate and pump | Lateral pressure difference, mechanical work, controlled fluid transfer | Vertical displaced-volume lift is not differential pressure loading | Closed gate with two known heads, then one bounded piston/pump stroke |
| Deformable floating object | Changing geometry, distributed inertia and internal compliance | One rigid body with fixed COM/geometry cannot express deformation | Articulated few-link float with exact part ownership before considering deformable solvers |
| Long-lived persistent harbour | Idle-to-active transitions, saved flux/driver/phase state, object identity and area handoff | Current authored setup and selected continuation are different persistence contracts | Save/reload or area-transfer around a fixed wake event, then exact and mechanical-quality comparisons |

These are forecasts, not measured capacity. Native Workbench admission bounds total proxies and owners, while each compound owner has its own rectangle/bounds validation; the rig/catalogue may impose stricter limits. Dividing an API limit by the boat's six proxies gives an admission arithmetic bound, not an application-supported fleet size or usable frame rate. [Native parser](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_granular_coupling.inc) · [Rig admission](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/physical_actor_rig.gd)

## Prioritised successor missions

**First: coupled observation and integration qualification.** Reuse the 55 native static cases, equal-cover trajectories and general row-field model. Separate observation bias from quadrature, preserve the current donor as control, and add connected/disconnected Water and moving boundaries. Deliver a bounded application-side design decision with measured cost and owner physical evaluation. This is an applied-physics mission, not an upstream Rapier migration.

**Second: native obstacle continuation semantics.** Complete common-suffix and phase controls, establish which state belongs to semantic time versus work performed, and test contact/pressure/wake continuation. Only then evaluate retained or localised mask publication. The demonstrated idle-work cost makes the question valuable, but the existing state-divergence result blocks a claim of semantics-preserving optimisation.

**Third: actual application hydromechanical quality on owner hardware.** Use the principal's accepted-runtime package for ordinary transactions and a separately identified Pixelboats Windows candidate for supplementary behaviour. Record real sample-age distributions, frame/input latency, force components, body properties and subjective handling. This is where useful performance and physical-quality acceptance targets can be negotiated from evidence.

**Fourth: mechanical geometry mutation with fluid feedback.** Combine a declared ObjectShard-like cut/split transaction with the fixed floating-body corpus. Track mass, COM, inertia, fragment velocities, exact occupied volume, Water quantity and pressure/wake state. Do not retrofit production M4 or Pixelboats while the representation question remains open.

**Longer research:** choose a single hydraulic machine or flooded-compartment instrument with explicit conservation and persistence semantics. This provides a more informative capability target than implementing a complete ship system merely to compare physics engines.

Questions for RENAISSANCE-001 are narrow: what supported APIs preserve explicit mass/COM/inertia during shape replacement; what manual-step and sleep guarantees exist across backend candidates; what joint/contact limitations matter for articulated floating machinery; and which batching/readback interfaces can retain ownership while reducing proven overhead? The companion's upstream capability atlas can answer those questions without duplicating this application's force-model investigation.
