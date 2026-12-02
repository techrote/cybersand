---
title: Botanical kernel performance mechanisms and development evidence
status: Current
document-kind: guide
scope: Exact local botanical computation optimisations and source-bound development measurements
canonical-for: [megaflora-performance-botanical-kernel]
last-reviewed: 2026-12-02
related-documents: [README.md, ../botanical-renaissance-performance.md, evidence/botanical-development/manifest.json]
---

# Botanical kernel computation

**Draft/HOLD.** These changes reduce repeated work inside the existing botanical
kernel. They preserve the 31 species, proposal order, finite nutrient payments,
support dependencies, eight-byte cell and all existing demonstration landscapes.
They introduce no per-cell or per-organism metadata and no biological multirate
model. The independent combined-source campaign and owner Windows acceptance
remain separate from the development observations below.

The pinned control is `867b31fcb3bee9a7b092e74641e30053fe1bb27a`.
The [evidence manifest](evidence/botanical-development/manifest.json) binds every
retained binary receipt to its compiler, flags, complete native input hashes,
source commit and any exact source overrides. Intermediate dirty builds are not
mislabelled as clean commits. The original source, budget, failed campaigns and
cutting refusal are preserved by the mission registration.

## Mechanisms and exactness boundaries

| Checkpoint | Implemented work reduction | Exactness boundary |
|---|---|---|
| A1, `c69a237fb6` | Reuse the source tuple; inspect attachment descriptors only for Root/Anchor; skip unfunded non-root planning when no eligible finite donor exists; read fresh neighbour tuples once per requested location | Support, hazards, masked parents and inhibition execute in their original order. The Anchor establishment marker is still written when required. Roots retain independent outlet/retirement work. |
| Census, `cadef3a96c` | Compile-time optional work counters | Disabled builds contain no counter instructions or storage. Counts belong to an explicitly observer-bearing build. |
| A2, `50930bc535` | Narrow same-species differentiation checks; skip impossible relay admission reads; dispatch specialised planner roles before unused bearings; use an exact Moore-direction table | Proposal and commitment order remain unchanged. Fresh target reads occur after donor debit, Water movement and growth writes. Invalid direction offsets still return zero. |
| A3, `251c8cf1ed` | Use the stable source pointer for interior stencil reads; compute interior and mask presence once; use one complete tuple lookup across chunk boundaries | The transient mask's occupied-index set is authoritative and immutable during the native tick. Pointer arithmetic stays within the admitted source chunk. A verification build compares reads against ordinary getters. |
| A4, `2d6ad6610e` | Recognise conservative terminal plans from the live tuple and perform material-only hazard/support reads | Only roles whose authoritative planner is empty for every neighbourhood qualify. Root and Anchor never qualify. Terminal tissue still retires on lost support and responds to its own Fire/Acid contact even when its parent is masked. |
| A5, `4010b90b96` | Project hot, chemical, wet, inhibitor, attachment and flora classes into immutable contact flags | The table covers all 256 possible byte material IDs. It derives attachment classes from the existing descriptors; depleted timber remains a live-tuple condition. All contact laws and accumulated outcomes are unchanged. |

Terminal classification is recomputed on every existing visit. It does not set
persistent dormancy or skip native cell visitation. Differentiation, erasure,
nutrient edits and support changes therefore use the existing wake mechanism.
The cheap path avoids constructing an unused planner context and reading unused
neighbour credit/development bytes. It does not make tissue less responsive.

The classification covers Dead/Dormant roles, woody phase-three Foliage, woody
phase-three Branch with zero developmental extent, and terminal Foliage in the
fungal/exotic planner family. Colony foliage and positive-extent cambium are
deliberately excluded. A property fixture enumerates every botanical material,
all 256 state bytes, five developmental extents and four varied neighbourhoods.
For each admitted classification it checks the authoritative planner has zero
buds and the role is neither Root nor Anchor.

The production storage delta is zero World bytes and zero Cell bytes for A1–A5.
A5 adds 256 immutable bytes to executable data, shared by all Worlds.
Existing bounded automatic planner/context objects remain local to a kernel
invocation. The optional diagnostic counter object is 120 bytes at the initial
census checkpoint and 128 bytes after A4 adds the terminal-path counter on the
tested Linux compiler. It is process-wide, aggregates all workers/Worlds,
detects overflow, and permits reset/snapshot only from a quiescent owner.

## Work census and causal findings

The unchanged original scale apparatus records whole-native visitation. A
separate diagnostic wrapper records botanical kernel activity. These scopes
must not be interchanged. Both census runs of the fungal fixture produced
identical counts; the forest census below is one complete diagnostic run.

| A1 census, one worker | Fungal 512×512 | Forest 512×512 |
|---|---:|---:|
| Botanical visits | 8,595,461 | 224,316,601 |
| Unfunded, no-donor short circuits | 1,790,342 | 54,086,726 |
| Planner calls | 6,805,119 | 170,229,875 |
| Planned calls with no writes | 6,571,280 | 166,195,390 |
| Growth attempts | 7,702,612 | 386,932,549 |
| Blocked growth attempts | 7,694,187 | 386,882,029 |
| Successful growth writes | 8,425 | 50,520 |
| Nutrient relay writes | 236,026 | 4,045,320 |
| Relayed finite credits | 2,950,909 | 15,364,790 |
| Dependency checks | 8,593,580 | 224,291,536 |
| Unsupported retirements | 0 | 399 |

At least 74% of the forest botanical visits were planned calls that made no
write. A further 24% took the unfunded/no-donor path; that path can preserve an
Anchor establishment marker and is therefore not labelled an unconditional
no-write count. More than 99.98% of forest growth attempts were blocked. This
supports reducing admission/planner overhead and studying exact invalidation;
it does not justify freezing tissue after one failed proposal.

Neither of these finite-soil specimens performed receiver-owned NanoFeed,
NutrientVein or timber uptake. That is a fixture observation, not a claim that
uptake can be removed. Independent differential fixtures exercise those donors,
their exact debit, masks, damage and local state restoration.

On GCC 14.2, the normal World object and the same source with census disabled
were byte-for-byte identical, SHA-256
`ab16641f2dfa6311c543e083f50e04c9859f3775955d3ef087643649025aabea`.
The enabled/normal fungal ABBA observed a 0.8504 duration ratio. The enabled
binary happened to be faster in that shared-host observation; compiler layout
and host variation prevent interpreting this as negative intrinsic observer
cost. Instrumented timings are excluded from production speed comparisons.

The final A5 census preserves every visit, planner call, proposed bud, growth
attempt/write, relay write/credit and dependency check in these fixtures. It
classifies 1,288,827 fungal visits and 29,514,610 forest visits as terminal;
those exact counts previously took A1's unfunded/no-donor path. Consequently,
A4's measured benefit here comes from cheaper material-only observation, not
from fewer planner calls or reduced biological work. The remaining unfunded
path counts are 501,515 and 24,572,116. A5's two enabled fungal counts match
exactly, no counter overflows, and all observer work/snapshot columns match
normal runs. Its final enabled/normal ABBA duration ratio is 0.9896; the
overlapping short-run ranges do not establish a precise intrinsic counter cost.
The 60.032-second forest diagnostic is a count run, not a matched speed claim.

## Matched development observations

All comparisons below use GCC 14.2, C++20, `-O2 -g0`, one native worker, the
unchanged `megaflora_scale` fixture and ABBA ordering. The cloud host identifies
as AMD EPYC 9V74 with nine available CPUs. Other engineering work ran on the
host; these are development selections, not clean acceptance results or
physical-owner predictions. Raw per-tick timings, every rest phase, recipes,
snapshot observations and each completed/incomplete status are retained.

The fungal fixture completes 8,192 ticks and retains 8,323 botanical cells with
hash `a0162a6ae863851d`. The forest completes 32,768 ticks and retains 47,847
botanical cells with hash `611de37796636853`. Every comparison below also checks
all non-timing tick columns and complete snapshot JSONL bytes, not only those
final populations. Independent full physical/canonical byte qualification is a
separate stronger check.

| Independent ABBA comparison | Forest mean active time, seconds | Forest ratio | Fungal mean active time, seconds | Fungal ratio |
|---|---:|---:|---:|---:|
| Original → A1 | 102.935 → 79.158 | 1.3004× | 3.1614 → 2.4243 | 1.3041× |
| A1 → A2 | 79.866 → 76.178 | 1.0484× | 2.4866 → 2.1645 | 1.1488× |
| A2 → A3a | 75.531 → 66.581 | 1.1344× | 2.6024 → 2.3232 | 1.1202× |
| A3a → A3b boundary shortcut | 65.166 → 65.113 | 1.0008× | 1.8826 → 2.0492 | **0.9187×** |
| A3a → A4 terminal path | 69.151 → 69.503 | **0.9949×** | 1.9981 → 1.7674 | 1.1306× |
| A4 → A5 contact flags | 64.105 → 56.973 | 1.1252× | 1.9917 → 1.6125 | 1.2352× |

![Matched incremental active computation](evidence/botanical-development/incremental-active.svg)

![Botanical work census](evidence/botanical-development/botanical-work-census.svg)

Ratios divide the first variant's active native time by the second's; values
above one are faster. Each row is a separate matched campaign. Multiplying
these ratios is not a valid final original-versus-combined claim. The original
600-second acceptance budget is unchanged; these local complete specimens used
a 300-second development stop without approaching it. Full p50/p95/p99/worst
latencies and phase totals are available in the per-campaign analysis and raw
CSV, including adverse tails.

A3a uses a small boundary tuple fallback. A3b restores a same-chunk shortcut
inside that fallback. It provided no demonstrated forest benefit and regressed
the fungal observation by about 8.1%; A4 retains the simpler A3a fallback. A4's
forest result demonstrates no additional improvement; its benefit in this
campaign is confined to the fungal workload. Both negative observations remain
in the evidence manifest.

### Direct original-to-A5 comparison

A separate final ABBA directly compares the original source with A5, with all
counters and read-verification instrumentation disabled. It retains the same
8,614,610 fungal native visits and 226,780,225 forest native visits. All
non-timing columns and snapshot JSONL bytes match across all four runs of each
fixture. Independent C qualification additionally passed exact physical and
canonical snapshot bytes through A5 with the local-read oracle enabled.

| Complete original fixture | Original mean active seconds | A5 mean active seconds | Active speed ratio | Original mean whole-window seconds | A5 mean whole-window seconds |
|---|---:|---:|---:|---:|---:|
| Forest 512×512, 32,768 ticks | 111.691 | 57.786 | **1.9328×** | 111.717 | 57.817 |
| Fungal 512×512, 8,192 ticks | 2.8776 | 1.6879 | **1.7048×** | 2.8843 | 1.7271 |

![Direct original-to-A5 active computation](evidence/botanical-development/final-direct-active.svg)

Forest active p95 ranges from 21.318–25.403 ms in the two original runs and
11.702–12.594 ms in A5; active p99 ranges are 26.118–44.701 ms and
13.839–14.678 ms. Fungal active p95 ranges are 2.271–2.759 ms and
1.524–1.829 ms; active p99 ranges are 3.441–4.009 ms and 1.773–2.026 ms.
These are two-run observations on the shared host, not confidence intervals.

**Adverse mature tails remain in this botanical-only comparison.** One A5
fungal repeat records zero-visit ticks of 28.113 ms at tick 3,571, 21.891 ms at
3,826 and 13.330 ms at 1,786. All three satisfy `tick % 255 == 1`, the inherited
epoch-clear cadence, and schedule no cores. A forest repeat records a
1.518-ms rest tick at 26,266 on the same cadence. Their magnitude is not
explained away as cloud noise. They remain in whole-window times, distributions
and the raw data. The separate B1 native mechanism in the first combined hosted
checkpoint targets epoch clearing; these A5-only runs cannot establish its
effect or claim mature-tail closure.

![Complete zero-visit latency tails](evidence/botanical-development/final-direct-rest-tails.svg)

## Qualification and remaining work

A1 passed five botanical native suites, 74,860 checks in total. A2's two planner
suites passed 7,401,145 checks. A4's expanded-state suite passed 161,176 checks,
including the terminal projection, exact direction mapping, finite nutrient
carrier, host support, physical restoration and dependency-path tests.
A5 passed 162,968 checks after adding exhaustive contact projection checks for
all 256 material byte values against the original predicates and descriptors.
Independent source comparisons for A1, A2, A3, A4 and A5 passed the complete quick
matrix of 16 control/candidate comparisons and 16 worker-parity comparisons.
A3, A4 and A5 also passed the direct-neighbour reference oracle. These observations do not
substitute for the combined candidate's native, sanitizer, MSVC, large-world,
material-retention and application gates.

The combined `85fcad8363` checkpoint also preserves the original long-horizon
Oak, Redwood, Banyan and Willow fixtures in 84 complete paired native render,
physical and canonical files through 32,768 ticks. The separate
[woody preservation record](woody-preservation.md) retains all original captures,
recipes, exact build identities and byte verification. Its observer-bearing
times are not added to the matched performance claims above.

An exact dirty-frontier cache remains a separate research direction. A previous
no-op cannot safely suppress a later visit unless all relevant same-tick local
writes invalidate it, masked geometry changes invalidate it, and periodic
hazard eligibility remains represented. Root outlets, finite debit, directed
support and opportunities exposed by earlier commitments all require fresh
state. A global organism graph and unconditional slow biological polling were
not introduced. Current source-local reads deliberately avoid stale planner
snapshots after growth, donor debit or Water displacement.
The [frontier eligibility review](frontier-eligibility-review.md) records the
precise exclusions, mutation paths and resident-memory tradeoff in the
separately compiled native experiment; it does not change the default kernel.

The historical 8,192-tick cutting refusal is immutable equal-trajectory
evidence. Faster computation cannot move biological maturity to an earlier
semantic tick. The already registered 32,768-tick rest-qualified cutting route
is the appropriate independent wake/repair workload; its outcomes must retain
their own source identity. Mature periodic epoch-clear tails belong to the
separate native scheduling mechanism, and physical Windows acceptance remains
an explicit owner requirement.
The [source-bound cutting phase analysis](damage-response.md) records the first
hosted combined candidate's 691-tick response to the registered broad cut,
including complete rest windows and the unchanged historical refusal boundary.

## Reproduction and adoption

Use `tools/megaflora_performance/compare.py` against the pinned control and exact
candidate commit for full-state differential qualification. Add
`CYBERSAND_VERIFY_LOCAL_NEIGHBOUR` to a diagnostic build to compare every local
stencil read with the ordinary getter path. Do not time that reference build as
the production candidate.

For original scale measurements, build `native/bench/megaflora_scale.cpp` from
the exact native input manifest and run the retained command with a fresh
output directory. The manifest includes recoverable overrides for intermediate
development sources and the binary hash actually used. The optional census
wrapper is `native/bench/megaflora_work_census.cpp` and requires
`CYBERSAND_BOTANICAL_WORK_CENSUS` consistently at build time.

Every native variant also has a lossless patch from the public control commit,
with compressed and original patch hashes. Apply that patch in a fresh control
checkout, then apply the explicitly recorded source overrides. This recovery
route does not require private specialist branch commits to remain reachable.
The public-source recovery check reconstructs each variant outside the working
repository and verifies every native input hash and each recorded apparatus
hash. No executable or toolchain is embedded in the evidence.

These mechanisms are botanical-specific exact optimisation candidates. The
source-local stencil pattern can inform other radius-one kernels, provided
their storage lifetime, transient masks and post-write reads receive their own
proof and tests. Production adoption remains owned by Material Convergence
and Mainline Performance Convergence; this document creates no competing
integration authority.
