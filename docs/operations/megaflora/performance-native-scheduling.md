---
title: Botanical performance native scheduling
status: Current
document-kind: evidence
scope: MEGAFLORA-PERFORMANCE-001 exact epoch-reset mechanism, mutation custody and scoped qualification
canonical-for: [megaflora-performance-native-scheduling]
last-reviewed: 2026-12-02
related-documents: [botanical-renaissance-performance.md, ../../architecture/simulation-tick-and-threading.md, ../../architecture/chunk-tile-and-buffer-model.md]
---

# Botanical performance native scheduling

## Conservative zero-epoch certificate

The candidate retains the existing eight-bit epoch and its 255-tick cycle.
When the cycle wraps, every stored cell epoch still becomes literal zero before
pending events or material work. A chunk that has remained untouched since its
previous clear already has precisely that representation, so its cell array can
be skipped.

One derived boolean in `World::Chunk` records whether epochs may be nonzero.
Fresh and restored chunks start uncertified. At tick entry the coordinator
harvests the existing `changed_this_tick` witness before clearing that witness.
The wrap path additionally reads the preceding tick/between-tick witness, clears
all cells of each uncertified chunk, then certifies that chunk. A between-tick
paint or erasure invalidates the certificate before its witness is retired even
if no material work follows. A recently active chunk may still pay one full
chunk clear at its next wrap. Repeated quiet wraps avoid all resident cell-array
visitation.

There is no lazy cell representation, altered epoch equality, hash normalization,
new persistent cell field, allocation, worker store or per-cell bookkeeping.
The existing physical hash and supported snapshot formats are unchanged. The
boolean's compiler-specific header size is included by existing storage accounting.
This mechanism can prefilter the separate #815 parallel-clear experiment: it
does not select that donor's worker path or create a second scheduler authority.

## Mutation-path audit

| Epoch-writing path | Existing serialized mutation witness |
| --- | --- |
| Ordinary `write_cell` and authoring `set` | Direct `changed_this_tick`, or `JobEffects::record` followed by the phase merge |
| Whole-tuple movement, swaps and FreeMass transfer | Both source and destination publish the same direct/merged witness |
| Pressure take/give | The local `witness` helper publishes direct or merged chunk effects |
| Ballistic Water deposit and release | `write_transferred_water` publishes the direct witness |
| Bulk Wave Water creation/removal | Worker-local `half.changed` and touched bounds are reduced by the existing serialized Wave merge |
| Supported physical restore | Each newly allocated chunk begins uncertified, including saved stamps on Empty cells |
| World clear/replacement | Retires all previous chunk certificates with their storage |

Wake-only and deadline-only observations need not invalidate a zero certificate:
they do not stamp any cell. Temperature-only edits may conservatively invalidate
it and therefore cannot cause an unsafe skip. A failed partial tick remains
quarantined under the existing World contract.

## Exact development comparison

The first candidate is compared against unchanged #862 source
`867b31fcb3bee9a7b092e74641e30053fe1bb27a` using the identical standalone
[`test_epoch_clear_certificate`](../../../native/tests/test_epoch_clear_certificate.cpp)
fixture. The [identity receipt](evidence/performance-native/epoch-first.json) binds
both world sources, fixture, compiler, executable bytes and complete output digest.
The [checkpoint stream](evidence/performance-native/epoch-trace.csv) retains exact
state, physical and supported serialized-byte digests.

Both executables pass 15,924 assertions; their complete output bytes match.
Eleven 1,024-tick trajectories cover one/four-worker phased execution plus serial,
quiet authoring, developing/damaged flora, FreeMass, pressure and Wave. State and
physical hashes enter the comparison every tick. Declared checkpoints cover
254/255/256, 509/510/511, late static edits/removal, new chunks, excluded-region
edits, re-entry, support cuts and finite nutrient addition. Supported snapshots
are restored across later wraps and checked for exact physical continuation and
byte-identical immediate reserialization. Wave serialization remains unsupported.

`make epoch-clear-certificate-test` compiles the additional
`CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE` oracle. At every wrap it checks every
cell, including any skipped chunk, and terminates if a nonzero stamp survives.
This deliberately expensive oracle is absent from ordinary application builds.
`make epoch-clear-certificate-sanitize` supplies the corresponding ASan/UBSan
entry point; its declaration does not imply it has already passed.

This first receipt establishes scoped Linux development correctness. Combined
candidate, ordinary native/material suites, current-source Windows/MSVC execution,
matched production performance and owner acceptance remain separate gates. The
original failed botanical campaigns remain unchanged in the predecessor report.
