# Cableworks NPC WIP — 2027-01-01 09:42 UTC

Exact draft #1092 parent `70cd013092ba00d55b62643b24f0d11a642d2b2c`. Distinct Pure Rope case, not the prior Winchbug gap: an already attached actor was ascending toward a small upper bay, then the requested destination moved to a much laterally displaced, lower supported deck. Its existing short catch continued reeling until 6 cells of line remained. In both mirror directions the physical actor stayed near its original hanger for all 1,200 ticks, never acquiring the forward catch.

## Scope
After the ordinary forward-momentum transfer check, and only for ungrounded Pure Rope on a live non-moving catch with currently observed non-alternate goal support, a very short line, slow actor and aged stalled decision may request normal `reel=-1.0` while retaining the actual held primary and aim. New admission requires the target over 42 cells lower and over 20 horizontally distant. It can continue for at most 150 decision-age ticks while vertically/laterally displaced and the observed goal floor remains more than 20 cells below. A later separately eligible short-line stall may retry. Existing motion steering and natural forward release are unchanged. No hidden forces, synthetic pose, goal replacement, new sensor, rig/control edits, or alternate support acceptance. This is a local opportunity to let gravity and ordinary rope forces develop usable momentum and reveal additional catches, not universal route planning or collision-free descent.

## Matched actual native witness
`test_cableworks_npc_pure_lower_retarget.gd` configures a native Pure Rope once at (160,230); genuine static geometry: floor y260, initial hanger centered 40 cells behind and y135, next hanger 43 cells ahead and y121, goal deck center 90 cells ahead and y205. Distinct mirrored layouts; current goal starts upper and changes only once an actual attached line has paid down to 20 or less; all motion via the production `advance(action,1/60)`, physics observation, anchors and landing calls. Native actor RID, finite motion, contact, same target and directional displacement of actual held anchor tracked. The fixture samples policy every three physics ticks, supplies actual moving-hook status and normal observations, and makes no pose/velocity writes. No full ordinary Workbench session claim.

| Actual outcome | Predecessor both supported arms | Candidate east | Candidate west |
| --- | ---: | ---: | ---: |
| Goal changes at native tick | 110 | 110 | 110 |
| First actual payout decision | none | 177 | 159 |
| Genuine different forward catch (>45 cells) | none | 238 | 409 |
| Maximum observed line during payout decisions | 0 | 49.7 | 63.5 |
| Continuous settled destination samples at t1200 | 0 | 748 | 0 |
| Final centre | east (117.277,144.57), west (202.915,144.79) | (252.889,193.766) | (87.278,191.434) |

East settles at the requested (250,190) for 748 consecutive native samples: ordinary grounded, released and less than 4 velocity, within unchanged 9-cell goal radius. West genuinely leaves the pinned original hanger and acquires the forward catch, then remains short of the goal (70,190) at t1200. Do not claim a bidirectional arrival or eventual arrival without evidence. The independently missing-deck control (same east arrangement except absent destination platform) takes no payout branch or forward catch for either policy, with exact same final centre (117.277,144.570). All actual actor identity and finite-state checks pass.

Predecessor exit4, 5/10 checks; candidate exit0, 10/10 checks. Existing directly relevant native Pure Rope deck-sensor test 37/37, production `physical_actor_session.gd --check-only` exit0. No actual Computer Use, ordinary GUI, Vulkan, broad performance or repeated unrelated route tests. The isolated native runtime is Godot 4.7 stable official 5b4e0cb0f, RapierPhysicsServer2D, Rapier2D v0.35.2; reused exact prior native DLL SHA256 4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496 and Rapier 8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22. Parent exact raw policy blob f541b833a2304c46dec5dc5772157febbd8fdc15. Rig exact c8fb54b11d2e4ac0d6e984d4585716c65b5c5a09 and session a97cfa2f44403a422be02e9fea2bf9e5d5c2b2d3 compared on live parent.

Private log hashes SHA256: baseline 676e73ac10491d4c7afb268f34d1964315800b277a3dcaee0cdbc3b7f4cb6602; candidate 729de073733edd7801b5ee41a8250eb407fbb7345086b9ccb7d5064b36b7a2c5; production parser d53c18e4ac8861149a7e4f88d80760e79ec39e3fa23935ec0d77ef75f0b89198; Pure local sensor 6b4fcac59d4b9485798ba5d4ccde889011bec0bb545f38027c524d19bb3846bb.

```sh
godot --headless --path godot --fixed-fps 60 --script res://tests/test_cableworks_npc_pure_lower_retarget.gd
godot --headless --path godot --check-only --script res://scripts/physical_actor_session.gd
godot --headless --path godot --fixed-fps 60 --script res://tests/test_cableworks_npc_pure_deck_policy.gd
```

Next: investigate the actual west follow-through after the distinct forward catch or a different blocked lower-landing approach; do not reprove the original short-catch transfer. Keep draft.