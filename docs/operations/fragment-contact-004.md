---
title: Timber and Acid fragment falls through the floor (TIMBER-337 / FRAGMENT-CONTACT-004)
status: Current
document-kind: guide
scope: Why a one-cell Wood split child tunnelled through the intact Wall floor and held the Timber and Acid Workbench at interval 337, the activation correction, the refusal witness, controls and evidence
canonical-for: [fragment-contact-004, timber-337]
last-reviewed: 2026-12-15
related-documents: [../architecture/workbench-mechanical-material.md, ../audits/fragment-contact-004/README.md, owner-playthrough-refinement-001.md]
---

# Timber and Acid fragment contact (FRAGMENT-CONTACT-004)

**Draft/HOLD.** Base: #1025 head `a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726`
(tree `67d958b9c47ca6cece075af281172de5f9bdcb05`). The base has no difference from
the owner's evaluator `55f6c7661ceb6ae067ce319c4639cc7dbdf3bb0e` in `native/`,
`godot/native_extension/` or the mechanical scripts. The correction is GDScript
only. Native code, runtimes and saves are unchanged. Nothing is published or
relabelled. Evidence: [FRAGMENT-CONTACT-004 record](../audits/fragment-contact-004/README.md).

## What the owner saw

Route: cumulative Workbench > Structures / Mechanics > Timber and Acid > Load scene
(Structures off) > enable > Play. No editing; 512 square, 1 native worker,
4 segments. The session stops with
`native_commit_native_material_motion_refused` after 337 intervals (1,348
segments). Native correctly reports `NotResident`: body 15, a one-cell Wood
fragment split from body 8, has left the 512-by-512 admitted region through the
bottom of the canvas. Both Step and Play reproduce it exactly on Linux.

## Why it tunnels

Body 15 does not pass through the floor by moving too fast. It falls through it
because it never touches it.

1. At interval 290 the native split creates body 15 already resting on the
   intact Wall floor. Its rotation is −3.12 rad (upside down) and its cell spans
   y 463.03–464.03 on the floor top at y 464. Native marks it **sleeping**.
2. The material owner reserves every body frozen with collision layer/mask 0.
   Activation then makes it rigid, sets layer/mask 1 and, in the same
   transition, applies the native sleeping flag.
3. Its neighbours (bodies 8 and 13) wake it at interval 291. From then on its
   only contacts are those two bodies. It has **no contact pair with floor
   chunk 58** and falls at free-fall rate: v_y 2.6 → 20.7 px/s by interval 298,
   under 0.1 px per segment.
4. By interval 306 it is deep inside the floor. Rapier then finds the overlap
   and pushes it out of the **bottom** face (normal +y). It falls clear of the
   floor by 320 and leaves the bounds at interval 338, segment 2.

The fresh-drop isolation reproduces this outside the Workbench. A
material-like body (mass 1, CCD cast-shape, friction 0.78) is reserved frozen
with layer 0, then made rigid and sent to sleep in the same transition while
touching a static floor. Rotated by −3.12 rad, it fell through the floor in
3 of 20 shape/gap cases (1×1 at gap 0 and 2; 8×2 at gap 0). Activated awake,
or sent to sleep only after one rigid step, it rested in all 20.

### What was ruled out

| Suspect | Finding |
|---|---|
| Collider replacement / resource identity | Floor chunk 58 keeps the same node instance and revision 1 throughout. Body 15's single 1×1 `RectangleShape2D` sits at local (1.5, 1.5) with mass 1 and inertia 1/6. |
| Space, mode, layers | Readback passes: RIGID mode, the owner space, layer/mask 1, no exceptions, CCD cast-shape. |
| Seams / occupancy | Floor 58 is one 64×8 rectangle; the body sits at x 136.45–137.45, well inside it. |
| Discrete vs continuous sweeps | Not implicated: under 0.1 px per segment when it enters the floor, so no sweep is needed. No contact pair exists at all. |
| Transforms | Pose and shape offsets agree with the native carrier. Re-setting the transform does not help (control below). |
| Contact persistence | The siblings keep their floor contacts throughout; only the body that was activated asleep has none. |

## Correction

`object_shard_owned_session.gd::_activate_material_body` always activates a
body **awake**. Rapier alone decides when it later sleeps, using its unchanged
sleep policy. The owner applies no delayed sleep request, speed threshold,
angular threshold or post-solver sleep command. This preserves contact discovery
while leaving subsequent motion, contact wake-up and natural quiescence to the
selected solver.

Activation reads back the awake state along with the existing mode, space,
layers and velocities. Completed solver state is then captured, published and
submitted to native without any intervening sleep mutation.
`material_diagnostics()` reports `awake_activations` and
`sleep_requests_awakened`; the latter counts native sleeping proposals that took
this awake activation path. These are diagnostic counts, not sleep controls.

**Superseded initial proposal.** The original #1032 candidate deferred the
native request by one segment and forced sleep below
`gravity * segment_delta * 1.5 + 0.01` and angular speed `0.05`. Review found that
this mutated the body after its completed observation/native payload was built,
so the real sleeping state could differ from both receipts. Low speed also did
not establish an absence of contact or sustained force. That heuristic and its
`deferred_sleep_applied`/`deferred_sleep_released` counters are removed. The old
Linux results below remain historical evidence for that earlier candidate;
they do not qualify this corrective source.

### Refusal witness

On `NotResident`, native returns before composing its motion diagnostic, so the
owner's receipt previously said nothing about which body left. A refused commit
now attaches `owner_witness` to `last_native_receipt`. It lists each body whose
attempted footprint leaves the admitted bounds, with its id, cell count,
attempted pose, velocity and footprint. The witness is diagnostic only. It is
absent when no body left the bounds, as in the separate `translation_limit` and
Tower refusals. Populating the native-side diagnostic is a separate native
change and was not attempted here.

## Initial proposal off/on comparison (historical)

| Route (600 intervals, Step and Play) | Base | Candidate |
|---|---|---|
| 1 worker, 4 segments (owner settings) | holds at 337, NotResident | 600 clean; 1,200 clean in the regression test |
| 4 workers, 4 segments | holds at 337 | 600 clean |
| 1 worker, 2 or 8 segments | 600 clean (the split lands at a different moment) | 600 clean |
| 1 worker, 1 segment | holds at 164, `translation_limit` | same, unchanged |

The 1-segment hold is a separate, pre-existing native per-segment travel limit:
body 10 reaches about 240 px/s, about 4 px per single segment. Native fills its
diagnostic correctly. It is not tunnelling.

**How it looks.** Body 15 now lands and stays where the split put it. It joins
the native floor cells at interval 297 instead of dropping out of the world. A split child marked sleeping by native is activated awake and subsequently follows the selected solver's contact and sleep decisions. This description concerns the earlier observation, not new-source acceptance.

**Cost.** Process CPU to interval 330 is unchanged: base 6.68 / 6.67 / 6.65 s,
candidate 6.64 / 6.71 / 6.67 s. The initial proposal scanned at most the 16 material records per segment; the natural-sleep correction removes that scan. Interval wall time is paced at 60 Hz (about 16.2 ms on both)
and is not a cost measure.

**Unassisted reference.** The correction has no switch. The original activation
order remains reproducible from the base commit; the earlier raw shape/drop
matrix is retained in the #1032 evidence record. The current activation fixture
calls the production owner and native transactions, checks every completed
segment and requires natural quiescence rather than copying an activation
sequence or manually putting test bodies to sleep.

### Controls that did not fix it

The fresh-drop matrix applied each control to the legacy same-transition sleep.
All failed to remove the hazard:

- removing the body from the space and adding it back (`body_set_space` off/on): 3/20 still fell;
- re-setting the transform: 3/20 still fell;
- requesting sleep through the server state instead of the node: 3/20 still fell.

Sleeping while still frozen and then unfreezing passes, but only because
unfreezing wakes the body (0/20 asleep after one step). It is the same as
activating awake, so it was not adopted as a separate mechanism.

## Tower continuation

The owner playthrough Tower case holds at native tick 85 on both base and
candidate, identically. That is a valid native `Quarantined` refusal with
predicate `contact_chain_destination_unavailable` at stage `protected_motion_claim`,
for an airborne body at y≈162. No body leaves the bounds or enters terrain. It
is **not** the TIMBER-337 mechanism and remains open (M5-03).

## Regression coverage

- `godot/tests/test_timber_acid_fragment_contact.gd`: the owner's ordinary
  route, Step by default or `--timber-mode=play`. It runs 480 intervals by
  default (`--timber-intervals=N`, minimum 400) and checks:
  - no fault;
  - no material rectangle centre more than 0.75 px inside intact terrain, every interval;
  - every actual rectangle footprint inside the admitted bounds, every interval;
  - Wood count never above its start;
  - a real native sleeping split proposal was activated awake;
  - actual and published sleeping state agree after every interval, and native sleep agrees at the same completed solver frontier;
  - every remaining body asleep at the end;
  - the refusal witness.

  On the base it fails with the owner's reason and detects body 15 embedded
  from interval 298, 40 intervals before the hold.
- `godot/tests/test_material_activation_sleep_contact.gd`: the activation
  path through an actual native World and production material owner, using 1×1
  and 3×3 Wood with one and four workers. A naturally sleeping parent is cut
  through native witnessed edits to create an actual sleeping split child. Every
  completed segment compares the actual sleep state with both the native pose
  and immutable published observation; all bodies must settle naturally and
  ownership leases must retire. No copied activation implementation or manual
  test sleep command substitutes for that path.

## Integration handback

- Stack on `codex/admit-refinement` (#1025). The change is two GDScript files
  plus two tests. The natural-sleep corrective checkpoint starts at integrated
  `eead161fd37b1aae8be48ba708b9210a84eb3fb5` with a local GDScript/test delta. Run both new tests and the broad mechanical/ObjectShard/M5
  suites. In the local comparison, 117 runs had identical exit status and ok
  flags on base and candidate, and 48 original-exact cases produced identical
  results.
- Hosted Native/GDExtension/Windows gates, runtime publication and owner
  replay on the Windows evaluator remain outstanding. Linux evidence only.

## Natural-sleep corrective qualification — 15 December 2026

This source removes post-observation mutation and delegates quiescence to the
selected solver. The integration worktree, source index and production runtime
bytes are unchanged by the local tests. Matched Linux source archives and test
results are recorded under
`CyberSand-Assessments/Consolidation-001/fragment-004-natural-sleep`; completion
and any limitations are recorded after the isolated runs. Windows and resulting
source application qualification remain independently required.

### Completed solver state and roster updates

A native chemistry/split boundary can legitimately propose a sleeping body
while the adapter has just awakened its replacement collider. The existing
`_install_material_geometry` already wakes changed geometry; new activation now
follows the same explicit awake rule. Population reconciliation publishes the
new roster without `native_tick_completed=true`. That is a new activation or
geometry frontier, not a completed solver pose. The Timber control compares
actual and immutable published state in both scopes, and compares native sleep
only at the same completed native frontier. The focused activation control
compares all three after **every prepared and advanced segment**, before native
chemistry and population changes, so an intervening sleep mutation cannot be
hidden by later segments.

A paused ordinary native ERASE on the newly awakened split child is also
exercised before its first segment. It accepts the exact current material/pose
witness, removes exactly one owned Wood cell, consumes no solver or native
time, acknowledges replacement geometry and then continues to natural rest.
The separate exact sleeping comparisons in compact reciprocal-contact preflight
and native velocity-only contact-response acknowledgement remain unchanged;
they concern post-solver responses rather than paused user edits. Any refused
contact response retains its existing custody and partial-time outcome.

### Corrective Linux outcome

The isolated receiving baseline is `eead161fd37b1aae8be48ba708b9210a84eb3fb5`.
Pinned Linux native SHA256 is
`61ecbc46845e439a0feb4f62ed257810a926c7d8b3e6b711c06975ad8cb721cf`,
Rapier is `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`,
and official Godot4.7 is
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
Both source copies use the same verified bytes; only the candidate owner and
the identical focused tests are overlaid in separate disposable WSL projects.
No production checkout, index or native binary is changed by execution.

- Real activation, native sleeping-parent split, paused child edit, per-segment
  custody and natural quiescence: **26,784 checks pass**. The matched earlier
  heuristic owner fails the same completed-state comparison with a clean
  failure receipt, proving that the control exercises the unsafe applied path.
- Timber Step: **4,816 checks pass**, 1,200 intervals / 4,800 segments.
- Timber Play: **3,617 checks pass**, 1,200 intervals / 4,800 segments.
- Each Timber run compares 5,319 completed-native body frontiers and 136 roster
  frontiers, records zero sleep mismatches, and ends with no awake bodies.
  Fifteen actual awake activations include one native sleeping proposal.
- All final processes report zero script/parse/load errors. Earlier intermediate
  test defects and failed comparisons are retained separately in the assessment;
  they are not qualified passes.

These are Linux headless controls with private data/config/cache and sequential
`nice -n 10` processes, bounded at 180 seconds for import and 600 seconds per
test. They establish no rendered/Windows or owner acceptance claim.

### Integrated Windows verification on 15 December 2026

The isolated Windows project used the Godot sources of `ac6ac03f56427b184274b42d641eebfa87e6be9b`
for these controls (final activation fixture copied as `latest_activation.gd`).
Godot 4.7 stable headless, Rapier 0.35.2, one worker and four segments for Timber.
SHA-256 values for the console launcher, engine, Rapier and native extension follow in order.

```text
d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c
b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8
8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22
b6d87525ccdfdb62d6314c3b76607480747fac2cc82e0176130557551a0b30cc
```

After an isolated import, run Godot with `--headless --path godot --script`
and each resource below. No per-test timeout was set for these local runs.
Require successful exit and no script errors in addition to the result marker.

- `res://tests/test_material_activation_sleep_contact.gd` passed 26,784 checks including a paused child edit.
- `res://tests/test_timber_acid_fragment_contact.gd -- --timber-mode=step --timber-intervals=1200`
  passed 4,816 checks. Replacing `step` with `play` passed 3,617.
  Both completed 4,800 segments with 5,319 completed and 136 roster samples,
  zero sleep mismatches, no floor penetrations, no bodies awake at the end
  and a peak Wood count equal to the starting 1,526.
- The earlier fixture incorrectly read a consumed scratch array and reported
  success despite a script error. A subsequent comparison at interval 290
  found native sleep proposals for bodies 8 and 15 while both Rapier and the
  fresh roster reported awake. The corrected fixture checks roster and
  completed solver observations separately as described above.

These checks cover headless behaviour. The Tower continuation and single-segment
refusal remain separate issues.
