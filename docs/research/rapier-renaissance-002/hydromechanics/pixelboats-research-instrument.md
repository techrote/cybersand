---
title: Pixelboats as a hydromechanical research instrument
status: Current
document-kind: reference
canonical-for: [rr002-pixelboats-research-instrument]
scope: Source-pinned unmerged donor analysis and ideal analytical references; not a Pixelboats implementation mission
last-reviewed: 2026-11-30
related-documents: [README.md, source-models.md, dynamics-and-quality.md, quality-and-owner-procedures.md]
---

# Pixelboats as a research instrument

The committed Pixelboats donor `59913b22bfd2bd653718c95fc203d3cb18967d03` provides a useful physical test plant: one free rigid hull with distributed buoyancy/resistance, a stern-mounted actuator and copied native Water observations. Its authored boat behaviour should be evaluated separately from generic hydromechanics and ordinary application scheduling. This record does not assume the donor has landed on accepted main.

## Actual representation and controls

The [profile](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboat_profile.gd) describes six nonoverlapping rectangles, recentred about their uniform-density centroid. The same rectangles supply visual, native-mask and Rapier collision geometry. It has one physical part, no joints, default mass 3.5, zero bounce and authored friction 0.42. The apparent cockpit is not an air compartment. No structural damage, passengers, flooding, self-righting torque or direct velocity controller is supplied by this profile.

The [controller](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboat_controller.gd) changes throttle toward a bounded target at the configured slew rate, applies a reverse multiplier of 0.55, multiplies by observed propulsor wetness, then rotates the force by hull angle plus trim. The stern mount determines torque. It does not set a target velocity. Gentle input changes the target to 35% of normal; trim approaches its target at 3 per second with a maximum angle of ±12°.

At default slew 2.4 per second, moving from neutral to full throttle takes `1/2.4 = 0.4167` simulated seconds, and full forward to full reverse takes `2/2.4 = 0.8333` seconds. A release from full forward therefore continues to apply declining positive thrust for approximately 0.4167 seconds. A reversal initially continues forward thrust until throttle crosses zero. These are source-derived actuator semantics, not measured input/presentation latency. The owner's coast/brake procedure must retain actual throttle alongside requested input.

The [physical rig](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/physical_actor_rig.gd) accepts hydromechanical observations through the bridge, uses zero propulsor wetness when its received observation is more than two rig steps old, and installs the controller's constant force and torque for the physical turn. Cancellation clears future actuator state without erasing existing momentum. The native propulsor test samples actual nearby Water cells; it is distinct from the reconstructed field used inside displaced-volume integration. Consequently visible Water, inferred hull wet area and propulsor wetness need not cross their thresholds at exactly the same pose. [Native observation source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/native_extension/workbench_hydromechanics.inc)

## Executed ideal geometry and hydrostatic references

The [analytic apparatus](../../../../tools/rapier_renaissance_002/hydromechanics/pixelboat_analytic_reference.py) reads the exact committed profile, derives its double-precision geometry and solves force/torque balance against an ideal connected flat reservoir. These are theoretical references executed as code. They are not native Water or Rapier measurements.

| Derived quantity | Ideal double-precision reference |
|---|---:|
| Solid area | 495 cells² |
| Centroid before recentering | (−1.1242424, −0.4272727) cells |
| Uniform-density inertia at mass 3.5 | 595.8342792 mass·cells² |
| Stern mount after recentering | (−24.8757576, 4.4272727) cells |
| Full forward force with wet propulsor | 220 mass·cells/s² |
| Unresisted forward acceleration | 62.8571429 cells/s² |
| Zero-trim thrust torque | −974 mass·cells²/s² |
| Unresisted angular acceleration | −1.6346827 radians/s² |
| Fully submerged buoyancy at density 0.02, gravity 156 | 1,544.4 force units |
| Weight at mass 3.5, gravity 156 | 546 force units |

Actual Godot `Vector2` construction uses its own floating precision; these derived values are explicit analytic references. Fluid resistance, generic damping, waterline changes and contacts reduce or alter the actual response. The sign and large moment arm explain why piloting necessarily exercises pitch, not only forward drag.

The calculation solves `A_sub=m/ρ` and the horizontal first moment of displaced area equal to zero. Near the upright configuration, the default hull's ideal balance has pitch about **4.1561°** and COM about **1.41845 cells above the waterline**. An inverted balance also exists near **183.3765°**, about **1.65769 cells above the waterline**. Both selected roots have restoring quasi-static pitch stiffness when vertical force is allowed to re-equilibrate. This establishes neither global stability nor the actual basin of attraction; it simply shows that an asymmetric solid hull need not float level and that automatic recovery from inversion cannot be assumed.

| Mass-only comparison | Near-upright pitch | COM y relative to waterline | Near-inverted pitch |
|---|---:|---:|---:|
| 2.45 (0.7 × default) | 3.9356° | −2.58420 | 182.8113° |
| 3.50 | 4.1561° | −1.41845 | 183.3765° |
| 5.60 (1.6 × default) | 3.8003° | +0.83035 | 184.3031° |

All values come from the [machine-readable reference](evidence/pixelboat-reference-02/pixelboat-reference.json). The model omits native midpoint bias, Wave wakes, delayed observations, surface resistance, thrust transients, added mass and solid contacts. The actual donor's curated light and loaded profiles also change inertia and drag. These mass-only roots must not be presented as predictions for those combined presets. [Preset source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboats_config.gd)

## Most informative piloting comparisons

Start with flotation and driver-off impacts to assess generic support and contact behaviour. Use identical authored conditions when testing mass, inertia, drag, thrust or slew independently. Then use the wave tank, current channel and overtopping scenes to expose moving-boundary, wake and entry effects. These source-defined scenarios exist to investigate different mechanisms; their raw frame rates are not interchangeable benchmarks. [Scene definitions](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboats_scenes.gd)

The strongest sequence for perceived handling is: neutral float; a fixed gentle impulse or short throttle command; steady forward; release; controlled reverse; opposing trim; entry/exit; and grounding. Record requested action, controller output, propulsor wetness, all native wrench components, body state, sample IDs and presentation times. The [owner procedure](quality-and-owner-procedures.md) pairs these records with concise subjective observations.

Several effects can masquerade as the same complaint. “Too light” may mean excessive buoyancy stiffness, insufficient rotational inertia, large thrust acceleration or insufficient damping. “Delayed” may mean throttle slew, an old fluid observation, a held semantic transaction or late rendering. “Unstable in waves” may mean genuine forcing, a gauge discontinuity, flow sampling bias or geometry-dependent force quadrature. A boat is useful precisely because it exposes those mechanisms together; diagnosis requires the isolated controls already established in this mission.

## Authoring, persistence and future machinery

The present donor prepares a fixed hull and fixed native owner roster. Geometry and authored mass properties are admission contracts, not live flooding or damage channels. Existing ObjectShard geometry mutation is a distinct ownership path; no current live M4/Pixelboats edit defect has been demonstrated by these experiments. Combining them needs a declared topology-change transaction and mass transfer policy.

An authored setup save is also different from a saved evolved mechanical/fluid continuation. The donor's active driver constrains travel because its continuation is not silently serialised as generic area state. A long-lived ship needs explicit persistence of hull/body identity, velocity, joints, compartment contents, fluid-driver phase and native flux state according to the accepted ownership contracts. [System contract](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/docs/systems/pixelboats.md)

Paddles and turbines need vertical and tangential fluid-relative motion, feedback at their working surface and an energy-accounting policy. Gates need pressure differences across connected regions. Pumps need explicit fluid transfer and work. Flooding ships need interior connectivity and moving Water mass. These are application representations and coupling requirements; higher rigid-body solver quality alone does not supply them. A succession of bounded instruments is preferable to assuming one generic “boat” demonstration qualifies all future hydraulic machinery.

The [vehicle and ship requirements](vehicles-and-ships.md) develop this distinction with source-pinned mass/COM admission rules, seven theoretical loading cases, effective preset inertia, trim torque and explicit proposed instrument scales. The [owner piloting record](quality-and-owner-procedures.md#a-matched-pixelboats-piloting-record) separates release, reverse, trim and public cancellation so that controller semantics are not misdiagnosed as fluid or solver latency.

## Reproduction

Run the source-pinned analytical reference from a checkout containing donor object `59913b22bfd2bd653718c95fc203d3cb18967d03`:

```sh
python3 tools/rapier_renaissance_002/hydromechanics/pixelboat_analytic_reference.py \
  --output /absolute/path/to/new-pixelboat-reference
```

The output retains the exact profile bytes, apparatus, integration module and identities. The fixed six root brackets are deliberate; failure to bracket another hull would require a new declared analysis, not silently selecting a root. This instrument is portable mathematical research and supplies no hardware-performance result.
