# Cableworks NPC WIP — 2027-01-01 06:42 UTC

Draft #1092 exact base `2db3c39d9c784e2847ffdd756383b700ab402ab1`.
This source-only focused increment changes the Trihex NPC decision policy
and adds an isolated deterministic GDScript witness. It does not alter
player controller, human controls, physics, an authored route, or native
runtime. No merge, evaluator, native Rapier or actual traversal claim.

## Reserved thrust is not always an available launch

The existing in-air upward correction requires a real strike, while the
long-rope fallback previously required fewer than one thrust charge.
Consequently an unstruck falling Trihex could remain idle despite a
currently measured high anchor and a higher requested goal. The new
fallback requires a falling velocity above 10 cells/s, a target more than
16 cells above the actor, no strike, no scrabble, no committed motor
phase and no planted feet. It uses the existing measured overhead
anchor selector and ordinary primary cast/reel input. A missing high
anchor does not manufacture a cast. The existing finite burst remains
preferred at actual strike, and exhausted-reserve recovery is unchanged.

After beginning rope recovery, subsequent policy decisions preserve a
currently finite live anchor while airborne and the target remains at
least eight cells higher, even when descent reverses or the rig briefly
strikes the wall. Normal peer-rope exclusion remains first; a grounded
walk, committed phase, and lowered target retain their own controls.
A missed cast still needs the normal input release edge.

## Qualification

Godot 4.8 stable official, cloud headless GDScript; exact parent source
Git SHA `7f7c5e9bc0c58614352bb94c761b8fb70360d5f3`.

- Same new 12-assertion test against exact parent: 9/12; missing initial
  high catch and two sustained live-line cases reproduced.
- Candidate: 12/12 (exit 0); negative controls include no upper anchor,
  ascent, actual strike priority, committed burn, exhausted reserve,
  peer release, lower target, missed cast release and planted walking.
- Unmodified existing Hauler policy fixture: 39/39.
- Unmodified existing Trihex staged policy fixture: 11/11.

The new witness uses synthetic observations in the actual production
policy, not physics geometry, a real claw/rope impulse or complete
traversal. Native headless/interactive Rapier witness remains the next
admission risk; test a genuinely falling Trihex with a measured overhead
catch and unspent reserve, then independently compare ascent/arrival and
hazard controls. Do not claim production completion from these checks.

Reproduce in existing Godot project:
```sh
godot --headless --path godot --script res://tests/test_cableworks_npc_trihex_air_recovery.gd
godot --headless --path godot --script res://tests/test_cableworks_npc_trihex_stage_policy.gd
godot --headless --path godot --script res://tests/test_cableworks_npc_hauler_policy.gd
```
