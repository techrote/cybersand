---
title: Dense contact after a compact release (OBJECTSHARD-COMPACT-DENSE-CONTACT-001)
status: Current
document-kind: guide
scope: Classification of the short Fragmentation Tower hold (compact then native release), the ordering-only reservation replan and the proven-wedge arrest research switches (both default off), their measured effects and the narrowed recommendation
canonical-for: [objectshard-compact-dense-contact-001, proven-wedge-arrest, contact-reservation-replans]
last-reviewed: 2026-12-17
related-documents: [m5-tower-continuation-006.md, objectshard-split-rounding-001.md, ../audits/objectshard-compact-dense-contact-2026-12-17/README.md]
---

# Dense contact after a compact release (OBJECTSHARD-COMPACT-DENSE-CONTACT-001)

**Research, defaults unchanged.** Base `0cd381b893185950738a5f3203ff254937f9b33e`.
Evidence: [dated record](../audits/objectshard-compact-dense-contact-2026-12-17/README.md).

## What holds

Fragmentation Tower, Jam Off: cut body 2 and release it as a compact, cut body
6 and release it as moving native rubble in the same tick. The compact falls
at about 146 cells/s into the fresh rubble and the interval refuses with
`contact_chain_destination_unavailable` at tick 83 / 85 / 84 (2 / 4 / 8
segments).

Two layers:

1. An **ordering artefact**: one admissible chain direction is closed only by a
   cell reserved by an earlier chain planned in the same interval. The
   coordinator already has a bounded fix (replan the cohort with the blocked
   contact first, at most two replans, unchanged admissibility), but only with
   Jam response on.
2. Underneath it, **real confinement**: after the replan every admissible
   direction ends at another body (proven support). The rubble is wedged
   between the compact and a body. Releasing the native rubble one or more
   intervals later never jams.

## Switches (both default off)

- `Coordinator::set_contact_reservation_replans(true)` lets the bounded
  reservation replan run without Jam response. Where no reservation conflict
  occurs it is World-hash identical to the base; here it turns the refusal
  into a proven wedge at tick 85 for all segment counts. It moves the strict
  Tower reference hold at 8 segments from 84 to 85, so it stays off.
- `Coordinator::set_proven_wedge_arrest(true)` applies the incumbent inelastic
  arrest only to proven wedges, without Jam response's other relaxations. The
  extension and session record the rewind frontier for it. On this route it
  lasts two or three more intervals before a lane tie or grazing-sweep budget
  hold that only full Jam response handles. Its arrest gives the supporting
  body no reciprocal impulse.

Status reports both flags (`object_shard_status`: `contact_reservation_replans`,
`proven_wedge_arrest`). There is no Workbench control.

## Recommendation

Do not ship either switch as a default fix for this route. Jam response
(Arrest or Bounce) already completes it with a settled scene at a 20–30% step
cost. A credible default response for simultaneous-release wedges needs a
reciprocal wedge impulse through the confined rubble to the supporting body,
together with the lane tie and grazing-sweep cases that follow; the evidence
favours keeping that work behind Jam response until it exists. If the reference
can move, the reservation replan alone is a safe diagnostic improvement (it
replaces a misattributed refusal with a proven one).
