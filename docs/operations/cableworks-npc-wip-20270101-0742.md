# Cableworks NPC WIP — 2027-01-01 07:42 UTC

Exact draft #1092 head `8f07bf82a4abea0de201b4ae7e0d259ef1a628ff`.
This increment adds an actual native, directly articulated game-rig witness
for the previously admitted unused-reserve falling Trihex rope policy.
No production source, player controls, Workbench lease, native solver,
mechanics, authored map, goal thresholds or runtime binaries changed.

## Focused real physics fixture

In a native Rapier space, configure the stock seven-body Trihex at
(100,100) exactly once. An overhead native static bar occupies x72..128,
y39..45, and the native lower floor is at y216. The first requested point
(100,55) is deliberately an elevated recovery point below the bar, not a
claimed supported destination. In the matched absent-bar arm the fixture
is identical except for removal of this single static bar. Both fall
under actual gravity, without velocity/pose writes, fake world support or
direct test forces. At three-tick cadence the actual production policy
receives the real rig observation, live anchor/landing probes and prior
ordinary command/reason; the resulting ordinary action is passed to
`rig.advance` every 1/60s. This is an isolated native gameplay plant
witness, not the full Shared Workbench session or a manual playthrough.

| Actual observation | Current bar | Current absent bar | Previous bar |
|---|---:|---:|---:|
| First qualifying fall tick | 3 | 3 | 3 |
| Initial fall velocity (cells/s) | 10.928 | 10.928 | 10.928 |
| First real attached line tick | 4 | none | none |
| First upward velocity below -2 cells/s | 5 | none with line | none with line |
| Longest attached line ticks | 114 | 0 | 0 |
| Total attached ticks (180 sampled) | 146 | 0 | 0 |
| Max centre y | 100.414 | 211.205 | 211.205 |
| Min attached centre y | 62.703 | n/a | n/a |
| Min finite thrust reserve | 3 | 2 | 2 |

Current first actual anchor (113.6918,45) lies on the authored native bar.
Native tension is observed positive and the first downward motion is
arrested/reversed; no finite thrust dose is spent during this high recovery.
Same actor RID throughout, no faults, no planted feet during elevated arm.
The bar and absent-bar predecessor trajectories are identical (both fell
to the floor, then used ordinary contact-dependent launch). The current
bar arm approaches the elevated point but is not observed resting on
it; the normal high-goal release can cause another descent and cast.

At the end of the bar arm, the current rig retains a real attached line.
Retarget to (84,205), over the ordinary lower floor, with unchanged actor
and ordinary inputs. Line releases within 12 ticks, subsequent native
contacts and ordinary finite launches correct overshoot, and the actor
settles near (86.4789,207.5353), 120 consecutive samples with >=2 feet,
distance <9 cells, speed <5 and no rope at the end of 420 ticks.
At the earlier 240-tick observation interval the actor had not settled;
the final fixture observes the actual longer recovery, not a shorter
claim or modified policy. Prior no-hook arm can also settle on the
lower floor, so no global movement-speed advantage is inferred.

## Exact evidence and limitations

Isolated DevRig, Godot 4.7 stable official 5b4e0cb0f, verified
`RapierPhysicsServer2D`, actual Rapier2D v0.35.2. Retained evaluator
Rapier DLL SHA256
`8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`
and CyberSand native DLL
`4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`
both match exact current Git LFS pointers. Exact current policy raw Git
blob `3b1058c09d0d31e7cbd56c670824c79e728c5321`; prior policy
`7f7c5e9bc0c58614352bb94c761b8fb70360d5f3` restored only for the matched
control. Rig, session, catalog, Trihex, rope and settings exact current
raw source blob identities matched the retained project; no full new
evaluator download. Current test 11/11 exit0; exact same final test
at prior policy 7/11 exit4, failing actual hook, sustained pull,
reserve/live-line lower retarget, and matched physical fall separation.
Absent anchor negative passes. Earlier scratch test had a malformed string
serialization, fixed and fully rerun. No new production changes, no
foreground, GUI, actual ordinary Shared Workbench ownership lease, manual
takeover or complete elevated route claim; these remain separate work.
Cloud exact source read succeeded but the two Linux LFS materializations
stalled, so used the retained isolated Windows native runtime instead.

Reproduce:
```sh
godot --headless --path godot --fixed-fps 60 --script res://tests/test_cableworks_npc_trihex_falling_native.gd
```
Native final log SHA256: 197f8a0e98482aca437d30689ad9c1ee9691b63f7978fec5ac0dbde32a878056. Prior control SHA256: 3795e54c25aeb3c57edf9a0b6fb57169af2482208468d6508edf4cc5aaba3e41. Test Git blob: 8da56f6a8e45246cd290ad90782328de00077678.
