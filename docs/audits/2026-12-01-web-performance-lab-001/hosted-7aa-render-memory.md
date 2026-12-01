---
title: Hosted renderer, RG8 upload and repeated memory evidence at 7aa12f4
status: Current
document-kind: evidence
scope: Source-bound hosted Chromium rendering and upload; compatibility and threaded private native replacement
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [render-memory.md, hosted-7aa-observed-summary.json, ../../operations/web-performance-lab.md]
---

# Hosted renderer, upload and memory results

**The hosted campaign completed all three C-lane experiments. The production
palette shader remains unchanged.** Chromium passed 23 shader pixel comparisons
and all 24 draw timing arms. Both native Web profiles completed 18 private world
replacement samples. RG8 texture creation and update passed six strict texture
readback comparisons across 512, 1024 and 2048 extents.

The useful findings are distinct: shader callback timings are too variable to
promote the candidate; the measured CPU upload API is much cheaper than the
separate diagnostic readback in this fixture; and replacement capacity reaches
the same plateau after each of three complete rounds. A capacity plateau is not
proof that all live allocations were released.

The [machine-readable observed summary](hosted-7aa-observed-summary.json)
contains source hashes, all reported distributions, derived ABBA aggregates,
per-sample file hashes, checks and artifact digests. This report supplements the
earlier [local and partial Web evidence](render-memory.md); it does not replace
those original failed, partial or negative observations.

## Evidence identity and scope

All hosted jobs used source
`7aa12f4393c093304c96c2404069780439c3de67` in
[run 46559615117](https://github.com/techrote/cybersand/actions/runs/46559615117).
The runner was Ubuntu 24.04. The isolated draw and upload browsers reported
Chromium **141.0.7390.37**, four logical hardware threads, and ANGLE Vulkan
SwiftShader. Their Godot engine identified itself as
`4.7.stable.official.5b4e0cb0f`.

These are hosted software-rendering results. They establish no performance
result for the owner's Windows, Firefox or TITAN RTX system. The draw apparatus
loads stable synthetic material planes without World, Rapier, Workbench or
product UI. The upload apparatus updates one synthetic RG8 texture. The memory
apparatus executes private native world lifecycles inside each sealed full
application export; it does not upload textures or exercise ordinary gameplay.

| Original uploaded artifact | Immutable ID | Size, bytes |
| --- | ---: | ---: |
| [Renderer and RG8 upload](https://github.com/techrote/cybersand/actions/runs/46559615117/artifacts/15445914386) | 15445914386 | 37,012 |
| [Compatibility replacement](https://github.com/techrote/cybersand/actions/runs/46559615117/artifacts/15445928709) | 15445928709 | 232,571 |
| [Threaded replacement](https://github.com/techrote/cybersand/actions/runs/46559615117/artifacts/15445649176) | 15445649176 | 233,623 |
| [Compatibility application export](https://github.com/techrote/cybersand/actions/runs/46559615117/artifacts/15445712990) | 15445712990 | 30,918,789 |
| [Threaded application export](https://github.com/techrote/cybersand/actions/runs/46559615117/artifacts/15445388829) | 15445388829 | 32,409,704 |

The summary preserves each full SHA256 artifact digest and expiry date.
The first extraction used original JSON printed by the jobs while the
interactive executor was unavailable. Later offline inspection of the original
artifacts filled the browser, worker, host, phase and pixel-parity fields.
No workload was rerun, and the earlier log excerpts remain unchanged.

Six full report/terminal files are retained byte-for-byte in the
[original-receipt manifest](render-receipts/hosted-7aa/original-receipt-manifest.json),
with artifact entries, byte counts and SHA256 values. All 36 individual
memory sample-file hashes were checked; their parsed contents match the
samples in the retained original terminal files. The 96 offline integrity
and consistency checks passed. No absent raw file was reconstructed.
The original renderer report includes all parity rows and raw intervals.

Primary retained excerpts:
[renderer/upload](hosted-7aa-renderer-upload-log-excerpt.log),
[compatibility memory](hosted-7aa-memory-compat-log-excerpt.log), and
[threaded memory](hosted-7aa-memory-threaded-log-excerpt.log).

## Shader candidate: parity passes, promotion remains on hold

The unchanged baseline palette comes from integration source
`83f68cca90dc3b221eed54a39c63d74be24ebdf4`, SHA256
`cfa8158749e7ab5094dbff0d0f383d8533f0d3a410e4e45553a29d0b28bc2b9a`.
The separately staged candidate has SHA256
`3a12e2b090e51094814914e5328c4e166a5cc1767116b938743f2fce76bf7a84`.
The [retained patch](settled-history-candidate.patch) moves previous-plane
sampling and classification behind `inside_view && snapshot_blend != 1.0`
in the Web path. All blend values other than 1.0 retain the historical
calculation inside the view. No product shader edit is part of this decision.

The efficient-palette parity suite covers atlas, water, sparse, empty and
empty-after-water fixtures at blend weights 0, 0.5, 1 and 1.25, plus three water
modes under clipped fractional view coverage. All **23** exact comparisons
passed. The original report records **19 distinct baseline raster hashes**,
above the eight-witness fallback-refusal threshold. Every parity row has zero
differing components and zero maximum component error. Detailed palette and
Firefox raster qualification are outside this run.

Timing used a 512 × 512 plane and 960 × 540 offscreen SubViewport. Each case
ran baseline, candidate, candidate, baseline, with eight warmup callbacks and
24 measured callbacks per arm: **576 measured intervals** across six blocks.
Textures remain stable inside each arm. Readback/hash verification occurs
after the timed interval loop. These are callback intervals and renderer
submission observations, not semantic ticks or physical display FPS.
See the [original draw rows](hosted-7aa-renderer-upload-log-excerpt.log).

| Case | Baseline mean callback interval, ms | Candidate mean, ms | Candidate change | Four observed arm medians in ABBA order, ms |
| --- | ---: | ---: | ---: | --- |
| Empty | 134.86 | 133.20 | −1.23% | 26.20, 30.10, 25.25, 86.50 |
| Sparse | 122.96 | 122.88 | −0.06% | 189.20, 83.85, 171.50, 156.95 |
| Water | 129.51 | 124.88 | −3.57% | 18.45, 173.05, 89.65, 102.70 |
| Dense | 134.30 | 127.98 | −4.71% | 98.60, 26.05, 113.55, 181.90 |
| Empty after water | 141.44 | 132.80 | −6.11% | 187.10, 32.05, 172.00, 198.70 |
| Water blending at 0.5 | 137.59 | 148.10 | +7.64% | 33.95, 26.55, 19.40, 30.15 |

The aggregate means above are calculated from the original equal-length
interval arrays. They are descriptive results of one ordered block per case,
not statistically established speedup estimates. An individual callback
reached **682.4 ms**; medians shift sharply even between the two baseline arms.
Renderer CPU submission medians were approximately 0.1–0.2 ms. Every GPU
timer sample was unavailable; the receipt correctly keeps its distribution
empty/null rather than reporting zero GPU cost.

The blending control also regressed in its mean. This combination of large
callback variance, no GPU-completion timer, mixed direction and only one block
per case is insufficient to promote the candidate. Exact raster agreement
establishes the tested visual witnesses, not a universal shader equivalence
proof. Preserve the patch and the negative evidence for later controlled A/B
qualification.

## RG8 upload: separate preparation, admission, waiting and readback

The [upload probe](https://github.com/techrote/cybersand/blob/7aa12f4393c093304c96c2404069780439c3de67/godot/tests/web_upload_lab.gd)
has SHA256
`6128b484484cb2c607b81d8397acb2cbb016399fff4ffb01c531cac1eb8fc156`.
It uses the product material-plane format, **two bytes per cell in RG8**.
Known synthetic bytes are filled, placed into an Image, passed through
ImageTexture creation/update and actually drawn. Initial and final
texture.get_image readbacks matched the expected complete payload bytes and
SHA256 at all three extents. The observed readback format remained RG8;
no conversion was needed.

A fresh isolated upload browser ran the extents sequentially, with three
warmups and 16 measured updates per extent. It waited for two post-draw
callbacks after every update to bound queuing. First use of each extent is
reported separately, but the second and third extents do not represent a
fresh browser or cold driver. The total isolated runner elapsed time was
6.363 seconds. No native World produced these synthetic pixels.

| Extent | Payload | Warm synthetic preparation median / p95, ms | Update API median, ms | Update API p95 / p99 / max, ms |
| --- | ---: | ---: | ---: | ---: |
| 512 × 512 | 0.5 MiB | 0.80 / 2.20 | 0.10 | 0.70 / 0.70 / 0.70 |
| 1024 × 1024 | 2 MiB | 3.95 / 7.20 | 0.40 | 1.30 / 1.30 / 1.30 |
| 2048 × 2048 | 8 MiB | 14.85 / 25.40 | 1.40 | 4.40 / 4.40 / 4.40 |

Synthetic preparation includes payload generation plus Image preparation.
Its p99 and max equal the displayed p95 at these sample counts. The
Image.set_data portion had a zero median on this observed clock; reported
durations advance in 100 microsecond steps, so zero does not establish
zero work. With only 16 samples, nearest-rank p95 and p99 both select the
maximum. These are bounded smoke distributions, not stable population tails.

The ImageTexture.update clock measures **CPU API admission elapsed time**.
It does not measure GPU transfer completion or bandwidth. The separate two
callback waits had medians 32.55, 28.60 and 16.35 ms. Those waits describe
scheduling and drawing; they are not GPU fences. This apparatus does not
claim that a complete product frame with its actual number of planes and
updates has the same cost.

| Extent | First texture creation API, ms | Initial readback API, ms | Final readback API, ms |
| --- | ---: | ---: | ---: |
| 512 × 512 | 0.50 | 100.20 | 457.00 |
| 1024 × 1024 | 4.40 | 95.40 | 463.00 |
| 2048 × 2048 | 4.70 | 163.00 | 498.20 |

The diagnostic readback is an especially material observer cost in this
hosted fixture. Its API can synchronize prior graphics work and copy bytes;
the experiment does not assign the entire elapsed time to GPU execution.
Readback, hashing and equality are outside the timed update windows. Their
hundreds of milliseconds must not be folded into an “upload time” or native
tick result. The full raw samples, cold-stage clocks, callback waits and
checks are preserved in the [printed upload receipt](hosted-7aa-renderer-upload-log-excerpt.log).

The fixture's WASM addressable capacity after retirement was 38.4375,
55.375 and 104.625 MiB as extents increased. That is capacity growth while
successively exercising larger inputs. It neither establishes a leak nor
measures native live bytes, GPU residency or physical RAM commitment.
No dirty-rectangle, tile or alternative-staging optimization is promoted:
this run measured their full-plane baseline, not their performance.

## Repeated private world replacement: capacity reuse, live use unavailable

Both sealed full application profiles completed three rounds of Current
512/1024/2048 and Wave 512/1024/2048, **18 samples per profile**. Each sample
retains the explicit default 1024 constructor, actual candidate/predecessor
overlap, target adoption, three native ticks separated by process-frame
yields, native full render copy and retirement. This is private diagnostic
work, never an ordinary session scheduling default.

All **28 host checks** passed in each profile. They include source hashes
from the compiled export's embedded source manifest matching the served
seal, the complete bounded corpus, unique fixture identities, each progress
sample retained once, native thread-profile consistency and no runtime
errors. Thus the result does not depend on hashing an absent exported .gd
file. The source manifest identifies original source bytes; it is not a
claim that those bytes equal compiled .gdc content.

| Profile | Completed samples | Capacity after round 1 | After round 2 | After round 3 | First-to-last capacity delta |
| --- | ---: | ---: | ---: | ---: | ---: |
| Compatibility | 18 | 444.625 MiB | 444.625 MiB | 444.625 MiB | 0 bytes |
| Threaded | 18 | 494.750 MiB | 494.750 MiB | 494.750 MiB | 0 bytes |

The measured bytes are respectively **466,223,104** and **518,782,976**.
The reported WASM limit was 2,147,483,648 bytes in both profiles. The raw
Godot tracked-memory field was zero and was normalized to **null/unavailable**,
not zero allocation. Total native live allocation, browser process RSS and
physical committed/resident memory remain unavailable. A narrower resident
cell-storage counter is available, as described below.

This finite experiment supports a narrow observation: the addressable WASM
capacity plateau was reused through these three complete rounds. Allocations
or a small leak could still fit within already allocated capacity.
Fragmentation, caches and intentionally retained diagnostic receipts remain
possible. Neither a no-leak verdict nor a measured leak follows from these
counters. The different profile plateaus are not independently attributed to
workers, stacks or any one allocator.

| Profile | Whole runner elapsed, s | Complete round wall times, s | Largest logical sample, ms | Measured cumulative progress publication, ms |
| --- | ---: | --- | ---: | ---: |
| Compatibility | 9.055 | 1.936, 1.483, 1.483 | 520.955 | 48.150 |
| Threaded | 11.438 | 1.845, 1.299, 1.216 | 470.019 | 55.255 |

These clocks are not native tick throughput. A logical sample includes
three ticks, construction, adoption, render copy, retirement and yielding.
Its wall duration is not the maximum uninterrupted browser task.
Publication cost is measured separately and is cumulative through the
previous completed publication, as the source explicitly reports.
The separate jobs are not an interleaved profile-performance A/B.

The full original reports resolve the earlier printed-subset omissions.
Both used Chromium **141.0.7390.37**, headless with explicit SwiftShader launch
arguments. Browser and OS observations report four logical processors.
The native no-thread runtime reports one logical thread and resolves Auto to
**one worker**. The threaded native runtime reports four and resolves Auto to
**four workers**. Distinct task-claiming participants per dispatch range from
one to four in the threaded samples; that counter is not utilization or a
claim that all workers were continuously busy.

The compatibility VM reports AMD EPYC 9V74; the threaded VM reports AMD
EPYC 9V45. These separate hosts do not form an interleaved worker-count A/B.
Embedded manifest bindings, host observations, launch options and final
browser boundaries are retained in the summary. Original terminal SHA256 values are
`448b0c7e0055802c84639ba3d2a8d6e85963f27c1471b24a3011b50253508e3f`
and
`b3c3c39945d58734e1afeee88e6d0b8a1c81ec9ce95689a433662d364fe0399f`.
See the corresponding [compatibility](hosted-7aa-memory-compat-log-excerpt.log)
and [threaded](hosted-7aa-memory-threaded-log-excerpt.log) excerpts.

## Sparse activity, storage and preparation are separate costs

At completed native tick 3, Current reports **8 active chunks, 40 scheduled
cores and 2,889 visited cells** in every extent and round. Wave reports
**7 active chunks, 38 scheduled cores and 2,049 visited cells**. These are
the original counter names; visited cells are not relabeled as total or
unique active cells.

| Extent | Resident chunks | Reported resident cell storage | Full native render-copy payload |
| --- | ---: | ---: | ---: |
| 512 × 512 | 36 | 5,907,456 bytes | 524,288 bytes |
| 1024 × 1024 | 100 | 16,409,600 bytes | 2,097,152 bytes |
| 2048 × 2048 | 324 | 53,167,104 bytes | 8,388,608 bytes |

This fixture keeps tick-3 active work counters constant as extent increases,
while resident cell storage and the copied render payload grow. It is sparse
activity in an admitted fixture, not dense-2048 throughput. Resident cell
bytes cover a named storage component, not the entire live heap; subtracting
them from WASM capacity would not identify wasted memory.

The source separately times the default 1024 constructor and the world
prepare call. First-sample constructor observations were 46.700 ms in
compatibility and 51.676 ms in threaded. Each sample performs that constructor
even when its target extent differs. The table gives directly measured
prepare clocks; repeated values are medians of only two observations.

| Fixture | Compat first prepare, ms | Compat repeated prepare, ms | Threaded first prepare, ms | Threaded repeated prepare, ms |
| --- | ---: | ---: | ---: | ---: |
| Current 512 | 96.31 | 66.17 | 85.67 | 62.25 |
| Current 1024 | 153.49 | 97.99 | 115.20 | 91.31 |
| Current 2048 | 273.17 | 200.44 | 229.78 | 141.37 |
| Wave 512 | 83.97 | 87.92 | 84.98 | 70.94 |
| Wave 1024 | 133.88 | 136.51 | 120.77 | 117.35 |
| Wave 2048 | 321.79 | 316.40 | 272.13 | 250.61 |

Preparation grows with extent despite unchanged tick-3 activity counters.
This measures world preparation, not native tick time. First-pass differences
do not establish a specific JIT/cache cause, and the different VMs prevent a
causal profile-speed comparison. Do not derive tick or render-copy time by
subtracting these phases from logical-sample wall time: unmeasured work and
browser yields remain.

Capacity before the series was 115 MiB in compatibility and 138 MiB in
threaded; it grew during the first pass to the reported stable plateaus.
All six memory stages for every sample, including candidate/predecessor
overlap, are retained. Final browser JS heap observations are separate,
not automatically additive with WASM capacity, and do not supply total native
live use or process RSS.

## Integration decisions and remaining qualification

WEB-RENAISSANCE-002 can consume the probes and receipt tooling independently
of the retained shader patch. The draw and upload PCKs reuse only the
hash-listed unchanged engine files from the compatibility export; they
inherit no CyberSand native-module, Rapier or evaluator qualification.

The successful deliveries here are causal measurement and reproducible
guards. The production shader remains unchanged. Exact pixel comparison
stays outside timing windows; memory absence stays null; replacement work
remains opt-in, finite and cancellable between logical samples. No native
simulation law, fixed step, persistent state, body identity or save format
changes follow from this lane.

The [physical A/B protocol](physical-ab-protocol.md) supplements the integration
owner's evaluator. The strongest later physical evaluation is a source-identical, interleaved
shader A/B on actual Firefox and the owner's GPU, with efficient and detailed
palette parity, separate callback/CPU/GPU timing, identical viewport size and
complete positive and negative controls. RG8 upload should be repeated with
the same payloads and a native-produced material plane, retaining the
distinction between admission and completion. Longer replacement series need
an observable live-allocation or process-memory counter before any leak
verdict. These are pending tests, not owner results.

The independent isolated-replay workflow is retained as an opt-in tool.
No redundant replay is required to establish the successful hosted results
reported here.
