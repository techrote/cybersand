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
Internal Vector2i values use width first. The principal material-ID plane
requires 16 MiB and an RGBA8 plane requires 32 MiB; native simulation,
rendering and checkpoint storage are additional.

The complete finite canvas remains the physical simulation region. Camera
visibility is not permission to suspend physically active offscreen Water.
Existing sparse native activity, Wave sleeping, dirty rendering packets and
regional hard-surface invalidation remain the intended processing facilities.

## Qualification and recovery status

The original local admission implementation passed its standalone native
extent contract and 47 Godot assertions before the first execution-environment
loss. Fresh pinned candidate-2 CI independently exercised the reconstructed
source: the seven-canvas native campaign passed 4,074 checks, and the actual
actor-admission campaign passed 163 checks with 288 Rapier steps across the
seven presets and five vessel profiles. The bounded native campaign includes
exact principal-world disk checkpoint continuation. It does not qualify the
failed candidate-2 full voyage or establish a graphical or owner-hardware pass.
The [pinned native evidence](../audits/pixelboats-renaissance-001/candidate2-native-canvas-ci.json)
retains the exact source, runtime and hosted-job identities, complete timing
rows, explicit qualification limits, and the failed route receipt.

Canvas admission alone does not establish realistic 8192-wide navigation,
frame rates, physical Windows qualification or save/reopen correctness.
Those remain explicit gates for the integrated production candidate.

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
as rendered FPS or total gameplay throughput. Integrated voyage, flooding,
Rapier constraints, and physical Windows evaluation are separate gates.

