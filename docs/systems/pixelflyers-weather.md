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
Density affects aerodynamics and never changes aircraft inertial mass. Samples
publish `wind` and its equivalent `velocity` alias as ambient world velocity;
neither is aircraft-relative flow.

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

Transport is an explicit configuration choice. A fresh legacy aerodynamic
configuration without a `transport` dictionary keeps its analytical field and
shared clock but does not update clouds, puffs or their rendering buffers. The
new expedition presets author that dictionary with `enabled: true`; existing
explicit transport choices remain effective. Every newly captured shared-weather
configuration records the effective choice. Earlier shared-weather v1/v2 saves
without the dictionary retain their historical implicit-enabled meaning during
reconstruction, so active retained clouds and puffs are not silently disabled.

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
particle and vector visibility and opacity are presentation controls. Wind
vectors remain available when transport is disabled: requesting them samples only
the analytical field and never activates cloud textures or puff populations.
Closing that diagnostic overlay returns to the inactive presentation path.
The optional v1 `transport` settings control enabled state, cloud cover, humidity proxy,
normalized cloud-layer height/depth and puff capacity. Scalars never replace
native temperature or material rules.

## Reconstruction and failure

The existing Workbench save envelope can contain the version-2 component
snapshot: exact configuration, shared seconds, world dimensions, focus and
`transient_policy: retain_active_region`. A bounded `regional_state` preserves
all 512 retained scalar cells, active puff identity/position/velocity/radius/
quantity/heat/age, emitter credit and lifetime, finite wind-source history,
transport-cache samples and pending cache invalidation. The derived cache is
retained because rebuilding it at a different phase could change the next two
transport ticks. These are copied semantic values, not opaque physics state.

Every nested field has explicit shape, finite range, capacity and common-clock
checks. JSON integer-looking values and StringName keys are compared by their
bounded numeric/string meaning; integer/range/capacity validation remains strict.
A new owner is completely prepared before publication. Diagnostic counters restart
at reconstruction; they are not part of physical weather continuation.

New v2 regional snapshots also carry `seconds_ieee754`, exactly eight bytes
encoded as sixteen lowercase hexadecimal characters, alongside the readable
numeric seconds. The pinned engine can parse a full-precision decimal clock one
float64 ULP away from its original value. Reconstruction uses the exact scalar;
validation accepts the numeric field only if it equals the decoded scalar or
that scalar's deterministic Godot JSON round-trip representation. Nonfinite,
out-of-range, malformed or mismatched clock values are refused without replacing
the accepted owner. There is no numeric tolerance. Earlier v1/v2 snapshots
without this optional witness retain their existing numeric-clock admission.

Version-1 snapshots remain supported with their declared
`restart_local_procedural_state` policy. `reconfigure` preserves seconds/focus and
intentionally uses that restart policy when changing weather laws. Aircraft
replacement with unchanged weather must keep the existing shared owner.
`validate_snapshot` checks the bounded copied state without allocating cloud grids.
Evicted remote state is still absent; no remote weather history is invented.

Invalid reconfiguration/restore preserves the accepted owner. A failed transport
step quarantines it: earlier components may have advanced, so the failed update
is neither a completed tick nor a rollback. Explicit reconstruction is required.
No opaque physics state or competing general save format is introduced.

## Qualification scope

`test_atmosphere_runtime.gd` covers reference field parity, all presets, shared
multi-consumer time, pause, source admission/expiry, bounded 1,200-cells/s regional
traversal, nonzero-epoch reconstruction and refused replacements. Retained donor
cloud/plume/cache/source-bridge suites remain under `tests/atmosphere_lab`.

The initial and continuity specialist checkpoints use the pinned Godot 4.7 Linux
engine in a script-only project. `test_weather_continuity.gd` round-trips live
clouds, twenty-five puffs, two emitters and two finite wind sources through JSON,
then compares 240 further host steps: scalar bytes remain identical, puff IDs and
motion agree within 0.00001 cells and queried air differences are zero in the
recorded same-runtime specimen. Malformed nested state is refused without
replacing accepted weather; v1 continuation and explicit retuning are exercised. It does not qualify ordinary coupled host wiring, combined
flight, Windows, rendered appearance or owner feel. Those require the integration
campaign and actual application captures.


`test_weather_population.gd` fills 512- and 2,048-puff pools alongside all 32
finite wind sources, checks capacity refusals, reconstructed population counts,
source-budget continuity and complete old-owner retirement through weak references.
Identical local motion at different outer world widths produces identical local
cloud state and cache work; this is atmospheric locality evidence, not a claim
that the native World supports the larger synthetic extent.

The recorded shared-host dense-pool timings retain substantial tail costs: with
32 simultaneous finite disturbances the 512-puff specimen had a 22.2 ms p95 and
32.3 ms maximum weather update; the 2,048-puff specimen had a 24.5 ms p95 and
24.9 ms maximum. These concurrent script-only runs exclude rendering, native
World and aircraft physics and establish neither owner hardware throughput nor a
matched performance improvement. Ordinary capacity remains 512 puffs.

`test_weather_view.gd` checks camera/content mapping, padded texture reuse, zoom
refresh, visibility and lifetime cleanup without advancing weather. It uses the
headless engine, so pixel appearance remains a rendered-application gate.

### Ordinary-save precision correction

The combined Workbench reconstruction exposed two representation differences:
default JSON serialization truncated tiny retained heat values, and one authored
primitive coordinate parsed one float64 ULP away from the original float32
`Vector2` value. The host manifest must serialize full precision. Atmosphere
configuration now canonicalizes only authored Wind Lab primitive vector arrays
to the exact `Vector2` precision already used by donor sampling; scalar
coefficients and legacy field settings retain their previous precision. Restore
compares those canonical spatial values with no numeric tolerance. The focused
regression proves exact accepted snapshot equivalence and unchanged actual donor
wind samples across 28 point/time pairs. This is representation repair, not a
relaxed physical continuation gate.

### Moving propulsion observations

`flight_source_bridge.gd` translates eight copied fields (`id`, `position`,
`point_velocity`, `wind`, `thrust`, `reference_thrust`, `propulsion_fraction`,
`interval_ticks`) into acknowledged finite exhaust bursts. Its caller supplies
actual applied thrust, actual application-point world velocity and one to fifteen
elapsed shared 30 Hz weather ticks. The adapter owns no recurring emitter or
clock. A new observation can use the same engine identity at a new location;
there is no emission left running at an obsolete aircraft position.

Plume transport already adds ambient wind. The adapter therefore supplies the
residual `point_velocity - wind - thrust_direction * exhaust_speed`, with the
explicit game exhaust speed bounded to 12–36 cells/s and the donor residual
velocity capped at 320 cells/s. Receipts expose requested/admitted residuals and
whether velocity was discarded. This is a visual suspended proxy approximation,
not exhaust momentum conservation. Powered partial propulsion support adds smoke;
zero applied thrust or zero propulsion support produces no powered emission.
Admission may be partial and never rolls back already acknowledged puffs.

The pinned-engine `test_flight_sources.gd` passes 82 assertions, including exact
first-tick horizontal transport with wind counted once, moving source identity,
finite emission after observations stop, invalid copied values and capacity-limited
partial admission. Actual host cadence and application-point observations remain
the ordinary session's responsibility.

### Rendered integration findings

The first real cloud-layer application capture on 2026-12-02 showed transported
clouds in the actual viewport (10,375 of 19,240 sampled world pixels changed when
weather visibility was toggled), with 60 completed Rapier steps and 61 native
steps. The gate correctly failed visible exhaust: the initial host adapter used
transparent clean-engine heat and repeated a still-active stationary emitter
identity, giving one refused observation. The finite moving-burst adapter above
addresses that application-level emission contract.

Visual inspection also exposed the padded cloud texture tinting the letterbox
outside the world content. Rendering now crops the retained halo texture to the
actual content rectangle; puffs/rain are bounded to the same rectangle. Cloud
optical coverage uses a small density threshold and stronger bounded opacity to
make scalar cloud banks readable. This changes presentation only. CPU cloud-build
and draw-submission timings are separate diagnostics, not GPU completion/FPS.
The headless view contract passes 86 assertions; the additional actual application
gallery checks rendered world changes and unchanged letterboxes independently.

The refined three-scene gallery passed on the combined Linux application with
the pinned engine and real Compatibility rendering through Mesa llvmpipe. Each
8,192-by-1,024 scene completed 60 actual Rapier steps and 61 native steps. Powered
SKYLINE and CANYON RUN each admitted twenty moving exhaust puffs without source
refusals; their puff-only visibility comparisons changed 81 and 62 sampled pixels.
The unpowered THERMAL FRONTIER glider produced no exhaust or puff-only pixel
change. Cloud visibility changed 13,206, 12,712 and 9,006 of 26,352 sampled world
pixels respectively; no sampled letterbox pixel changed. Each scene retained all
six near/middle/far GPU material-history probes, and teardown joined the worker.

Paired readback holds the ordinary camera framing as well as physics and weather
time, because paused follow-camera smoothing would otherwise contaminate pixel
differences with moving terrain. A bounded presentation exposure makes admitted
exhaust readable while preserving donor mass, decay and extinction samples;
transparent clean-engine heat remains invisible. All three final PNGs were
visually inspected. They show actual cellular aircraft, transported cloud banks
and faint moving engine trails within the native landscape view.

This specialist capture used a frozen copy of the combined working tree plus the
renderer/test change, with engine, native library, test and capture hashes. It is
local integration evidence, not final immutable-head Linux/Windows qualification,
an owner-hardware frame-rate result or physical owner acceptance. The existing
eight-capture flight gate remains separate and unchanged. Exact measurements,
source scope and retained failed attempts are recorded in
`../research/pixelflyers/evidence/weather/beta-rendered-2026-12-02.json`.

### Legacy workload attribution

The two hosted Windows checkpoints retained a mixed-workload regression from
52.69 to 37.51 completed physical steps/s, while observed native means remained
6.24 and 6.37 ms. Inspection found that the legacy `gusts` configuration silently
enabled transported clouds through a default value. A focused 600-step pinned
Linux specimen reproduced that admission and measured mean weather update and
cloud presentation-preparation costs of 867 and 912 microseconds. Explicitly
disabled transport took approximately 5 and 2 microseconds in the same specimen.
The opt-in correction measured approximately 3 and 1 microseconds for the fresh
legacy configuration, with exact analytical wind parity. These concurrent-host
component measurements exclude native World, Rapier and GPU completion. They
identify unintended work; they do not establish that it explains the whole
Windows throughput difference or prove a final end-to-end performance recovery.

The retained findings and post-correction semantic qualification are recorded in
`../research/pixelflyers/evidence/weather/beta-transport-optin-2026-12-02.json`.
The reproducible diagnostic is
`godot/tests/pixelflyers/measure_legacy_weather.gd`; its receipt records the exact
engine, fixture and sampled-module SHA-256 identities. Run it with the pinned
engine and `--headless --path godot --script res://tests/pixelflyers/measure_legacy_weather.gd`.
It compares the implicit legacy
configuration with an explicitly disabled control; timings are measurements and
are not pass/fail latency thresholds.
