# Cableworks NPC WIP — 2027-01-01 16:42 UTC

Exact draft #1092 parent `8392b32d115a63335ca269d9a1a5c523eef2fe14`. Game-local Pure Rope goal authoring: the normal Controllers panel's Send Cable NPC action used the ordinary control-edit handoff even when the live and authored source was already enabled external policy. The handoff cleared live input, incremented generation and invalidated the outstanding lease. The session's already-qualified same-goal refresh could therefore preserve its decision receipt while the actual button revoked the input underneath.

The button now retains the same current enabled external producer instead of issuing a redundant control edit. The existing owner/editability gate remains; a different producer requires the existing explicit handoff. The goal setter still handles same-target refresh and new-target receipt invalidation. Manual pilot takeover still revokes old input and retires the goal. No engine, movement, physics, route or player motor changes.

## Actual local Workbench witness

`godot --headless --path godot --fixed-fps 60 --script res://tests/test_cableworks_npc_panel_goal_refresh.gd -- --map=cableworks`

Actual ordinary Workbench, native material owner and Rapier actor, actual configuration panel button signal. Go from explicit human pilot to external goal, wait only for a live decision (not a route), click same destination, then a new destination, then retake manual pilot. Both arms use the same fixture and local input. No simulated UI mock or route replay.

| Observation | Exact stock | Candidate |
| --- | --- | --- |
| Same and new target generation | 13 → 14 → 15 | 13 → 13 → 13 |
| Live input lease | 11 → 0 → 0 | 11 → 11 → 11 |
| Manual retake generation | 17 | 15 |
| Checks | 12/15, exit 1 | 15/15, exit 0 |

Candidate preserved decision receipt on same target, native body identity, lease and sequence, then acquired a fresh ordinary decision on new destination. Manual control excluded old goal in both. Stock failed exactly generation preservation, lease/sequence preservation, and retarget handoff preservation. Native Godot 4.7 / Rapier2D v0.35.2; retained native DLL SHA256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`. Candidate log SHA256 `5ab4afb2bf95b9cd9318ffbc77f96819b898a619f00c6ce1b513af3daf72be47`; matched stock log `9718db52b27a248bbda854fe91848b5c6ffb1c286df6f4b8640cca97d96ecff8`. Isolated DevRig headless only; no foreground/GPU/graphical layout/full regression or route completion claim.

Keep experimental draft. This is a game-local authoring/control-lifecycle improvement, not a general planner or real-world control system.
