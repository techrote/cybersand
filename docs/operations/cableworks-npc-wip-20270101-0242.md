# Cableworks NPC WIP - 2027-01-01 02:42 UTC

Draft #1092 parent 1408ff1eddb51cb7fa3c358d3a718e70f668487e. The previous actor-session blob is unchanged (8a4925df188c4d572eb23ef3ef2eaef48538b37c). Policy parent 700d25caf051ae80158905a3e98b036ec7ff5d39 -> 2fa46e8358e0a2859d655255f4f5ea4b48f95032.

## Pure Rope prolonged destination creep following live reversal

A native Pure Rope actor receives an ordinary distant goal (48,219), then a genuine reversal (145,219) while physically travelling left on the authored deck. Both stock and candidate accept the new goal at tick 25, report it at tick 26 and reverse normally. The initial 900-turn stock test passed 7/7. However over 1600 turns the settled contact drifts sideways until it exceeds the existing nine-pixel arrival radius and repeatedly churns between walk and settle, leaving zero consecutive stable samples at the endpoint.

The correction is limited to the actual grounded, detached Pure Rope on a currently walkable exact goal (not an alternate), within the existing goal radius but at its rim, with horizontally meaningful error and quiet speed. It uses normal bounded local steering; no pose mutation, extra forces, actor control changes, new motor, or other model changes. It does not certify arbitrary goal stability, crowd navigation, midair reversal, or terrain-loss recovery.

## Matched native evidence

DevRig isolated retained Godot 4.7-stable official evaluator, Rapier2D 0.35.2, native DLL SHA256 4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496. No live foreground use. Same authored native actor and body RID, world, original and replacement goals, decision cadence, 1600-turn duration; only policy changes.

| Arm | Result | Goal receipt | Max error after t600 | Final stable ticks | End position |
|---|---|---:|---:|---:|---|
| Stock, same matched fixture | 6/8 (expected hold failure) | 26 | 9.05008 | 0 | (150.3346,226.2716) |
| Candidate | 8/8 | 26 | 7.89106 | 1169 | (147.9811,226.2701) |
| Candidate, existing Pure Deck Walk | 7/7 | unchanged | n/a | 252 | (63.76244,220.1725) |

Existing deck walk still makes 54.30 pixels actual initial foot progress, spends 180 walked turns and 18 attached turns. Both retarget arms retain manual retake behavior. The stock negative fails the two sustained destination gates, not the reversal, so this is a contact-drift refinement rather than a claim to fix goal replacement.

Reproduction:

    godot --headless --path godot -s res://tests/test_cableworks_npc_retarget_live.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure

    godot --headless --path godot -s res://tests/test_cableworks_npc_pure_deck_walk.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure
