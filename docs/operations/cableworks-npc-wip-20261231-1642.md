# Cableworks NPC WIP — 2026-12-31 16:42 UTC

Exact #1092 base `39909d2481901a0d1596df86799f5f5157519bef`, tree
`be8ea9c340168abb80d339072ba9d0d45d83b7ea`. Isolated DevRig native headless
Windows build; the touched stock files, rig, harness and runner blobs were
matched against the exact base. Godot 4.7 official console SHA256
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`,
native world DLL `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`,
Rapier2D 0.35.2 DLL `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`;
actual RapierPhysicsServer2D. No GPU/render or foreground input.

## Pure Rope — high short catch recovery and progress-aware ground approach

A real overhead hanger can leave a short-tethered Pure Rope reporting
contact high above the requested deck. It keeps reeling despite a usable
lower static floor. The nearby foot-route check is wrongly inapplicable
while caught high up. On a slow, aged short fixed line, with the live
destination lower and farther horizontally in a bounded envelope, observe
an adjacent outward descent corridor toward a static floor at the same
height as the requested support. Require clear native center and outward
shoulder rays and local static landing samples. Use ordinary release and
contact drive toward that transient waypoint; never make it the public
goal. Revalidate the drop column and deck every due decision; refuse a
moving hook, alternate/missing landing or blocked column, and retire the
one-per-goal stage on landing, invalidation or bounded time. No new motor,
actor relocation, force override, scripted route or change to human input.

Initial candidate did release to the floor, but then the accepted local
walking decision stalled against a small physical step at x97.6. Rather
than preserving a convincing-looking stuck state, yield to the existing
rope planner when an aged Pure Rope foot approach has genuinely low speed.
The subsequent ordinary recast picks a different live support. This is a
small local heuristic, not global route planning or a guarantee against
every obstruction or moving collider.

## Actual matched native fixture

The new ordinary Workbench test launches the authored apprentice-hoist
deck, waits for real physics grounding, and inserts a temporary static
headroom obstruction that makes the initial foot decision unavailable.
The normal external-policy NPC chooses a real rope. At the same measured
short line on both runs (body 127.1441, 199.4507; actual anchor
122,191.3321 and payout 9.95397), replace the test-only obstruction with a
real temporary collider intersecting the outward drop rays. Independent
native test rays observe 48 consecutive blocked turns; original goal
(58,219) and actor RID remain unchanged. Remove that collider at turn
48, not an actor or a route edit. All NPC movement executes the normal
action lease and physical motor. The fixture does not issue movement
commands or write actor pose.

* Stock **9/12**: zero recovery and zero supported arrival after 540
  turns; continued 6-cell tether at final (126.2469,195.6177).
* Candidate **12/12**, deterministic repeated trajectory with final
  independent fixture: 48 blocked turns with no staged release before
  removal, 45 release-reason ticks, 123 actual grounded/unhooked recovery
  walking ticks. After landing, normal walking stalls against the small
  step; the fallback chooses real anchor (72.0465,207) and later releases.
  Final (60.3687,226.2739) within the original 9-cell goal radius for
  212 consecutive slow supported unhooked ticks. Manual retake clears the
  NPC receipt and refuses another external goal.
* Retained existing native Pure Deck traversal passed **7/7** (183 foot
  approach ticks; 18 attached ticks; 249 supported arrival ticks).
* Retained local collider decision control **37/37**, including airborne,
  attached, blocked headroom, gap, moving bridge, static replacement.

Pinned native headless launch (separate disposable application profiles;
no user foreground):

```sh
godot --headless --path godot -s res://tests/test_cableworks_npc_pure_catch_release.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure
godot --headless --path godot -s res://tests/test_cableworks_npc_pure_deck_walk.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure
godot --headless --path godot -s res://tests/test_cableworks_npc_pure_deck_policy.gd
```

The new case is registered with the required native runner flags.
Next: a distinct rig affordance or real manual GUI observation when
available; no repeated play of this fixture. Full CI, rendered Vulkan
interaction and a new portable evaluator remain unqualified.
