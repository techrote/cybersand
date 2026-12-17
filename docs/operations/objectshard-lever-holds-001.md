---
title: Rocking ObjectShard lever holds (OBJECTSHARD-LEVER-HOLDS-001)
status: Current
document-kind: guide
scope: Attribution of the native holds on rocking ObjectShard levers carrying native rubble, the read-only owner-contact refusal witness, the touching orthogonal peer/owner tie resolution, controls, measured results and remaining hold classes
canonical-for: [objectshard-lever-holds-001, orthogonal-owner-tie, owner-contact-refusal-witness]
last-reviewed: 2026-12-17
related-documents: [objectshard-sleep-load-001.md, m5-tower-continuation-006.md, ../audits/objectshard-lever-holds-2026-12-17/README.md]
---

# Rocking ObjectShard lever holds (OBJECTSHARD-LEVER-HOLDS-001)

**Draft.** Base `6f60f4f4795bcb6a11b5e21f14d7a549ea956dda` (sleeping weight
integrated over #1055). Native lane, extension and one test change; no
setting, default, budget or runtime binary changes. Evidence:
[dated record](../audits/objectshard-lever-holds-2026-12-17/README.md).

## What was holding

Awake native rubble sliding down a tipping lever eventually holds the
mechanical interval (`native_semantic_completion`). The native owner-contact
witness shows the exact cause every time: a carrier **already touching** (entry
fraction 0) the lever face below it and a live rubble neighbour that slides
with it, moving into both. The lattice found two simultaneous blockers with
different owners and normals and refused (`native_contact_incompatible_tie`).
This is not a sweep budget, discretisation, vacancy or ownership failure.
A lever rocking on a narrow terrain pivot does **not** hold (an earlier
attribution was wrong).

## The correction

When every touching blocker is either the one owner, through faces with a
single normal (its corners allowed), or a live rubble claim touching through a
face orthogonal to that normal or through a diagonal corner, the contacts are
independent frictionless contacts and the carrier has no vacancy along its
sweep. The lane then sends the authenticated owner narrowphase that owner
face (derived from the cells, not scan order): the owner receives its
reciprocal impulse, the carrier keeps its cell, and its remaining velocity is
left to the ordinary peer path. Static terrain, a second owner, owner faces
with two normals, a peer face along the owner normal, or any later entry keep
the peer rule out of the decision. `Lane::set_orthogonal_owner_ties(false)`
disables this peer rule. Debris stats report `orthogonal_owner_ties`.

The extension's native-contact status now carries `last_refusal`: the refused
request (source, sweep, velocity, entry, normal, mask, tick) and every swept
blocker of the held World with its owner, material, claim and tie flags. It is
read-only and changes no decision.

## Two masked owners at one raster entry

A separate rule applies when the entire earliest set contains exactly
two different nonzero masks. The lane records both IDs in the request.
A static cell or third ID invalidates the pair for that entry, regardless
of traversal order. The Godot adapter requires both owners to be bound,
sweeps the complete prepared cohort and accepts only a uniquely earliest
physical hit on one member of the pair. Overlapping contact intervals,
unbound masks, unrelated hits and physical misses still refuse. The
ordinary energy, storage prefix and reciprocal impulse checks apply.
The decision must echo the verified second ID at both resolution and
acknowledgement. No extra impulses, per-cell objects or new settings.

This rule leaves the orthogonal peer switch independent. With opt-in
Jam response, pre-existing raster arrests still take priority. See the
[repeated cut evidence](../audits/m5-grazing-continuity-001/README.md#two-owner-follow-up).

## Result (Loaded Levers, awake rubble, Jam response Off)

| Segments | Before | After |
| ---: | --- | --- |
| 4 | holds 56 intervals after cap removal, levers +0.117 / −0.114 | 200 intervals, levers +0.265 / −0.266 (onto their posts), 87 ties resolved |
| 8 | holds at 52 | 200 intervals, +0.265 / −0.266, 89 ties |
| 2 | holds at 61 | holds at 82 with `contact_quantization_adds_energy` (separate class below) |

Jam response Arrest/Bounce no longer needs any arrest on this route (it
absorbed 25–44 grains before). Weightless, Wake and Rest are unchanged.

## Remaining hold classes (not changed here)

- `contact_quantization_adds_energy` at 2 segments: the remaining coherent
  block slides on the tipped lever and pushes a six-member rubble chain whose
  representable response would add energy (the known Tower class).
- Before this change, Jam response at 8 segments also met a peer–peer global
  contact-solve refusal (`peer_contact_holds`), owned by the awake-dependency
  lane; it was not reached after the change.
