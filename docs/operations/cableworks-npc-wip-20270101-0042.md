# Cableworks NPC WIP - 2027-01-01 00:42 UTC

Draft #1092 exact parent cb0866679f38570417f316cdb04407ddc066c1a2.
Session blob c6c070702f1e179c7006ec672f69a4e62b405427 -> a288f8ebe62c2ca89e45b614b493a6d7c91ef767.
NPC policy, rig, map, native DLL, ordinary pilot controls, force constants, and all prior side-jet and peer witnesses are unchanged.

## Hauler: allow a previously unavailable side-drop lane to reopen

The existing Hauler staged side-drop was a once-per-goal affordance, but an unsuccessful *observation* of a blocked corridor was treated identically to an already physically used lane. When geometry later reopened while the same goal remained active the actor never looked again. A rejected initial probe now records its tick; only the no_clear_column outcome is eligible for a retry after at least 24 ticks and only inside the same current physical stall/landing conditions. The existing live center and shoulder clearance probes must succeed before the normal side-drop release. An actually started, cleared, or invalidated lane remains one-shot. No new motor/input, guessed clearance, target rewrite, teleport, or forced body motion.

## Native qualification

DevRig actual Godot 4.7 stable official and Rapier2D 0.35.2, headless, isolated approximately 92 MiB retained evaluator copy, no full clone/build or graphical claim. SHA-256 native DLL 4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496; Rapier x64 8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22. Independently matched exact parent policy, session, rig, cableworks_yard, prior Hauler side-drop, play and cumulative Workbench test blobs against GitHub. Not a complete source rebuild.

Three matched arms retain the same original native actor/lease and goal (228,270). A real temporary StaticBody2D collision floor at (236,207), size 64x2, is introduced at t448 when the actor is near (238.22,191.00); all arms reject at t460. No input is injected into the rig: the same actual Workbench controller makes every hook, release, approach and brake choice.

| Native arm | Checks | Block removal | Side drop | Lower approach | Endpoint |
|---|---:|---:|---:|---:|---|
| Exact parent, no added blocker (existing test) | 11/11 | n/a | t460 | t598 | 188 stable samples at t970 |
| Exact parent, temporary blocker (new test) | 8/11 expected fail | t508 | none | none | (237.2996,191.137), 0 stable |
| Candidate, temporary blocker (same new test) | 11/11 | t508 | t574 | t730 | (235.1742,274.2284), 323 stable |
| Candidate, permanent blocker (same new test) | 9/9 | retained | none | none | (237.2996,191.137), 0 stable |

The stock negative failed exactly three desired outcomes: newly cleared corridor admits bounded retry; ordinary released shaft descent; settlement at original lower goal. Candidate staged after 66 ticks of ordinary recovery following removal, at real pose (237.1937,191.033), observed waypoint (249.1659,231.0093), and rope was released. It reached max y=275.2054 and arrived physically on the requested lower deck. The permanent obstruction produced repeated correctly rejected live probes (for example ticks 598,622,646,670,718, and 1078); no staged side drop, no premature release via that stage. Manual retake and actor continuity passed all three matched arms. The inserted body is a collision fixture only, not a fabricated material-edit or whole-world route claim.

## Reproduction

From the supported native project:
- godot --headless --path godot -s res://tests/test_cableworks_npc_hauler_side_drop_retry.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_hauler
- Add --keep-blocker for the permanent negative control.
- Use exact parent session blob for the matched stock arm.

Raw local log SHA-256:
- Existing exact parent unblocked: e414ea042fd7e1f4c1f8ad850465bd94eca11a38e20e003146f714252eb8cf33
- Matched exact stock temporary: 75291167c1cf131ce23979d4892d27dc2e2a63217a3146c145fffb7945ba2618
- Candidate temporary: 5abfbc2610a28355fafdbbd282015a73ba17f1e96dea38f7744f075363e70b82
- Candidate permanent: 5f3a9b0e68777fefe3d2d4885dc1c3edd7cb1301d88dc19011814f200b48cae3
