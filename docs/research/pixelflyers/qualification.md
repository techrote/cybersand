---
title: PixelFlyers qualification and limitations
status: Current
document-kind: research
scope: Source-bound automatic qualification, measured workload scope and remaining owner evaluation
canonical-for: [pixelflyers-qualification]
last-reviewed: 2026-12-01
related-documents: [../../operations/pixelflyers-programme.md, ../../operations/pixelflyers-evaluation.md, ../../systems/pixelflyers.md]
---

# PixelFlyers — qualification review

**Recommendation at the completed 72f2 checkpoint: AEROGENESIS ACCEPTABLE WITH
LIMITATIONS for owner evaluation. Integration remains Draft/HOLD.** The native
aerial workload combines optional aerodynamics, material geometry and mass,
fragments, real cargo, both principal worlds and a shared-runtime Lab.
Automatic results do not establish owner Windows acceptance or authorize merge.

The tested application source is
`72f2a1b7022e3a3a71c061ba2c25fd018b4847d7`.
Its runtime publication is the immediate four-file child
`8932b7b60542005feb87409d2ab7dd20f9e33faa`.
[Workflow 46554436424](https://github.com/techrote/cybersand/actions/runs/46554436424)
passed Linux qualification, Windows native build, extracted Windows application
and rendered evaluation, and guarded runtime publication.
[Original machine-readable receipts](evidence/checkpoints/72f2-qualified-applications.json)
retain the suite, native, full-host and rendered records. Later candidates must
earn their own receipts; an earlier pass is not silently assigned to new source.

## What the gates establish

Nineteen suites pass on each platform with pinned Godot 4.7 and Rapier 0.35.2.
Windows suites execute inside the normally extracted owner package. Linux uses
the source-built native library. Platform-specific native coupling stress counts
remain explicit. Assertion totals include repeated observations and invariant
checks; they are not counts of independent scenarios.

The full-host suite reports 239 checks on each platform. It starts the actual
launcher/Main scene and uses the native worker, Rapier and PUBPRES. It covers named
save/reopen, recovery, material edits, cargo, environmental failure, temporary-save
cleanup, camera preservation, contact, mixed operation and principal traversal.
Headless input qualification overrides only the window-focus predicate.
No test-authored transform steering is applied during flight.

Ten native executions cover structure, compound capacity, World admission,
payload transfer and the inherited material baseline, each normally and under
ASan/UBSan. The inherited baseline preserves its compiler flags and source order.
Receipts bind executed commands, compiler identity, input/executable hashes,
sanitizer environment and completion markers. Expanded admission tests exercise
the new actual side/area limits.

Eight rendered Windows captures cover the depot, all five Lab tabs and both
principal canvases. Twelve CPU/GPU material probes verify populated principal
textures, beyond allocation. Captures show actual aircraft, native terrain,
navigation and readable controls. The adapter is Microsoft Basic Render Driver
through ANGLE: software Compatibility evidence, not TITAN RTX performance.
Dummy audio is used only for hosted no-device CI, not owner launch.
Lab captures are paused at tick zero and establish layout; they do not establish
live overlay/history animation quality.

## Mechanical evidence

Three force models share aircraft configuration, physical force application and
atmospheric sampling. A common-start 20-second Rapier comparison uses identical
mass, inertia, pose and 160-cell/s initial velocity. Thrust-only falls 7,917.96 cells;
lumped lift descends 243.60; distributed surfaces descend 852.49 and produce
emergent angular response. These are simulation-scale comparisons, not real
aircraft claims or universal catalogue performance. Production archetypes have
separate flight/route tests.

The isolated 18,000-step hover represents 300 simulated seconds. It omits native
World and rendering and is not a long wall-clock soak. The subsequent prepared
ten-aircraft 1,800-step witness has a scoped 4.7.2 compatibility record; its pinned
runtime qualification must be read from that candidate's CI.

Native region changes alter actual occupancy, mass, COM, inertia, colliders,
aerodynamic area and centroids. Wing removal changes subsequent flight.
Impulse witnesses check backend mass after creation, cargo acknowledgement and
thaw. Drop Weight checks mass, linear/angular momentum and kinetic energy when an
independent native component is detached. Tiny fragments retain computed inertia.
Capacity refusal retains ownership instead of silently deleting excess fragments.

PELICAN's nine actual Water cases cover buoyancy/resistance, partial immersion,
damaged floats, ballast and a water-to-air transition. Conventional forward-speed
seaplane takeoff, liquid flooding/slosh and universal damaged stability remain
unqualified. Existing native Fire reactions and actual Water delivery are bounded
material witnesses, not a continuous aircraft thermal solver.

## Terrain contact and mixed operation

WISP starts at 4,000 cells/s against a one-cell native Wall, with clear-space
controls on both axes. Per-step travel is 66.51–66.54 cells, exceeding the complete
38-/11-cell aircraft collider extent. Clear controls cross the plane. Barrier
leading edges peak at 255.97557 and 256.19974 for a barrier spanning 256–257.
The vertical case penetrates about 0.20 cell and does not cross the far face.

This exercises combined native collision response and Rapier shape CCD; it does
not isolate which subsystem prevents crossing. Five in-loop poses plus the final
acknowledged state cover six steps without gaps. The next candidate reads collider
corners from the authoritative RID transform so a final native correction cannot
be obscured by scene-node cache lag.

The integrated 512×512 AEROLAB uses four aircraft and an independent material
fragment: five bodies and 17 body shapes, seeded gusts, real contacts and 256 Water
cells dispensed by NIMBUS. It completes 6,000 physical steps and 6,001 native ticks,
or 100 simulated seconds. All 5,997 observed populations have finite state and all
expected poses. The cargo ledger closes. This does not imply continuous emission
after stock empties or that every aircraft remains airborne.

Windows completes the interval in 115.889 seconds (51.77 semantic steps/wall-second);
Linux takes 149.813 seconds (40.05). Windows Rapier step p50/p95/p99 is
0.119/0.167/0.190 ms; latest worker-turn observations are 7.049/8.169/8.760 ms.
Those last-value timers may describe different worker turns. Tracked Godot
allocation grows about 3.4 MB on Windows: not process RSS or proof of no leaks.
Body/shape ownership and worker teardown have direct assertions.

## Principal worlds and performance

Dimensions below are height × width. Both worlds contain actual terrain,
reservoirs and environmental materials. Measurements keep the authored extent and
ordinary native simulation, without reducing offscreen physical activity.

| Case at 72f2 | Windows physical/native steps | Peak cells/s | Windows elapsed / semantic steps per wall-second | Linux elapsed / semantic steps per wall-second |
|---|---:|---:|---:|---:|
| 1024×8192 SKYLINE, reduced 210 thrust | 1812/1813 | 266.13 | 67.160 s / 26.98 | 65.455 s / 27.68 |
| 1024×8192 SKYLINE, stock 2100 thrust | 561/561 | 846.86 | 27.800 s / 20.18 | 25.897 s / 21.66 |
| 2048×4096 STRATOS, HELIX climb | 270/270 | 548.89 | 17.642 s / 15.30 | 17.153 s / 15.74 |

The stock route starts from rest near x655 and reaches x7865, crossing 113 distinct
64-cell bands. STRATOS gains about 1,500 cells altitude. Every observed route pose
remains available. Both principal 16 MiB material-ID planes save/reopen with
identical hashes.

**The responsive large-world performance target is not established.** These hosted
headless semantic rates are below 60 steps/wall-second and do not measure render
FPS. Earlier 72bdd Windows rates were 35.18 stock and 25.70 vertical; Linux stock
was 22.21. Runner variability, scheduling and native work are not controlled well
enough to attribute the difference. Retain the variance without claiming a proven
regression or optimization.

Maximum worker-turn observations reach about 142–184 ms. These are not native
tick costs. The historical 72bdd `maximum_native_step_ms` key actually holds worker
turn time; source/later labels correct this without rewriting original receipts.
Rendered software-driver texture submissions also show substantial cost; they
cannot predict the owner's GPU.

The next pass preserves the routes and observes fresh native-completion identity,
using a fixed 267-bin histogram and 16 slowest records with explicit missing ticks.
Existing cumulative Wave counters are copied at same-owner endpoints.
Snapshot copy already contains render-exchange/hard-surface packet work; do not
sum these twice. A complete causal trace and measured attribution remain separate
planned work. The uint8 epoch reset is a source-inspected candidate cost, not an
established explanation for an observed tail.

## Persistence, packaging and remaining work

Named Flight snapshots retain evolved material IDs, aircraft cells/components,
resources, ledgers, cargo, atmosphere, rigid motion and detached components at an
accepted pause/transfer boundary. Held inputs are omitted. Reopen starts paused
and preserves camera state; edits retain manual/overview choices. Fresh KESTREL
worlds use the wider 960-cell view.

The inherited World file excludes fractional fluid quantity/overfill, airborne
parcels, cell velocity, pressure, temperature, reaction timers and solver history.
Water IDs restart at policy initial fill. Aircraft inventory persists separately,
but whole-World fluid quantity is not conserved across reopen. The UI and owner
guide state this boundary. It is not replay equivalence.

The GitHub artifact is an outer delivery container holding a distribution ZIP
and checksum. Extract the distribution ZIP, then launch `Start PixelFlyers.cmd`.
The package includes pinned engine, Rapier, native DLL, required VC runtime,
reciprocal tools, sources, controls and diagnostics. Its manifest binds the tested
source. CI tests the actual extracted application and ordinary Windows extraction.
See [the owner guide](../../operations/pixelflyers-evaluation.md).

Remaining production work: target-PC feel/presentation and tail latency; full
fluid/thermal persistence; impact-driven progressive material failure; wider
collider/fragment envelopes; articulated gear; tethers; conventional seaplane
operation/flooding; conservative propulsion wash; and general graphical authoring.
Fuel is not material-backed; energy is explicitly abstract. Weather is analytic,
not CFD. The 2048×8192 stretch canvas is selectable/admitted but lacks the same
full traversal/persistence/rendered qualification as the principal worlds.

The [programme roadmap](../../operations/pixelflyers-programme.md) identifies
existing mechanisms, remaining source areas and qualification obligations.
Owner physical Windows evaluation is the next acceptance gate. Keep PR #820
draft and mainline unchanged.

## Later measured checkpoint: ebe764

[Workflow 46558130924](https://github.com/techrote/cybersand/actions/runs/46558130924)
completes all four PixelFlyers jobs for source
`ebe764370d82e31856bf3f77f6e2b5d9bb5e79f0`, followed by runtime child
`d20df7a2c4aa80f91a21aeff5d5f50944b31dfd0`. The Linux library remains byte-identical;
its new manifest and the Windows runtime are independently verified.

Both platforms pass 251 full-host checks and 95,783 flight assertions. The
additional isolated population runs 1,800 steps / 18,000 aircraft updates with
all ten production airframes, ten bodies and 42 shapes, and returns body/shape/
joint counts exactly to baseline. See [the pinned population record](evidence/flight/mixed-population-pinned-ebe764-2026-12-01.json).

The complete source-bound [Linux profiles](evidence/environment/ebe764-linux-native-profile-analysis.json)
and [Windows profiles](evidence/environment/ebe764-windows-native-profile-analysis.json)
retain four raw profiles, cumulative Wave endpoints and derived checks. Linux
mixed-World throughput is 59.97 semantic steps/wall-second; Windows is 52.27.
Stock SKYLINE is 28.96 / 20.33 and STRATOS is 22.55 / 15.21 respectively.
No simulation algorithm or dimensions were reduced. Hosted variance is not an
optimization claim.

Only 58–70% of native completions were observed by the Linux physical-step
sampler. Its distributions describe those observed completions. All retained
large-world top-16 tails occur during early native ticks; this does not establish
an epoch-reset cause. Cumulative Wave stages cover complete measured intervals,
with column dispatch the largest measured Wave stage. Stage times include worker
dispatch/barriers, so they do not identify pure arithmetic cost. The following
candidate partitions the same routes after the first observed native tick at or
after 90, labels the exact boundary and retains both incomplete-coverage counters.
It does not call that boundary proven sleep or steady state.

The historical column-tiling prototype remains rejected and unavailable; the
native adapter explicitly refuses its switch and a focused test checks refusal.
No rejected implementation is imported or enabled to improve these numbers.

Broader CI separately exposed the missing report-corpus entry and the two named
flight classes absent from the tracked portable script registry. The exact
registry repair matches the SHA-256 of the actual pinned Godot import diff.
[The integration repair record](evidence/checkpoints/integration-bootstrap-review.json)
retains those failures and distinguishes the prepared corrections from subsequent
complete regression passes. Neither strict gate is relaxed.

## Live Lab checkpoint: 3b3d02

Source `3b3d02f8637cc2988b00f53125e26ddfac831a2b` passes all nineteen application suites on Linux and extracted Windows, with 263 full-host checks per platform, 195 input-lifecycle checks, ten native normal/sanitized runs and all 22 manifest / 21 staging unit tests. The original eight-capture Windows rendered gate also passes. The broader documentation and Linux displayed Art gates pass.

The new native-window Lab gate executes 108 checks and correctly fails one: the destination chart is hidden at the paused replacement capture. Actual scripted thrust, Lab focus isolation, held-key exclusion, force/history display, paused sample deduplication, manual release-to-rearm and changed-owner recording boundaries pass. The [original failure receipt](evidence/checkpoints/3b3d02-live-reset-failure.json) retains all observations and exact artifact identity. Runtime publication is skipped; this source has no newly qualified evaluator artifact.

Source review identifies a deferred installation hiding the chart between the ordinary 150 ms HUD refreshes. The following candidate refreshes the existing HUD/chart immediately from the installed owner. It does not step the paused simulation, modify the strict captured-publication checks, or reclassify the failed run as a pass. Independent complete qualification is required.

The [3b3d02 earlier/later profile record](evidence/environment/3b3d02-linux-windows-native-phase-analysis.json) retains both platforms' whole and later distributions, all three Wave endpoints and exact counter partitions. The observed split is native tick 90 or 91, not a proven steady-state boundary. For stock SKYLINE, six measured Wave wall-time scopes average 59.481→6.573 ms/tick on Linux and 146.375→16.021 ms/tick on Windows across those earlier/later intervals. These scopes include dispatch and barriers; sampled native distributions remain incomplete. No algorithm treatment occurred, and cross-run timing changes are not an optimization result. The hosted live rendered history records low single-digit render FPS on Microsoft Basic Render Driver; it cannot establish owner TITAN RTX performance.
