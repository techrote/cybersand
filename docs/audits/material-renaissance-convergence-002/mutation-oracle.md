---
title: Material convergence independent botanical mutation oracle
status: Current
document-kind: reference
scope: Local public-API invalidation regression, negative control and native source scope
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [mutation-oracle-results.json]
---

# Independent botanical mutation oracle

MATERIAL-RENAISSANCE-CONVERGENCE-002 remains **Draft/HOLD**. This fixture adds
correctness coverage; it neither promotes an optimisation nor supplies hosted
Windows, complete large-forest, timing or physical owner acceptance.

## Independent comparison

[`test_botanical_cache_mutations.cpp`](../../../native/tests/test_botanical_cache_mutations.cpp)
uses the public native World interface. Before each inspected tick it serializes
the existing authoritative state, restores that state into a separate fresh
World, applies identical public mutations, and advances both owners. The original
World retains any derived botanical certificates; the restored World starts
without certificates. No test reads the private cache representation.

The comparison requires equal native tick index, admitted visits, moves and active
blocks; complete native and physical hashes; and all supported physical save
bytes. The save comparison covers stored material/state/epoch/temperature and
activity data beyond visually observable population. The test explicitly asserts
one/two/four/six-worker parity for each tested storage geometry.

Transient masks are host-owned and absent from physical saves. The mask witness
therefore restores before installing identical occupancy into both Worlds and
then advances those owners in lockstep. It does not claim that CYPS stores masks.
Wave live continuation remains unsupported and is not reclassified by this test.

## Covered mutation seams

- Signed coordinates and storage/core boundaries with 32-, 48- and 128-cell chunks.
- One, two, four and six workers, plus serial execution.
- Direct full botanical tuple and finite nutrient edits.
- Direct erase, painted cuts, chemical/thermal hazards and inhibition.
- Temperature storage preparation and temperature edits.
- Simulation coverage removal, edits outside coverage, and subsequent re-entry.
- Whole-cell relocation through the existing public native mechanical seam.
- Multiple epoch rollovers after both mutation and quiet periods.
- Source/parent transient masking, exposed-child Fire and mask removal.
- Generated chunk installation and unchanged already-resident refusal.
- Four repeated clear/reuse generations and fresh physical reconstruction.

The fixture intentionally retains meaningful invalidation pressure from nearby
living fungi while established unfunded Oak tissue becomes cacheable. It does
not lower any original specimen size, registered timing target or resource law.
The existing 31-species, finite-resource, exact-trajectory and application tests
remain separate required coverage.

## Executed evidence

The [machine-readable receipt](mutation-oracle-results.json) binds the precise
apparatus, native source, compiler flags and binary hashes. The source underlying
both builds is `ccfc0dac42e7d14ebc0644d18e1b44c5dd48ef6c`; only the new fixture and
qualification registration were working-tree increments.

| Build | Actual result |
|---|---|
| GCC 14.2, C++20, O2, ordinary v3 cache | 17,481 checks passed |
| Same native source with literal-on-hit, epoch-clear and local-neighbour oracles plus cache census | 17,482 checks passed; 1,967,682 hits and 906,920 certificates |
| Deliberately broken invalidation in an isolated uncommitted source copy | Rejected at check 249: native work/activity trajectory differs |

All thirteen final worker/geometry/serial content and physical observations match
between ordinary and internal-oracle builds. Cache census and verification builds
are diagnostic; their durations are excluded from performance acceptance.

The negative control adds an unconditional return at the start of coordinator
invalidation, leaving the test, authoring laws and internal oracle macros unchanged
(the macros are **disabled** in this negative build). Rejection thus comes from the
independent fresh-World comparison rather than the implementation's own
literal-on-hit assertion. The corrupted source is never a production candidate.
Its exact source hash and failure are retained in the receipt.

## Qualification registration and limits

`tools/megaflora002/qualify.py` includes the fixture in the inherited Linux and
actual MSVC native test roster. The test reports cache counters only when its
diagnostic build explicitly enables them; ordinary production counters and cell
formats are unchanged. New computational source requires a fresh execution of
this fixture together with the complete original trajectory and hosted gates.

This oracle isolates derived-cache reuse from authoritative physical state.
Fresh restoration still uses the same biological kernel, so shared kernel defects
require the separately pinned predecessor differential and finite-resource tests.
No graphics, process-memory leak conclusion, Windows execution or physical owner
result is inferred from this local correctness evidence.
