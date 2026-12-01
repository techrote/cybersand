---
title: Atmosphere laboratory wind and terrain-flow primitives
status: Current
document-kind: reference
scope: Draft-HOLD bounded wind implementation, neutral sampling contract, approximations and focused qualification
canonical-for: [atmosphere-lab-wind-primitives]
last-reviewed: 2026-12-01
related-documents: []
---

# Atmosphere laboratory wind and terrain-flow primitives

**Current experimental source / Draft-HOLD:**
[`wind_field.gd`](../../../godot/scripts/atmosphere_lab/wind_field.gd) provides
pointwise atmospheric velocity without a world-sized velocity array. It is
independent of the native material World, Rapier, aircraft forces, the scene tree
and rendering. Integration remains owned by PixelFlyers. Cloud execution does not
establish physical Windows flight feel or production acceptance.

## Representation and research basis

A fixed number of analytic sources makes distant weather cheap: a query evaluates
at most 32 authored plus 32 retained dynamic sources. No atmospheric tile is
allocated by this module, and no update sweeps the 8192-wide world. A caller may
sample a bounded coarse transport grid when many particles need velocity; direct
aircraft queries can continue to use the analytic field.

[Bridson, Hourihan and Nordenstam, *Curl-Noise for Procedural Fluid Flow*
(SIGGRAPH 2007)](https://www.cs.ubc.ca/~rbridson/docs/bridson-siggraph2007-curlnoise.pdf)
describes pointwise procedural velocity and flow primitives as alternatives to a
full fluid simulation, and derives curl-based flow to avoid the artificial sinks
produced by independent velocity noise. This implementation uses an analytic
three-octave trigonometric stream function, **not** the paper's Perlin-noise and
solid-boundary construction. Each octave has
`psi = (amplitude / frequency) * sin(x_phase) * sin(y_phase)` and velocity
`(dpsi/dy, -dpsi/dx)`, so that turbulence term has zero divergence analytically.
Its octave amplitudes sum to the configured turbulence bound.

[NWS turbulence training](https://www.weather.gov/source/zhu/ZHU_Training_Page/turbulence_stuff/turbulence/turbulence.htm)
identifies terrain-generated eddies, windward rising flow, leeward descent and
rotors, and surface-heating convection. Those mechanisms motivate the authored
primitives below; their parameter values are game-unit choices, not measured
meteorological calibration.

The complete combined field is not asserted incompressible: gusts, thermal
columns, shear, terrain approximations, canopy drag and the final speed limit
are intentionally bounded game approximations. There is no pressure solve,
momentum conservation, atmospheric mass ledger or real terrain collision query.

## Neutral query and source contract

Coordinates are game cells; `+y` is down. Time is an explicit integer semantic
tick at 30 Hz, in `0..2147483647`. Rendering callbacks and sample order do not
advance the atmosphere.

| Entry point | Contract |
|---|---|
| `default_config()` | Fresh configuration dictionary with explicit defaults. |
| `configure(config)` | Merge supplied top-level fields into defaults, validate, copy and reset. Invalid proposals preserve all accepted state. |
| `configuration()` | Independent deep copy of accepted authored settings. |
| `velocity(position, tick)` | Local `Vector2` in cells per semantic second, limited to magnitude 320. Invalid coordinates/ticks return zero. |
| `sample(position, tick)` | Dictionary with `valid`, `reason`, `velocity`/`wind`, `vertical_flow`, `density`, `turbulence`, `turbulence_vector`, `temperature_proxy` and `humidity_proxy`. |
| `emit(source, tick)` | Copy one finite transient source at the supplied current/future tick, or return false with `last_error`. Capacity refusal does not evict existing sources. |
| `advance(tick)` | Monotonic explicit retirement of expired dynamic sources. Equal ticks are harmless. |
| `source_descriptors()` | Independent copies for optional diagnostics. |
| `diagnostics()` | Capacities, resident counts, sample/source-visit counts, accepted/expired/refused operations and the advanced tick. |

`vertical_flow = -velocity.y`, so an updraft is positive. `density` is a
clamped dimensionless exponential altitude proxy, not inertial mass.
`temperature_proxy` and `humidity_proxy` are bounded to `[0,1]`; neither has SI
thermodynamic meaning. The scalar `turbulence` is the magnitude of the procedural
turbulence term divided by 80 and clamped to `[0,1]`. It excludes separately
authored gusts, vortices and terrain deflection; it is not a measured variance or
an aviation turbulence category. The vector term is available for inspection.

The compact source descriptor is created with
`make_primitive(kind, center, radius, strength, id)`. Its fields are `id`, `kind`,
`center`, `radius`, `strength`, `direction`, `propagation`, `start_tick`,
`lifetime_ticks`, `temperature_delta` and `humidity_delta`. Vector fields are
JSON-compatible two-number arrays. Direction is normalized for gust/sea breeze;
propagation is source-center velocity in cells/second. Source strength is a
velocity-scale parameter except canopy drag, where it maps to a bounded
fraction, and ridge, where it scales authored slope following.

Authored non-gust sources may use `lifetime_ticks = 0` for persistent weather.
Authored gusts and all dynamically emitted sources require at least two ticks;
a dynamic source lacking a duration gets 180 ticks. A transient smoothly ramps
in over its first 12% and fades over its last 25%, then contributes exactly zero
at its exclusive end tick. `advance` reclaims its slot. Every accepted dynamic
source is finite; no accumulating fire or engine history is retained forever.

The field can be queried at arbitrary valid ticks while sources remain retained.
Retirement discards expired dynamic history: an old-time query after retirement
is **not** a historical replay. Reset and replay the accepted source-event stream
for reproducible past states. Exact reproducibility is scoped to the same Godot
runtime and accepted event ordering; cross-platform floating-point bit identity
is not promised.

## Primitive behavior and limits

| Kind | Implemented behavior | Approximation boundary |
|---|---|---|
| Prevailing/shear | Constant wind with bounded altitude-dependent shear. | No boundary layer or synoptic pressure solve. |
| Gust | Local ellipse, direction/strength, propagation and finite time envelope. | No shock front or acoustic wave. |
| Thermal | Compact upward column and optional temperature/humidity deltas. | No buoyancy solve or conserved return flow. |
| Downdraft | Compact downward column. | No actual precipitation drag. |
| Vortex | Elliptic stream-function derivative, finite stationary core and smooth compact edge. | Authored vortex strength and lifetime. |
| Ridge | Windward lift, lee descent and a finite lee rotor around an authored compact hill. | Hill geometry is supplied implicitly by source parameters, not sampled from native cells. |
| Valley | Horizontal speed-up within an authored corridor. | A side-view proxy, not a three-dimensional valley model. |
| Canopy | Local prevailing-wind reduction and compact downstream circulation. | No vegetation or branch state is changed. |
| Sea breeze | Local directed flow with cooler/moister proxy defaults. | No Water mass transfer or autonomous coastline discovery. |

An authored ridge uses a compact hill
`surface_y = center.y - 0.55 * radius.y * (1 - local_x^2)^2` for
`abs(local_x) < 1`. Its influence fades with clearance and at the ground-facing
edge; the lee rotor fades at the lateral edge. This smooth support avoids a
field jump when a proxy enters or leaves the authored region. The underlying
prevailing flow is not blocked by the hill: collision/occlusion and real
terrain-derived authoring are separate owner contracts.

## Focused qualification and integration advice

[`test_wind.gd`](../../../godot/tests/atmosphere_lab/test_wind.gd) checks the
quiet state, transactional refusal, copies and independent instances, reset,
clock limits/reversal, density/temperature altitude response, source signs,
gust propagation/fade/expiry, vortex tangency, terrain-flow reversal and support
continuity, canopy/corridor/sea proxies, seeded query-order independence,
turbulence divergence/period seam, full source capacities and reclamation,
maximum velocity, and extreme supported time and distances.

The focused local run on 2026-12-01 passed **264 checks** with
`Godot 4.7.stable.official.5b4e0cb0f`, Linux x86-64. The root qualification receipt
binds final staged source hashes and commit identity; this local implementation
checkpoint is not evidence for a later untested change. Reproduce through:

```text
python tools/atmosphere_lab/stage.py /tmp/atmosphere-lab-fresh
/path/to/Godot_v4.7-stable_linux.x86_64 --headless --path /tmp/atmosphere-lab-fresh --script res://tests/atmosphere_lab/test_wind.gd
```

Use direct field queries for a few aircraft sample points. For dense plume/cloud
transport, compare a bounded interpolated cache against these analytic queries;
measure cache approximation error and keep neutral aircraft force interpretation
downstream. Material owners can translate heat/fire into finite thermal events,
water evaporation into humidity events, and canopy/terrain snapshots into
bounded authored descriptors. No such event is permission to mutate native
material cells or apply rigid-body forces inside this module.
