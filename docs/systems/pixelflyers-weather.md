---
title: PixelFlyers shared weather
status: Current
document-kind: contract
scope: Ordinary-host atmospheric clock, bounded transport and camera overlay with explicit reconstruction limits
canonical-for: [pixelflyers-shared-weather]
last-reviewed: 2026-12-02
related-documents: [pixelflyers-flight.md, pixelflyers.md, ../operations/pixelflyers-evaluation.md]
---

# PixelFlyers shared weather

## Ownership and clock

`godot/scripts/pixelflyers/atmosphere_runtime.gd` is a RefCounted component driven
by the ordinary coupled host. It owns no processing callback, timer, native World
or aircraft force. `advance(delta, focus, events)` accepts one completed host
step of at most 0.05 seconds; zero delta is an exact no-op, including focus and
source admission. Every aircraft and surface point calls `sample(position)` at
the same accepted semantic seconds. Aircraft creation must not reset this owner.

The existing atmosphere sampler remains the authored mechanical field. Legacy
wind and density results remain unchanged. A separate bounded registry adds only
finite admitted source disturbances, once, capped with total air at 320 cells/s.
Density affects aerodynamics and never changes aircraft inertial mass.

Cloud, plume, source-bridge and transport-cache modules are selectively adopted
from ATMOSPHERE-LAB-001 source `0de20eb8f9fe10a4347bb39a6935f4e1b6f2db78`.
The preflight already supplied its wind module. The integrated owner never runs
the standalone laboratory evaluator. Cloud/plume `restart_at` explicitly rebases
fresh local state to an existing semantic epoch.

## Transport and admission

The common host clock derives sequential 30 Hz source/plume ticks and 10 Hz
scalar steps, without wall-time catch-up. A 209-vector, 64-cell-pitch cache serves
transport only; aircraft air samples remain analytical. Wind-Lab transport uses
a vector-only query matched exactly to the full mechanical sample, avoiding
per-vertex density and telemetry dictionary allocation. Cloud storage has 512
scalar cells at 32-cell pitch. Overlap survives local focus changes, entering
cells use procedural background, and evicted dynamic state is counted/discarded.
Analytical wind remains continuous beyond the active storage window.

Ordinary puff capacity is 512, configurable up to 2,048. Bounds are 32 plume
sources, 32 finite wind sources, 64 component source attempts per 30 Hz tick and
sixteen copied events per host call. Source admission returns accepted/refused
or partial receipts. Earlier successful components of a partially admitted event
remain owned; no rollback is claimed. Off-window puffs retire, and distant
emitter output is discarded without catch-up.

`submit_event` translates copied fire, evaporation, spray, dry-disturbance,
damaged/clean-engine and canopy observations. The caller owns their truth,
identity and cadence. Every receipt reports zero native material writes. These
are atmospheric proxies, not native Water/Smoke/Steam/temperature or fuel.
Clean-engine heat is transparent; visible exhaust requires an admitted exhaust
source. Finite thermals enter smoothly from zero strength at admission.

New `expedition`, `thermal_frontier`, `canyon`, `archipelago`, `storm_front` and
`stratos` presets supply bounded dimension-scaled thermal/ridge/valley/coastal/
gust/downdraft approximations. These are authored fields, not automatic live
terrain reconstruction or calibrated meteorology.

## Presentation

`atmosphere_view.gd` is a transparent Control that ignores mouse input. The host
calls `present(runtime, world_rect, content_rect)` with actual world-camera and
local-pixel rectangles. It never advances weather. A 48-by-30 sampled cloud
texture refreshes once per scalar tick while its padded coverage remains valid;
camera/zoom changes can require fresh coverage. World-space anchoring preserves
motion during panning. Clouds, retained puffs and precipitation share that mapping.

Up to 512 visible puffs draw; excess presentation culling is counted separately
from atmospheric retirement. Optional vectors sample sixty local points. Cloud,
particle and vector visibility and opacity are presentation controls. Optional
v1 `transport` settings control enabled state, cloud cover, humidity proxy,
normalized cloud-layer height/depth and puff capacity. Scalars never replace
native temperature or material rules.

## Reconstruction and failure

The existing Workbench save envelope can contain this component snapshot:
version, exact configuration, shared seconds, world dimensions and focus, plus
`transient_policy: restart_local_procedural_state`. Local anomalies, puffs and
finite source history restart on reconstruction; authored analytical wind keeps
its phase. Remote dynamic weather is not persistent. `reconfigure` preserves
seconds and focus with the same explicit transient restart. `validate_snapshot`
checks the bounded envelope without allocating cloud grids.

Invalid reconfiguration/restore preserves the accepted owner. A failed transport
step quarantines it: earlier components may have advanced, so the failed update
is neither a completed tick nor a rollback. Explicit reconstruction is required.
No opaque physics state or competing general save format is introduced.

## Qualification scope

`test_atmosphere_runtime.gd` covers reference field parity, all presets, shared
multi-consumer time, pause, source admission/expiry, bounded 1,200-cells/s regional
traversal, nonzero-epoch reconstruction and refused replacements. Retained donor
cloud/plume/cache/source-bridge suites remain under `tests/atmosphere_lab`.

The first specialist checkpoint uses the pinned Godot 4.7 Linux engine in a
script-only project. It does not qualify ordinary coupled host wiring, combined
flight, Windows, rendered appearance or owner feel. Those require the integration
campaign and actual application captures.
