# Cableworks NPC WIP - 2027-01-01 11:42 UTC

Exact draft #1092 parent `538550670996fa193ff9a9f469b1798c5606bef3`. The previous 09:42 experiment established both real forward catches but specifically left the westward follow-through unsolved. This increment addresses that unaccepted outcome, not the successful eastward route or initial payout transfer itself. The westward actor released near its goal, drifted beyond the narrow release envelope while still high above the deck, then caught the overhead hanger again. A bounded continuation after the ordinary observed-landing release keeps the same original goal while applying normal lateral air braking. It expires at 72 decision-age ticks or immediately on grounded/attached state, lost/alternate support, excessive displacement, or inadequate floor range. It does not introduce a hidden force, new physics, physical input adapter, changed player key, or claimed general planner.

## Matched native result

The witness `godot/tests/test_cableworks_npc_pure_descent_commit.gd` configures an actual Pure Rope native actor once, using the uncompleted westward retarget arrangement from the previous lab. Initial actual short line then live target change at tick 110, physical forward catch at tick 409 unchanged. The only fixture comparison removes the actual destination deck. Native actor identity, finite physical state, actual tether, and ordinary production `advance(action,1/60)` are measured; no pose/velocity writes. The fixture calls production policy and observations at 3-tick intervals, and tracks the new reason only on actual policy decisions. No accepted eastward case replayed.

| Outcome at 1,200 ticks | Exact stock | Candidate |
| --- | ---: | ---: |
| Retarget / actual forward catch tick | 110 / 409 | 110 / 409 |
| New post-release commitment decision ticks | 0 | 57 |
| New commitment with wrong target, synthetic attach request, closed observation or grounded/attached actor | 0 | 0 |
| Continuous settled original destination samples | 0 | 536 |
| Final centre (goal 70,190) | (87.27761,191.4342) | (65.74517,193.8743) |
| Matched absent deck final centre | (202.9146,144.7889) | (202.9146,144.7889) |
| Matched absent deck payout/commitment/arrival | 0 / 0 / 0 | 0 / 0 / 0 |

Stock exit 4 (3/5); candidate exit 0 (5/5). Production session parser check exit 0. Native runtime Godot 4.7 stable official 5b4e0cb0f, RapierPhysicsServer2D / Rapier2D v0.35.2. Retained native DLL SHA256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`; retained Rapier SHA256 `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`. Exact remote preimages compared: policy `f210259c01ab9fb30b4a6cc0a24c01829aa895c7`, rig `c8fb54b11d2e4ac0d6e984d4585716c65b5c5a09`, production session `a97cfa2f44403a422be02e9fea2bf9e5d5c2b2d3`, predecessor test `58b41d2620545e6c45dfe9c168b3f0509050c2c1`. Headless isolated DevRig; no foreground/Computer Use, Vulkan, full session or broad regression claims.

```sh
godot --headless --path godot --fixed-fps 60 --script res://tests/test_cableworks_npc_pure_descent_commit.gd
godot --headless --path godot --check-only --script res://scripts/physical_actor_session.gd
```

Next: another rig or genuinely new obstacle/live obstruction case; do not replay the now-qualified retarget route. Keep draft.

Private log SHA256: candidate-final.log=866e75c0f59af2bb1ba08fce0315b4b61bfd79923a2c023617908f4259e9d6db; session-check.log=d53c18e4ac8861149a7e4f88d80760e79ec39e3fa23935ec0d77ef75f0b89198; stock-final.log=f9d8290daa21b648815f58ed8993bb21afdaf9f5c2b824d1dfd39d0e7f908ced.
