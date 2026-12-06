---
title: Pixelboats large worlds and native checkpoints
status: Current
document-kind: reference
scope: Draft finite Workbench admission and exact Pixelboats Wave persistence contracts
canonical-for: [pixelboats-large-worlds]
last-reviewed: 2026-12-01
related-documents: [pixelboats.md, ../operations/pixelboats-evaluation.md]
---

# Pixelboats large worlds

The finite Workbench admission contract permits sides of 512 through 8192
cells, aligned to 64 cells, with a maximum area of 8,388,608 cells. Native
historical fixtures retain their existing 256-cell minimum. These limits are
shared by authored setup validation, material baseline files, painting and
native prepared construction. Individual edit budgets remain unchanged.

Pixelboats offers seven presets, labelled as **height × width**: 512×512,
512×768 (legacy), 512×2048, 1024×1024, 1024×2048, 1024×4096 and 1024×8192.
Internal Vector2i values use width first. The default material/condition RG8
CPU image requires 16 MiB at the principal extent, and one RGBA8 GPU plane
requires 32 MiB. Additional native state, history images, GPU staging and
checkpoint storage have separate costs. Regional publication retains full-extent
GPU current/previous targets, so principal rendering requires support for an
8192-wide target. The display witnesses qualify the tested backends; the
renderer does not split the destination into independent smaller textures.

The complete finite canvas remains the physical simulation region. Camera
visibility is not permission to suspend physically active offscreen Water.
Existing sparse native activity, Wave sleeping, dirty rendering packets and
regional hard-surface invalidation remain the intended processing facilities.

## Qualification and evidence scopes

The principal world is selectable through the normal Pixelboats world picker.
Opening the picker reads preferences without constructing the selected world;
the explicit **Create selected world** action performs construction. The
Pixelboats launcher retains the compact legacy inlet entry point.

The seven-canvas native campaign, actual actor admission, complete physical
journey, bounded graphical display and integrated save/reopen are distinct
qualification gates. Native throughput is not render FPS, and the graphical
camera inspection does not substitute for navigating the real vessel.

Candidate four first completed the actual end-to-end principal route on both
hosted platforms, with 122 contiguous internal 64-cell transitions. Its exact
paused voyage check still failed. Candidate five corrected the unchanged paused
mask publication and passed the strict native equality check together with
compact and principal fresh-process UI voyages. Candidate six repeated those
source passes. The final candidate is C8,
`4a86ff073231651fb3a0a6db94e360dbc68f5d6f`; its final source-bound evidence is
recorded in the mission performance comparison and qualification record.
Both original C8 source campaigns passed. Linux completed 16,997 native and
physical journey steps; Windows completed 16,964 of each, reaching the far
harbour at x7984. Each route crossed 122 internal 64-cell boundaries. These
published tick values are already deltas from the captured journey starts;
raw crossing records use absolute counters.

The mandatory graphical witness separately passed ten post-draw landmark views
and continued offscreen owners. The seven-canvas native run passed 4,074 checks,
the actual actor-admission run passed 163 checks with 288 Rapier steps, and the
unchanged-paused-checkpoint regression passed 501 checks. Compact and principal
live voyages reopened in independent processes with exact native bytes/hash at
the paused boundary, then continued real native and physical ticks. The
[source-bound final audit](../audits/pixelboats-renaissance-001/large-world-final-qualification.json)
records these scopes and their limits.

The [performance comparison](../audits/pixelboats-renaissance-001/performance-comparison.md)
retains baseline and intermediate measurements, exact source/runtime identities,
full journey clocks, graphical frame counts, native latency distributions and
persistence costs. Earlier failures remain attributed to their original source.
All seven presets exercise native material packets and actual Rapier owner
admission. Independent graphical Workbench cases cover the compact, legacy and
principal extents; intermediate sizes do not have separate full graphical
journeys. Hosted software rendering does not establish performance on the owner's
Windows 11 / Ryzen 5 5600X / TITAN RTX configuration. The integration remains
Draft/HOLD pending that physical evaluation.

## Exact runtime checkpoint ownership

The simulation worker admits a checkpoint only while paused and after pending
edits and replacement transactions complete. It reuses the existing bounded
capture slot, which fences authoring and World replacement until the main
owner retires the token. Capture runs on the exclusive native owner at a
completed, non-stepping turn. The asynchronous poll never exposes native
World storage.

The schema-1 capsule contains CYPS6 bytes and their SHA-256, the native
physical hash and completed tick, canvas dimensions, exact vessel compartment
grids and water-driver settings and phase. Its maximum native payload is 512 MiB. The versioned outer voyage file is
bounded separately to 576 MiB, plus its 40-byte envelope.
A restore stages all cellular and compartment authority privately, validates
the saved roster and Water-law configuration, then uses the established
prepared-World swap. A refused restore leaves the previous World installed.

The main owner separately restores authored setup, vessel configuration and
Rapier body state at the frozen boundary. Held manoeuvre inputs are neutral
after reopening. Rigid-body contacts and solver caches are reconstructed;
the native checkpoint does not claim an exact Rapier engine snapshot.
Current-law Pixelboats checkpoints are explicitly refused by this Wave
runtime path until a separately qualified complete continuation exists.

World-preserving construction refuses while any native compartment owns
water. Bilge the reservoirs before replacing vessel configuration or retuning
the cellular World. Ordinary painting within the existing owner does not
discard compartments. Explicit full reset and checkpoint load replace both
external and internal authority together. The native check is authoritative
even when the latest main-thread telemetry predates new ingress.

A sparse dirty-patch capacity sized to the reserved finite chunk grid and
halo replaces the historical 64-patch cap. This avoids forcing a full canvas
render publication merely because more than 64 physically active chunks
changed. Full initialization and requested refreshes remain explicit work.

## Pressure-only publication compaction

The explicit `CYBERSAND_RENDER_PENDING_COMPACT=1` experiment adopts the exact
overwrite compactor from presentation donor #948, source
`6829f9eff6c03bf118ed18ededccb804ad6c7f14`. It runs only when the existing pending
byte or rectangle budget would otherwise demand a complete native refresh.
It removes an older rectangle only when a later rectangle overwrites precisely
the same area, preserving chronological overlap, material and condition bytes,
the baseline, serials, generations, immutable publications and acknowledgement
ownership. Failure falls back to the original full-refresh path. The existing
finite-grid budget and the 32,768 absolute rectangle cap remain enforced.
The experiment is disabled by default; adaptive presentation is not adopted.

The principal graphical witness and its compact companion retain the same
180 physical ticks, ten actual camera views, native material probes and offscreen
continuation. Both record frame wall intervals, completed native-step samples,
coupled progress intervals and upload timings with p50/p95/p99, separate semantic
and rendered clocks, memory, pending rectangles/bytes and acknowledgement history.
These observed CPU/renderer clocks are not owner GPU measurements. Exact journal
oracles separately cover R8/RG8, delayed ACKs and immutable prior publications.

## Authored box compilation

Box-only recipes use a vertical-boundary sweep. Each vertical band applies paint
in authored order to sorted horizontal intervals; material zero erases. Equal
adjacent intervals merge, then matching intervals on adjacent bands extend the
same canonical rectangle. The result has the same rectangle order as the
previous cell raster. Brush strokes and inputs exceeding four million bounded
interval operations retain the original raster path. Native construction and
runtime cellular resolution are unchanged.

The witness `godot/tests/test_pixelboats_rectangle_sweep.gd` compares the new
implementation with the retained independent cell-raster oracle for seeded
overlaps, erasure, empty bands, brush fallback, and the actual Long Coast recipe
at every selectable extent. Its timing rows measure authored rectangle
construction only. They do not measure simulation throughput or render FPS.

## Large-world qualification entry point

`godot/tests/test_pixelboats_large_world_native.gd` creates the actual Long Coast
material recipe at all seven presets, advances 64 warm-up and 128 measured native
semantic ticks per preset with active finite-water forcing, checks the material
publication bounds, and edits every internal 64-pixel terrain boundary. It
measures native and render-packet latency separately and refuses a full-world
terrain refresh or material publication during the local-edit checks. The
principal world then makes a value-only binary disk checkpoint and checks exact
native continuation for 16 ticks with four source workers and one restore
worker. This is a bounded qualification run, not a soak test.

Reported cell and Wave side storage are component counts, not process RSS. The
native witness has no rigid bodies and no GPU; its rates must not be presented
as rendered FPS or total gameplay throughput. The complete physical journey and bounded graphical witness use actual Main,
native cellular and Rapier owners; the integrated voyage separately saves and
reopens wet compartments, ballast, trim, payload, equipment and far-edge edits.
Physical Windows evaluation remains a separate owner gate.

