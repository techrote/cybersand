---
title: Web performance lab renderer and memory evidence
status: Current
document-kind: evidence
scope: Isolated palette rendering, rejected optimisation, memory receipt guards and replacement apparatus
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../operations/web-performance-lab.md, render-memory-summary.json]
---

# Renderer and memory investigation

**Hosted follow-up:** Source `7aa12f4393c093304c96c2404069780439c3de67`
subsequently completed 23 Web pixel comparisons, 24 draw timing arms,
RG8 upload at 512/1024/2048, and 18 replacements in each native Web profile.
The [hosted results and source-bound receipts](hosted-7aa-render-memory.md)
update the pending hosted qualifications below. The shader remains on hold.
The following local and partial-run results remain retained as historical
evidence and are not replaced by the later run.

**Research / Draft-HOLD. The shader candidate is not promoted.** Exact raster
comparisons passed on native software OpenGL and actual Chromium WebGL2.
Timing evidence is mixed, and the longer Web experiment crashed after seven
timing rows. The production palette shader remains unchanged. The
[machine-readable summary](render-memory-summary.json) and
[original-receipt manifest](render-receipts/receipt-manifest.json) retain
successful comparisons, regressions, incomplete rows and source identities.

These are shared-cloud measurements. They do not establish owner Windows,
Firefox or TITAN RTX performance. No native simulation, Rapier, Workbench or
whole-application throughput claim follows from an isolated raster test.

## Source and measurement boundaries

The baseline is WEB-RENAISSANCE-002 source
`83f68cca90dc3b221eed54a39c63d74be24ebdf4`. Its palette shader has SHA256
`cfa8158749e7ab5094dbff0d0f383d8533f0d3a410e4e45553a29d0b28bc2b9a`.
The proposed shader has SHA256
`3a12e2b090e51094814914e5328c4e166a5cc1767116b938743f2fce76bf7a84`.
The [small source patch](settled-history-candidate.patch) and
[candidate receipt](settled-history-candidate.json) preserve it independently
of production. The patch moves previous-plane lookup and classification behind
the Web condition `inside_view && snapshot_blend != 1.0`. Every other weight,
including diagnostic extrapolation at 1.25, retains the historical path.
Neither owned textures nor publication ownership changes.

The apparatus copies the actual palette and material LUT into an isolated
Godot project, creates RG8 current/previous planes and draws into a SubViewport
using production Web shader defines. This measures offscreen raster and frame
callbacks, excluding final canvas composition, physical display presentation,
application overlays and UI. It loads no native World or Rapier extension.
Stable textures are uploaded before each arm; timed intervals contain no
intentional texture update. This experiment does not independently time upload
bandwidth.

The native executable is pinned Godot 4.7, SHA256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
The renderer reports `llvmpipe (LLVM 19.1.7, 256 bits)`, using OpenGL through
an isolated Xorg dummy display. The Web experiment uses actual Godot 4.7
JS/WASM engine files retained from compatibility export source
`e3b76fd4a500c9671946823a6c67f74bd314b685`. Every engine file is hashed in the
[Web input manifest](render-receipts/web-source-manifest.json). Only those
unchanged engine files are inherited. The donor application PCK, native/Rapier
extensions and evaluator acceptance are not inherited.

The corrected isolated Web PCK has SHA256
`ff2cffd05b0eeab40e1abae48830adcda95092e3cc786395967ed09c21c0e851`.
The measured Web probe has SHA256
`792cce6feef3f11792bf2955e97519713e32a27c08e015bbcd48382b542f1ea3`.
Native runs used earlier probe revisions. Their manifests and compact
reproduction patches are retained beside the receipts, so those revisions
remain distinguishable from the later Web fixture.

## Raster equivalence observed

[Native raster parity](render-receipts/native-parity-01.json) passed 19 exact
RGBA8 comparisons. The timing campaign independently repeated those 19
comparisons, producing 19 distinct baseline hashes. The matrix includes all
132 material identities, varied condition bytes, sparse content, Water
coverage/history, blend weights 0, 0.5, 1 and 1.25, three Water visual modes,
and a clipped view with fractional camera origin. These are rendered-pixel
comparisons, rather than algebraic equivalence alone.

The corrected [Chromium run](render-receipts/chromium-parity-02.json) passed
23 comparisons in 4.923 seconds on Chromium 141.0.7390.37 with SwiftShader:
2,260,992 RGBA8 components, zero differences, 19 distinct baseline rasters.
The additional four cases distinguish ordinary empty current/previous planes
from an empty current plane with Water history. Distinct raster witnesses
prevent an identical fallback image from masquerading as parity. Browser
script, shader and page errors are fatal to the host runner's success result.

All completed comparisons used efficient palette mode. Detailed-mode,
Firefox, real GPU and whole-product visual qualification remain pending.
An exact finite corpus result is not universal shader-equivalence proof.

## Draw timing and rejection decision

Native arms use stable 512-by-512 input textures and a 960-by-540 SubViewport,
eight warmup frames and 48 measured frames, in baseline/candidate/candidate/
baseline (ABBA) order. Receipts contain every sample, median, nearest-rank
p95/p99 and maximum for callback intervals and available renderer timers.
With 48 samples p99 equals the maximum; it is not a well-estimated population
tail. Readback and receipt publication occur outside measured windows.

These are **frame-callback interval medians in milliseconds**, not native tick
times or completed physical display frames. Arm order exposes time drift.

| Fixture | Baseline A1 | Candidate B1 | Candidate B2 | Baseline A2 |
| --- | ---: | ---: | ---: | ---: |
| Empty current, Water history | 11.763 | 16.828 | 23.465 | 16.569 |
| Sparse material area | 7.236 | 6.439 | 5.931 | 6.491 |
| Water | 12.746 | 8.728 | 8.537 | 10.632 |
| Dense mixed materials | 9.775 | 6.976 | 7.635 | 9.322 |
| Water at blend 0.5 | 15.845 | 14.989 | 15.479 | 11.851 |

The [complete native receipt](render-receipts/native-abba-01.json) names the
first fixture `empty`; the earlier implementation populated its previous plane
with Water. The summary identifies it as `empty_after_water` without rewriting
the original receipt. The later Web fixture names both cases explicitly.

Reported GPU timer medians, in ABBA order, were 7.770/8.647/9.609/9.513 ms for
empty-after-Water, 4.792/3.706/3.649/4.062 ms for sparse,
10.035/6.452/6.564/8.527 ms for Water, 7.258/4.381/4.391/6.942 ms for dense,
and 10.536/11.913/11.527/9.629 ms for blending Water. These are software
backend observations. They overlap frame intervals and cannot be added as
disjoint costs.

Water and dense controls improved in this native block. Empty-after-Water
regressed; blend-0.5 Water showed no robust improvement. The
[execution receipt](render-receipts/native-abba-01-execution.json) records
one-minute host load rising from 4.04 to 8.09 during the 36.524-second campaign.
Other workloads share the host. Compiler layout, backend behavior and host
contention remain possible explanations; this block does not separate them.

The longer [Web attempt](render-receipts/chromium-abba-02.json) crashed after
43.968 seconds. Its preserved original prefix contains 23 passing parity rows
and seven timing rows. Ordinary-empty ABBA medians were
77.60/72.15/92.65/84.35 ms. Sparse retained 77.30/62.45/75.15 ms and lacks its
last baseline. GPU timers were unavailable and remain null. The empty block
does not establish a stable gain; sparse cannot establish a complete A/B.
The crash cause is unassigned. No memory or driver diagnosis is inferred solely
from that failure.

Large callback intervals can therefore occur in a cloud Web renderer with no
simulation or Rapier present. This does not quantify the full application's
rendering, scheduling, upload or simulation cost. The mixed/incomplete evidence
supports retaining the hypothesis and leaving production unchanged.

## Failed apparatus attempts

The first editor `--export-pack` attempt exited 137 before producing an export.
A bounded raw-source PCKPacker path was then used. Its first PCK omitted the
Godot global script class cache, causing an explicit loader error. The
[first browser report](render-receipts/chromium-abba-01.json) records that error
and a page crash; its [supervisor receipt](render-receipts/chromium-abba-01-abort.json)
marks termination without any accepted trial. This is not a performance pass.

The corrected staging helper includes the required LUT class cache entry,
and the packer verifies manifested inputs before writing a new PCK. The host
runner now retains original cumulative receipts at publication boundaries
and terminates on a page crash. This preserved the later seven-row prefix.
Publication never occurs inside a measured draw window.

## Separate texture upload API qualification

The independent [`web_upload_lab.gd`](../../../godot/tests/web_upload_lab.gd)
entry keeps the historically measured draw probe unchanged. It defaults to
the product's RG8 format (two bytes per cell), with RGBA8 as an optional
four-byte control. It creates known payloads at 512, 1024 and 2048, records cold
image/texture creation, then
performs three warmup and sixteen measured updates per size. Every update
changes the complete payload and four corner markers, reuses one Image and
ImageTexture, and waits for two draw callbacks before the next update. A small
128-by-128 SubViewport samples the texture. These callbacks bound submission
cadence; they are not GPU completion fences. Initial and final full-texture
readbacks compare every byte and SHA256 outside the measured update interval.

The [actual native RG8 run](render-receipts/native-upload-rg8-01.json) passed
all six initial/final full-byte and SHA256 readbacks with observed RG8 format
and no conversion. Its [execution receipt](render-receipts/native-upload-rg8-01-execution.json)
records 1.921 seconds and unchanged one-minute load at 2.09. Its observations
were:

| Side | RG8 payload | Warm preparation median (ms) | Update API median (ms) | Update API p95 / max (ms) | Final readback API (ms) |
| --- | ---: | ---: | ---: | ---: | ---: |
| 512 | 0.5 MiB | 0.372 | 0.220 | 0.622 | 0.071 |
| 1024 | 2 MiB | 1.364 | 0.319 | 1.047 | 0.768 |
| 2048 | 8 MiB | 9.423 | 1.039 | 5.451 | 3.151 |

The separately measured [RGBA8 control](render-receipts/native-upload-01.json) passed all six
readbacks on pinned Godot 4.7 / llvmpipe OpenGL. Its
[execution receipt](render-receipts/native-upload-01-execution.json) records
2.533 seconds and unchanged one-minute host load at 3.63. The driver warned
that changing V-Sync mode was unsupported. All clocks below are milliseconds.

| Side | Payload | Warm preparation median | Update API median | Update API p95 / max | Final readback API |
| --- | ---: | ---: | ---: | ---: | ---: |
| 512 | 1 MiB | 0.698 | 0.240 | 0.380 | 0.364 |
| 1024 | 4 MiB | 2.768 | 0.431 | 0.488 | 0.978 |
| 2048 | 16 MiB | 18.880 | 2.675 | 4.300 | 10.430 |

Preparation includes allocating/filling the known synthetic payload and
`Image.set_data`; the payload fill dominates this fixture's preparation.
The API clock measures the elapsed `ImageTexture.update` call, not transfer
completion or a physical GPU bandwidth limit. Readback can include waiting for
earlier GPU work and copying its results. Its clock remains separate.

Cold creation is retained separately: initial payload preparation was
6.200/3.797/96.416 ms and texture creation was 3.715/1.215/51.392 ms for the
three sizes. These are single first-use observations in size order, not stable
population estimates or complete product startup times. Raw warm samples,
median, p95, p99 and maximum remain in the original receipt. Sixteen samples
put both p95 and p99 at the sample maximum.

These are native software-backend qualifications. They do not establish browser
GPU upload performance, and the two format runs are not an interleaved A/B
campaign. RG8 matches product byte layout, but synthetic payload preparation
still does not measure the native render-packet producer or the product's
image preparation. The originally measured RGBA8 source is preserved
[byte for byte](render-receipts/upload-rgba8-probe.gd); the later selectable
format probe has a separate source hash. The new probe reports requested and
observed readback formats. Any conversion produces a separately labeled
witness and cannot pass its strict raw-byte gate. Hosted Web replay of the same
entry remains a distinct evidence class. A headless control explicitly refused
upload qualification, with [its original receipt](render-receipts/upload-headless-refusal-01.json)
retained.

## Memory replacement and guard qualification

The new opt-in
[`web_memory_replacement_probe.gd`](../../../godot/scripts/web_memory_replacement_probe.gd)
reuses the admitted private native fixture from `web_memory_probe.gd`. It runs
two to six rounds of Current and Wave at 512, 1024 and 2048. Each sample retains
default 1024 constructor cost, candidate/predecessor overlap, adoption, three
native ticks separated by process-frame yields, full native render-packet copy
and retirement. The probe creates no GPU texture or ordinary session. Default
three-round execution comprises 18 replacements.

The API is `run(tree, rounds=3, progress=Callable(), cancelled=Callable())`.
Invalid rounds and early cancellation return before native class resolution
or construction. Cancellation and a 600-second budget are checked between
logical samples. Atomic constructor, adoption, tick and render-copy calls
cannot be preempted by this wrapper. The receipt reports its largest sample
wall duration and identity; this includes yields and is not maximum
uninterrupted browser work. Each progress event copies bounded metadata and
only a newly completed sample. It never republishes the growing sample
history. Publication overhead is accumulated separately, with the previous
completed count/cost visible in each event.

| Observation | What it establishes | What it does not establish |
| --- | --- | --- |
| WASM linear-memory capacity | Current addressable linear buffer size | Live bytes, physically committed/resident pages, browser RSS |
| WASM maximum | Exposed growth ceiling | Current allocation or residency |
| Godot static memory counter | Allocations tracked by Godot in that build | Every C++ allocator, JavaScript heap or driver allocation |
| Capacity after equivalent retirement | Reuse/growth trend | Proven unreachable-allocation leak |

Missing, zero, negative, nonintegral or nonfinite counters normalize to null
while retaining raw observations. A delta requires two available endpoints;
missing readings cannot manufacture allocation growth or decline. Only
complete rounds enter the retirement trend. The report counts intentionally
retained sample receipts, whose allocations can rise during a campaign.
Fragmentation, caches and reuse remain possible explanations for capacity
growth.

The latest [guard receipt](render-receipts/memory-guards-03.json) records
**54 checks, zero failures**, under pinned Godot 4.7 with actual production
dependencies in an isolated project without the native extension. It covers
refusal before native resolution, missing-counter handling, legitimate signed
deltas, cancellation, immutable progress snapshots and publication of only
newly completed samples. It does not execute memory endurance. Repeated native
and Web replacement, process RSS and allocation-lifetime leak analysis remain
pending. Earlier 41- and 49-check guard receipts are retained separately.

Product exports compile GDScript and remap source paths. Directly hashing a
missing `.gd` file would not identify exported code. An
[actual retained-PCK check](render-receipts/memory-packed-source-01.json)
qualified the production resolver against the embedded
`res://web-application-source.json`: its original-source declarations and hash
match the served application source seal, and a missing source entry remains
null. Source projects still hash their readable files directly. This metadata
identifies original source inputs, not bytecode bytes. The host independently
verifies the complete export seal and checks the terminal receipt's embedded
manifest hash and commit against that seal.

## Reproduction and next useful experiments

The [staging helper](../../../tools/web/stage_render_lab.py) reads a git-pinned
baseline and accepts an explicit temporary candidate file. Materialize the
baseline shader, apply the retained patch in that temporary location and
verify the candidate hash above. Production need not be edited for staging.

```sh
python3 tools/web/stage_render_lab.py \
  --output /tmp/cybersand-render-stage \
  --engine-runtime-dir /path/to/verified/CyberSand-Web-compat \
  --candidate-shader /tmp/cybersand-palette-candidate.gdshader

/path/to/pinned/Godot_v4.7-stable_linux.x86_64 --headless \
  --path /tmp/cybersand-render-stage --script res://pack_render_lab.gd

node tools/web/run_render_lab_browser.mjs \
  --directory=/tmp/cybersand-render-stage/web \
  --output=/tmp/cybersand-render-parity \
  --browser=chromium --parity-only=true

node tools/web/run_render_lab_browser.mjs \
  --directory=/tmp/cybersand-render-stage/web \
  --output=/tmp/cybersand-render-water \
  --browser=chromium --case=water --frames=16
```

Output directories must be new. Individual fresh-browser cases are `empty`,
`sparse`, `water`, `dense` and `empty_after_water`. Full suites also include
blend-0.5 Water. `--detailed=true` requests separate detailed-mode parity.
Firefox is supported by the runner but unqualified here. Native parity requires
an actual rendering backend; headless drawing is refused. Native arguments
use the probe's `--render-lab-*` interface instead of browser queries.

For the separate upload entry, add `--apparatus upload` to staging, retain the
same bounded pack step, and run the host with `--frames=16 --case=512` (or 1024
or 2048). Omit `--case` for all three. Each invocation starts a fresh browser;
use distinct output directories. RG8 is the default; `--format=rgba8` requests
the optional control. Native upload arguments are
`--upload-lab-output=...`, `--upload-lab-samples=16` and optionally
`--upload-lab-side=512` or `--upload-lab-format=rgba8`. This entry's receipt has schema
`cybersand-web-upload-lab-v1` and `upload_trials`; no `render_trials` are invented.

Next measurements should run bounded per-case ABBA in fresh hosted browsers,
qualify detailed and Firefox rasters, and execute the guarded replacement probe
in both Web profiles. Full application texture preparation, upload submission,
overlays and presentation need separate phase clocks. The current production
full-image patch path, texture ring and desktop blit publisher already exist;
they are not new optimisations from this lab. The desktop blit publisher is
not admitted on Web, so it cannot establish browser upload performance.

The full-application replacement runner accepts a fresh source-bound export
that actually contains the new probe. Older sealed exports are refused before
launching a browser. It serves a verified isolated copy using the existing
cross-origin headers, saves each original sample immediately, retains progress
JSONL and a terminal original receipt, and bounds the owned browser process
group to 900 seconds. Missing terminal results, cancellation or failed samples
prevent a pass. Its optional scheduling observer is off by default.

```sh
python3 tools/web/run_memory_replacement_lab.py \
  --directory /path/to/new/sealed/CyberSand-Web-compat \
  --output /tmp/cybersand-memory-replacements \
  --browser chromium --timeout-seconds 900
```

Use the independently sealed threaded export for the threaded profile. The
runner retains each profile's actual worker count, source hashes, memory
availability and longest logical sample. A 600-second in-application budget
applies between samples; the external deadline also bounds a sample that fails
to yield. Host termination can therefore leave a valid partial receipt rather
than a completed campaign. That prefix must not be presented as a leak result.

A later owner physical A/B should hold scene, camera, state, shader, canvas
dimensions, browser build and profile fixed, with semantic tick and
presentation counters kept separate. Promotion must account for the negative
empty/history and blending controls as well as favorable Water/dense rows.
