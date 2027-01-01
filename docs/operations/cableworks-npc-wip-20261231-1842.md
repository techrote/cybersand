# Cableworks NPC WIP — 2026-12-31 18:42 UTC

Exact draft #1092 base `4f98683a6516b7dd4d18e4d7f03ca6e46b4be49c`, tree
`4d056e338822b21426a364f868ad9a893922dace`. Cloud CPU-only focused decision
fixture; Godot 4.8 stable official (6b1d9928d), isolated minimal project
and exact source policy blob. Native Rapier/Windows, renderer and physical
movement have **not** been qualified in this pass.

## Sidejet — distinguish a clear local walking attempt from progress

A legitimate local floor observation is not proof that a contact drive
is making progress. If the Sidejet has followed the local deck or
resumed from a cleared shelf but is physically stalled, the old policy
suppresses all fresh casts for up to 180 reason ticks.

Retain the established 180-tick ceiling, but after 48 ticks require
actual forward velocity over 3 cells/s to keep the walk/release reason.
A genuinely new aged short catch remains eligible for the previous
ordinary release; the same stalled continuation cannot qualify as a new
short catch. Resume ordinary observed-anchor planning when not moving
forward. No new forces, input bindings, reserve refill, pose edits,
perception or collision changes. The shelf avoidance stage retains
priority over normal replanning.

The matched CPU decision fixture uses both signed directions and checks
brief slow contact, aged stall, forward/reverse motion, post-shelf
stagnation, original stale/fresh line behavior, missing local floor,
occupied shelf priority and absent anchor. Exact stock **12/20**;
candidate **20/20**. No live collision or movement evidence; requalify
native Sidejet deck and falling-shelf journeys before admission. The
new no-argument test is automatically discovered by the existing
regression runner.

```sh
godot --headless --path godot -s res://tests/test_cableworks_npc_sidejet_progress.gd
```

A native fixture demonstrating an actual obstructed contact approach
and successful new catch is still required; do not describe the CPU
result as a proven physical traversal.
