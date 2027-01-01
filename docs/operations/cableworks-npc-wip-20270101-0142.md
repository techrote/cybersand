# Cableworks NPC WIP - 2027-01-01 01:42 UTC

Draft #1092 parent 4666d78baee330b6e3dfc9ac953bb8f5f16e202e. Session blob a288f8ebe62c2ca89e45b614b493a6d7c91ef767 -> 8a4925df188c4d572eb23ef3ef2eaef48538b37c. The NPC policy, all manual controls, motors, maps, fixture spawns and native DLL are unchanged.

## Same-model parked peer with no admissible wait pocket

The existing Winchbug peer planner could detect a same-model peer at the requested goal, yet its blocked-pocket fallback was reserved for a mixed-model Hauler. When a parked Winchbug occupied both the offset goal and nominal wait pocket, the active Winchbug continued normal rope/alternate planning and physically shoved its peer. Use the existing grounded brake when the blocked pocket belongs to a genuinely parked peer of either supported model, and retain that exact peer instance until its live grounded/occupancy observation says the goal is clear. Initial same-model park acquisition requires no separate NPC goal, no attached rope and velocity <=4. Already-active same-model peers are not given an additional permanent hold; their existing wait-pocket competition behavior is retained. No motor changes, pose writes, synthetic player controls, or peer command injection.

## Matched physical witness

DevRig actual Godot 4.7-stable official, Rapier2D 0.35.2 headless; retained DLL SHA-256 4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496. Verified exact parent session, policy, map selector/yard, shared test harness and existing peer-test source blobs against GitHub. Same isolated retained evaluator, not a complete native rebuild. No interactive graphical claim: foreground was not cleared for this run; no competing desktop takeover.

Two actual authored Winchbugs begin x150 and x130. After natural settlement at t60 the first receives its ordinary external goal (121,219); the second is parked, uncommanded, and physically occupies both the offset goal and nominal (141,219) wait pocket. At t300 the second receives its own ordinary departure goal (58,219). Same actor RIDs and shared physics space across every sampled turn.

| Native arm | Checks | Longest hold | Minimum centre gap | Parked displacement | Vacated / resumed | Endpoint stable samples |
|---|---:|---:|---:|---:|---|---|
| Exact parent, new matched fixture | 13/15 expected fail | 0 | 10.906 | 4.968 | 408 / 409 | 614 / 197 |
| Candidate, new matched fixture | 15/15 | 240 | 19.992 | 0.008 | 413 / 415 | 399 / 159 |
| Candidate, existing active same-model fixture | 12/12 | 261 normal wait | 15.152 | n/a | 516 / 517 | 115 / 323 |
| Candidate, existing mixed parked blocked fixture | 15/15 | 240 | 19.932 | 0.026 | 354 / 361 | 562 / 87 |

The parent failed exactly the bounded hold and unperturbed parked-peer gates. Candidate remained in ordinary grounded hold for the whole parked interval and resumed only after actual peer departure. Both original independent destination/arrival checks and ordinary human retake pass. This is bounded local goal occupancy, not general collision-free crowd navigation. The active same-model shared-goal preservation test used the original authored routes and reached both destinations without a new hard hold.

Reproduction (normal native test runner):

```
godot --headless --path godot -s res://tests/test_cableworks_npc_peer_wait_same.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug --cable-npc-peer
```
