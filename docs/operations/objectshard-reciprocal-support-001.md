---
title: Reciprocal support reaction during compact rubble jams (OBJECTSHARD-RECIPROCAL-SUPPORT-001)
status: Current
document-kind: guide
scope: Opt-in sidecar that measures (shadow) or delivers (deliver) the reaction a proven movable support should receive when Jam response arrests an owner against it through confined rubble; oracle outcomes, safety rules, measured effects on the short Fragmentation Tower wedge and the Rubble Press, and the next hold
canonical-for: [objectshard-reciprocal-support-001, support-reaction-sidecar, reciprocal-support-reaction]
last-reviewed: 2026-12-17
related-documents: [m5-tower-continuation-006.md, ../audits/objectshard-reciprocal-support-2026-12-17/README.md]
---

# Reciprocal support reaction during compact rubble jams (OBJECTSHARD-RECIPROCAL-SUPPORT-001)

**Research, opt-in, defaults unchanged.** Base `887209e23763eaebf07825c9fc4a95027246d81e`
(`codex/m5-rubble-press-001`); wedge classification from `941c43a6504a9b7398ffa75686e236af6055af94` (not on this base). Evidence: [dated record](../audits/objectshard-reciprocal-support-2026-12-17/README.md).

## The gap

Jam response (Arrest restitution 0, Bounce 0.35) arrests an owner whose chain
of rubble is proven to end at a support: the owner is rewound and receives a
one-sided impulse along the contact normal. Nothing reaches the support. When
the support is another full body or a compact, the momentum the owner loses
(and, for a persistent arrest, its resting weight) disappears.

## The sidecar

`Coordinator::set_support_reaction_mode(mode)` (extension
`object_shard_set_support_reaction(mode)`, between segments only):
`0` off (default), `1` shadow, `2` deliver.
`object_shard_support_reaction_status(full)` reports the mode, totals and the
last 64 records.

The chain plan already proves support. The sidecar keeps the identity of each
proof (edge, Solid/Wall, full body, compact, shape owner, unavailable
destination), choosing the best-aligned one. For each arrest it records one
outcome:

| Outcome | Meaning |
| --- | --- |
| `immovable` | edge, Solid/Wall or an unavailable destination: keep the arrest |
| `ambiguous` | two different supports equally aligned |
| `stale` | support not live, quarantined, pending geometry, the owner itself or without mass |
| `support_arrested` | support already arrested in this cohort or at the previous call (wedged) |
| `separating` | no closing speed at the support point, or the owner is not approaching |
| `energy` | the two-body exchange would not lose kinetic energy |
| `capacity` | the bounded pending table is full |
| `shadow` / `delivered` | a movable support gets impulse `J` |

`J` is the frictionless two-body impulse along the arrest normal
(`(1+e)·u/(kA+kB)`, with the support's effective mass at the support cell). It
is capped by the owner's own one-sided arrest impulse, so the owner is never
pushed back harder than the incumbent arrest. A persistent (resting) arrest
uses `e = 0`; the owner still rests and its incident momentum, its weight in
practice, goes to the support.

Deliver mode:

- softens the owner's stop to `J`;
- queues the exact opposite impulse (linear and angular) for the support.

The support's response is published only with an accepted cohort, once per
call. If the support is itself arrested in the same cohort, the owner's
response reverts exactly to the incumbent arrest (`reverted`). It is never a
half exchange.

The support's response is velocity-only and uses the existing response
protocol (a full-body `before` frontier, or the compact observation). It adds
no new force and no gravity, does not bypass quarantine and does no
per-substep scan. The work is one proof per chain direction plus one table of
at most `bodies + compact slots` entries.

## Measured (Linux, Godot 4.7, Rapier2D 0.35.2)

Short Tower wedge (compact body 2 and native body 6 released in the same tick):

- **Sidecar off and shadow** are World-hash identical to the unmodified base at
  2/4/8 segments for Jam Off, Arrest and Bounce. Jam Off still holds at
  83/85/84.
- **Shadow confirms the gap.** Every Jam configuration has arrests against
  movable proven supports. The clearest case is Bounce at 4 segments: all 811
  arrests are body 2 resting on full body 10 through rubble, and its weight
  never reaches body 10. At 4 segments with Arrest, 464 of 466 arrests are
  against Solid (correctly `immovable`).
- **Deliver** continues 300 steps everywhere, with no new refusal. Effects are
  mixed:
  - 2 segments: identical to the incumbent (the reactions are paired and
    revert).
  - Bounce 4: arrests fall from 811 to 27 and the step median from about 12.8
    to about 9.7 ms. The jam clears.
  - Arrest 4: weight is carried to body 10 (646 deliveries). Arrests rise from
    466 to 656 at a similar cost.
  - 8 segments, both modes: the compact and body 2 drift into a **mutual
    arrest pair**. Each is the other's support, and both are rewound every
    substep. Arrests rise to about 3,270 (from 72 and 1,629), and the step
    median rises 20–50%.
- **Rubble Press** (`--wake`, `--wake --bounce`, `--compact`): passes in every
  mode with identical hashes. Its two arrests are against `immovable`
  supports.

## Recommendation and next hold

The missing reaction is real and the deliver path is exact and safe, but it
should stay opt-in. The first hard blocker for promoting it is the **mutual
arrest pair**: two owners wedged against each other through shared rubble.
Neither can take the other's reaction, and they never come to rest. Fixing it
needs a two-owner rigid cluster (treat the pair and the rubble between them
as one wedge and arrest or solve them together), not a larger impulse. Until
then deliver is worth testing in scenes where one body rests on another
(Bounce 4 is the positive witness). It should not replace Arrest or Bounce.
