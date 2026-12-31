# Cableworks NPC WIP — 2026-12-31 15:42 UTC

Base #1092 `dbc4e553c7647ce33a22cb10a526da4302bdfd9d`, tree
`98b1c726fc14929c267e94da1fdcf47b72046c94`. Isolated DevRig Windows
headless source copy, verified policy/session/rig/authoring and changed
test/runner blobs against this exact source. Pinned official Godot 4.7
console SHA-256 `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`,
native world DLL `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`,
Rapier2D 0.35.2 DLL `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
Native `RapierPhysicsServer2D`; no GPU capture, foreground or Main-PC use.

## Winchbug: retain a real parked mixed-peer occupancy when there is no safe wait pocket

The existing local peer-yield path checks the real parked Hauler, then
tries a nearby static waiting pocket. But if that pocket overlaps the
parked actor, or its observed floor/clearance is inadequate, it returns
ordinary navigation. The requested goal can still be physically occupied.

Keep that occupancy distinct from an accepted alternate landing. On the
same bounded local decisions, if the eligible parked/previously observed
Hauler has no admissible wait pocket, use the ordinary grounded Winchbug
brake and released primary, report "winchbug holds before occupied goal",
retain the exact requested goal and re-observe every due tick. Valid
alternate pockets retain the original behavior. If the peer departs,
the local receipt is retired and normal navigation resumes. Active
competing mixed peers and existing same-model policy are not newly claimed.
No movement force or priority reservation, no authority over the peer's
motor, no changes to the player input or authored map. This is local
occupancy handling, not a universal multi-agent scheduler or avoidance proof.

## Matched ordinary Workbench positive and negative

Use the existing authored mixed Winchbug/Hauler fixture and require both
to settle normally. At t60 the same real bodies are near (129.99,222.92)
and (149.96,222.88). Grant only the Winchbug the offset goal (159,219).
The actual parked Hauler is within 13 cells of that goal and less than 16
from the nominal approach-side waiting pocket (139,219). The test measures
both constraints before granting the ordinary external-policy lease.
The parked Hauler receives its separate ordinary departure goal (228,270)
at t300; neither pose nor motor is scripted to the destination.

Stock **13/15**: zero blocked-wait ticks, min gap 15.6766 while parked, and
2.0493-cell parked-peer displacement. At t120 the Winchbug had driven to
(135.56,222.85) and pushed the uncommanded peer to (151.96,222.87), then
settled on a different alternate. The two strict parked hold/undisturbed
checks fail. Both later complete their individual goals.

Final candidate **15/15**, identical to the first positive trajectory:
240 consecutive grounded, detached, slow hold ticks, min gap 19.9322,
parked-peer displacement 0.0258 cells. The independent departure vacates
the offset objective at t354; original target is observed again t361.
At t1100 both are supported, slow and unhooked in their own 9-cell goal
radii (562 / 87 consecutive ticks), original body RIDs retained. Both
manual retakes clear the ordinary policy receipt.

The unchanged documented mixed-peer normal-pocket control passed **14/14**
on the final source: 240 wait ticks, min gap 19.88, peer shift 0.0258,
ordinary departure/arrival and manual control. Active competing mixed
arg control passed **15/15**: zero parked claims/waits, 334 actual peer
occlusion samples, zero peer hook ticks, ordinary non-peer support used
and separate settlements after reassignment. No claims about every layout
or collision-free active competition.

The native runner explicitly registers correct launch context for this
new case and the previous Pure Deck walk (which otherwise lacks its
required Pure Rope spawn flags). The Python runner parsed successfully
and both tuple entries were checked from its AST.

Reproduce the changed native case and two retained controls on the pinned
native engine, with separate application profiles:
```sh
godot --headless --path godot -s res://tests/test_cableworks_npc_peer_wait_blocked.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug --cable-npc-mixed-peer
godot --headless --path godot -s res://tests/test_cableworks_npc_mixed_peer.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug --cable-npc-mixed-peer
godot --headless --path godot -s res://tests/test_cableworks_npc_mixed_peer_active.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug --cable-npc-mixed-peer --mixed-active
```

Next: a genuine changed local support route or actual manual GUI
observation of the controller roster, not another replay of this parked
pair. Full CI, rendered Vulkan interaction and a new portable evaluator
remain outstanding. No release/merge.
