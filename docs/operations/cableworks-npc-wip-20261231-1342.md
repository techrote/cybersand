# Cableworks NPC WIP — 2026-12-31 13:42 UTC

Base draft #1092 `3a51838fac55aeb9b19c0fe775f8b1325f926c80`. Isolated
DevRig source copy from the previous retained evaluator; the Cableworks
policy/session and relevant stock authoring scripts were compared with
the exact draft, and the latest static-corridor parent change was applied
before the following tests. Windows CPU headless only: no display or
owner session used. Actual pinned Godot 4.7 stable console
SHA256 `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`,
World DLL `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`,
Rapier2D 0.35.2 DLL `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.

## Trihex: do not spend second staged dose into a changed corridor

The first burst uses the verified lower-hull and vertical-column checks.
On the original staged policy, the second lateral burst depends on the
unchanged endpoint floor and native body state, but does not re-observe
the intervening flight space. A new obstacle after the first launch can
leave the destination valid while the route is no longer open.

Share the existing second-dose eligibility predicate between session and
policy. Only on a due decision, sample the actual current centre and
upper-hull rays toward the independently measured destination through
the same native terrain collision space. A remaining forward distance
of 3–42 cells and vertical separation no more than 20 cells bound this
local staged transfer. A hit from static or dynamic terrain, or absent
observation, refuses the staged dose, marks the lane spent and returns
ordinary neutral movement. No change to motor force, reserve,
collision ownership, normal manual inputs, map or native DLL. This is a
two-ray local perception check, not complete swept-body pathfinding.
A fresh owner goal can choose a new stage; this is not an indefinite
suspension or a substitute destination.

## Matched native observations (not an executed flight)

`test_cableworks_npc_trihex_live_transfer.gd` configures the actual
Trihex rig and native Rapier collision bodies, with a retained static
floor, then adds and removes a static and a moving obstruction in the
transfer corridor. All four arms keep the same observed static landing.
The stock policy passed **10/15**, incorrectly authorizing the second
dose with the two real blockers and with absent live observation.
Candidate passed **15/15**: clear arms authorize normal lateral burst,
blocked arms retire the stage before the second dose. The clear-again arm
is a fresh matched decision snapshot, not an automatic rearm of a spent
stage. Existing source-level staged decision checks passed **11/11**,
including the retained old-W edge refusal.

## Actual Workbench movement, positive and newly blocked

The existing staged step test ran on ordinary native Workbench:
**14/14**, two finite doses, highest y188.79, reserve minimum1.0,
first supported arrival stable64 turns, then actual ordinary retarget
with391 stable turns at the endpoint. Final pose (95.55,192.04),
manual retake passes.

New `test_cableworks_npc_trihex_transfer_obstacle.gd`: same Workbench
native staged start, actual first burst; a test-only static body is
introduced **after** the first dose at turn26, position (86,195).
The actual collider and actor share the same Rapier space. At turn52 the
policy rejects the newly obstructed transfer while the landing remains
static at y202 and reserve is still2.0. No second staged dose spent.
The test removes the blocker and retargets through the ordinary
external-policy interface to (64,219), no pose writes; supported recovery
for170 consecutive ticks, final (70.70,222.41), same active body, human
retake clears receipt. **9/9**. First experimental test-only collider was
attached outside the actor's native physics space and was invisible to
the actual policy; excluded as a setup error, corrected to the rig's
parent. This is a physical injected obstruction witness, not a newly
authored production map or a human playthrough.

Reproduce with official pinned engine and isolated profile:
```sh
godot --headless --path godot --script res://tests/test_cableworks_npc_trihex_live_transfer.gd
godot --headless --path godot --script res://tests/test_cableworks_npc_trihex_stage_policy.gd
godot --headless --path godot --script res://tests/test_cableworks_npc_trihex_staged.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_trihex --trihex-stage-step
godot --headless --path godot --script res://tests/test_cableworks_npc_trihex_transfer_obstacle.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_trihex --trihex-stage-step
```

Next: a real authored obstacle insertion/removal with retained goal,
or a distinct Pure Rope approach affordance. No need to repeat this
exact witness unless changed. Actual Vulkan hands-on/GUI and full CI
remain unqualified; no merge/release.
