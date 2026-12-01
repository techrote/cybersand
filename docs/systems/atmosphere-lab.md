---
title: PixelFlyers atmosphere laboratory
status: Current
document-kind: contract
scope: Draft-HOLD atmospheric queries, sources, residency and qualification; independent of native matter and aircraft forces
canonical-for: [pixelflyers-atmosphere-laboratory]
last-reviewed: 2026-12-01
related-documents: [smoke-heat-pressure-roadmap.md, ../architecture/data-ownership-and-lifetimes.md, ../decisions/ADR-008-bounded-approximate-fidelity.md, ../research/atmosphere-lab/mission.md]
---

# PixelFlyers atmosphere laboratory

**Current on the ATMOSPHERE-LAB-001 research branch; Draft/HOLD.** This additive,
native-independent laboratory starts from accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Ordinary Workbench behavior is unchanged.
The [mission and evidence](../research/atmosphere-lab/mission.md) separate source
capabilities, cloud execution and physical flight evaluation.

## Ownership and handoff

One caller owns an `AtmosphereWorld` instance and advances its explicit integer
30 Hz semantic clock. The field components own no Node, native World, material cell, Rapier
RID, aircraft force or thread. Query results are copied values. The downstream
PixelFlyers owner interprets velocity and density in its own flight model. Existing
native Smoke, Steam and Water retain their laws; their [field roadmap](smoke-heat-pressure-roadmap.md)
remains authoritative.

Source: [composed instance](../../godot/scripts/atmosphere_lab/atmosphere_world.gd),
[wind](../../godot/scripts/atmosphere_lab/wind_field.gd),
[clouds](../../godot/scripts/atmosphere_lab/cloud_field.gd),
[particulates](../../godot/scripts/atmosphere_lab/plume_field.gd),
and [transport cache](../../godot/scripts/atmosphere_lab/velocity_grid.gd).
Each component can be adopted independently through explicit preloads.

## Query contract

Positions and distances are authored game cells; velocity is cells per second;
positive y points down. `world.air_sample(position)` is the preferred aircraft
interface. It returns the current semantic tick, `valid`, `wind`/`velocity`, density
proxy, positive-up `vertical_flow`, turbulence, temperature/humidity proxies,
cloud density, precipitation proxy and cloud optical extinction. It never scans
the particulate pool. `world.sample(position)` adds particulate contributions and
their extinction for deliberate inspection; its work scales with the bounded
active pool. Air density is dimensionless, not native
occupancy or aircraft mass. Cloud temperature uses a Celsius-shaped game scale,
not conserved thermodynamics. `wind_temperature_proxy` and `wind_humidity_proxy`
preserve authored wind metadata separately from transported cloud temperature
and humidity. `humidity_content` preserves the unclipped scalar; `humidity_proxy`
is clipped to [0,1]. No meteorological prediction is claimed.

```gdscript
const Atmosphere = preload("res://scripts/atmosphere_lab/atmosphere_world.gd")
var atmosphere = Atmosphere.new()
if atmosphere.configure({"focus": Vector2(1024, 512)}):
    atmosphere.advance() # exactly one semantic tick, once per owner step
    var local_air: Dictionary = atmosphere.air_sample(Vector2(1030, 480))
    if local_air.valid:
        print(local_air.velocity, local_air.density, local_air.vertical_flow)
```

The integration owner, `PIXELFLYERS-AEROGENESIS-001` or its explicit successor,
receives ambient air velocity in world coordinates. It derives aircraft-relative
motion from air and aircraft velocities, then decides how that enters lift, drag
and control response.
The laboratory applies no forces and introduces no aircraft dependency.

For wind-only adoption, instantiate the standalone `Wind` module and call
`sample(position, tick)` with the owner's semantic tick. The composed
`AtmosphereWorld` allocates cloud and plume components even when its air-only query
is used; `air_sample` avoids scanning the puff pool, not allocating that pool.

Aircraft queries always evaluate the analytical field directly. `cached` and
`analytic` transport modes affect only cloud/puff advection. The default transport
cache samples a bounded 64-cell lattice every third semantic tick and after focus
changes. It uses bilinear spatial interpolation and the latest accepted cache time;
outside coverage it falls back to the analytical field. Approximation error is
measured separately from deterministic replay.

`transmittance(start,end)` is a visibility proxy in [0,1]. Puffs integrate their
compact kernel analytically. Clouds use 32 fixed midpoint samples, converting
dimensionless cloud extinction to per-cell extinction by 1/128. Very long rays
can miss narrow cloud details; this is not a collision or calibrated visibility oracle.

## Sources and admission

`world.emit(source)` returns `{accepted, target, kind, tick, reason, version}`.

| Target | Kinds | Payload |
|---|---|---|
| Clouds | humidity, vapour, cloud, mist, spray, rain | position, radius, amount, optional heat; one bounded injection |
| Plumes | smoke, dust, ash, exhaust, clean_exhaust | id, position, optional radius/amount/heat/velocity; burst or rate with finite lifetime_ticks |
| Wind | gust, thermal, downdraft, vortex, ridge, valley, canopy, sea_breeze | descriptor from Wind.make_primitive; finite lifetime required for emitted sources |

At most 64 source attempts are admitted per composed semantic tick. Unknown kinds,
invalid geometry, nonfinite values, exhausted capacities and invalid clocks return
explicit refusals. Forest-fire specimens author a wind column and heated smoke
separately, without inferring combustion or removing native matter. Sources are
gameplay proxies, not conserved transfers from the cellular world.

The optional [copied-event bridge](../../godot/scripts/atmosphere_lab/source_bridge.gd)
translates a small observation supplied by a material owner. It reads no native
World/cell storage, polls no cells, owns no timers and retains no owner objects.
The caller supplies an already configured atmospheric world:

```gdscript
const SourceBridge = preload("res://scripts/atmosphere_lab/source_bridge.gd")

var copied_event := {
    "id": "forest-edge:fire-17", "kind": "fire",
    "position": Vector2(980, 770), "radius": 16.0,
    "intensity": 0.75, "duration_ticks": 180
}
var result: Dictionary = SourceBridge.submit(world, copied_event)
for admission: Dictionary in result.get("receipts", []):
    print(admission.target, ": ", admission.accepted, " ", admission.reason)
```

The input requires a stable 1–48-character ASCII ID, finite bounded position,
radius 1–64 cells, intensity 0–1, and duration of 2–900 semantic ticks. At zero
intensity it is a valid no-op. Supported events are:

| Copied event | Atmospheric translation |
|---|---|
| `fire` | Heated smoke plus a finite thermal |
| `evaporation` | One humidity dose |
| `spray` | One cloud/spray dose |
| `dry_disturbance` | Finite dust emission |
| `damaged_engine` | Finite smoke and exhaust emission |
| `clean_engine` | Finite transparent clean-exhaust/heat emission |
| `canopy_shed` | Finite suspended dust proxy; no actual seed or spore identity |

`translate(event)` returns copied `{valid, sources, reason}` data without submitting.
`submit(world,event)` returns per-target receipts and `complete`, `partial`,
accepted/refused/unknown counts. Targets admit sequentially: a full wind registry
can refuse a thermal after smoke has been admitted. Successful admissions remain;
there is no atomicity or rollback. A missing or malformed target acknowledgement
is an unknown outcome, never silently counted as success.

Batch helpers accept at most sixteen events, producing at most thirty-two
component source attempts. The entire input batch is validated before submission,
including duplicate IDs within that batch. The caller owns deduplication across
batches, event order, observation timing and the shared per-tick budget.
Evaporation and spray deposit a duration-integrated scalar dose immediately;
the bridge does not schedule future scalar transfer. Use shorter copied
observation windows when that timing distinction matters.

Native Water, combustion, vegetation, debris and aircraft owners retain material
identity, conservation, lifecycle and force decisions. The bridge neither
removes material nor claims automatic coupling to those systems. Further proxy,
clock and source limits are recorded in the
[cloud/source research note](../research/atmosphere-lab/clouds.md#copied-material-event-adapter).

## Budgets and residency

| Component | Default | Hard bound and behavior |
|---|---|---|
| Analytical wind | prevailing flow, coherent turbulence, authored primitives | 32 authored + 32 finite dynamic primitives; maximum 320 cells/s |
| Clouds | 32 × 20 scalar cells, 32-cell spacing, 10 Hz | maximum 2,048 cells; 20,480 packed scalar bytes at default |
| Particulates | 1,024 puffs, 32 live emitters, 30 Hz | maximum 2,048 puffs and 64 emitters; overflow counted as discarded |
| Derived cache | 19 × 13 vectors, 10 Hz or focus shift | maximum 4,096 samples; 1,976 default payload bytes plus rebuild scratch |

The cloud window preserves overlapping cells and regenerates entering cells from
seeded procedural background. Evicted dynamic state is discarded and counted.
The default storage rectangle is 1,024 × 640 cells; the continuous supported
query rectangle is 896 × 512, with a two-cell blend region inside it. A retained
two-cell interpolation halo keeps storage-boundary shifts out of the query blend.
The renderer samples procedural background across its full visible rectangle,
including outside retained tiles. Remote dynamic cloud history is not
persisted. Off-window puffs retire. Distant emitter output is discarded without
catch-up. No update or storage scans all 8,192 columns of the world.

Analytical wind has no activation boundary. A fast camera can recreate cloud
background or discard a trail: those are explicit residency limits, distinct from
wind discontinuity. Packed buffer sizes exclude bounded Dictionaries, optional
diagnostic snapshots, renderer resources and runtime overhead.

## Clock, replay and failure

Wind/puffs use 30 Hz; clouds update every third tick at 0.1 seconds. A scalar source
admitted between cloud updates participates in the next full 0.1-second step;
its phase can therefore be advanced by up to 2/30 second. This bounded approximation
does not integrate fractional source age. No wall-clock
RNG or render delta drives laws or source schedules. Seed, configuration, event
order, semantic ticks and focus route determine same-runtime results. Transcendental
floating-point operations mean cross-platform bit identity is not promised; each
platform runs semantic gates independently. Authored settings recreate a scene;
there is no live cloud/puff save-and-resume API.

Configuration prepares complete replacement instances before retiring accepted
state. Invalid replacements preserve the old instance. A failed composed update
quarantines the instance and does not publish a completed tick. Earlier components
may already have mutated; no rollback is claimed. A fresh valid configuration
recovers the instance. This preserves the repository's failed-owner boundary.
