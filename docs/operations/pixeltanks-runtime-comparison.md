---
title: PixelTanks runtime generation comparison
status: Current
document-kind: guide
scope: Source-bound ordinary PixelTanks generation comparison; headless CPU evidence only
canonical-for: [pixeltanks-runtime-comparison]
last-reviewed: 2026-12-02
related-documents: [pixeltanks-evaluation.md, terramechanics-lab-evaluation.md, ../systems/pixeltanks.md]
---

# PixelTanks runtime generation comparison

The neutral observer in `tools/pixeltanks/compare_runtime.py` and
`tools/pixeltanks/compare_runtime.gd` compares the original Genesis source
`0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8` with a frozen Mechanogenesis checkout.
It loads each checkout's ordinary PixelTanks runtime through its own `res://`
tree. No product code, physics law, counter or terrain implementation is
backported to the baseline.

This is a generation comparison. Genesis retains its original `sampled`
locomotion and legacy material displacement; Mechanogenesis uses the selected
`raycast_virtual` mechanism and native regional soil. Mechanical and workload
differences remain visible in the actual vehicle definitions, body populations,
material receipts, motion, warnings and stage measurements. This apparatus does
not reopen the locomotion architecture decision.

## Source and runtime admission

Use two isolated, committed checkouts. Do not benchmark an integration checkout
while another worker is editing it. The runner rejects a non-Genesis baseline,
uncommitted product sources in source-qualified mode, missing producer native
receipts, mismatched compiled input inventories or native bytes, an engine other
than pinned Godot `4.7.stable.official.5b4e0cb0f`, and a different repaired Rapier.
The native inventory includes `native/experiments/terramechanics`; it is compiled
into Mechanogenesis and cannot be omitted from source custody.

The original Linux baseline was recovered from Actions run `46553340580`,
artifact `15443888292`: ZIP SHA256
`fb6dd143a699813aaec6a3b75a4469561ed00ba46c20c524cccbc3656a4d82df`, native
SHA256 `a80f331cb444e6d4df1d66e6d26e4f18317fa1584894f4e7c3e22fb4db672a18`.
Its producer receipt binds all 119 native inputs. Five non-native PowerShell
working-tree files differed only in CRLF normalization; their Git blobs and
normalized bytes matched the original broad build inventory. Retain the downloaded
producer receipt and original qualification separately from a new comparison.

Both Linux projects must contain the existing repaired Rapier addon 0.35.2 /
Rapier2D 0.35.1 binary SHA256
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
The runner also validates each project's retained repair provenance. It never
downloads or replaces a backend.

A native receipt may have an earlier source commit than the current GDScript
checkout only when its complete native input inventory and binary still match
exactly. Both identities are retained. Current product sources and observer
sources and the pinned engine are hashed before and after the campaign. Tracked
resource bytes, including images/fonts/audio and existing import sidecars, are
included. Deleted tracked sources remain dirty inputs; a missing file cannot
silently disappear from the source inventory. Newly generated import sidecars
and the engine import cache remain outputs rather than source. A mutation invalidates the
comparison; failed evidence is preserved. `--development-unqualified` permits
local investigation with an unreceipted developer binary, and labels the report
accordingly. It supplies no production runtime or platform qualification.

## Matched workloads

The default matrix contains 27 pairs: flat ground and the original suspension
proving course at 1024 × 512, the original Traverse at 8192 × 1024, one/two/four
Scout machines, and idle/drive/loaded drive. A fresh process owns every case.
Baseline and candidate process order alternate. `--repeat` retains repeated pairs
independently. Workers, requested turns, input demand and crop schedule match.

The flat fixture removes the suspension course's above-ground obstacles through
the native authoring API before any ticks. Traverse starts the controlled Scout
in its original Sand beds; distant unattended machines occupy the original wet
sediment, granular slope and quarry regions. Initial placement uses the existing
vehicle semantic reconstruction API before physical progress. Constructor scene
transforms must be published first, and the first actual semantic step checks that
the authored pose survived. No physical poses are assigned during measurement.

The complete authored material-ID map is fingerprinted once through bounded
native crops outside measurement. Matching map hashes and spawn positions are
required for a pair. This fingerprint does not separately compare temperature
or state bytes; those retain each source's authored defaults. There are no
per-turn full-world copies.

Loaded cases fit two actual authored mass units to every Scout. Mechanogenesis
uses finite constructor stock; Genesis uses its original pre-run ballast setter.
The observer verifies actual ballast, mass and inertia and records them. No
replenishment, release or native cargo lifecycle is claimed by this workload.
Only the selected machine receives driving controls. All retained machines
continue through the ordinary coupled runtime.

## Measurements and retained limits

Every successful call must advance the runtime semantic count, the actual native
World tick index and the Rapier bridge's completed manual-step counter by exactly
one. Attempted or omitted ticks cannot stand in for completed work. A successful
process exit without an explicit completion receipt, a script error even at zero
exit status, mismatched counts or an incomplete timing series is rejected.

The observer times the entire synchronous `runtime.step` call externally,
including observation/history/redraw bookkeeping. Original Genesis's internal
`step_ms` ends earlier; it is retained for diagnosis and excluded from matched
full-call ratios. Native, direct Rapier, material and collider stage timings are
reported independently with median, nearest-rank p95/p99 and maximum. Additional
Mechanogenesis machinery, locomotion and projection stages remain absent on the
baseline, rather than being silently zero-filled.

Measured wall progress includes the same 512 × 288 cropped presentation update
schedule and periodic event-loop service. The runner retains cold configuration,
fixture authoring, fingerprint, fleet spawn, first semantic call and teardown
costs separately. Godot static allocator bytes are labelled separately from
sampled process RSS/working set, which includes native and Rapier allocations.
RSS is sampled every 50 ms by phase; shorter peaks can be missed. No GPU memory,
renderer FPS or physical-owner performance claim follows from headless results.

Completed timing workloads can still contain a stalled machine. Net displacement
and the final sixty-turn displacement are reported, and low progress remains an
explicit traversal warning. A benchmark execution pass is not a combined gameplay
or traversal acceptance. Body instance identities must retire during ordinary
runtime close. Failed cases, long tails, source drift and changed workload scope
remain in the output; the runner never overwrites an existing evidence directory.

## Invocation

From the candidate source tree, with installed source-matching native binaries:

```sh
python3 tools/pixeltanks/compare_runtime.py \
  --godot /path/to/pinned/Godot \
  --baseline /path/to/frozen-genesis \
  --candidate /path/to/frozen-mechanogenesis \
  --baseline-receipt /path/to/genesis/actor-candidate.json \
  --candidate-receipt /path/to/mechanogenesis/actor-candidate.json \
  --output /path/to/new-evidence-directory
```

Use repeated `--scene`, `--machines` and `--mode` selectors for a narrower matrix.
The defaults settle 180 turns, warm up for 30, and measure 600 actual turns per
case. `--skip-import` is only for an already imported project; it supplies no
import qualification. All cases isolate application profiles and saves. Run the
evidence admission controls with:

```sh
python3 tools/pixeltanks/compare_runtime_test.py
```

The output contains `comparison.json`, a readable `comparison.md`, both source
inventories, exact retained producer native receipts, every raw process log, case configuration, timing series and case
receipt. Final Windows owner acceptance and ordinary graphical Workshop
qualification remain separate requirements in the
[PixelTanks evaluation guide](pixeltanks-evaluation.md).

## Asynchronous continuation gate

Performance completeness does not establish ordinary file continuation. Run
`godot/tests/pixeltanks/test_mechanogenesis_frame_restore.gd` separately against
the qualified project. It saves and reopens actual moving fleet and loaded
excavator states, then observes real scene and physics frames before resuming a
coupled turn. Pose, motion, cargo, soil history and all three clocks must survive
those observer frames; previous and reconstructed bodies must retire.

Its completion marker is `MECHANOGENESIS_FRAME_RESTORE`; set
`CYBERSAND_MECHANOGENESIS_FRAME_RESTORE_REPORT` to retain the full JSON receipt.
The [dated reconstruction witness](../audits/2026-12-02-mechanogenesis-frame-restoration.md)
preserves the delayed scene-pose overwrite, the intermediate sleep/motion failure
and the exact hosted-native correction run. This semantic continuation gate does
not serialize or claim exact continuation of opaque solver caches.

## Stage 3 measured predecessor

The [2 December stage 3 comparison](../audits/2026-12-02-mechanogenesis-stage3-runtime-comparison.md)
retains both full 27-pair matrices and a narrow four-worker follow-up for published
`ba30caa8`. All 112 processes completed their independent owner counts and source
checks. The report preserves slower outcomes, large-world native costs, fleet
traffic, a tipped proving endpoint and incomplete loaded-soil diagnostics.
Its actual physical traces match between repeats and across the four compared
worker configurations. A later braking correction requires a fresh final-source
matrix; these predecessor timings must not be relabelled as that result.
