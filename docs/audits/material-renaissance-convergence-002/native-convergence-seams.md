---
title: Material compatibility seams with native performance and prepared admission
status: Current
document-kind: reference
scope: Source review of frozen PR 815 and PR 800 interfaces; no combined implementation admission
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [native-convergence-seams.json, prepared-persistence.md, scheduler-independent.json]
---

# Native convergence compatibility seams

MATERIAL-RENAISSANCE-CONVERGENCE-002 remains **Draft/HOLD**. This review identifies
the interfaces a later cumulative merge must preserve. Neither donor was imported,
and no combined material/native-performance candidate was executed in this review.
The material candidate's independent exactness and prepared-World witnesses do
not qualify code that has not yet been integrated.

## Frozen source scope

| Role | Exact reviewed source | Source tree |
| --- | --- | --- |
| Selected material native implementation | `d504f3811456e3748bf76a4e4f85edca7b32de17` | `2c9c69e242169e3f98cc12499734080000479508` |
| Native performance PR #815 | `dcb3d450e14232cea143ff8b2227b9e9f2792c05` | `5bb5475cd7bf20e28648bdb9cb0387983764efb6` |
| Prepared admission PR #800 | `485cb89e7e50bdddb7681abfc6b271ed430cfc84` | `2a0ae96959135bf607ce13ff424b04fae3de95ed` |

The machine-readable companion records exact file hashes. Both donor PRs were
Draft/open when inspected. Their current branch names are discovery references,
not substitutes for these immutable source identities. The material native input
inventory is `56ac634cc0a128fe46f0120df025edd55c8645f0128d34d0c9da9e1b0140b183`.

## Prepared storage, bulk reads, and physical identity

PR #800's `copy_stored_cells` copies authoritative tuples into caller-provided
storage. It is a read operation, not a bulk World installation API. Its stored
value carries the full material ID, 16-bit `state_a`, 8-bit `state_b`, and signed
temperature. The prepared builder still constructs a new World and installs each
validated tuple through `set_cell_state` and `set_temperature`. A future bulk
installation route therefore needs its own review; it is not already qualified
by the row-copy implementation.

The native payload capture makes two row passes, first counting retained cells
and then hashing their canonical fields. Its writer retains both bytes of
`state_a`; the material candidate's botanical development/resource encoding must
not be narrowed during an eventual merge. The current botanical exception in
normalization and the complete 198-slot validity rules must remain authoritative.
The older donor cannot replace those contracts with its predecessor catalogue.
The two-pass reader also requires a quiescent World owner: a C++ `const` method
does not synchronize a concurrent simulation writer.

PR #800's physical-hash acceleration uses the same byte stream with a zero-run
hash implementation and an independent per-byte oracle. A combined candidate
must rerun that oracle over all 31 species, high-byte botanical state, signed
coordinates, nonambient empty cells, and prepared/captured/restored Worlds.
Do not equate its physical fingerprint with the legacy full `state_hash`.
The [prepared/persistence witness](prepared-persistence.md) documents why a fresh
prepared World and its immediate restoration can have different initial chunk
quiet summaries despite identical stored tuples, physical hashes, and CYPS2 bytes.
Full legacy hashes are required after the first canonicalizing native tick.

Reviewed sources:
[bulk stored reads](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/native/src/world.cpp),
[prepared construction](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/native/include/cybersand/prepared_world.hpp),
[native payload capture](https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/native/include/cybersand/liquid_run_receipt_native_capture.hpp).

## Epoch, deadline, and resident-chunk scheduling

The #815 EP1v2 rollover path distributes directory clearing over bounded worker
tasks, drains those tasks before temporary dispatch context retires, handles sparse
outliers on the owner, and restores the single World update epoch. The material
candidate's `epochs_may_be_nonzero` is a derived proof that may avoid redundant
clearing. A combined design must preserve one update-epoch authority, literal
stored epoch bytes, and the proof harvested from writes. Running two independent
rollover protocols or skipping proof harvesting behind a new scheduling gate is
not justified by either predecessor's separate results.

The #815 `earliest_interaction_tick` is a minimum-deadline summary. Both direct
scheduling and merged worker deadlines lower it; Restore starts it at one so the
first tick rebuilds the actual summary. The selected material implementation's
`resting_metadata_certified` has a stricter meaning: every block was proved
inactive, unchanged, and free of a pending deadline. Both deadline writers
invalidate that certificate. A merge must carry both updates wherever they
share a write, and must preserve quiet-summary canonicalization, dirty counts,
active counts, coverage transitions, and end-of-tick epoch harvesting.

The #815 `resident_order_` cache reproduces native map iteration order with
owner-held chunk pointers. It is invalidated for membership or rehash changes and
rebuilt before use; capacity is admitted before chunk publication. Event or Wave
growth can require another refresh before active collection. A botanical cache
allocation within an existing chunk does not change membership. World clear,
replacement, and destruction must retire both derived structures without leaving
pointers to former chunks.

Reviewed source:
[epoch, deadline, resident-order and finish paths](https://github.com/techrote/cybersand/blob/dcb3d450e14232cea143ff8b2227b9e9f2792c05/native/src/world.cpp).

## Wave commits and botanical invalidation

The selected material source invalidates botanical no-op certificates once a
Wave commit has valid changed bounds, before the later low-peak/no-transition
wake suppression. This placement matters: authoritative Water mass may change
even when the ordinary wake threshold is not reached. The #815 Wave v2 shortcuts
must retain that owner-side invalidation after workers drain and before a no-wake
early return. An unchanged half-pass can remain a no-op; a committed change cannot
borrow a previously valid botanical certificate.

Do not move shared packed-certificate clearing into Wave workers. Source-core
byte ownership proves the existing certificate writes; it does not automatically
prove arbitrary overlapping neighbor invalidation. Masks, coverage changes,
aquatic species, nutrient donors, hazards, and support changes require the same
complete invalidation contract in the combined implementation.

Reviewed sources:
[selected material Wave invalidation](https://github.com/techrote/cybersand/blob/d504f3811456e3748bf76a4e4f85edca7b32de17/native/src/world_wave.inc),
[donor Wave v2 implementation](https://github.com/techrote/cybersand/blob/dcb3d450e14232cea143ff8b2227b9e9f2792c05/native/src/world_wave.inc).
Neither source review establishes exact live Wave continuation through the
existing authored-start or CYPS2 persistence routes.

## Retirement and future environmental edits

The #815 LC1 destructor orders unique chunk owners for release. If its temporary
ordering allocation fails, normal member destruction remains the fallback.
Botanical derived storage belongs to its chunk and must retire with that owner.
All dispatched work must be drained before World destruction or replacement;
the order of deallocation cannot make a pending native operation safe.
Preserve the selected cache's allocation-refusal fallback to literal evaluation.
Report reserved capacity, requested live allocations, and allocator-retained
memory separately when repeating retirement measurements.

Future mechanical or vehicle edits should enter an owner-controlled native
mutation transaction. Material/state/temperature changes, transient masks, and
occupancy or support changes must invalidate every affected radius-one botanical
neighborhood before a certificate can suppress evaluation. A future bulk install
must either start from entirely empty derived state or explicitly invalidate its
written region and neighbors. Copying only eight-byte cells into a previously
used World does not transfer valid certificates. Nutrient and structural authority
remain native; no external repair path may supply free biological resources.

Reviewed source:
[LC1 retirement and World ownership](https://github.com/techrote/cybersand/blob/dcb3d450e14232cea143ff8b2227b9e9f2792c05/native/src/world.cpp).
Rapier, ObjectShard, vehicles, and Web implementations were not imported or
qualified by this review.

## Required focused witnesses for a future combined candidate

| Interface | Witnesses that must execute on the combined source |
| --- | --- |
| Prepared admission and complete state | `test_material_convergence_prepared`, native receipt identity, physical-hash byte oracle; all valid identities and full botanical state bytes |
| No-op caches and custom geometry | `test_botanical_cache_mutations`, `test_botanical_noop_cache`, source/worker trajectory matrix; actual 1/2/4/6 workers and unaligned fallback geometry |
| Rollover and scheduled wake | Epoch-wrap/epoch-clear tests, all three botanical/epoch/rest metadata oracles, temporal material-quality and pressure witnesses |
| Wave and environmental masks | Wave empty-derived/mask-extremes controls plus aquatic/hazard/coverage mutation cases; changed low-peak commits must invalidate |
| Retirement and refusal | `test_botanical_cache_residency`, repeated World destruction and native replacement; denied optional allocation remains exact literal fallback |
| Performance | Original ordinary-material retention and botanical growth/rest/rollover/damage windows on matched sources; no substituted extent, worker count, tick target, or watchdog |

These are required integration checks, not a declaration that a hypothetical
combined implementation has passed. A frozen native-convergence source should
first be integrated on an auxiliary branch, with normal ancestry retention and
fresh source-bound receipts, before any primary material candidate is changed.
