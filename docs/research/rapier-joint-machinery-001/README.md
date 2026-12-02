---
title: Rapier Joint Machinery 001 — first experimental component delivery
status: Draft
document-kind: research
scope: bounded actuation, isolated joint specimens and owner workbench
last-reviewed: 2026-12-02
---

# RAPIER-JOINT-MACHINERY-001 — incremental delivery

**Experimental / Draft-HOLD. No mainline merge, production promotion or physical owner acceptance.**

The implementation is stacked on #831's exact tested application checkpoint
`b5c04e0796bda6ee32e15f26280cb69f90a448b4`. The donor's nine coupled and bare
apparatuses are preserved byte-for-byte. #847 remains the Mechanogenesis
convergence owner; #825 retains the selected backend and main-thread ownership.
The new apparatus uses that inherited Rapier bridge in an isolated private space,
without a competing global scheduler, direct transform control or terrain solver.

## New component contracts

[Actuation](../../../godot/scripts/joint_machinery/actuation.gd) is a stateless,
host-called value/impulse component. Its caller must retain exclusive ownership
of the live endpoints, invoke it on the main thread before the single authorized
step, and withdraw endpoints when their owner retires them. It refuses missing,
same-body, queued-for-deletion and cross-space endpoints, unsupported modes,
nonfinite/out-of-envelope values and invalid timesteps. It requires explicit
positive authored inertia and custom COM; rotation-locked, solver-constrained or
mass-modified assemblies need their own characterization. It owns no RIDs.

- Rotary: shortest-angle position servo, velocity regulator, torque request,
  dissipative brake and free disengagement. Position/velocity rate setpoints
  are capped; this is not an externally enforced hard angular speed limit.
- Axial: spring/damper applied at real local endpoints; compression/tension
  version or slack/taut tension-only version. It is a force-law approximation,
  not a native prismatic joint, rope solver or winch drive. No positive cable
  impulse, no tension while geometrically slack.
- Every impulse is capped by effort times timestep and by a conservative
  instantaneous unconstrained kinetic-work estimate. For relative speed v,
  scalar inverse effective mass w and power P, choose |J| such that
  |J v| + 0.5 w J² <= P dt. The numerically stable cap is
  2 P dt / (|v| + sqrt(v² + 2 w P dt)); zero budget at rest also gives zero.
  This bounds this actuator impulse, not total solver work, energy consumption,
  joint reaction, collision work or net mechanical energy across a complete tick.
- Equal and opposite angular impulses act on both free bodies. Axial impulses
  act along the line between the two physical attachment points. Fixed endpoint
  reactions are explicitly external. No fabricated constraint reaction data.

A local independent Python re-expression of the scalar cap tested 100,000
deterministically seeded samples (including zero power and zero velocity);
no scalar effort/work-bound violations were observed. This is arithmetic
cross-check evidence only, not execution of the GDScript or physical acceptance.

## Joint capability atlas — scope and evidence

| Mechanism | Representation | Evidence boundary | Classification |
| --- | --- | --- | --- |
| Pin/rotary constraint | Native PinJoint2D | Prior donor tested; new loaded hinge and loop cases pending | SPECIALIST COMPONENT (donor); EXPERIMENTAL (new) |
| Angular limit | Native PinJoint2D limit | Donor bounded tool cases; new limit-under-load pending | SPECIALIST COMPONENT (donor) |
| Linear guide | Paired native GrooveJoint2D constraints | Donor telescopic/ballast; new compliant guide pending | SPECIALIST COMPONENT (donor); EXPERIMENTAL (new) |
| Rotary position/velocity/torque/brake | Application impulses through selected backend | New reciprocal, overload and brake cases registered | EXPERIMENTAL |
| Axial spring/damper | Application force law | New free pair and guided load registered | EXPERIMENTAL |
| Tension-only distance connection | Application force law | New slack/taut case registered; donor has independent rated winches | EXPERIMENTAL |
| Four-bar loop | Four native pins + reciprocal drive | New collision-free parallelogram case registered | EXPERIMENTAL |
| Pin collision exclusion | Native joint flag | New isolated specimens additionally mask all incidental contacts | EXPERIMENTAL; no collision-heavy claim |
| Fixed/weld and native spring/motor APIs | Not separately exercised here | Do not infer support from the Godot public API alone | UNCHARACTERISED |
| Gear teeth, differential, scissor lift, pulley and segmented rope | No new implementation | Segmented rope remains donor reference-only | REFERENCE ONLY / UNIMPLEMENTED |

No new component is promoted to production candidate before witnessed execution.

## New workbench

From the matching qualified Godot installation and source tree:

```sh
godot --path godot res://joint_machinery.tscn
```

Six new isolated specimens (plus the nine preserved donor specimens reachable
via the Machinery Lab button):

| Specimen | Purpose |
| --- | --- |
| Loaded hinge | Native pin and angular limits, gravity load, capped servo effort |
| Reaction wheel | Free two-body assembly, equal/opposite torque, reversal and brake |
| Four-bar | Four actual pins forming a closed parallelogram, two commanded positions |
| Free spring-mass pair | Two independent inertial bodies with reciprocal spring/damper |
| Slack/taut tether | Hanging body, elastic tension only, load release |
| Guided suspension | Double-groove vertical guide and axial compliance under gravity |

The initial state is paused. Space toggles run, period steps, R resets. The
picker, target, effort/power, damping, stiffness, reset-only load/gravity,
playback and zoom controls expose a bounded physical operating envelope.
Scripted demo sequences issue commands at fixed tick boundaries. Release
removes the fixture's constraints while retaining its bodies and disables all
further component effort. The displayed viewport is actual scene geometry.
Readouts distinguish solver step count, angle, speed, length, anchor error,
effort, estimated work bound and controller/bridge timing. All new fixtures
exclude incidental body collisions to isolate the mechanical principle; this
is not an impact, contact-heavy, native-material or terrain qualification.
The old Machinery Lab supplies existing native-material demonstrations and
separate custody witnesses.

## Registered qualification (not executed by the author)

`godot/tests/machinery_lab/joint_machinery.gd` fixes seven independent cases
before candidate measurement: six default specimens and a low-effort
loaded-hinge negative control. Each must complete 720 actual selected-Rapier
steps, with a separate release step; no omitted ticks or missing rows.
The exact-source runner checks all seven case identities, terminal receipt,
assertion count, emitted report identity, original logs and dependency hashes.
Physical assertions include effort and work bounds per tick, pin error,
both commanded linkage poses, crossbar orientation, actual braking and
reversal, finite loaded motion, saturation/refusal to attain the target,
spring settling, slack and tensile phases, vertical compliance, free-system
momentum, release and node retirement. Failed cases must remain visible.

The branch-specific PR workflow uses the donor's pinned Godot/Rapier/native
candidate method, an exact checkout, Linux compilation and Windows cross-build
with native Windows execution. No original donor qualification is relabelled
as new evidence. The dedicated suite is opt-in; inherited default suite
inventory stays unchanged.

## Open work and handoff

- Linux and Windows execution, actual graphical control/visual review, portable
  sealed Windows packaging and extracted launcher qualification remain gates.
  The current scene is source-delivered, not an owner evaluator archive.
- No joint-reaction measurement, inertia/solver calibration, broad mass/timestep
  or population sweep, true shock/impact trial, active suspension, reeled cable,
  material-work extension, new semantic reconstruction, full assembly editor
  or damage corpus is claimed. The current guided suspension measures
  gravitational loading, not a physically qualified landing gear.
- The workbench uses the inherited 60 Hz semantic step. Slow playback changes
  wall-time pacing, not the solver delta. Solver configuration comparison
  remains research.
- PixelTanks: consume only after real-engine evidence; retain #829's raycast
  virtual traction and #847's converged seams. Pixelboats/Flyers: use rated
  reciprocal effort and endpoint force laws only after application-specific
  validation. ObjectShard and state-continuity owners retain component
  lifetime/reconstruction authority. Native World retains material authority.
- Preserve all failed thresholds and qualify against the owner Windows
  machine separately from hosted timing.

**No merge or Ready transition.**
