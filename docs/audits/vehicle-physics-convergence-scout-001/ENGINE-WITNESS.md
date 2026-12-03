# Godot-native candidate and execution boundary

Added an isolated command-plan adapter and three synthetic engine specimens under
`godot/qualification/vehicle_physics_scout/`. These do not modify ordinary
Workbench, any vehicle controller, the production owner, native code or
runtime provenance. The adapter supports five production command kinds
(force, impulse, force_at, impulse_at, torque), not the full seven-kind
owner API. It is deliberately not a coordinator or a mechanical owner.

## Real-engine test invocation (NOT RUN)

From a checked-out source tree with exact source-matched Godot 4.7/Rapier
runtime and required native extension installed/imported:

```sh
godot --headless --path godot --script res://qualification/vehicle_physics_scout/test_vehicle_command_plan.gd
```

Require a natural exit 0, affirmative VEHICLE_PHYSICS_SCOUT receipt and
no engine errors. Execute separately on Linux and Windows. Confirm strict
runtime provenance against the pinned #863 baseline; do not substitute an
unrelated runtime if source-build/validation fails.

The fixture uses real owned sessions, two collision-disabled bodies with
nonzero COMs, explicit one-step commands, independent velocity/angle-rate
expectations, detached observations, no replay, stale generation/revision and
pending-batch refusal. These are synthetic input fixtures, not the actual
vehicle donor controllers, terrain, hydromechanics, flight or equipment.
Their proposed tolerance is 0.003, to be reviewed against the existing
production delivery tolerance and qualified backend float precision.
No threshold change to any predecessor test is made.

Local execution was impossible (no Godot, no shell DNS to GitHub).
The GDScript is not parsed, imported, or engine-tested in this mission;
the 94 checks in the separate V8 reference test do not qualify this port.
No actual integration branch with each full vehicle is constructed.
The next specialist session must execute these witnesses, correct any engine
or syntax failure, then wire the real donor intents in isolated trees and
requalify full domain-specific behaviours. Do not merge this candidate into
the production foundation before review.
