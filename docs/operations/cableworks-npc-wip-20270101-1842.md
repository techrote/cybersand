# Cableworks NPC WIP — 2027-01-01 18:42 UTC

Exact experimental #1092 base `4c53af883728ead3e58d0e973e7fa6aa3dfba46c`. Ordinary game Workbench goal admission, not a traversal route or general controller.

The real Controllers panel permits numeric goal input to 65535, but current canvas is 1024×640. The prior session accepted any finite point, even exactly or beyond its right/bottom limit or negative. The panel handed manual control away before the validity check. An invalid new goal could also retire a valid pending policy receipt. The shared nonmutating preflight now requires a live Cableworks actor, finite point and membership of the current authoritative canvas (half-open bounds). The panel calls it before ownership edit; the session applies the same check to direct setters. No movement/actor/rope/physics or lease behavior for valid goals is changed. All five rigs keep the same policy inputs; manual takeover remains authoritative.

## Native focused changed scenario

`godot --headless --path godot --fixed-fps 60 --script res://tests/test_cableworks_npc_goal_bounds.gd -- --map=cableworks`

Actual ordinary Workbench, native actor and Rapier shared physical space. Initial invalid panel coordinate x=1024, then valid goal (185,204), wait only for one real decision, invalid panel y=640 and five direct invalid values (negative x/y, exact upper x/y, nonfinite). No route completion or foreground interaction.

| Observation | Exact stock | Candidate |
| --- | --- | --- |
| Manual control generation after invalid button | 10 → 12 | 10 → 10 |
| Prior goal retained after invalid new edit | no | yes |
| Direct invalid destinations rejected | 1/5 | 5/5 |
| Active valid input lease after invalid edit | 11 → 11 | 11 → 11 |
| Checks | 12/16, exit 1 | 15/15, exit 0 |

Stock has one additional recovery check because its invalid initial send unexpectedly relinquished manual ownership. First stock run confirmed the ownership defect but a stale inspector interrupted the remainder; corrected explicit refresh produced the fully matched result above. Both valid sends acquired an ordinary external policy, same actual body RID remained and manual retake cleared the goal. Native Godot 4.7 / Rapier2D v0.35.2; unchanged DLL SHA256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`. Stock log SHA256 `aa7c40b7ccb4dc8a1ff83fb6a7a5dad640d8c330bd6ae42a0dbfd4f3a81221c4`; candidate `d832d3afa53ebfc1f5352b25623c69d0722831c6267dbecb3f66eebc7f3ae9b2` (PowerShell-captured exact raw logs). Single new launch mapping verified with AST; no hosted or GUI/full-regression qualification. Dated experimental evidence only; preserve draft disposition.
