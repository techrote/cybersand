---
title: Shared rubble wedge between two bodies (OBJECTSHARD-SHARED-WEDGE-001)
status: Current
document-kind: guide
scope: Explanation of the eight-segment shared rubble wedge exposed by the reciprocal support sidecar (circular support, arrested creep, erased gameplay impulses), the distinction between stable rest and deadlock, the opt-in shared-wedge candidate (excitation-preserving persistent arrest and resting-partner composition), measured effects and the HOLD recommendation
canonical-for: [objectshard-shared-wedge-001, shared-wedge, circular-support, excitation-preserving-arrest]
last-reviewed: 2026-12-18
related-documents: [objectshard-reciprocal-support-001.md, ../audits/objectshard-shared-wedge-2026-12-18/README.md]
---

# Shared rubble wedge between two bodies (OBJECTSHARD-SHARED-WEDGE-001)

**Research, opt-in, defaults unchanged.** Donor `fa5f84c54e383583e2367158f58a26efcf91bcda`
(branch `claude/objectshard-reciprocal-support`, kept). Evidence:
[dated record](../audits/objectshard-shared-wedge-2026-12-18/README.md).

## What the eight-segment cycle is

This is the short Fragmentation Tower wedge at eight segments, with Jam Arrest
and support reaction Deliver.

- **Pinned sandwich.** Compact slot 0 rests on a one-cell rubble layer that
  lies on full body 2. Body 2 is tilted about 0.75 rad and leans into the same
  layer from below. Each body's arrest proves the other as its support,
  through adjacent carriers (184,172) and (183,172) of that layer. The support
  is circular: neither proof reaches immovable matter.
- **Two arrests per substep.** Both bodies are arrested every substep, which
  makes 16 arrests per step at eight segments. All of their reactions end
  `support_arrested`, so no momentum is exchanged.
- **The compact is at true rest.** It submits gravity only, and its pose is
  identical from step 150 to 899.
- **Body 2 creeps.** It is zeroed every substep yet still turns, by 0.137 rad
  and 1.5 cells over 200 steps.
- **Origin.** The trajectory first differs from plain Arrest at step 84, the
  first delivered impact (compact into body 2 at 129 cells/s). The pair forms
  at step 97.

**Stable rest or deadlock.** A configuration is stable rest when it holds
still and answers a push. It is a deadlock when a push disappears.

| Case | Verdict |
| --- | --- |
| Plain Arrest/Bounce (one body on one rubble cell) | **Stable rest**: a kick frees it |
| Previous Deliver, eight-segment pair | **Deadlock**: a 30 cells/s gameplay kick on body 2 leaves the World hash identical to the unkicked run |

The cause of the deadlock is incumbent: a persistent arrest sets every
velocity to zero. A push into a pinned contact is therefore erased, including
its sliding and spinning parts.

## Candidate (`set_shared_wedge_mode(1)`, extension `object_shard_set_shared_wedge`)

Default `0`. The extension can set it between segments only.

1. **Excitation-preserving persistent arrest.** An *excited* resting arrest
   uses the ordinary inelastic normal stop (restitution 0, bounded friction)
   instead of full rest.
   - An arrest is excited when its submitted velocity differs from the
     velocity it was last given by more than 2 cells/s. Gravity cannot do that
     in one substep, so only kicks and contact pushes qualify.
   - The kept speed decays to 0.8× per consecutive arrest, and to zero below
     0.5 cells/s. Gravity alone never re-arms it, and kept motion never grows.
2. **Resting-partner composition (with Deliver).** A support that is at
   persistent rest in the same cohort receives the reaction inside its own
   arrest response, velocity only, instead of being reverted. This is the
   simultaneous response for the two bodies.
   - If the whole cohort's kinetic energy would rise, every composition is
     undone.
   - Poses, masks, claims and custody are untouched.

There is no new force and no added gravity. Work stays bounded (one memory row
per arrested owner). Quarantine and refusal are unchanged.

## Measured (Linux, Godot 4.7, Rapier2D 0.35.2, short Tower, 300 steps)

| Arrests (Arrest / Bounce) | 2 segments | 4 segments | 8 segments |
| --- | --- | --- | --- |
| Plain | 5 / 3 | 466 / 811 | 72 / 1629 |
| Previous Deliver | 5 / 3 | 656 / 27 | 3269 / 3273 |
| Candidate (Deliver + shared wedge) | 5 / 3 | **6 / 18** | 3118 / 1530 |

- **Parity.** Off is World-hash identical to the base and the donor in every
  case, including Jam Off (83/85/84). At two segments the candidate is
  identical to plain.
- **Four segments.** The gain is kept and grows. Arrest falls from 466 to 6
  arrests while bodies keep moving (body motion over steps 100–300 is 48.9
  cells against 45.3 for plain). Bounce falls from 811 to 18.
- **Eight-segment Arrest.** The pair becomes **stable rest**. The poses are
  identical from step 150, and a kick moves body 2 by 6.9 cells (Deliver: 0).
  It re-forms the 16-per-step cycle afterwards.
- **Eight-segment Bounce.** The scene ends like plain Bounce, at 8 arrests per
  step, and a kick moves body 2 by 4.4 cells.
- **Cost.** At eight segments, median step time is 26–28 ms, against 14.5 /
  22.2 ms plain and 24 ms Deliver. Resting on rubble still costs one arrest
  per resting body per substep.
- **Rubble Press** passes in every mode with identical hashes. The candidate is
  inert there.

## Recommendation: HOLD

Keep the candidate opt-in, behind Deliver. It does three things worth keeping:
it ends the erased-kick deadlock, keeps the four-segment win and settles the
eight-segment pair.

It should not become a default, because the eight-segment cost is clearly
worse than plain Jam. A small published velocity (about 0.08 cells/s) also
remains on a pinned pair without moving it.

The first hard blocker is architectural. Native rubble is not a Rapier
collider, so any body resting on rubble is held by one arrest every substep.
No velocity rule can remove that cost. Two routes could:

- rest admission (sleep) for a stably wedged owner in the session's response
  protocol;
- a backend proxy collider for a pinned rubble layer.

Both are integration work. Rubble carriage between two moving bodies needs
fractional overlap of a lattice cell, which the contact law forbids, so it
was not attempted.
