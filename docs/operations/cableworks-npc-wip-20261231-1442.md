# Cableworks NPC WIP — 2026-12-31 14:42 UTC

Base draft #1092 `0c5cb71b77f44a0413c76f09f6d3e10d40c6b8e5`,
base tree `4228e1e7b1b35cf8e520a5063c35913f0e25d333`. Isolated Cloud
CPU game checkout, real pinned Godot 4.7 stable official SHA256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`,
retained world library SHA256
`132a5d154c14fccf8d9a7a8dab6a7d6d2bb860680dfa7262e37aacc854de7201`,
and retained Rapier2D 0.35.2 Linux library SHA256
`e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
Actual backend `RapierPhysicsServer2D`. Headless, no DevRig GPU, actual
Vulkan input session or owner profile. An early Workbench launch was
missing shaders and example resources in the sparse checkout; corrected
by adding the actual tracked directories before tests. No runtime files
or generated imports belong to the patch.

## Pure Rope: choose the live walking affordance before recasting

The original short local walking branch permits a verified goal corridor
of at most 32 cells. A distant supported goal instead falls straight
through to the generic rope planner, even if the ground motor already
has a useful static route. On the existing apprentice-hoist deck this
can cast into the maintenance throat and sit on the short line, rather
than progress to a distant goal.

For Pure Rope only, in an unhooked grounded pose more than 32 cells
horizontally from a still-observed goal and within 14 cells vertically,
use the existing bounded 12-cell local floor probe; require its static
footing samples and additionally one upper-torso clearance ray. The
policy then countersteers using the ordinary contact movement action
instead of casting. Recheck at each due decision. A gap, moving slab,
headroom obstruction, absent observation or loss of contact falls back
to the ordinary rope planner. It never changes the public requested goal,
nor authorizes a new motor, force or player action path. The explicit
ownership/retake mechanism is unchanged. The local corridor is sampled
and bounded, not a global path guarantee. Sidejet/Winchbug behavior and
existing near-goal/rope momentum rules are untouched.

## Matched actual collider observation

`test_cableworks_npc_pure_deck_policy.gd` instantiates the actual Pure
Rope rig in native Rapier geometry while holding the requested distant
static floor constant. It feeds the live terrain facts to matched
policy snapshots; these decision arms are not executed traversals.
Eight arms: intact deck, airborne, attached, blocked headroom, restored
headroom, open gap, moving equal-height bridge, static replacement.
Stock **31/37**: refused to use a viable local foot approach in all three
clear-ground arms. Candidate **37/37**: uses ordinary forward motion in
those arms; the other five retain ordinary casting/rope decisions. No
fake static replacement or changed goal. Measured floor is y111 throughout.

## Native ordinary Workbench traversal (same authored deck, matched goal)

`test_cableworks_npc_pure_deck_walk.gd` uses a normal launched Shared
Workbench with Pure Rope on the existing apprentice-hoist deck, waits
for actual ground contact, then sets goal (58,219) through the ordinary
external policy lease. No pose write or scripted input path to the goal.
Stock **5/7**: at turn540, 540 attached ticks, short hook around
(122,204.91), trapped near (120.90,211.05), no supported arrival.
Candidate **7/7**: 32 grounded/unhooked local deck decision ticks,
walked from (114.81,220.71) to (90.73,219.29), falls back to real rope at
next local discontinuity (24 attached ticks total), then approaches on
ordinary contact drive. Final (59.53,226.27), 371 consecutive slow,
unhooked, supported ticks within goal radius through t540. Same native
body and requested target remain valid; human retake clears the receipt
and refuses another external goal. This demonstrates a newly completed
route, not a speed benchmark or guarantee for all maps. Start positions
and normal settled-contact trigger are matched; startup frame/turn
timing can vary by run.

The retained Sidejet/Winchbug static corridor native regression passed
**43/43** on the restored candidate, including both dynamic and clear
controls.

Reproduce with the official pinned native engine in an isolated profile:
```sh
godot --headless --path godot --script res://tests/test_cableworks_npc_pure_deck_policy.gd
godot --headless --path godot --script res://tests/test_cableworks_npc_pure_deck_walk.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure
godot --headless --path godot --script res://tests/test_cableworks_npc_static_corridor.gd
```

Next: a distinct authored Workbench change while a grounded approach is
in progress, or another unqualified movement affordance. Do not replay
this exact fixture as a new milestone. Full CI, manual GUI and a new
portable evaluator remain unqualified. No merge/release.
