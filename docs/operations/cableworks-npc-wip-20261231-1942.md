# Cableworks NPC WIP — 2026-12-31 19:42 UTC

Exact draft #1092 base `fe49445caafeb064c283eb9260be42403e743a71`, tree
`946328a2c8409c92e7559192149e867415c2c867`. DevRig exact source archive,
Godot 4.7 stable official, Rapier2D 0.35.2. Native DLL SHA256
`4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`;
Rapier64 `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
Independently matched unchanged policy, rig, session and inherited three
test source blobs against exact remote head. No production policy, motor,
terrain-query, physics, map, player input or resource changes.

## Partial clearance is not a clear route

This new **native matched physical** witness extends the prior falling
shelf experiment, but differs importantly from rapid consecutive full
clearance versus untouched debris. Sidejet has the ordinary original
goal (48,219) and actual authored ride. The normal Workbench Breakable
cut at t60 removes 302 cells; the actor physically yields at t64. One
actual partial external material cut at t180 removes 114 cells, but
both arms must continue grounded detached waiting. The delayed-positive
arm has another ordinary edit at t300 (80 cells) and t310 (52 cells);
the partial-only arm receives no later material edits. No policy knows
the fixture timing, map coordinates or a simulated hazard flag.

- Native delayed-positive **12/12**, t900: wait after partial 113
  grounded slow detached samples; no premature resume. Observed
  clear-deck resume at t301 (128.009,220.1482), ordinary released travel
  to first different physical catch t391 (99.65402,222.8156), anchor
  (18,174.153), 28.35 cells horizontal released travel. Final
  (51.18077,226.2723), 236 consecutive stable detached goal ticks,
  full jet reserve. The t300 cut is sufficient to initiate the observed
  resume here; the additional t310 edit removed remaining stock while
  motion was underway. Do not claim both delayed edits were necessary.
- Native partial-only **9/9**, t650: same initial 302/114 removed cells
  and matching sampled motion through t300, 464 grounded slow detached
  wait samples after partial clearance. Zero resumed or recast steps,
  no false goal success, final (128.2032,220.1521).
- Both preserve the original actor RID, goal and active controller.
  Ordinary human retake clears the autonomous receipt, rejects a new
  external goal and accepts a normal manual action through the existing
  lease. No motor/pose write or privileged action.
- Both new tests use exact launch context in the normal CI sharding
  registry; existing unit suite: 127 tests, 0 failed, 1 skipped.

A separate actual native graphical repeat in a private Desktop with GTX
1650 SUPER OpenGL Compatibility (no owner's foreground or OS-input
bridge) passed **13/13** including one authentic 1440×900 viewport capture.
It reproduced the entire positive result exactly and the final artistically
authored machinery/actual actor/visible Jet 3.0/3 display was reviewed.
This was scripted ordinary game interaction, **not** human or CUA
manual-play proof. Shared GPU lease acquired and released.

Receipt digests (raw logs and framebuffer remain private):

| Evidence | SHA256 |
|---|---|
| Native delayed-positive log | dd128a7ecacebd19b4f2017dfae9fc1654c1fb8c58da82fd14a0c17a1cbaa263 |
| Native partial-only log | d9c500758901f08bba1c7355e6beb09089bbc105560c1d023fb7454e1e738d66 |
| Graphical positive log | d19430c567c54ea5d2901ed8fbe61d73c312d97ad0f67d3487c0b8ec56b51f05 |
| Graphical endpoint PNG | 182ac8e28dcb612742905275ce33cf01f15e721ad0dc677e41cab0e4374ec1d1 |

Reproduce (exact private native runtime, separate profiles):

```sh
Godot --headless --path godot -s res://tests/test_cableworks_npc_sidejet_delayed_clearance.gd -- --map=cableworks --ride=cw_sidejet
Godot --headless --path godot -s res://tests/test_cableworks_npc_sidejet_partial_only.gd -- --map=cableworks --ride=cw_sidejet --partial-only
python -m unittest discover -s tools/ci -p test_godot_regression_sharding.py
```

Optional rendered repeat: use a private graphical project/profile and an
external test script extending `res://tests/test_cableworks_npc_sidejet_delayed_clearance.gd`;
override `exercise()` to `await super.exercise()` then
`await capture("sidejet-delayed-endpoint")`; supply private
`CYBERSAND_CUMULATIVE_CAPTURE`, same map/ride flags, approved shared GPU
lease, no owner's foreground.

This qualifies the current Sidejet policy in a newly delayed live
clearance and partial-only negative, not a direct proof of the prior
48-reason-tick aged *local-deck* stall branch. The positive transiently
slows near x74 through t540 under the different ordinary
"walk / brake on goal deck" reason and later self-resumes; further
investigate that branch using a genuinely persistent physical blocker,
not fabricated policy input. No global success, speed superiority,
merge, release, or native DLL claim.

