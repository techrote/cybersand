---
title: Botanical no-op frontier eligibility and invalidation review
status: Current
document-kind: guide
scope: Independent source review of the optional bounded native frontier experiment
canonical-for: [megaflora-performance-frontier-eligibility-review]
last-reviewed: 2026-12-02
related-documents: [README.md, botanical-kernel.md]
---

# Botanical no-op frontier review

**Experimental, default off; Draft/HOLD.** This is a source-level review of
Specialist B's second bounded frontier prototype against the frozen combined
A5/B1 source `85fcad8363c90688d9049eb90000575bf8e6ecbc`. It establishes the
conditions under which repeating a botanical invocation can be omitted. It
does not promote the experiment, close ordinary-material retention, establish
unmeasured performance, or replace independent differential qualification.

The reviewed `frontier-candidate-v2/native/src/world.cpp` has SHA-256
`63715b8683ac0a343866b6db6d2960897ff352df3f9a6eedb2d0d5826b9a48ed`.
Its unchanged botanical kernel has SHA-256
`5ac149832d033ae08670e22950f3d6bd6648aaf20a9a6cc76700e84374585c09`.
The experiment is selected only by `CYBERSAND_BOTANICAL_NOOP_CACHE`; the separate
`CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE` observer executes the original kernel at
every proposed hit and terminates if its no-op certificate is contradicted.
A separately measured v3 refinement must retain its own input identity and
qualification; v2 observations must not be silently reassigned to that source.

## Eligibility proof and exclusions

For an eligible botanical invocation, the current kernel's decision is a
function of its fixed coordinate, immutable species traits, source tuple and
visible radius-one neighbourhood. Finite nutrient uptake, relay, root outlets,
attachment and directed support all stay inside this dependency set. The local
planner does not consume a mutable random stream. Coordinate-derived planning
inputs therefore remain unchanged while the neighbourhood remains unchanged.

A previous no-op alone is insufficient. The prototype certifies only when the
literal kernel returns false **and attempts no write**, the source has no pair
reactions, all visible neighbours are free of hot/Acid/ToxicSludge contacts,
and the species is outside the aquatic-displacement family. These exclusions
have distinct reasons:

| Exclusion or condition | Dependency it preserves |
|---|---|
| No attempted write | A refused write can become admissible after prepared capacity, region admission or transient occupancy changes. A false return must not erase that future opportunity. |
| No hot, Acid or ToxicSludge contact | The two botanical hazard paths use tick-dependent temporal lanes and can publish `keep_cell_active` while making no write. Those invocations must continue literally. |
| No source pair reactions | Shared chemistry precedes the botanical kernel, has temporal eligibility, and can produce quantity events or pending interaction wakes. |
| Exclude `is_aquatic` species and MarshReed | Water displacement additionally depends on destination residency and prepared temperature storage, and uses a movement helper outside the attempted-write witness. MarshReed needs this explicit exclusion. |
| Preserve outer epoch and source-mask admission | A no-op certificate cannot override the native rule's once-per-tick or transient-body ownership rules. |

After those exclusions, no remaining no-write botanical path publishes a wake
or event. Support loss cannot be ignored indefinitely: the supporting cell is
one of the local inputs and its mutation invalidates the dependent certificate.
The same is true for donor depletion/addition, root removal, soil replacement,
new neighbours and a newly exposed growth port. Masked support and inhibitor
contacts remain eligible only while their visible input is unchanged.

## Mutation and ownership audit

The certificate must be discarded after every relevant local mutation, even
when the changed cell lies in an adjacent chunk. The reviewed paths provide:

| Mutation class | Invalidation path |
|---|---|
| Direct painting, state/temperature edits, serial movement and transient masks | Existing neighbourhood wake publication clears certificates within radius one. |
| Earlier writes within the same worker job | The hit path intersects the source's radius-one neighbourhood with that job's accumulated touched-chunk bounds before allowing a hit. Waiting until the phase barrier would be too late. |
| Phased ordinary, pressure and botanical writes | Job effects invalidate expanded changed bounds at the existing coordinator merge. |
| Wave publication | The Wave coordinator explicitly invalidates expanded changed bounds before publishing its changes. |
| Ballistic Water transfer | Its direct transfer writer already publishes the ordinary neighbourhood wake. |
| Region pause/re-entry | A selected scheduling-core region transition discards all populated certificates before the new coverage is scanned. |
| World clear/replacement and physical reconstruction | New chunk vectors begin at zero; clear resets the World summary. No certificate is serialized as physical cell authority. |

Worker threads write only their own source certificate bytes. Shared populated
summaries and cross-source invalidation are coordinator work after worker
completion. Before any job's effects are merged, the coordinator publishes
**all** chunks receiving new certificates in that phase. This ordering matters:
otherwise a first-time certificate could escape another job's invalidation
because its chunk summary still appeared empty. The prototype uses individual
bytes rather than shared packed words, avoiding a new bit-update data race.

The job bounds can conservatively reject hits or clear certificates for cells
that did not change. That costs potential performance; it does not miss a
recorded mutation. Touched-chunk or authoritative-activity overflow throws at
merge and places the World in the existing failed-state quarantine. This
review found no healthy-world reuse path after such an overflow. Explicitly
rejecting hits when the job's overflow flag is set would be additional defensive
hardening, not a demonstrated correction to a successful tick.

## Memory and adoption limits

The prototype adds one transient byte per **resident cell**, plus one vector
and populated summary per resident chunk and small World/job counters. It adds
no bytes to the eight-byte persistent Cell, no organism graph and no serialized
biological state. At 8,388,608 resident cells the flags alone occupy 8 MiB.
Authored area is not a bound on resident allocation: halo/reserved chunks must
also be counted. The configuration bound is
`maximum_chunk_count * chunk_size * chunk_size` flag bytes, plus vector and
allocator overhead; for 2,048 chunks of 128 × 128 cells this is 32 MiB. The
owned-storage estimator includes vector capacity. This is a separate memory
tradeoff from A1–A5's zero-World-byte implementation.

The source audit found no botanical semantic blocker for this conservative
eligibility set. Adoption still requires exact complete state comparisons,
the every-hit oracle, worker parity, mutation/restore boundaries, complete
equal-work measurements and ordinary-material retention. A changed future
botanical law must re-audit its temporal/global inputs and no-write side effects
before it can inherit this cache. The default build and frozen evaluator do
not silently inherit the experiment.
