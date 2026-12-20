---
title: ObjectShard P1 contact trials
status: Current
document-kind: guide
scope: Experimental full-body carriage, reciprocal contacts and withdrawal in the P1 evaluator
canonical-for: [objectshard-p1-contact-trials]
last-reviewed: 2026-12-19
related-documents: [objectshard-sleep-load-001.md]
---

# ObjectShard P1 contact trials

These are opt-in trials. The Workbench defaults stay unchanged. Each launcher
starts Godot in an isolated profile. One World tick represents 1/60 s and
contains eight mechanical segments. The player waits for your command after
setup. Choose **Play** or **Next interval**. The default ¼ speed makes the
short test easier to follow. **Restart** repeats a finished run. Close each
trial before launching the next. Use the controls in the trial strip. The
ordinary Workshop shortcuts are disabled while a test owns the session.

| In the Windows evaluator | What to watch |
| --- | --- |
| 01 Stable lift and 02 Lift reference | A loose 4×3 load on a wooden tray above an eight-grain bed. Compare the angle after the same long wait before applying lift. |
| 03 Offset J3 | The original cut leaves a rigid fragment on the left. Watch for tipping even as both body origins rise. |
| 04 Straight original and 05 Straight clear | The same support removal and downward drive. Watch the middle of the brick row and the first clear step. |
| Play Tilt and Recenter | Select the receiver, then arm, withdraw and tilt, recenter, and release the cargo. The temporary hold is an applied force. |
| 07 Blocked exit | Obstruct the left exit. The last packing step must refuse on both sides. |
| 08 Narrow payload and 09 Narrow reference | A centred incoming weight on the lifting tray. |
| 10 Edge impact | An overload that can overturn the tray and lose the uninterrupted grain path. |
| Open Workbench | Normal application controls. No trial switches. |

**Rerun P1.cmd** requires Python 3. It verifies the package manifest before
starting probes sequentially with a 160 s timeout per launch. Find the
dated proof directory and play sessions under **CyberSand-P1-Runs** in the
Windows profile. Use `python -B P1/check_tilt.py path/to/session.json` for
a completed guided session. A time in the interactive strip includes trace
collection. Inspect untraced owner costs separately.

## What the switches own

Native World retains all material and custody. Godot owns commands, visible
presentation and the read-only observation of installed Rapier poses. The
test apparatus lives in `godot/tests` and the checks in `tools/objectshard_p1`.
The movement laws are in `native/src/object_shard_coordinator.cpp`. All flags
are process-local, default off, and used here with explicit full-body coupling.
No compact delivery, split recovery, new sleep default or change to the T3
transit experiment is implied.

- `CYBERSAND_P1_TRIAL_STATIC_WALL_TANGENT=1` enables the separate Kick2
  correction only for a witnessed single-cell static Wall tangent. Start
  from the P1 prerequisites. Bare main lacks the support and ownership APIs.
- `CYBERSAND_P1_COLUMN=1` permits a moment only through a unique witnessed
  grain on a common vertical line through both submitted faces. The paired
  impulse includes rotational inertia at the installed centres. An ambiguous
  or separated pair has no angular credit. The rocking lower plate may pivot
  with one-third normal restitution, subject to the original occupancy
  recheck. Translation alone remains plastic.
- `CYBERSAND_P1_SEAT=1` treats a simultaneous centred landing on 4–16
  contiguous carriers as a flat pressure patch. The usual planner must
  first admit every move. One full-body vertical arrival, a nonrotating
  rectangular face, identical contact fractions, one hard material and
  bounded incoming speed spread are required. For body mass M, N unit grains,
  downward body speed v and minimum incoming grain speed u, the common
  increment is ceil(64 (v − u) / (1 + N/M)) / 64. Opposite lever arms
  cancel. The body receives the opposite total impulse, keeping its
  incoming spin. Reject the substitution if any carrier would still be
  closing, speed bounds fail or the backend energy check refuses. All
  other landings keep the original result.
- `CYBERSAND_P1_DILATE=1` is a deliberately approximate unloading rule.
  An arrested, nearly horizontal tray must be over a wider or equal plate
  moving away. One even row of 4–12 hard grains must span the centred tray.
  Each additional eighth-cell opening permits at most one bilateral packing
  step. Each half shifts out one cell. The final step needs two free cells
  per end to clear the corners. Both exits, intermediate cells, live claims,
  geometry, foreign occupancy, and existing plan capacity must all admit
  the move before the tail-first World commit. It declines competing
  chains, transit, more than eight owners or more than 128 claims.

Dilation keeps each chip's height, subcell phase and velocity. This changes
where its momentum is carried. It is neither a conservative model of
lateral flight nor a torque delivered to a plate. The test joins the
pre-move snapshot from the same solver segment because gravity can update
velocities between World ticks. A placement preflight, a wake, or a
rewound pose never earns displacement or launch credit.

## Qualification boundary

The previous review tip dfa82f19f48b and package cf067d638753 shared native
implementation 5e4b151d7c8b. The original straight W3 and W4 failures remain
required negative controls. The standalone corrected prerequisite
d9958a88d05d and Kick2 b96c1b5e6da8 are independently reviewable on main
08891b388a6d. The original prerequisite introduced a Linux GLIBC 2.35
import. The bounded length calculation removes it. Use the corrected
producer and verify the 2.34 bundle floor.

Windows and Linux native producer [50553119523](https://github.com/techrote/cybersand/actions/runs/50553119523)
targets f5f4c519f793684a79935fece99f1db3359703de. The Windows trial uses
Godot 4.7, Rapier2D and the extension with SHA-256
`da9ebcc6c89403a07cdf45cfb893c13473ec6658af5b84ba35afbe29809e5e14`.
The observer and score changes at c56cb526d1db leave the producer inputs
unchanged. Check the specific package pin for the runnable tree.

The original J3 score uses accepted body origins. It retains 17 grain
identities but has a real offset impact at step 209 and about 57° of tip.
At the centred landing, the former sequential impulses at step 109 gave
the tray 0.09291 rad/s of angular speed. Equal increments of 23.828125
remove that bias. For the longer settled trial the peak tray angle fell
from 8.53° to 0.68°. The extended score requires both tray and load to
remain within 2°, both bodies to rise by at least one cell, and the rise
difference to stay within 1.5 cells with no bypass.

On the original downward pull, the first cargo arrest occurs at step 185.
The old row stayed in the corridor even as the plate fell 9.41 cells and
cargo fell 2.57. Dilation opened the path at step 206. The unchanged W3/W4
score also requires no further paired load and continued acceleration.
A narrower row or obstructed exit can still hold the path closed. The
guided tilt route has a separate hold, recenter and release score. None
of these fixtures establishes a general granular load coefficient,
arbitrary-stack stability or whole-game performance.

### Receipts and remaining limits

On Windows, the 97-case matrix at application selection
366ce5d89ba593afba73eac1ecdbf823f1299b66 retained the signed sleeper,
both off paths, seven opt-out refusals, slide, 17-grain J3 and mirrored
contact checks. The first scoring pass stopped when the torque reader
found a settings list among the arm JSON files. Keeping that list in
`enabled.flags` allowed the frozen reader to score the same records.
The [selected application workflow](https://github.com/techrote/cybersand/actions/runs/50554316599)
binds this tree to the two native producers. The Linux library SHA-256 is
`7c168b4a4f133dc0e494fc2cdf58c22e7d8ce1735388f5ae85766bab5d6c4459`.

All eleven centred cases met the level and custody criteria. Independent
offset tray arms ended at +15.45° and −14.13°. Extreme edge impacts
overturned the tray by more than 100° and lost the continuous grain
corridor. In the straight trial, descent was 2.942 cells with 22 cargo
rewinds, versus 2.570 and 30 originally. The pair counter stayed at 52.
With the left stop the fourth split refused and three cells remained
in the path at the end. Guided Tilt and Recenter cleared for 668 rows,
with 48.30 cells of descent after the operator released the held cargo.

The Windows 11 60 Hz timing sample used one worker, three rotating runs
per arm, six fixtures, separately paced and unpaced, in headless Godot.
A total of 3,888 intervals completed. Stock and opt-out agreed at both
endpoints. The paced trial recorded 20 of 648 steps over 16.67 ms and
48 late completions. Settled tray median and p95 were 9.39 and 18.02 ms,
straight 7.11 and 10.71 ms, and offset J3 11.13 and 15.28 ms. These
measure the owner call and exclude rendering, setup and support removal.
Trajectories differ with coupling. This does not establish consistent
60 Hz frame pacing or a speedup.
