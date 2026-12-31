# Cableworks NPC WIP — 2026-12-31 04:42 UTC

Starting PR #1092 head: 53e96da8f06a6a25cb0f53494b10a16bd65873ef.
DevRig native Windows Godot 4.7 official, Rapier2D 0.35.2,
DLL SHA256 4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496.

Reviewed the prior intact Sidejet 7/7 and three failed post-pin alternatives.
For an independent earlier hazard window, used the normal native workbench
blast of 302 actual cells at turn 60 (rather than 90). Stock reaches the
settled ledge/debris but gets stuck: p=(107.19,194.36) at t850, stable goal
0. Actual detached CoherentMaterial_ was falling by t63. No simulated
hazard or synthetic body, no scene changes except the ordinary cut.

The new narrow Sidejet game-only caution observes actual nearby detached
shapes and falling speed, checks a compatible static support surface
behind the current position, releases the normal hook, backs onto that
surface, and waits if the original local obstruction persists. The aim
is to avoid pinning before contact, not assert that the route is passable.
The stage clears if the obstruction or supported retreat is no longer
observed; traversal then returns to the ordinary policy. No control
changes for other actor models.

Dedicated native witness: 8/8, actual damaged game at t280. Yield at
t64, position (112.002,222.4904); final (127.9926,220.1535), 184 wait ticks,
157 consecutive grounded slow ticks, same actor RID, same original goal,
no rehook after yield, manual retake passed. Exploratory long run t850
ended grounded at (128.27,220.15), no completion; prior stock got pinned.
Existing intact test 7/7, stable goal 488 consecutive ticks, final
(48.88749,226.2746), full jet reserve. Native-only (headless), not a
Vulkan visual or CUA result; foreground inventory could not be verified
safely. Prior Winchbug result 14/14 is historical and not retested here.

Remaining: actual clear-obstruction resumption and other shaped shelves,
not route repetition or post-pin recovery. The settled debris may still
block the goal indefinitely. No general route completion claim.
No Main, merge, release, or product status change.
