# Pixelboats hydromechanics qualification — 2026-11-30

**Disposition: mechanical candidate passes the recorded automated witnesses;
mission remains Draft/HOLD for owner physical Windows evaluation.** This is dated
engineering evidence, not an acceptance of large-world performance or owner feel.

## Exact run identity

The final compact run used source commit
`894abf01ebb4202e78f91071690319914884c922`, Godot 4.7 stable
`5b4e0cb0f`, the retained Rapier 0.35.2 integration, and Linux x86_64 headless.
The diagnostic native extension SHA-256 was
`fcc50512b83120861e0e25388a7ee679a52461f5baf540816b38672055413111`.
Its local GCC 14 diagnostic build is distinct from the pinned hosted release
build. The mission did not replace the Godot or Rapier dependency pins.

Command, from the repository root:

```sh
Godot_v4.7-stable_linux.x86_64 --headless --path godot \
  --script res://tests/test_pixelboats_renaissance_mechanics.gd
```

A Python subprocess runner imposed a 420-second timeout and recorded wall time,
child peak RSS, exit status and SHA-256 values for nine participating scripts.
The run owned the sole Godot process after concurrent Main/large-world runs had
encountered host memory pressure. Its fixture is **256 pixels high × 384 wide**.

The evidence bundle's `hydromechanics/` directory contains
`renaissance-final-source.log` and `renaissance-final-source-run.json`.
The tested fixture's SHA-256 is
`4019b396994bfc98974393ea92fc1c2fe6a5dfcdc82a0c77293da96859961ff4`.

## Result and cost

| Measurement | Observed result |
| --- | --- |
| Assertions | **435 checks, 0 failures** |
| Process exit | 0 |
| Actual semantic steps | **7,679** |
| Simulated time at 1/60 second | 127.983 seconds, across several experiments and resets |
| Whole fixture wall time | 88.131 seconds |
| Whole fixture semantic throughput | 87.1 steps per wall second, unpaced and including setup/reset/teardown |
| Peak process RSS | 268,452 KiB, approximately 262.2 MiB |
| Timed ordinary steps | 7,559; the separate 120-step delayed-receipt trial is excluded from this distribution |
| Step elapsed time p50 / p95 / maximum | 8.036 / 12.792 / 198.406 ms |
| Sustained compound segment | 1,800 actual steps, 30 simulated seconds |
| Two-vessel segment | 360 steps, 10 real bodies, 20 native proxies |

These are diagnostic headless measurements. They include real native Water and
Rapier stepping but no rendered-frame measurement. They are not a Windows
hardware benchmark, a real-time pacing result or a long-duration soak.

## Qualified mechanical behavior

The [runtime fixture](../../../godot/tests/test_pixelboats_renaissance_mechanics.gd)
uses ordinary actor leases, copied native coupling receipts and actual Rapier
bodies. It does not substitute separate laboratory physics.

- Pump and Unweight change effective gravitational force while actual mass and
  inertia remain unchanged. They produce increased immersion and ascent. Two
  simultaneous active vessels establish that Pump remains vessel-specific.
- Forward/reverse thrust, independent pitch torque, airborne Brace and Kick
  exercise real forces and impulses. Dry-probe tests prohibit normal air thrust.
  The deeper outboard foot corrects ordinary equipped-vessel trim leaving the
  former propulsor mostly dry.
- Ballast changes actual hull mass; trim changes actual COM and inertia.
  Galilean-offset witnesses reject translation-dependent artificial spin from
  internal mass-map redistribution. Simultaneous ingress/bilge updates retain
  finite, dissipative momentum-transfer behavior.
- A delayed-receipt trial changes ballast/trim after native sampling. The first
  large mass change rejects its old force while retaining the Water receipt;
  **119 of 120** hull wrenches are admitted across the complete trial. This
  verifies that continuous small trim changes do not starve Water accounting.
- The laboratory anchor applies a bounded unilateral spring-damper tether to a
  world point. The physical anchor and drogue are actual released bodies with
  equal/opposite tether forces. These tethers are force constraints, not extra
  Rapier joints. Reported joints are the actual carry joints.
- Each vessel begins with five bodies and eight carry joints. Release preserves
  payload body identity and velocity, removes two joints and reduces attached
  mass. Two-vessel release retains ten bodies and twelve carry joints, with
  independent finite payload inventories.
- Physical anchor/drogue retrieval returns devices to nearby carry positions,
  reconstructs carry joints without teleportation, and supports continued
  simulation. Restowing a device does not permanently suppress its collision
  with a mature detached payload. The bounded release-grace state is persisted.
- Persistent neutral weight, actual hull angular damping and attachment offsets
  are bounded, editable and saved. Older settings resolve defaults. NaN cadence
  revokes held actions and clears every pending apparatus force; simultaneous
  Pump/Unweight returns to configured neutral weight.

Preparation also reserves complete ballast and all 168 compartment cells within
the native mass-100/inertia-1,000,000 limits. An oversized generic Workbench mass
multiplier is refused before a later valid valve or ballast action could exceed
that contract. Restored aggregate properties are validated before body mutation.

## Complete flooding and recovery witness

The actual Flooding Test Vessel starts with both valves closed, then receives
0.5 ballast and opens both valves at 32 cells per second. The native compartment
owner reaches **42,840 integer Water quanta**, its full 168-cell capacity. This
is **3.36 model mass units**, giving attached assembly mass **11.53**.

The hull moves from vertical position **94.989** to **137.679** and is still
descending at **8.880 cells/second**. Thus complete flooding with the specified
ballast causes genuine loss of buoyant equilibrium. The external-plus-internal
integer Water sum remains exact, and independently represented equipment mass
is not duplicated inside the hull.

Closing both valves and enabling the bilge at 64 cells per second returns all
owned Water to the external cellular world. The total integer quantity remains
unchanged and the vessel returns to **y = 97.870**. This recovery uses bilge
discharge alone, without Unweight or an artificial pose/velocity reset.

## Earlier component evidence and independent review

The earlier diagnostic native build
`932f3e459e686732e6557dfe66e4ef376e00abc3bc6dd869d9ce9f4f65dd3e7b`
passed the dedicated native wall/equivalent-cover fixture **43/43** and inherited
hydromechanics fixture **123/123**. The former reproduces the predecessor's
blocked-gauge lift loss and collider-cover dependence before checking the
one-sided unknown-gauge treatment and exact bilinear polygon integration.

Independent cross-lane review identified the coasting-COM artificial-spin issue
and the Water-receipt starvation behind rejected force packets. The final run
qualifies their corrections. Subsequent review added the loading reservation,
invalid-cadence cancellation, mature-payload collision and saved-grace fixes.
The separate [fresh-process voyage fixture](../../../godot/tests/test_pixelboats_voyage.gd)
owns disk save/reopen and new-owner reconstruction evidence; the compact run
does not replace that test.

## Remaining approximations and owner questions

The [current hydromechanics contract](../../systems/rigid-body-hydromechanics.md)
records the actual source laws and capacities. Exterior row gauges reconstruct
a local waterline rather than a resolved pressure field. One blocked side is
estimated from the other; two unknown sides infer no Water. Wet-surface drag,
native flow velocity and fluid transfer momentum remain bounded approximations.
Exact Water quantity ownership is not a claim of exact two-solver momentum or
energy conservation.

Internal mass redistribution preserves linear and COM spin momentum while
keeping the collider origin fixed. It does not resolve an internal actuator's
trajectory or positional recoil. The small native compartments support settling
and asymmetric loading, not structural hull damage or trapped-air pressure.
Released payloads are finite; live payload replenishment requires a fresh
prepared vessel. The dimensional mechanics are planar pitch, not independent
three-dimensional roll or yaw.

Owner evaluation must still judge thrust and steering feel, camera behavior,
the onset of propulsion ventilation, Brace strength, the character of hard
re-entry, useful tether stiffness/slack/break settings, sinking recoverability,
and visual readability. The principal 1024-high × 8192-wide world, physical
Windows performance, packaged application and longer sustained operation need
their separate qualification. This compact pass does not close those gates.
