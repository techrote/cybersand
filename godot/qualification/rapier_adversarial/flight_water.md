# Boats, aircraft and high-speed workload specimens

`flight_water.gd` contributes neutral rigid-body workloads to the existing Rapier
qualification apparatus. It imports no Pixelboats, PixelFlyers, native Water,
payload owner or production mass-synchronization implementation. These tests
exercise force delivery, live mass properties, constraint loads, contact,
detachment and lifecycle behavior that those programmes need. They do not select
the architecture that should implement those operations.

## Source-grounded scale and semantics

The inspected main source is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
The existing [manual-step fixture](../../tests/test_rapier_manual_step.gd) tests
three reference bodies and a one-pixel floor with 240 pixel/s initial motion.
The [coupling contract](../../../docs/architecture/rigid-body-and-cellular-coupling.md)
defines pixels/cells, seconds, radians and adapter mass units; there is no
production SI calibration. Its older 64-record description is not used as an
admission limit: current [source](../../scripts/rigid_body_coupling.gd) declares
`MAX_BODIES = 4096`.

Read-only predecessor references supply representative inputs:

* Pixelboats source
  [`99a28299703b94bb4403b27c2cfcd88852e134f1`](https://github.com/techrote/cybersand/blob/99a28299703b94bb4403b27c2cfcd88852e134f1/docs/systems/rigid-body-hydromechanics.md)
  describes a 49 by 12-cell, six-rectangle hull, gravity 156, distributed
  buoyancy, force/torque receipt application and load-dependent mass. The lab
  uses a separately authored six-strip hull in the same envelope. It does not
  claim to reproduce the native displaced-water or wet-surface model.
* PixelFlyers source
  [`acc33e19db2954e114f09bd09d85447d6bf61561`](https://github.com/techrote/cybersand/blob/acc33e19db2954e114f09bd09d85447d6bf61561/godot/tests/pixelflyers/test_flight_physics.gd)
  independently probes `F dt/m` and `torque dt/I`, and tests a 16-pixel-wide body
  at 1000 pixel/s against a one-pixel wall. This corpus extends the scale to
  radius-one and radius-one-eighth bodies at 12000 pixel/s: 200 pixels per
  fixed step.
* The same flyer's
  [mass-property investigation](https://github.com/techrote/cybersand/blob/acc33e19db2954e114f09bd09d85447d6bf61561/docs/systems/pixelflyers-mass-properties.md)
  records why cached inverse-property readback is insufficient: the first
  actual impulse can still use old solver properties after custom mass, centre
  of mass and inertia changes. The lab probes the actual physical response
  immediately, without an intervening integration or a hidden synchronization
  repair. Source-specific production remediation remains independently owned.

## Reusable cases

| Case | Load and witness |
| --- | --- |
| `buoyancy_wrench` | Six prescribed forces per compound hull; compare each actual velocity/angular-velocity increment with independent sums. The last 60 steps are dry, checking that a previous force is not retained. |
| `buoyancy_omitted_force_control` | Calculate the same expected wrench but deliberately omit force submission. Both independent motion equations must reject it. |
| `mass_payload_transitions` | Five immediate probes per body at ticks 0/30/60/90/120, masses 2/10/0.25/100/2, inertia `100 × mass`, and custom COM changes. Apply known impulses and their opposites without stepping. |
| `payload_release_recoil` | Two-body assemblies; remove a pin at tick 60, apply equal opposite impulses, require unchanged total linear momentum and later physical separation. |
| `compound_hull_impacts` | Six-shape hulls enter at 180 pixel/s plus gravity. Track every rotated collider corner, peak floor penetration and actual contact. |
| `thin_wall_ccd_fast` | Radius-one bodies hit a one-pixel barrier at 12000 pixel/s. Require launch, contact, velocity arrest, bounded penetration and no full traversal. |
| `thin_wall_no_ccd_control` | The identical launch with CCD disabled. The control only qualifies if all registered tunnel/contact/velocity failures appear; a shared small penetration failure is insufficient. |
| `thin_wall_missing_barrier_control` | Omit the barrier while retaining the same CCD launch and assertions. Completed finite motion cannot qualify absent geometry. |
| `thin_wall_ccd_tiny` | Radius-one-eighth bodies and a quarter-pixel barrier, with the same 0.25-pixel penetration allowance. |
| `landing_gear` | Three-body units: mass-12 fuselage and two mass-0.75 wheels with two springs and two grooves. Require ground contacts and bounded wheel travel. |
| `control_surface_breakup` | Mass-20 fuselage and two mass-0.25 hinged surfaces. Reverse torque, measure world-space pin-anchor drift, remove pins at tick 180, and require separation. |
| `aircraft_ground_impact` | Four-body units strike terrain at 1000 pixel/s. Actual contact must precede breakup at tick 30. Track floor penetration and mechanical energy before any deliberate breakup impulse, then require detached debris motion. |

Requested populations are dynamic-body counts. Static terrain is additional and
reported separately. Multipart cases fill incomplete final groups with isolated
stationary bodies and explicitly report `unassembled_remainder_bodies`; only
complete assemblies satisfy joint/release oracles. Minimum population and
duration checks prevent truncated runs from qualifying unexercised transitions.
The seed selects only explicit integer phase/angle patterns. No wall-clock or
unseeded random input chooses the physical specimen.

## Frozen physical envelopes

The following values are encoded in the fixture before the corresponding
qualifying execution. No result is accommodated by loosening a tolerance.

| Oracle | PASS bound; exceeding it is FAIL |
| --- | --- |
| Force-derived velocity/angular increment | Absolute error at most 0.002 per step |
| Immediate `J/m` and `torque impulse/I` | Absolute error at most 0.0001, before any next step |
| Opposite impulse probe restoration | Linear and angular error at most 0.0001 |
| Payload release total linear momentum | Absolute vector error at most 0.002 |
| Compound hull and aircraft floor penetration | Deepest transformed shape corner at most 2 pixels below the floor |
| Fast-body barrier penetration | Centre at most near face minus radius plus 0.25 pixels |
| Full barrier traversal | Centre must not pass far face plus radius plus 0.25 pixels |
| Post-impact horizontal velocity in barrier cases | At most 1 pixel/s after the full run |
| Pin anchor drift | At most 2 pixels |
| Landing-gear mount-to-wheel distance | At most 30 pixels for a groove ending 26 pixels from the mount |
| Unforced aircraft energy before breakup | At most 1.02 times initial kinetic plus gravitational energy |

The mechanical-energy calculation includes actual angular velocity and the
reported inverse inertia, along with mass, translation and gravity. It ends
before any intentional breakup impulse. It is a bounded instability oracle, not
a proof of total energy conservation or a calibrated crash model.

Physical failures remain FAIL even when latency is fast. PASS/DEGRADED/FAIL
timing bands, raw step samples, memory, semantic-step accounting and process
deadlines are owned by the common runner. Per-body contact counts are capped and
may count one physical pair twice. Finite motion alone is never a contact pass.

## Development observations retained for the principal campaign

Local diagnostic runs used the pinned Godot
`4.7.stable.official.5b4e0cb0f` and the retained Rapier v0.35.2 Linux library.
They used four dynamic bodies and the direct adapter. Their process clocks are
development diagnostics, not a cross-machine or uncontended performance claim.
The principal runner binds final source hashes and retains original receipts.

Observed counterexamples are deliberately left in the corpus:

* The first prescribed buoyancy wrench produced zero actual velocity change at
  tick 0. Later motion occurred; a warm-up exclusion would conceal the missing
  first application, so the first sample remains measured. The largest recorded
  linear discrepancy was approximately 2.58514 pixel/s, exceeding 0.002.
* Every immediate mass-property probe failed its independent equation in the
  first four-body diagnostic. At tick 30, after changing mass from 2 to 10, a
  central impulse `(0.5, -0.25)` changed velocity by `(0.25, -0.125)` rather than
  `(0.05, -0.025)`. The reported inverse mass already read approximately 0.1.
  This demonstrates why a property readback cannot substitute for physical
  response. The initial tick-zero impulse also had no effect.
* Fast radius-one bodies reached centre `x=128.023056` against the one-pixel wall
  centred at `x=128`, exceeding the fixed permitted centre `126.75`. Contact and
  velocity arrest still occurred, and the bodies did not fully traverse the
  barrier. The first diagnostic used the overly broad code `CCD_TUNNEL` for
  this envelope failure. It is retained; subsequent receipts distinguish
  `CCD_PENETRATION` from true full traversal without changing the original
  numerical bound.
* Enabled and disabled CCD initially yielded identical complete physical trace
  digests despite actual server modes 1 and 0 respectively. Therefore this
  no-CCD control has not established sensitivity to tunneling on this exact
  runtime. It remains invalid unless its entire registered expected failure
  set is observed. The separate missing-barrier control tests the containment
  oracle without assuming CCD-off must tunnel.
* The source-pinned addon
  [getter implementation](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_physics_server_impl.rs)
  maps either enabled CCD request to `CAST_RAY` on readback. The fixture checks
  enabled versus disabled delivery, not an unsupported distinction between
  enabled enum values.

The initial hull, payload-release, tiny-CCD, landing-gear, articulated-surface and
aircraft runs passed their then-current physical assertions. The aircraft
fixture was subsequently strengthened with the pre-break energy and
all-collider floor-envelope checks; the weaker diagnostic pass is not promoted
to a pass of those later assertions. Consult final source-bound receipts for
current outcomes. No negative result is repaired inside this laboratory.

## Pointing the workload at a candidate

Use the common runner's `direct`, existing bridge or candidate-owned adapter
selection with identical fixture source, count, seed, duration and thresholds.
Raw force, mass and joint operations are visible laboratory stimuli; adapter
integration is owned by the principal harness. A candidate that cannot receive
a stimulus through its intended ownership route requires an explicit adapter
and a new receipt, not an assumption that a direct-server result qualifies its
production path. Fresh World teardown, reconstruction and native cellular
interaction have separate specimens and acceptance scope.
