---
title: Physics Coupling Lab 001 — evidence manifest and failures
status: Current
document-kind: research
scope: Receipt provenance, retained failures, measurement boundaries and specimen interpretation
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../physics-coupling-lab-001.md, ../../../../native/experiments/physics_coupling_lab/GRANULAR.md, ../../../../native/experiments/physics_coupling_lab/fluids/README.md, ../../../../native/experiments/physics_coupling_lab/reactive/README.md]
---

# Evidence manifest

**Research / Draft-HOLD.** This directory supports the
[bounded experimental handoff](../../physics-coupling-lab-001.md).
The experiments link actual native World; none executes Rapier. A passing
receipt qualifies its recorded inputs, fixture domains and assertions. It
does not qualify the application bridge, Windows, owner playfeel or production
architecture.

## How to read the evidence

The [final hosted campaign](https://github.com/techrote/cybersand/actions/runs/46553804916)
passed on `f7edae56aafc2d4d7094738a46a1e80f3cbba7b9` in both optimized
(job `142323672505`) and ASan/UBSan (job `142323672774`) modes. The
[optimized receipt](optimized-receipt.json) and [sanitized receipt](sanitized-receipt.json)
each contain three executions of all four lanes: 47 / 762 / 13,049 / 1,137
checks, all exits zero, unchanged input hashes and exact semantic repetition
including benchmark counters. The shared input digest is
`16214ca87ad907281c8882d8822518e18822a07dd0344ce8a13a480b5194c6db`.
Both jobs also pass 13 runner-acceptance regressions. Sanitizer execution is
fail-fast and reports no finding.

The committed receipts are **lossless JSON-text exports from the workflow's
receipt-print step**. Original numeric tokens, including 64-bit integers, were
preserved without a JavaScript parse/reserialize round trip. Their compact
serialization differs from the pretty-printed artifact files; file hashes refer
to the committed serialization. The full original receipts and diagnostics are
also retained as the run's optimized/sanitized artifacts (90-day retention).
Later evidence/documentation commits preserve all qualified C++/runner inputs;
a source HEAD alone is insufficient if any input hashes differ.
Development outcomes below remain separate from the hosted campaign.

[qualification.json](qualification.json) collects the exact source/receipt hashes,
test counts, local documentation/provenance checks and retrieval comparison.
[hosted-artifacts.json](hosted-artifacts.json) records original artifact IDs,
digests and retention expiry. The [specimen PNG](specimens.png),
[SVG](specimens.svg) and [figure metadata](specimens.metadata.json) use the
qualified optimized run and distinguish native material states from host proxies.

[development-failures.json](development-failures.json) records reviewed receipt
SHA-256 values where captured, full input digests, per-process summaries,
observed failure diagnostics and the disposition of reviewed attempts. Its
metadata is not a reconstructed raw receipt. It includes these development
qualifications:

| Receipt label | Per-process checks | Processes | Interpretation |
|---|---:|---:|---|
| `coupling-contract-motion-review` | 47 | 2 | Contract fixtures, including finite motion bounds |
| `granular-qualified-03` | 720 | 2 | Granular/transition source before the connected crash case |
| `coupling-fluid-development-004` | 13,049 | 2 | Final fluid lane source |
| `reactive-qualified-1` | 1,137 | 2 | Final reactive/living lane source |
| `coupling-aggregate-development` | 47 / 720 / 13,049 / 1,137 | 3 each | Combined development source before the crash and runner corrections |
| `granular-impact-qualified-02` | 762 | 2 | Frozen granular source including contact-driven impact and breakup |

All six listed receipts pass their own runner. The first five used a repetition
comparison that excluded entire benchmark rows. Their equality claim covers
functional rows; it does not independently compare benchmark work counters.
The last listed run uses corrected normalization: only declared timing fields
are removed, while benchmark counters remain in exact comparison. Repeated
same-host equality is the promised scope. No cross-platform or scheduler-wide
determinism result is inferred.

The original granular failure is retained byte-for-byte. The failed local
sanitizer receipt was independently read and hashed before its temporary file
became unavailable:

| Original receipt label | SHA-256 | Meaning |
|---|---|---|
| [granular-original-support-failure.json](granular-original-support-failure.json) | `80f7509d259cc4531d485b0432e63370dc28e12bf7671fad63d9b62cebe29d03` | 365 checks, one failed ordinary-support assertion |
| `coupling-contract-sanitizer-001` | `c0c269639f37d454f2512f8a665efa05ab22d7b302a2d579860c6d66f46e7d73` | Three native core compiles killed; no lane execution |

The raw granular copy was verified against the original bytes and hash. The
sanitizer raw file could not be recovered after executor replacement, so only
its previously read hash, build outcomes and exact compiler diagnostics are
retained in the structured ledger. That metadata is not substituted for a raw
receipt or published under its original hash. The original granular header/main
are recoverable at checkpoint
`58cb6aae5e60f29f68ebd1760a5d21d30ea1dd3b`; their hashes match the failed
receipt. Its source HEAD predates that checkpoint.

## Native world versus host proxy

| Workload | Native evidence actually executed | Host approximation or unqualified part |
|---|---|---|
| Granular support and heavy contact | Packing predicate, stored payload, masks, conservative relocation and real World ticks | Scalar body integrator and capped laboratory bearing/friction law; no rigid solver |
| Cellular structure and debris | Exact material/state/temperature removal and placement, destination refusal, quantity and membership ledger | Authored cohesion/membership, unit pixel mass, declared rigid motion and loss when ordinary cells cannot carry it |
| Connected fast crash | Real SteelPlate obstacle read by a bounded sweep; actual eight-cell debris deposition | One horizontal ballistic interval, finite authored impact/damage law and fixed-wall reaction reservoir; last-clear sample is not exact TOI |
| Water interaction and container | Stored Water, mask distinction, quantity/overfill, native relocation/ticks and serialized FreeMass ledger | Exterior plane has a declared vented/connected premise; pocket relocation tests accounting rather than a physical ejection path |
| Floating and flooded trajectory | Separately qualified native sampling functions | Trajectory uses a prescribed fluid plane and scalar body integrator; no dynamically coupled native free surface or native reaction momentum |
| Heat, chemistry and living matter | Stored thermal values, acknowledged material edits, masks, finite growth/crush budgets and a native fire-tick witness | Declared heat capacity, weakening, corrosion dose and attachment springs; Renaissance carriers are explicit prototypes, not imported material kernels |
| Contract | Native sampled class/temperature and local hard-surface packet | Freshness/cap/sweep semantics; probe paths do not certify whole-shape collision coverage |

Native-cell authority and coherent-body authority remain distinct. Fixed
environment, reaction and discarded-motion reservoirs are accounting entries,
not hidden native momentum or heat transfers. The connected crash keeps 32
source members partitioned as eight native debris cells plus 24 coherent
members, advances owner generation, and reports the surviving 1,280-cell/second
velocity. It does not claim the capped impulse stopped the body.

## Failure ledger and what changed

The first granular moving-body candidate sampled only `floor(bottom)`.
Subcell phases missed the immediately external row, and the ordinary load
reached centre y=65.8901153 in 180 ticks. The retained matched control still
reproduces it. With the narrow contact-band candidate, the same body ends at
y=47.8848292; its last 60-tick range is 0.0150778 cells. That range includes
settling drift, so it is not a detrended jitter measure. The heavy proxy's
650 relocations and 523 unresolved encounters are cumulative operations,
not distinct grains or a soil constitutive calibration.

Sparse probes miss thin support, local packing admits an initially floating
island, endpoint-only contact misses a crossed wall, sparse sweep paths miss
between-path obstacles, and cell-centre rasterization can lose tiny fragments.
These are retained domain limits. Nearest-cell debris quantization can alias
members and therefore refuses before ownership changes. Capacity exhaustion
does not delete material or silently report success.

Fluid negatives reject interior Water overlap as immersion after displacement,
overfill as extra geometric volume, and centroid-only rotational drag. Four
drag sites underestimate the analytic linear-drag moment by 25%; sixteen reduce
that error to 6.25%. Missing surface boundaries, fragmented columns and exhausted
read budgets remain explicit refusals.

Reactive development exposed an invalid monotone-temperature oracle and a real
accounting bug that counted masked writes the native World refused. Corrections
use total energy/envelope checks and acknowledged writes. Free Fire contact
changed no Wood identities in 256 ticks; a separate retained-contact fixture
observes ignition and transformation over 1,024 ticks without changing native
rules. The original negative remains evidence of insufficient contact duration.

The first connected-crash receipt passed 762 native assertions in both
processes but failed semantic equality because `coupling_us` remained in the
comparison. The runner now excludes that named wall-clock field and the fresh
run passes. This is a receipt-classification failure, not evidence of physical
nondeterminism.

Compiler failures are separate from experimental failures. Recovered reactive
and fluid attempts report `cc1plus` killed before execution; another reactive
attempt reports no space left on device. The local sanitizer attempt has three
such killed compiles and no executed lane. No particular kill cause, runtime
sanitizer defect or sanitizer success is inferred. A fluid header write was
also truncated during disk exhaustion, detected and restored before compilation;
there is no standalone file-write receipt for that incident.

## Specimen images and remaining measurement gaps

`specimens.metadata.json` binds generated specimen charts to the exact receipt
and rendering code used. Images visualize recorded native cells or reported
proxy trajectories; they are not a rendered Rapier application and cannot add
qualification beyond their source rows.

CPU samples come from a shared Linux cloud host. Each benchmark declares its
timing scope and counters. Support, footprint, relocation, fluid and reactive
kernel measurements do not include unreported setup, native ticks, rendering
or rigid stepping. Single connected-crash timings are observations, not a
latency distribution. No full-game frame-budget extrapolation is justified.

The unresolved measurements are live Rapier coupling and multibody stability;
whole-shape continuous collision coverage; post-crash subsequent steps;
cross-platform and multithread determinism; detrended standing jitter and soil
calibration; dynamically coupled Water surfaces, equal/opposite fluid momentum,
sloshing and hydraulic topology; arbitrary fracture connectivity and production
ownership acknowledgement; allocation-failure atomicity and persistent identity
allocation; and megaflora load paths, branch topology and large-world scaling.
These are handoff limits, not reasons to substitute unmeasured claims.

