---
title: Vehicle loading, ship representation and staged hydromechanical requirements
status: Current
document-kind: reference
canonical-for: [rr002-vehicles-ships-hydromechanical-requirements]
scope: Source-pinned authoring limits, executed theoretical references and prospective workloads; no vehicle implementation or capacity qualification
last-reviewed: 2026-11-30
related-documents: [pixelboats-research-instrument.md, quality-and-owner-procedures.md, requirements-and-opportunities.md, surface-and-wake-controls.md]
---

# Vehicles, loading and future ships

CyberSand's present boat is a useful single-body instrument. A loaded or articulated ship introduces different ownership and numerical questions: where mass resides, what volume displaces Water, which body owns a force, how topology changes, and which fluid state must persist. These requirements should guide a future backend evaluation without assuming that a larger rigid-body solver supplies the missing application model.

The exact supplementary source is `59913b22bfd2bd653718c95fc203d3cb18967d03`. The [vehicle reference apparatus](../../../../tools/rapier_renaissance_002/hydromechanics/vehicle_mass_reference.py) reads its profile, controller, curated presets and admission contracts. It executes theoretical mass, actuator and ideal hydrostatic calculations. Its [record](evidence/vehicle-mass-01/vehicle-mass-reference.json) retains all eight source digests, dependencies and **33 passing checks**. None of the hypothetical cargo cases was admitted to the native adapter or simulated in Rapier.

The structural investigator independently checked all eight source hashes, reconstructed the mass moments and clipped polygons at all fourteen reported roots without importing this lane's integration code. Maximum displaced-area error was 5.68×10⁻¹⁴, first-moment residual 4.13×10⁻¹² and inertia discrepancy 1.14×10⁻¹³. Its [retained review](../structural/evidence/recovered-02/hydro-vehicle-independent-review.json) also confirms that the Workbench compound admission contract is distinct from M4's active Cargo state.

## Current contracts that matter

The [physical rig](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/physical_actor_rig.gd) bounds an actor to eight physical parts, fourteen joints and eight rectangles per compound part. A compound part must have zero authored part offset and angle; its rectangle union must have its area centroid at the physical origin, and its extent is bounded to 128 cells per axis. The rig explicitly sets a compound body's local COM to zero. Ordinary rectangle parts have their own existing articulation path; the compound restriction does not mean that all multipart rigs are prohibited.

The [native Workbench parser](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_granular_coupling.inc) independently checks the compound area centroid, nonoverlap and bounds. All proxies of one owner share its mass, inertia, pose, velocity and sample identity. Within a retained session, mass, inertia, friction, geometry and owner/proxy allocation cannot silently change. These are explicit application contracts, not measured backend limits.

The [bridge](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/workbench_physics_bridge.gd) does read the actual backend COM, mass and inertia. It computes world COM from `pose * direct.center_of_mass_local`, while proxy centres are transformed from the stored collision rectangles. The native sample then expects each proxy offset to be expressed about that COM. Merely changing a backend COM without changing the geometry coordinate contract would be inconsistent; reading a custom COM is necessary but does not make arbitrary loaded compound shapes admissible.

Hydromechanical settings are copied into each physical part's native owner when supplied, while the present boat controller and returned propulsor observation address part zero. The authored profile contains one hull and one propulsor, with no joints. A multi-engine ship therefore needs an explicit map from actuator and fluid probe to physical owner, not a repeated copy of a root-body controller. [Profile and controller](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboat_profile.gd)

The [sandbox capacity contract](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/workbench_sandbox_capacity.gd) separately charges logical actors, physical bodies and occupancy proxies. Defaults are eight actors and 64 bodies/proxies; configurable upper bounds reach 4096. These are admission ceilings and storage bounds. They do not establish that 4096 interacting ships, or even 64 complex wet bodies, meet a performance or physical-quality target.

## A feel preset is not cargo

The [curated presets](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboats_config.gd) supply separate mass and inertia factors. The rig first multiplies authored inertia by the mass factor and then by the inertia factor. The loaded preset consequently has **2.24 times** default inertia, not 1.4 times. [Panel assignment](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboats_panel.gd)

| Source-defined feel | Mass | Inertia | Inertia/default | Water drag factor | Unresisted fully wet forward acceleration |
|---|---:|---:|---:|---:|---:|
| Balanced | 3.50 | 595.8343 | 1.00 | 1.00 | 62.8571 cells/s² |
| Light | 2.45 | 333.6672 | 0.56 | 0.85 | 89.7959 cells/s² |
| Loaded | 5.60 | 1,334.6688 | 2.24 | 1.15 | 39.2857 cells/s² |
| Low drag | 3.50 | 595.8343 | 1.00 | 0.45 | 62.8571 cells/s² |

These values are source-derived calculations. Actual acceleration includes resistance, gravity, contacts and changing propulsor wetness. A comparison of Balanced and Loaded cannot attribute a handling preference to mass alone. The Low drag preset supplies a narrower source-defined comparison, but its state still needs an identical authored restart.

For an attached point load of mass `m_c` at hull-relative position `r`, the combined COM is `c = m_c r/(m_h+m_c)` and its inertia is `I_h + m_h m_c |r|²/(m_h+m_c)`. The point-load assumption deliberately adds no displaced volume or local cargo inertia. It is a bounded theoretical instrument for the mass-ownership question, not a model of a real crate or passenger.

| Same total mass 5.6, unchanged displaced solid | COM relative to default hull | Combined inertia | Ideal near-upright pitch |
|---|---|---:|---:|
| Uniform mass scaling | (0, 0) | 953.3348 | +3.8003° |
| Curated Loaded preset | (0, 0) | 1,334.6688 | +3.8003° |
| Point cargo 2.1 at (0, 0) | (0, 0) | 595.8343 | +3.8003° |
| Point cargo 2.1 at (−15, −5) | (−5.625, −1.875) | 923.9593 | −12.4508° |
| Point cargo 2.1 at (+15, −5) | (+5.625, −1.875) | 923.9593 | +15.3218° |
| Point cargo 2.1 at (0, −10) | (0, −3.750) | 727.0843 | +4.2885° |

The ideal roots use the same 495-cell² solid hull, density 0.02, a connected flat reservoir and exact sharp-plane integration. All these mass-5.6 cases require 280 cell² displaced area, yet their pitch and inertia can differ substantially. The reference recentres the hull and propulsor about each new COM and solves force and torque balance. A shifted COM leaves a nonzero **area** centroid relative to that COM and fails the present multi-rectangle admission rule. Central point cargo meets that particular centroid condition, but there is still no cargo feature or live mass-change channel. The table establishes why authoring must distinguish mass distribution from a feel multiplier.

The near-upright and near-inverted brackets are explicit; a missing bracketed root is retained as such. Restoring quasi-static pitch stiffness permits vertical re-equilibration and does not predict nonlinear capsize, recovery or the actual native midpoint model. Inertia affects dynamic response but does not enter this static force/torque balance.

## Trim is a force-vector control with asymmetric torque

The stern mount lies at approximately `(−24.8758,+4.4273)` relative to the default COM. For forward force magnitude `F` and trim angle `θ`, torque is `F(r_x sin θ − r_y cos θ)`. Rotating the complete hull rotates both vectors and preserves this relative torque. The source uses ±12° trim, with no independent trim torque. [Controller](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboat_controller.gd)

| Fully wet forward thrust, 220 units | Force in the upright hull frame | Torque about COM |
|---|---|---:|
| −12° trim | (+215.1925, −45.7406) | +185.1156 |
| Approximately −10.0916° | (+216.5964, −38.5488) | 0 |
| Zero trim | (+220, 0) | −974 |
| +12° trim | (+215.1925, +45.7406) | −2,090.5471 |

Thus equal and opposite trim commands are not equal and opposite torque commands. The physical mount intentionally gives the neutral thrust a moment arm. With screen coordinates, positive angle rotates clockwise; owner observations should record angle and force signs rather than assuming that “up trim” names a universal pitch response. Fluid torque, body pose and propulsor wetness still determine the actual trajectory. No measured claim about piloting preference follows from this table.

## Staged future instruments

The following are proposed bounded workloads, not implemented gameplay or measured capacities. Each asks one architectural question before adding another source of complexity.

| Instrument and explicit proposed scale | Question and required observation | Main representation or computational pressure |
|---|---|---|
| One hull, fixed attached load; three mass locations | Can a declared new COM/inertia be admitted while preserving the same world geometry and force arms? | Mass-origin representation, owner recreation, coordinate transforms and persistence |
| One hull, one sliding internal weight | Can internal mass motion exchange momentum without teleporting the hull or double counting the weight? | A separate rigid load/joint versus time-varying aggregate mass; joint quality and transaction ownership |
| Two floating components and one hinge | Do joint forces, wet-part forces and free-surface sampling preserve a stable articulation? | Per-part hydro settings, anchor error, coupled pitch/heave and sample timing |
| One to eight separated hulls with one versus eight equivalent proxies | Does each physical owner receive an explainable share of bounded wake work? | Shared budget, internal proxy seams, deterministic traversal and activation; [prepared protocol](multi-owner-wake-protocol.md) |
| One flooded compartment with one declared opening | Does inside/outside connectivity alter displaced volume and carried Water mass correctly? | Fluid ownership, trapped-air policy, variable mass/COM and exact quantity transfer |
| One gate between two reservoirs | Does a pressure difference produce a coherent force and torque without sampling through the gate? | Connected-region observations, moving-boundary updates and work accounting |
| One paddle or turbine plus an explicit load | Can vertical/tangential surface motion produce declared fluid feedback and reciprocal torque? | Present horizontal wake approximation, surface quadrature and an energy budget |
| One local hull cut followed by two fragments | Are removed solid mass, admitted fragment velocities, Water displacement and force epochs consistent? | ObjectShard handoff, changing integration geometry, bounded admission and persistence |
| The same wet assembly through pause, save/load and area transfer | Does the chosen continuation contract preserve body/joint/Water state and phase? | Native material and flux state, Wave continuation phase, controller lease and topology identity |

The strongest argument for aggregation is fewer rigid bodies and constraints; its costs are custom mass redistribution and harder momentum accounting. Separate rigid components make mass and joints explicit but increase solver work, native owners and coupling transactions. Neither representation is selected here. A fixed load can be represented either way only after the geometry, mass and ownership contract is declared.

For articulated machinery, a backend must supply stable joints, controllable motors, meaningful mass/inertia/COM readback and explicit stepping. For flooding and hydraulic machinery, the application additionally needs a force and mass-exchange model. The measured gauge, integration and bounded-wake effects in this dossier constrain that model independently of the backend's joint quality.

## Required ownership and persistence decisions

A future mass/topology transaction should state which owner retires, when the new body is admitted, how world geometry and COM coordinates are related, how velocity is assigned after COM movement, and which native samples become stale. It must account for retained, removed and newly attached mass. Re-expressing a body's coordinates is different from physically moving its material, and the two must not accidentally inject motion.

Sealed-envelope displacement, empty internal cells and carried Water are different representations. A hollow ObjectShard cover or a painted cockpit does not define a watertight compartment. If Water can enter, the design must decide whether it remains world-owned cellular material, becomes an attached internal fluid state, or crosses an explicit interface. Simultaneously counting it as global fluid and rigid attached mass would violate the declared model.

Persistence needs the selected physical continuation: material quantities and states, body poses and velocities, joint state, any internal mass state, Water flux, Wave phase, driver phase and geometry epochs. Authored-start persistence is useful but does not provide that continuation. The [measured Wave phase intervention](continuation-phase-findings.md) demonstrates that equal visible cells alone are not a sufficient state contract.

## Reproduction

From a checkout containing the pinned donor Git object:

```sh
python3 tools/rapier_renaissance_002/hydromechanics/vehicle_mass_reference.py \
  --output /absolute/path/to/new-vehicle-mass-reference
```

The standard-library script refuses an existing output directory. It retains exact source identities and copies the relevant source profile, controller and presets. A Windows Python run checks the same mathematical apparatus; it supplies no Windows runtime or throughput qualification.
