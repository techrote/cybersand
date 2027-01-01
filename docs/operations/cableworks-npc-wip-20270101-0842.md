# Cableworks NPC WIP — 2027-01-01 08:42 UTC

Exact draft #1092 base `ca593139189a7f178ad76c3b74b14d15f1b2b5fb`.
Observed new Winchbug case (not a prior route): a distant roughly same-height
goal lies across a missing span with no usable overhead catch. Ordinary
approach drives over the lip until its actual hook catches the edge. The
braced/heavy rig becomes stuck against the lip; even restoring the missing
deck later does not promptly clear this physically awkward pose.

## Narrow adaptive policy

Only the actual `cw_winchbug` while grounded and **unattached**, with
a target more than 12 cells away horizontally and within 14 vertically,
and without an existing viable overhead anchor, requests the existing
native hull-aware ledge observation (12-cell lookahead, 20-cell search,
two rays). The existing anchor scan is reused, not rerun. Only positive
evidence of an unsupported forward edge (available ray, no support,
drop lower bound > 12) invokes the ordinary supported heavy brake
`move=(0,1)`, released primary. No change to the goal, actor body, motor,
native physics, input ownership, terrain, other models, or existing
intentional lower-destination logic. Missing/unavailable observations,
live catches, grounded lower goals, and unsupported airborne actors
retain existing behavior. Every ordinary policy decision re-observes
the gap; when support returns the normal planner continues the same goal.
This is a limited local edge precaution, not a swept-path guarantee,
obstacle-aware global planner, or a claim of universal gap detection.

## Actual native paired witness

Winchbug starts on ordinary native static deck x0..140 at y220,
with a 40-cell unbridged span x140..180 and a second deck x180..280;
native lower floor y316. Initial configure once at (100,205), goal
(226,208); all movement is via the actual production rig's ordinary
`advance(action,1/60)`, with real Rapier gravity, contacts, hook and brake.
The observed actual production policy is sampled every three turns.
No pose/velocity writes, direct forces, fake support, scripted
motion or altered actor definition. Two independent arms are identical
until t300. One retains the physical gap; the other inserts a real
static 40-cell bridge in the gap as changed environment. Same native
body RID throughout all 1,050 turns of each arm. The fixture supplies
the existing native observation under the equivalent predicate; the
production session wiring compiles in the current native runtime.
It does not exercise a full Workbench session or graphical UI.

| Real observation | Exact predecessor both arms through t300 | Candidate open gap | Candidate restored deck |
|---|---:|---:|---:|
| First unsupported forward observation | 93 | 93 | 93 |
| First actual supported heavy brake | none | 94 | 94 |
| Longest continuous brace ticks | 0 | 956 | 209 |
| Maximum centre x before t300 | 149.917 | 119.204 | 119.204 |
| Maximum centre y before t300 | 227.884 | 213.047 | 213.047 |
| Release/resume after physical bridge | not actually progressing | n/a | 303 |
| Final stable goal samples | 0 (both) | 0, deliberately waiting | 303 |
| Final centre | gap (146.669,220.747); bridge (141.194,215.617) | (118.988,212.919) | (218.514,212.919) |

Stock did **not** fall to the deep floor; it crossed the deck lip and
caught/stalled, so no deep-fall prevention claim. Candidate waits
without short-line recatch, then physically traverses the repaired span
and settles within the unchanged existing 9-cell goal radius (actual
speed <4, grounded, released) after support returns. In both actual
negative/control arms the native body and fault checks pass.

## Provenance

DevRig, isolated headless Godot 4.7 stable official 5b4e0cb0f;
`RapierPhysicsServer2D` / Rapier2D v0.35.2. Retained matching DLL hashes:
Rapier `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`;
native `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`.
Prior raw Git blobs match connector exact base: policy
`3b1058c09d0d31e7cbd56c670824c79e728c5321`, session
`2d00924fb931519904ffaca1f91865d7b7b6984a`, rig
`c8fb54b11d2e4ac0d6e984d4585716c65b5c5a09`, cable catalog
`2f17beacec43e311f88c27b7c76fac1344d80a03`, actor catalog
`dd53179ea88bf9eb70c4001d4b45c35cec2f2982`.
Candidate direct native test 9/9, predecessor exact same test 6/9,
three meaningful behavior failures. Native production session
`--check-only` exit0 after explicit PackedVector2Array typing.
Initial fixture parser typo was corrected before either comparison.
No Vulkan or independent ordinary GUI qualification this wake.

```sh
godot --headless --path godot --fixed-fps 60 --script res://tests/test_cableworks_npc_winchbug_edge_native.gd
godot --headless --path godot --check-only --script res://scripts/physical_actor_session.gd
```

Private actual logs SHA256:
stock `856b7c2b2ba34a1604baae5a429c529228a8f55d46e92ce7a04b396ef1642833`;
candidate `19f04db93c99f25cd5cbfa44a6f52f663f251bdca3a29e6321de6f40468d1018`;
session `d53c18e4ac8861149a7e4f88d80760e79ec39e3fa23935ec0d77ef75f0b89198`.

Next: ordinary Workbench witness on a distinct live edge with the same
owner-generated sensor feed, and a mirrored/alternate-floor case when
meaningful. Keep draft. No changes to admitted Cableworks player controls.