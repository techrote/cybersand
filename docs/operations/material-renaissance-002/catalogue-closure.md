---
title: Material Renaissance 002 catalogue and receipt closure
status: Current
document-kind: evidence
scope: Append-only schema-3 identity custody, historical receipt preservation and bounded current-source qualification
canonical-for: [material-renaissance-002-catalogue-closure]
last-reviewed: 2026-11-30
related-documents: [owner-evaluation.md, artistic-lab.md, living-lab.md, gallery-costs.md, performance-closure.md]
---

# Material Renaissance 002 — catalogue and receipt closure

## Disposition and predecessor

This is a **Draft/HOLD source successor**, with experimental identities available to the gallery. A source-custody pass does not establish performance clearance, Windows physical evaluation or production readiness.

The retained predecessor is #813 closing commit `b9f3e0f579a63b286a9cbf77968578debb0988c0`, whose qualified runtime source was `41da04299612101cebc5df9787a697329177d653`. The original immutable #353-A compatibility lock and the schema-1 to schema-2 checkpoint at `6daaf1f3b9680778d0af2f5fff8c25318d6a2a96` remain unchanged. The new guard authenticates that earlier checkpoint against a temporary view of the retained #813 source before admitting schema 3.

## The append-only allocation

All existing descriptor rows 0–160, capability and appearance rows outside the six new IDs, Invalid10, the Gas alias, 56 compact interaction pairs and 19 specialized interaction records retain their identities. Material IDs remain one byte. No storage format or state carrier is widened.

| ID | Identity | Kernel | Hard surface / granular support | Write radius |
|---:|---|---:|---|---:|
| 161 | Crystal Solution | 31, ArtisticMatter | false / false | 1 |
| 162 | Wick Fibre | 31, ArtisticMatter | true / false | 1 |
| 163 | Reactive Foam | 31, ArtisticMatter | false / false | 1 |
| 164 | Edge Weaver | 32, LivingLaboratory | false / false | 1 |
| 165 | Memory Mesh | 32, LivingLaboratory | true / false | 1 |
| 166 | Nutrient Vein | 32, LivingLaboratory | true / false | 1 |

The two kernels append to the existing ordinal prefix. Capabilities are explicit masks; neither a Solid phase nor an ID interval grants hard-surface behavior. Reactive Foam becomes a hard material only when its rule converts it to existing Aerogel.

Memory Mesh uses the existing compact presentation byte to distinguish active excitation (255), a remembered latch (128), and an unlatched state (0). An independent native oracle checks the projection, including the complete state-B latch range with zero excitation. The projection never writes simulation state.

The only admitted edit to an old material-law include is one additional `charged_neighbour` predicate for active Memory Mesh. Synaptech still admits a signal through its own inhibitor, body-mask and refractory checks. The schema-3 guard rejects any other change to the old exotic include; old living-kernel bytes remain identical.

## Compatibility and authoring custody

`tools/material_catalogue/compatibility.py` keeps the original checkpoint table and adds a distinct `LABORATORY_SUCCESSOR`. It requires the exact predecessor, a full retained source commit, all 36 protected/generated LF hashes, a committed audit record, complete ancestry, and the unchanged earlier admission chain. Missing pins, source drift, missing or symlinked inputs, extra capability consumers, changed old IDs, changed rule ordinals, stale masks and unauthorized write radii fail closed.

The current catalogue/compiler use schema 3. The Materials Lab admits valid current templates through 166 and retains isolated synthetic ID 167. The six examples in `materials/catalogue/fixtures/renaissance-002/` carry the current catalogue digest. Both earlier fixture cohorts remain unchanged and serve as stale-source refusal controls. These are explicit successor exports, not silent reinterpretations of old presets.

The source-bound native parity tool also names the current schema and descriptor count explicitly. Its older schema-1/132-slot checks were stale for an append-only successor; the updated oracle retains the exhaustive byte-ID capabilities, descriptor, interaction, transport and appearance comparisons.

## Fallback qualification correction

The first source-bound native-parity attempt on source checkpoint `c402baed7b7dabb1f0d249ac7105fac22932b623` reached a stale tooling comparison: current native 167 palette rows were compared with the immutable 132-row lock. The failure is retained. The corrected tooling keeps that frozen prefix comparison and independently reads the authenticated current fallback literals; it does not refresh the lock or claim fallback physics parity.

That stricter current-source comparison exposed two actual metadata discrepancies. The new Wick Fibre, Memory Mesh and Nutrient Vein had accidentally received a granular-support flag alongside their intended hard-surface flag; the successor corrects them to hard=true, granular=false, matching established solid semantics. Their names are now explicit in the GDScript hard-surface predicate. An inherited #813 gap also omitted Ash 134, Conductive Granules 138, Nano Feed 139 and Nano Waste 140 from the fallback granular predicate despite their existing native capabilities; those four literal IDs are now included. The original 132-ID prefix and old native material laws remain unchanged. This is a narrowly scoped fallback metadata/interaction correction, not a new fallback implementation.

Current literal checks cover 167 palette rows, 166 valid identities, 118 hard surfaces and 13 granular-support identities. The existing Slush density distinction (native 1080, fallback 1100) remains explicit. Source-bound compatibility and native compilation must be rerun against the corrected checkpoint; the failed intermediate source and its audit remain retained.

## Liquid receipts: three distinct generations

Crystal Solution adds one current CellularYield liquid. The current request therefore contains 16 assignments and 70 words. Transport policy v1 still contains 81 material entries and 39,529 words. Water quantity and normalization contracts remain unchanged.

The original dated Windows receipt archive and #813's Linux receipt archive remain byte-identical. `liquid_run_receipt_contract.py` now authenticates and independently re-encodes both archives before checking the new `liquid-run-receipt-renaissance002-vectors.json` and native include. Native tests require current receipt hashes to differ from both retained generations and reject both stale policy envelopes.

Four current physical hashes were freshly measured from the native fixture with explicit material/state/temperature, quantity, transport and liquid-count assertions:

| Fixture | Physical hash v2 |
|---|---:|
| Empty | 9384576763624273445 |
| Selected region | 15618307262190297306 |
| Pressure extension | 8973545096021508751 |
| Normalized Water | 10402616346237542173 |

These are measured native facts, not independent physics proof. The seven receipt byte sequences are independently constructed with Python `struct` and `hashlib`. The native receipt suite passed 88 assertions and all seven complete-byte comparisons. The capture and its 91-file native input manifest are retained under `evidence/receipt-*.json`; the executable and raw receipt vectors belong in the mission evidence artifact.

## Qualification boundaries

The current generated catalogue, capability masks, liquid policy matrix and wire vectors all passed read-only regeneration checks. Water normalization retained all eight independent canonical vectors. Nineteen focused receipt/policy Python tests passed. The catalogue/guard run exercised 109 tests; an obsolete test's expected invalid kernel 31 was corrected to the new first unallocated kernel 33, and that test plus thirteen output-path protection tests then passed. Source-authenticated Lab import and full native parity must run after the exact source and audit commits exist; the pending successor deliberately cannot report admission.

The native capture was compiled with GCC 14.2.0, C++20 and O1 on Linux. It does not substitute for source-matched CI, owner Windows evaluation or the registered performance matrix. Performance findings and the unresolved gate are documented separately in `performance-closure.md`.
