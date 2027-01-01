# Cableworks NPC WIP - 2026-12-31 17:42 UTC

Exact draft #1092 base `0f93d8bd3a377d988e7b1737c07f3bf7728aa4b0`,
tree `5d66022261a2258bf08c88bad3968fdf5c77aa2c`. DevRig isolated native
headless, Godot 4.7 official console, live RapierPhysicsServer2D 0.35.2.
Verified stock session, inherited test and runner file hashes against base.
Native world DLL SHA256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`;
Rapier `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
No foreground input, GPU, renderer qualification, or pose writes.

## An unchanged goal is not a new journey

An external NPC owner can poll or refresh the same destination while
finite movement is underway. Previously every same-coordinate goal
submission cleared the staged movement, reason age and decision timer.
Repeated intent could strand a rig after consuming a finite jump dose,
even if perception still saw the exact original support.

Keep the existing stage and scheduled decision cadence only for an exact
goal match in the same current epoch and instance, after the existing
validity, external-policy, and ownership checks pass. New destinations
retain the original invalidation behavior. No changes to the rig motor,
physical resource limits, human control, action budget or perception.
Live decision probes still invalidate changed support; this is not goal
arrival caching, destination snapping or suppression of genuine retargets.

## Matched native witness

The normal authored Cableworks Trihex original-stage deck, normal actor
lease and ordinary external policy are used. The test inherits the actual
native two-dose trajectory and calls the public set_cable_npc_goal only
while lift/transfer is observed. It does not command movement or write pose.

- Stock **9/14**: first exact-goal repeat erased the active stage and
  receipt; no two-dose transfer, stable elevated landing or retarget.
- Candidate **16/16**: 114 exact-goal refreshes while the physical lift and
  lateral burst occurred, all receipt comparisons identical before/after
  refresh. Minimum actual reserve 1.0, highest y=186.5464, 64 consecutive
  slow planted ticks at original raised destination, then a genuinely
  different target cleared prior receipt and remained stable 346 ticks
  at (87.50546,189.1928). Same native body RID throughout, normal manual
  retake cleared the receipt. Candidate reaches two additional checks
  of the inherited test because it completes the real retarget.

```sh
godot --headless --path godot -s res://tests/test_cableworks_npc_goal_refresh.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_trihex --trihex-original-stage --six-ticks
```

The fixture is registered with its correct runner flags. Full hosted CI,
rendered interactive testing and a new portable evaluator remain pending.

Actual support-loss control with the same goal refresh test and
`--trihex-original-stage --stage-damage` instead of `--six-ticks`:
**16/16**. The native Breakable blast removes 184 cells during initial
lift; 15 unchanged-goal refreshes preserve receipt but do not defeat live
support invalidation. Transfer is refused, normal lower destination
(56,219) is accepted and physically supported for 414 consecutive slow
ticks, final (58.07024,222.9231). One real dose remains consumed (min
reserve 2.0). No forced pose or route state.
