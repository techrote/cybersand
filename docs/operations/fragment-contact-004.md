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

`object_shard_owned_session.gd::_activate_material_body` now always activates a
body **awake**. A native sleeping request is remembered and honoured after the
first completed segment (`_apply_deferred_material_sleep`, from the segment
payload).

- If that rigid step left the body at rest, it is put to sleep.
- If the step moved it by more than one step of gravity, something touched it.
  The request is then dropped and the physics engine's own sleep decides.

This is the general rule: no material body goes to sleep before it has
completed one rigid step in the space. Readback guards, consumed time,
residency, custody and the frozen reservation are unchanged. There are no
teleports, deletions, clamps or fixture checks.

`material_diagnostics()` now reports `deferred_sleep_applied` and
`deferred_sleep_released`. In the Timber and Acid route the single sleeping
activation (body 15) was released, because its neighbours were already moving it.

### Refusal witness

On `NotResident`, native returns before composing its motion diagnostic, so the
owner's receipt previously said nothing about which body left. A refused commit
now attaches `owner_witness` to `last_native_receipt`. It lists each body whose
attempted footprint leaves the admitted bounds, with its id, cell count,
attempted pose, velocity and footprint. The witness is diagnostic only. It is
absent when no body left the bounds, as in the separate `translation_limit` and
Tower refusals. Populating the native-side diagnostic is a separate native
change and was not attempted here.

## Off/on comparison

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
the native floor cells at interval 297 instead of dropping out of the world. A
split child that native marked sleeping may now take one segment (about 4 ms of
game time) to settle, or a little longer if a neighbour is still moving it.

**Cost.** Process CPU to interval 330 is unchanged: base 6.68 / 6.67 / 6.65 s,
candidate 6.64 / 6.71 / 6.67 s. The new per-segment scan touches at most the 16
material records. Interval wall time is paced at 60 Hz (about 16.2 ms on both)
and is not a cost measure.

**Unassisted reference.** The correction has no switch. The old activation
order is a hard-fault bug with no gameplay value. It remains reproducible from
the base commit and is pinned by `test_material_activation_sleep_contact.gd`,
which reports the legacy hazard on the selected backend without asserting it.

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
  - every body inside the admitted bounds, every interval;
  - Wood count never above its start;
  - every deferred sleep request resolved;
  - every remaining body asleep at the end;
  - the refusal witness.

  On the base it fails with the owner's reason and detects body 15 embedded
  from interval 298, 40 intervals before the hold.
- `godot/tests/test_material_activation_sleep_contact.gd`: the activation
  sequence on the selected physics server, for 1×1, 3×3, 8×2 and 2×5 bodies, gaps
  0 and 2, upright and at −3.12 rad. Every corrected case must rest with a terrain
  contact.

## Integration handback

- Stack on `codex/admit-refinement` (#1025). The change is two GDScript files
  plus two tests. Run both new tests and the broad mechanical/ObjectShard/M5
  suites. In the local comparison, 117 runs had identical exit status and ok
  flags on base and candidate, and 48 original-exact cases produced identical
  results.
- Hosted Native/GDExtension/Windows gates, runtime publication and owner
  replay on the Windows evaluator remain outstanding. Linux evidence only.
