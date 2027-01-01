# Cableworks NPC WIP — 2027-01-01 04:42 UTC

Draft #1092 exact parent `fd9dc91e148c62c6b1f1d9c7638250a75db23d29`.
Isolated retained Windows Godot 4.7 stable official / Rapier2D 0.35.2,
native DLL SHA-256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`.
Raw blob checks against the parent matched rig, policy, session and both
shared Workbench test harnesses. Native headless, no foreground CUA or
rendered GUI claim; no owner evaluator, player motor or DLL changes.

## False-clear landing shoulder

The four existing occupancy point samples catch many blocked goal heads,
but omit the footprint-ray starts at the sides on the goal's actual y.
Rapier's ordinary ray defaults can miss an obstruction containing its
start and report only the static floor below. The policy then walks toward
a physically occupied destination. Keep inside hits on the existing
landing footprint rays; their zero normals fail the existing upward-floor
condition. No additional rays, different body geometry, motor, scripted
route or new collision layers. This is sampled clearance, not a complete
hull sweep or a guarantee of global route reachability.

Matched native collider fixture in `test_cableworks_npc_goal_clearance.gd`:
all five configured Cableworks models, same real floor at y111, target
(116,100), origin (98,100), a 2x3 blocker inserted at (120,100), then
removed. Exact parent 36/51, candidate 51/51. Every parent arm wrongly
accepted the occupied shoulder; candidate chooses nearby measured
(102,100) instead and on removal chooses original again. Native query
evidence with a matched policy observation, **not** five completed
movement routes. Retained static-corridor contract 43/43 passed.

## Actual moving Workbench witness

On the ordinary native Cableworks apprentice-hoist deck, Pure Rope
begins around (150,216), settles normally and receives (128,219). The
test-only 2x3 static collider at (132,219) shares the actor's actual
Rapier space and obstructs the goal shoulder while the normal floor
remains intact. The same collider is removed at t180 for both arms;
the original external goal is never reassigned. No pose writes or
special forces. Direct native test fixture is distinct from prior
deck destruction and does not claim an authored production obstacle.

| Arm | Checks | Alternate target sample turns | Consecutive stable physical alternate turns | Stable original turns after t180 | Final |
|---|---:|---:|---:|---:|---|
| Parent | 7/8 | 0 | 0 | 311 | (134.5794,222.5801) |
| Candidate | 8/8 | 179 | 162 | 246 | (134.4691,222.3746) |

Parent physically stalled near x135.8 at the obstruction while continuing
to identify the original target. Candidate waited on independently
observed (142,219), physically at x148.15, then after clearance moved
about 13.68 cells toward the original. Both retained the same body and
successfully returned to ordinary human/pilot control. No speed advantage
claim (parent starts closer after the cut). The actual probe is explicitly
invoked with Workbench arguments rather than silently discovered without
its mount context.

Reproduce:
```
godot --headless --path godot --script res://tests/test_cableworks_npc_goal_clearance.gd
godot --headless --path godot --script res://tests/probe_cableworks_npc_goal_clearance_live.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure
godot --headless --path godot --script res://tests/test_cableworks_npc_static_corridor.gd
```

Remaining: different corner/swept-hull observations, multi-rig actual
play, and genuine interactive controller exploration. The next lane
should not repeat this exact shoulder fixture unless a changed dependency
requires it. No release, merge or product status change.