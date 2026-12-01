---
title: WEB-PERFORMANCE-LAB-001 causal findings and integration handoff
status: Current
document-kind: evidence
scope: Source-bound cloud performance causality, measured selective changes and retained negative experiments; no owner-hardware acceptance
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../operations/web-performance-lab.md, ../../operations/web-threading.md]
---

# WEB-PERFORMANCE-LAB-001 — causal findings and integration handoff

**Research / Draft-HOLD.** The evidence separates native work, browser callback
delivery, actual Rapier steps, rendering, texture preparation/admission and memory
capacity. It does not support a single universal FPS explanation or a universal
worker count. No material law, fixed quantum, persistence format, body identity,
Rapier scheduler owner or browser platform default was changed.

The most defensible implemented optimisation is a bounded shader-code digest
cache in the existing observation path. Native and actual Firefox/Chromium
microbenchmarks preserve all 91 dictionary/mutation checks and reduce this API's
warm median elapsed cost by approximately 71–76%. General dry-column and
zero-stored-Water experiments improve dry fixtures but retain wet-workload
regressions, so both remain disabled by default. The palette shader candidate
also remains unpromoted: pixel equality passed, consistent performance benefit
did not. Application-level qualification is recorded separately below.

This mission used one principal and exactly three specialist agents: native/WASM,
browser scheduling/threading, and rendering/upload/memory. Work began at
WEB-RENAISSANCE-002 source `83f68cca90dc3b221eed54a39c63d74be24ebdf4`.
[Draft PR #830](https://github.com/techrote/cybersand/pull/830) is a laboratory
handoff to [#824](https://github.com/techrote/cybersand/pull/824), not a replacement
integration branch or final owner evaluator. The owner's integration branch has
continued moving independently; select changes rather than assuming this frozen
intake should replace it.

## Reading map

| Section | What it establishes |
|---|---|
| Evidence and measurement contracts | Which source, runtime and original receipts support each conclusion. |
| Native and WASM envelopes | Native tick costs, worker scaling, sparse activity, sleep and cold/tail behavior. |
| Browser causality and scheduling | Why cheaper native ticks may not improve wall progression or presentation. |
| Rapier and actor coupling | Actual solver-step costs separated from native work around moving and sleeping bodies. |
| Rendering and upload | Exact pixel/byte checks, submission costs, preparation costs and negative shader results. |
| Memory and world adoption | Capacity reuse, preparation/storage scaling and the limits of leak evidence. |
| Changes, experiments and qualification | Selective improvements, rejected variants and reproducible regression protection. |
| Integration and physical evaluation | What the integration owner can consume and which claims still require physical hardware. |

## Evidence and measurement contracts

The initial native campaign is source `f70455b5`; the comprehensive current Web
baseline is `7aa12f43`. These are independently sealed snapshots. A later harness
can analyze an earlier export, but its Git commit never becomes that application's
source identity. Artifact ZIP digests, original file hashes, compiler commands,
compiled payload hashes, source manifests and experiment ordering are retained.

| Evidence class | Principal original run | Scope |
|---|---|---|
| Native core, instrumentation overhead and sparse rollover | [46552376103](https://github.com/techrote/cybersand/actions/runs/46552376103) | 144 ordinary rows, 144 instrumented rows, 12 additional rollover rows; 48 equal-work comparison groups. |
| Current compatibility and pthread core | [46559615117](https://github.com/techrote/cybersand/actions/runs/46559615117) | 312 complete original rows across both profiles and compatibility compiler experiments; 156 distribution groups. |
| Ordinary full browser application | Same current run | Both Firefox/Windows and Chromium/Linux, each compatibility and threaded; empty, authored Wave512 and real actor episodes. |
| Rendering, RG8 upload and repeated replacement | Same current run | Isolated actual WebGL apparatus and 18 replacements in each application profile. |
| Existing browser worker sweep and pacing controls | [46562598488](https://github.com/techrote/cybersand/actions/runs/46562598488) | Successful threaded reference/pacing episodes; original compatibility admission failure retained. |
| Balanced dry-column experiment | [46562519244](https://github.com/techrote/cybersand/actions/runs/46562519244) | Native ABBA/BAAB and both WASM profiles, with future-state witnesses. |
| Conservative dry-world experiment | [46565428539](https://github.com/techrote/cybersand/actions/runs/46565428539) | Separate default-off certificate, equal-work campaigns and additional carrier/deposit witnesses. |
| Clean diagnostic-cache qualification | [46564557340](https://github.com/techrote/cybersand/actions/runs/46564557340) | One frozen isolated PCK, native and actual browser correctness/timing. |

The [registered corpus](../../../tools/web/performance_lab_corpus.json) has twelve
finite workloads: empty/near-empty512, Wave512, representative1024, a separately
identified Current1024 control, identical active islands at 512/1024/2048,
dense2048, an active material front, resting1024 and a native-mask control.
Native masks are explicitly not Rapier bodies. The ordinary browser actor
fixture supplies real Rapier work separately.

Command admission, World tick and observation are separate clocks. Optional
compile-time instrumentation splits World metadata/boundaries, pressure, Wave,
activity collection, core gathering, job preparation, material dispatch, merge
and finishing work. Wave phases and worker task/wait spans are nested; they are
not additional disjoint pieces to add to the enclosing tick. Browser Workbench,
render exchange/copy, upload, Rapier and observation section timings have their
own lifetimes and sampling cadence.

Every retained timing series carries median, nearest-rank p95/p99 and maximum
where available. Native distributions retain every measured tick. Full-browser
phase distributions sample the latest completed values at nominal 500 ms;
they are not every-tick traces. Browser RAF/timer/Long Task histories retain
their own raw samples and explicitly disclose ring truncation. Sixteen dense or
upload samples cannot establish a robust population p99: their p99 is the
observed maximum. A single input witness is not a latency distribution.

Semantic native ticks/s, actual actor steps/s, physics callbacks/s, process
callbacks/s, engine drawn frames/s and RAF opportunities remain separate.
At the configured 60 Hz material quantum, 10 completed native ticks/s corresponds
to one sixth of the nominal material schedule. Unpaced core capacities above
60 ticks/s do not mean that the application automatically accelerates its game
clock. No physical scanout or independent real-time game-clock instrument was
available.

Within a runtime, fixed work requires matching terminal versioned physical,
legacy state and content hashes. Across native64 and WASM32, physical/content
hashes agree for all twelve initial fixtures; the legacy hash differs because it
hashes a `size_t` field at the platform's native width. The unchanged physical
hash uses explicit-width fields. This is documented in
[cross-runtime-hash-audit.json](cross-runtime-hash-audit.json), rather than hiding
a mismatch or changing save/hash contracts to make a benchmark pass.

## Native and WASM envelopes

The table below uses the ordinary-counter **compatibility Node WASM** campaign
at `7aa12f43`. It excludes Godot, Rapier, browser callbacks, texture upload and
drawing. Native tick elapsed distributions and completed-work wall rates are
different statistics; rate is not computed as the reciprocal of median tick.
The rate column is nearest-rank p50 over two complete-window rates (the lower
of the two), whereas tick quantiles pool the measured ticks. Dense groups have
32 pooled samples, 16 per repetition; their p99 is still the observed maximum.

| Fixture | Tick p50 ms | p95 ms | p99 ms | Max ms | Semantic ticks/s |
|---|---:|---:|---:|---:|---:|
| empty512 | 0.0062 | 0.0124 | 0.0148 | 0.0229 | 72609.43 |
| near-empty512 | 1.2201 | 1.9420 | 1.9738 | 1.9836 | 733.18 |
| wave512 | 7.1024 | 7.2306 | 7.3529 | 8.2836 | 141.24 |
| representative1024 | 59.6668 | 62.9048 | 64.0795 | 64.3215 | 16.66 |
| current-mixed1024 | 10.0106 | 10.4036 | 10.5315 | 10.7604 | 98.71 |
| sparse512 | 2.2451 | 2.6198 | 3.3798 | 3.7640 | 425.91 |
| sparse1024 | 2.2564 | 2.6112 | 2.7272 | 3.9061 | 423.74 |
| sparse2048 | 2.3137 | 2.6438 | 3.9894 | 4.2174 | 411.48 |
| dense2048 | 254.8474 | 258.5576 | 260.0475 | 260.0475 | 3.89 |
| active-front512 | 12.2463 | 12.6791 | 13.1253 | 13.6656 | 81.16 |
| resting1024 | 0.0076 | 0.0208 | 0.0468 | 1.0859 | 44101.16 |
| masked-wave512 | 11.5074 | 11.7190 | 11.7944 | 12.8832 | 86.11 |

These workloads explain why a single world dimension does not predict useful
throughput. Active representative1024 and dense2048 are substantial simulation
work. Sparse2048 is a different class: its enclosed active island has the same
two active chunks and 768 generic visited-cell operations as the smaller sparse
cases. The compatibility tick medians remain around 2.25–2.31 ms across the three
extents, rather than growing sixteenfold with world area. Their registered
warm horizons differ, so the dedicated equal-horizon rollover experiment is the
stronger comparison for tails.

Generic visited-cell counts are not all simulation activity. Wave512 can report
zero generic material visits while the Wave solver dominates its tick. Receipts
therefore retain active blocks/chunks, scheduled cores, solved Wave chunks/tasks,
material quantities and actual work counters separately. They do not relabel
generic visits as a unique count of all active cells.

In the first native instrumented campaign, active Wave fixtures spent roughly
83–94% of their one-worker time in Wave. Current1024 spent about 97% in material
dispatch. Changing the Water solver family would change the laws being measured;
the Current fixture is a labeled control, not an optimisation claim.

### Worker envelope

Within the current **threaded Node WASM** host, four workers help the heavier
fixtures, while two suit several lighter ones. Six show no consistent advantage.

| Fixture | 1 worker p50 ms | 2 workers | 4 workers | 6 workers |
|---|---:|---:|---:|---:|
| wave512 | 9.631 | 5.996 | 5.465 | 5.908 |
| representative1024 | 74.046 | 41.612 | 34.501 | 35.642 |
| dense2048 | 322.502 | 172.207 | 146.660 | 147.482 |
| current-mixed1024 | 14.475 | 8.004 | 7.504 | 7.665 |
| near-empty512 | 1.514 | 1.161 | 1.399 | 1.510 |
| sparse2048 | 2.925 | 2.042 | 2.176 | 2.331 |

These are genuine one/two/four/six worker core experiments. The standalone
harness sets `parallel_job_threshold=2`, versus the production default of 8;
its envelope therefore includes that explicit task-granularity choice. The full browser's
existing policy instead clamps a request for six to four on its four-logical-CPU
hosts. That browser request is not evidence about six simultaneously used native
workers. Compatibility and pthread core jobs also ran on different AWS/Azure
hosts; their one-worker difference cannot be attributed solely to pthread
machinery.

Pool receipts supply actual dispatch counts, task counts, first-task delays,
completion tails, owner waits and overlapping task elapsed spans. For example,
Wave512 uses about ten dispatches and 68 tasks per tick at four workers; summed
first-task delays and completion tails rise at six. Dense2048's task elapsed-span
sum rises from about 569 to 780 ms while owner wait stays about 145–148 ms. These
overlapping wall intervals include preemption and do not measure CPU occupancy.
They support the observed saturation without inventing utilization percentages.

![Worker scaling and cold-versus-warm native tick envelopes](performance-envelopes.svg)

The chart's [input data](envelope-figure-data.json) binds its original summaries;
[plot-envelopes.py](plot-envelopes.py) regenerates it without running workloads.

### Sleep, first use and rare area-dependent work

Resting1024 reaches zero active and solved Wave chunks. Its current compatibility
warm tick median is about 7.6 microseconds, while its cold first tick is orders of
magnitude larger. Construction, first tick, explicit warmup and steady samples
remain separate in every core receipt. Browser launcher, first-world admission,
Water import/apply and first observed actor progress are separate intervals too.

Sleep does not remove all area-dependent tails. At update-epoch wrap, existing
`World::begin_tick` clears epoch bytes across every allocated cell. The first
reset occurs at completed tick256, then every255 ticks. A common one-cold +100
warmup +120 measured run ends at 221 and misses it. The dedicated300-tick sparse
campaign measured `begin_metadata` at 0.158/0.739/3.124 ms for512/1024/2048 at that
first wrap, while adjacent ticks were roughly 0.001/0.001/0.006 ms. This is a
confirmed periodic capacity-related tail, not evidence that ordinary sparse work
scales with the full world every tick.

Detailed core/cold/barrier distributions, storage counters and compiler
comparisons are in [wasm-core-7aa-results.md](wasm-core-7aa-results.md), its
[machine-readable results](wasm-core-7aa-results.json), and the compressed full
[distribution groups](wasm-core-7aa-distributions.json.gz). Earlier native
distributions are retained in [baseline-metrics.json](baseline-metrics.json) and
[baseline-phase-quantiles.csv](baseline-phase-quantiles.csv).

## Browser causality and scheduling

The strongest presentation isolation uses a paused empty World. Native ticks,
simulation revision and upload serial stay constant, while only viewport size
changes in large/small/small/large order. Current Firefox compatibility process
delivery is21.28/47.49/46.76/21.34 callbacks/s. Chromium compatibility gives
2.59/9.18/10.63/3.80. Native simulation and new texture uploads cannot explain that
within-World effect. Pixel area, presentation and UI layout/draw work remain in
the changed path; this does not isolate a single GPU shader instruction.

Running Wave has a different limiting balance. The first large/small windows
show these independent counters:

| Browser/profile | Large: native ticks/s | Process/s | Engine drawn/s | Small: native ticks/s | Process/s | Engine drawn/s |
|---|---:|---:|---:|---:|---:|---:|
| firefox/compat | 10.26 | 5.13 | 5.13 | 10.89 | 5.44 | 5.44 |
| firefox/threaded | 11.10 | 5.55 | 5.55 | 13.01 | 6.51 | 6.51 |
| chromium/compat | 5.82 | 2.91 | 2.91 | 16.84 | 8.42 | 8.42 |
| chromium/threaded | 10.02 | 5.01 | 5.01 | 26.60 | 13.30 | 13.30 |

The browser recipe imports64,266 Water cells through the actual file chooser and
acknowledges Wave configuration. Its reservoir geometry matches the core recipe,
but authorable ReinforcedConcrete58 replaces the core's legacy Wall1. They are
related workloads with different material identities and must not be treated as
equal native initial state. Running viewport windows also evolve over time;
their order alone is weaker causal evidence than the paused isolation.

The existing private reference sweep provides a separate same-host worker
experiment. On Firefox, the960-world native median falls405.84→188.52 ms from one
to four workers, with wall progress rising2.36→4.90 ticks/s. Chromium's corresponding
native median falls98.43→64.58 ms, but wall progress stays7.24→7.25 ticks/s.
Native parallelism helps the primitive while callback/presentation cadence can
remain limiting. Reference order is1/2/4/6/Auto, not ABBA, and its terminal
authored-level hash is a narrower oracle than the standalone physical-state hash.

Public catch-up controls make the rate distinction visible without changing the
fixed quantum. In the existing threaded pacing fixture, Chromium's1/2/8-step
limits yield about 1.92/3.88/15.43 semantic ticks/s while process delivery remains
about 1.9 callbacks/s. Firefox yields12.99/24.84/59.57 ticks/s while process
delivery is12.99/12.42/10.93. More completed fixed steps are distinct from more
presentation frames. A larger burst also changes uninterrupted work and evolving
state reached within a wall interval; no new scheduling default was selected.

Cooperative yielding between complete ticks is measured and useful, but cannot
preempt an atomic tick already in progress. The Firefox one-worker960 reference
recorded a447.3 ms maximum native tick. Splitting that authoritative operation
requires an owner contract beyond this lab. Timers and RAF record actual delays;
they do not turn a requested8-second measurement into exactly8seconds when the
event loop finishes late.

Input witnesses use a trusted ordinary pause event, a copied pause-state change
and two subsequent RAF callbacks. Listener-to-witness-plus-two-RAF was238–654 ms
across the four Firefox empty/Wave episodes and 526–1336 ms across Chromium's
episodes. Separate event-timestamp-to-listener delays are also retained. These
are one episode per report and include nominal500 ms observation delay; they
are not physical input-to-photon measurements or latency percentiles. Firefox
did not expose the Long Tasks API, which remains unavailable rather than zero.

The external scheduling probe's paused OFF/ON/ON/OFF comparison showed no
consistent slowdown in its two windows per arm. That does not prove zero
perturbation. The application's own observer was substantial: empty running
window medians were about 8–14 ms in Chromium and 59–77 ms in Firefox per nominal
500 ms publication. Test-only control collection is part of these totals;
shader provenance is also collected by the ordinary Web observation path.

All64 ordinary/actor windows,20 threaded reference rows, six pacing conditions,
timing tails and exact original identities are retained in
[hosted-browser-analysis.md](hosted-browser-analysis.md) and
[hosted-browser-summary.json](hosted-browser-summary.json).

## Rapier and actor coupling

The ordinary Setup-v2 imports create zero or eight actual passive barrel bodies
over the same512 floor/walls. Falling, awake contacts and natural sleep are
observed through existing owned RIDs. The apparatus does not force sleep,
enable extra contact monitoring or mutate physics directly. All four
browser/profile runs observed contacts and natural sleep; every retained
observation in each sleep window classified all eight bodies as sleeping.

In Firefox compatibility, falling/contact native tick medians were about 68.22/
63.66 ms, versus0.32/0.22 ms for actual Rapier steps. The sleep window retained
about 35.08 ms native ticks versus0.18 ms Rapier steps. Across all profiles,
sleep-window Rapier medians were0.05–0.18 ms while native medians were8.58–35.08 ms.
This fixture therefore attributes most of its measured phase cost to native and
host coupling work, rather than the Rapier solver alone.

Sleeping bodies did not imply a sleeping native World: four active native blocks
remained at both endpoints. The admitted policy kept healthy Wave enabled with
two substeps despite zero stored Water. This is a concrete target for a later
matched-host actor A/B of the disabled dry-world candidate. It is not evidence
that the candidate has already improved actor throughput, nor permission to
remove body/native exchanges or change sleep laws.

First observed actor progress includes UI admission and publication delay. This
mission does not claim to have isolated the first Rapier allocator/solver-use
cost from all other cold work. Native obstacle masks and actual Rapier bodies
remain separate evidence classes throughout.

## Rendering and upload

The actual WebGL shader experiment passed23 exact raster cases, including
material/coverage witnesses, blend0/0.5/1/1.25 and clipped fractional views.
Six complete ABBA blocks produced24 timing arms and 576 measured callback
intervals. Candidate callback-mean changes ranged from about 6.1% better to 7.6%
worse, with severe within-block variation and a682.4 ms maximum callback interval.
CPU draw submission medians were about 0.1–0.2 ms; GPU timers were unavailable.
The production shader remains unchanged. Pixel correctness alone does not
establish a performance win.

The independent upload apparatus uses the product's RG8, two-byte-per-cell
format. Three warmups and 16 updates per extent are followed by separately timed
validation readback. All six initial/final byte and SHA256 checks passed with
no format conversion.

| Extent | RG8 payload | Synthetic preparation median / p95 | Texture update API median / p95 | Final validation readback |
|---|---:|---:|---:|---:|
| 512² | 0.5 MiB | 0.80 /2.20 ms | 0.10 /0.70 ms | 457.00 ms |
| 1024² | 2 MiB | 3.95 /7.20 ms | 0.40 /1.30 ms | 463.00 ms |
| 2048² | 8 MiB | 14.85 /25.40 ms | 1.40 /4.40 ms | 498.20 ms |

Preparation here is synthetic GDScript payload/Image generation, not native
World rendering. `ImageTexture.update` measures CPU API admission, not completed
GPU transfer or bandwidth. Readback can synchronize queued graphics work and
copy bytes; its hundreds of milliseconds remain outside upload windows. A
stale application's `upload_last_ms` is not a new transfer unless its upload
serial advances. The paused viewport comparison explicitly observes no such
advance.

No dirty-rectangle implementation was promoted. The evidence supports measuring
changed coverage and preparation/copy work before selecting it; a mostly changing
Water surface may erase its advantage. Full-application UI, optional overlays
and framebuffer draw costs also remain larger scopes than the isolated palette
quad. See [hosted-7aa-render-memory.md](hosted-7aa-render-memory.md), the
[observed summary](hosted-7aa-observed-summary.json) and its exact retained
[original-receipt manifest](render-receipts/hosted-7aa/original-receipt-manifest.json).

## Memory and world adoption

Both profiles completed18/18 replacement samples: three rounds of Current and
Wave at 512/1024/2048. All28 host checks passed per profile. Actual resolution
was one native worker in compatibility and four in threaded, under the existing
Auto policy. Both used Chromium141.0.7390.37. Each sample includes default World
construction, candidate/predecessor overlap, adoption, three yielded native
ticks, full render copy and retirement.

| Profile | Capacity before replacement episode | Capacity after each complete round | First-to-third retired delta |
|---|---:|---:|---:|
| Compatibility | 120,586,240 bytes | 466,223,104 bytes (444.625 MiB) | 0 bytes |
| Threaded | 144,703,488 bytes | 518,782,976 bytes (494.750 MiB) | 0 bytes |

This demonstrates reuse of the allocated linear-memory envelope through the
three rounds. It does not prove absence of a leak: a small leak could fit within
retained capacity. Godot tracked-allocation readings were raw zero and correctly
became null/unavailable. Live native bytes, browser RSS and physically committed
or resident pages were not observed. Initial configured memory, addressable
capacity, partial World storage and process memory must not be interchanged.

The replacement records also separate activity from preparation/storage. At
tick3, Current has 8 active chunks/40 scheduled cores/2,889 generic visits at every
extent; Wave has 7/38/2,049. Yet resident chunks grow36/100/324 and resident cell
storage grows5.91/16.41/53.17 MB. Those are partial native storage counters,
not total live allocation. Repeated compatibility preparation grows from roughly
64–68 ms to 198–202 ms for Current512→2048, and 88 ms to 312–321 ms for Wave.
Avoiding unnecessary default1024 construction is a possible future admission
investigation; this lab did not change its lifetime or state contracts.

The largest logical replacement sample was520.955 ms compatibility and 470.019 ms
threaded. These contain multiple operations and yields; they are not maximum
uninterrupted tasks or single native ticks. Cancellation remains bounded between
logical samples rather than forcibly interrupting authoritative construction.
Longer endurance, repeated full reload and allocator/lifetime profiling are still
needed for a comprehensive leak or fragmentation verdict.

## Changes, experiments and qualification

### Selectively consumable changes

The source-only diagnostic cache is commit
[`7d58049e`](https://github.com/techrote/cybersand/commit/7d58049e0e47247154bb725cb498d16471a73e3d).
It keeps at most two exact code/digest pairs, avoids hashing the same source
twice, and reads the actual backing-file digest on every call. It retains no
Shader, RID or body identity. Path changes, independent file edits, source/variant
mutations, returned-dictionary mutation and 32 temporary source revisions are
covered by the91checks. Exact baseline/candidate dictionaries match in all
native and clean browser arms. Web-efficient ABBA medians were4.05/1.1/1.0/4.0 ms
in Chromium and 36/10/10.5/36 ms in Firefox. This is a measured diagnostic API
improvement; it is not a71–76% game/FPS improvement.

The compatibility reference repair is separate commit
[`0e2a6f9`](https://github.com/techrote/cybersand/commit/0e2a6f9f79e384224656ab32b379bc486bfe73a2).
Pinned Godot rejected an untyped ternary `[1]` branch assigned to `Array[int]`
before the probe published progress. Explicit typed initialization preserves
the same one-worker compatibility and 1/2/4/6/Auto threaded requests. The original
failed browser timeout and exact local failing/fixed microcases remain evidence.

The measurement apparatus is consumable independently: corpus/build/strict
runner/reducer, opt-in native clocks, interleaved coordination, bounded browser
sampling, ordinary actor/Water admission, renderer/upload staging and repeated
replacement probes. The Node forced-exit capture repair uses retained regular
files instead of a POSIX pipe, preserving large JSON and timeout prefixes.
Originally truncated receipts are still failed originals. All experimental
native macros stay absent from ordinary product builds.

### Retained negative and mixed experiments

| Experiment | Evidence and disposition |
|---|---|
| Initial per-column dry arithmetic skip | Exact state/future witnesses pass; dry gains coexist with roughly 5% dense native regressions. Rejected as a default. |
| Short-circuit per-column revision | 232 unique native/WASM receipts and 328/1416 future-state checks pass. ABBA confirms near-empty gains but wet regressions remain. Disabled. |
| Whole-world zero-stored-Water certificate | Removes per-cell certificate accumulation;232 receipts and 328/1416/291witness gates pass. Native dry gains14.60%/8.32% at 1/4 workers coexist with dense regressions2.90%/1.75%; compatibility also has an11% inactive-Current shift. Disabled. |
| Settled-history shader bypass | 23 pixel cases pass; complete timing blocks include regressions and large variation. Shader unchanged. |
| O2, LTO and SIMD | All12 compatibility correctness groups pass per variant. O2 improves near-empty about 8% but worsens Current about 11.5%; LTO/SIMD active results are small and mixed. Compiler defaults unchanged. |
| Additional workers | Useful workload-dependent saturation evidence; no global Auto/platform-policy change. |

The [per-column results](dry-column-interleaved-results.md),
[dry-world proof](dry-world-certificate.md) and
[dry-world results](dry-world-interleaved-results.md) retain the complete
comparisons and qualifications.

The dry-world proof relies on the exact integer stored-Water quantity ledger,
including paused/masked cells and compressed carrier mass. Boundary deposits
complete before task execution; the owner does not mutate the ledger during
column/flux/apply barriers. Untimed qualification independently scans actual
gathered masses. It retains gather, head, flux, metadata and quiet-state work.
The new witnesses cover parcel-only admission followed by deposit, wet/paused/
erased/resumed worlds and one-unit/compressed Water. A historical flux witness
does not by itself prove simultaneous zero visible quantity plus retained
nonzero flux; the records do not claim that stronger condition.

### Regression protection and limits

Strict finite/type/runtime/instrumentation/count/clock checks reject malformed
receipts. Interleaving preserves every scheduled original, including failures;
missing rows cannot disappear into a favorable aggregate. Terminal hashes and
future activation witnesses test more than a visually empty final screenshot.
Thirty Python performance contracts and 16browser/fixture contracts pass, alongside
the native pool's19,944 timing-envelope and 509 lifetime checks from intake.
Timing remains descriptive; no tight hosted-CI speed threshold was introduced.

The epoch/capacity tail, dry/wet regressions, unsupported GPU/Long Task/live-memory
counters, failed local browser launches, truncated Node output and failed
provenance packaging are retained. An executor restart interrupted local access;
recovered source bytes and original artifact ZIP hashes were subsequently
verified. Reconstruction was never relabeled as a prior execution pass.

### Application-level qualification in progress

[Run 46569550351](https://github.com/techrote/cybersand/actions/runs/46569550351)
at `245ee32ba875680ef3fdd79d4a8296f985340403` rebuilds the compatibility
native module and complete sealed application from its current source. Separate
Firefox and Chromium jobs compare retained7aa baseline and candidate in fresh
paused A/B/B/A arms, with the same extent, efficient shader provenance, renderer,
canvas and external harness. A separate Firefox job exercises the repaired
compatibility reference/pacing route. These results are pending at this
checkpoint; the already-qualified isolated API benefit is not a claim that these
application tests passed.

## Integration and physical evaluation

WEB-RENAISSANCE-002 should consume the cache and compatibility-probe repair as
small separate changes, then select measurement tooling as needed. The lab's
default-off dry experiments and preserved shader patch are research inputs,
not a request to adopt every file or merge this branch wholesale. Source-pinned
material-catalogue compatibility records refer to this lab's actual ancestry;
another cherry-pick topology needs its own reviewed source record.

For 1024, separate sparse/resting feasibility from active mixed/Wave cost. For
2048, the useful target is responsive admission and presentation of sparse work,
with explicit dense stress limits. Do not require dense2048 to be60FPS or imply
that less frequent drawing changes its fixed simulation quantum. Native work,
host callback opportunities and actual visual cadence need separate budgets.

The [physical A/B protocol](physical-ab-protocol.md) is a supplement for the
integration owner. It fixes source and payload seals, browser/version/driver,
world recipe, quality, tick horizon, balanced ordering, cold/warm intervals and
separate input/render/memory evidence. The ordinary runner now accepts an
explicit default-backend request; software remains its cloud default. A default
request is not proof of hardware acceleration: inspect the actual renderer.
Playwright's supported Firefox build and an owner-approved stock-browser route
remain different execution choices.

No owner physical Windows/Firefox/TITAN RTX measurement was available. Hosted
Firefox used a software Windows adapter; Chromium used ANGLE/SwiftShader. The
successful source-bound results establish cloud causality and consumable changes,
not owner-machine acceptance, final browser policy or permission to merge.
