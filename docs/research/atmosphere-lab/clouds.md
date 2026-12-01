---
title: Atmosphere laboratory cloud and vapour proxies
status: Current
document-kind: research
scope: Bounded non-cellular humidity, cloud, rain and temperature proxies with fixed-tick transport; Draft/HOLD and no flight-feel or native Water acceptance
canonical-for: [atmosphere-lab-cloud-proxies]
last-reviewed: 2026-12-01
related-documents: [../../reference/status-and-roadmap.md]
---

# Cloud, vapour and precipitation laboratory

The cloud component supplies evolving scalar state to atmospheric queries.
It does not own cellular materials, flight forces, a scene tree, a physics space
or native Water. This is **Research / Draft-HOLD**, implemented against accepted
main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. The separate PixelFlyers
integration remains the aircraft owner.

Source lives in [cloud_field.gd](../../../godot/scripts/atmosphere_lab/cloud_field.gd),
with executable [cloud tests](../../../godot/tests/atmosphere_lab/test_clouds.gd).

## Research choice

[Harris, Baxter, Scheuermann and Lastra, *Simulation of Cloud Dynamics on Graphics
Hardware* (2003)](https://markmark.net/cloudsim/harrisGH2003.pdf) describes
advecting separate vapour and condensed-water fields, exchanging them according
to saturation, and coupling those fields to a full fluid and thermal model.
Sections 3.1–3.3 provide the useful separation: transport first, bounded local
phase exchange second. This laboratory adopts that separation only. The
paper's fluid-pressure projection, three-dimensional GPU solver and physical
mixing ratios are absent. The [authors' project page](https://markmark.net/cloudsim/index.html)
provides the original context and publication identity.

| Representation | Useful property | Limitation in this laboratory |
| --- | --- | --- |
| Analytical density alone | Constant memory, deterministic distant weather, continuous drift | Cannot retain arbitrary local emissions or humidity-to-cloud changes |
| Fully populated world grid | Straightforward scalar transport everywhere | Work and storage grow with world area, including unseen regions |
| Active coarse grid plus analytical background | Retains local source interaction while bounding work independently of world width | Evicted dynamic perturbations are discarded; revisits regenerate background |

The third option is implemented. Separate experiments elsewhere in the
laboratory compare velocity-field representations; this module consumes any
admitted velocity callable and does not select the wind model.

## Data, units and limits

The default window contains **32 × 20 cells at a 32-authored-cell pitch**:
1,024 × 640 authored cells of local coverage. Configuration permits 8–64 columns,
8–32 rows and an 8–128 pitch, capped at 2,048 scalar cells. Four
`PackedFloat32Array` fields store humidity, cloud density, precipitation and a
temperature anomaly; four equally sized scratch fields support transport and
window movement. Default scalar payload is **20,480 bytes**, with **65,536 bytes**
at maximum capacity. These figures exclude Godot object/allocator overhead,
optional diagnostic snapshots and the supplied wind implementation.

Two retained cells on every edge form an interpolation halo. The default
continuous query-support rectangle is therefore 896 × 512 authored cells,
inside the 1,024 × 640 retained grid. Queries blend from zero dynamic influence
to full dynamic influence over a further two-cell band inside that support.

Positions use authored world cells, with positive y downward. Velocity uses
authored cells per second. Humidity, cloud density and precipitation are
dimensionless proxies, each bounded to 0–4. Temperature is a Celsius-style game
proxy, bounded to −80–80, and the reported pressure is an altitude-dependent
dimensionless proxy. Neither is a meteorological calibration.

`saturation_at()` increases with temperature and includes a bounded pressure
proxy. Configured altitude cooling therefore lets rising humid parcels
condense. Condensation transfers available humidity into cloud; evaporation
transfers available cloud back into humidity. A configurable small latent-heat
proxy warms condensation and cools evaporation. Dense cloud can transfer into
precipitation, whose transport includes a downward fall velocity. Rain never
creates native Water cells or drains a water surface.

Semi-Lagrangian backtracing with bilinear interpolation transports the scalars.
A bounded nearest-neighbour averaging pass supplies explicit coarse diffusion.
This transport is **not mass-conserving**: interpolation, ambient mixing,
configured decay, capacity clipping and window eviction can change total proxy
quantity. Only the closed, calm phase-exchange control asserts approximate
humidity-plus-cloud conservation. No native material quantity is represented by
these proxy sums.

## Narrow interfaces

| Call | Contract |
| --- | --- |
| `default_config()` / `configuration()` | Scalar-only settings; the latter returns an independent copy |
| `configure(config) -> bool` | Validate before reset; invalid candidates preserve the previous configuration and scalar state |
| `focus(position, tick) -> bool` | Snap a bounded window to the global lattice, retain overlapping global cells, initialise entering cells from background |
| `emit(source, tick) -> bool` | Deposit one finite source kernel in the active window, or return an explicit refusal |
| `advance(wind_velocity, tick) -> bool` | Advance exactly one 0.1-second cloud step; callback takes `(position, tick)` and returns `Vector2` |
| `sample(position) -> Dictionary` | Return validity, activity weight, humidity, cloud density, precipitation, temperature, pressure proxy and extinction proxy |
| `snapshot_cells()` | Optional independent dictionaries for at most the configured cell count, each with world centre and pitch |
| `diagnostics()` / `state_digest()` | Bounded state/capacity counters and a same-runtime byte-comparison digest |

The semantic clock is 30 Hz. Cloud updates accept ticks **3, 6, 9, …** after
configuration. Repeated, skipped and backward updates are refused. The caller
can submit sources at the current cloud tick and its following two semantic
ticks; it advances clouds before emitting at the next cloud boundary. A focus
operation accepts the current tick through the next cloud boundary. It does not
advance time or perform hidden catch-up. A pause therefore changes no state.

Sources submitted on intervening semantic ticks are present for the next full
0.1-second cloud update. Their transport is a low-cadence approximation, not
exact timestamp advection: an event at tick 2 can be transported for up to
2/30 second more than its precise age at tick 3. Phase error is bounded to two
semantic ticks; the caller should use the cloud cadence when that distinction
matters. No wall-clock or frame-rate-dependent source correction is applied.

Each source has exactly `kind`, `position: Vector2`, `radius`, `amount`, and
optionally `heat`. Kinds are `humidity`, `vapour`, `cloud`, `mist`, `spray`, and
`rain`. Humidity/vapour add humidity; cloud/mist add cloud; rain adds
precipitation; spray splits into 60% cloud and 40% precipitation. Radius is
positive and at most 256 authored cells; amount is 0–4 and describes the kernel
peak rather than conserved integrated mass. Narrow sources receive minimum
support of one grid pitch, so a moving narrow source cannot almost disappear
between four cell centres. This is a coarse source footprint, not subcell fluid.
Heat accepts −80–80 proxy degrees. Unknown fields, nonfinite data, stale ticks
and sources without active support are refused before changing scalar state.

Velocity callbacks must return finite vectors with length at most 2,048. The
first update pass writes only scratch while validating callbacks. The second
pass publishes scalar changes only after every callback succeeds. A failure
late in the window therefore preserves the entire prior observable field.

Material owners can translate water evaporation, mist, spray, engine vapour or
other accepted events into these sources. The atmosphere neither reads live
native storage nor changes native material laws. Amount conversion and material
accounting remain the integration owner's responsibility.

## Streaming and deterministic scope

An analytical seeded cloud layer supplies continuous distant density and drift
without allocating distant tiles. Active query values blend to that background
over a two-cell boundary band positioned by the **continuous focus**, with a
separate retained interpolation halo. Moving 0.02 cell through a snapped-grid
threshold therefore cannot abruptly change the blend envelope or its nonzero
sampling footprint. This does not establish that arbitrary authored plumes
never pop during a teleport. Overlapping cells survive a window shift exactly. Evicted dynamic
humidity, cloud, rain and heat are discarded; no map of forgotten tiles grows
behind the camera. A revisit regenerates the current seeded background, not the
former dynamic cloud. Diagnostics count activated/evicted cells, refused distant
sources, clipped values, phase exchange and discarded cloud proxy.

Same configuration, sources, focus operations, callback values and integer
ticks reproduce exact packed scalar bytes on the same tested runtime. No RNG is
consumed during updates; analytical phases depend on seed, world coordinates
and semantic time. Floating-point transcendental functions and supplied wind
callbacks prevent a general bit-identical cross-platform claim. Background-only
queries also use the last completed cloud tick; they do not consult wall time.

## Qualification and handoff

### Copied material-event adapter

The optional [source bridge](../../../godot/scripts/atmosphere_lab/source_bridge.gd)
translates copied owner events into component sources. It never reads native
World storage, polls cells, retains timers or mutates water, vegetation or fire.
Its [focused tests](../../../godot/tests/atmosphere_lab/test_source_bridge.gd)
exercise the actual atmosphere owner as well as copied-value boundaries.

An event has version 1 (optional), a required stable `id`, `kind`,
`position: Vector2`, `radius`, `intensity`, and `duration_ticks`. IDs are 1–48
ASCII letters/digits or `-_.:`; generated component suffixes remain below the
downstream 64-character limit. Radius is 1–64 cells, intensity is normalised
0–1, and duration is an integer 2–900 semantic ticks. Zero intensity translates
to an explicit no-op. Unknown fields, missing duration and nonfinite/out-of-range
values are refused before any component calls.

| Copied event | Translated atmospheric sources |
| --- | --- |
| `fire` | Heated smoke emission and a finite thermal at the event position |
| `evaporation` | One humidity-proxy dose, proportional to intensity and the stated observation duration |
| `spray` | One mixed mist/precipitation dose, with no native Water transfer |
| `dry_disturbance` | Finite wind-advected dust emission |
| `damaged_engine` | Finite smoke and exhaust emission |
| `clean_engine` | Finite clean-exhaust heat, with zero smoke extinction |
| `canopy_shed` | Finite suspended dust proxy, explicitly without biological seed/spore identity |

`translate(event)` returns `{valid, sources, reason}` plus copied identity and
scope metadata. It is deterministic and stateless. Puffs receive one immediate
burst, then a bounded rate until the event duration expires; every puff has a
finite lifetime of `max(60, duration_ticks)` and can outlive the source.
Evaporation and spray deposit one duration-integrated proxy dose immediately:
respectively `0.1 × intensity × duration_seconds` and
`0.12 × intensity × duration_seconds`, capped by admission to at most 3 and 3.6.
Those are authored proxy mappings, not native mass/energy budgets or precise
time-resolved evaporation. An upstream owner needing timing resolution should
submit shorter observation windows instead of assuming this adapter schedules
future material exchange.

`submit(world, event)` calls the atmosphere's `emit` boundary in fixed order and
returns a separate admission receipt for every source. The overall `valid`
flag refers to input validity. `complete`, `partial`, accepted/refused/unknown
counts and per-target reasons describe actual admission. A fire can admit smoke
while a full wind pool refuses its thermal, or admit the thermal while the plume
registry is full. **Successful admissions remain live; there is no cross-owner
atomicity or rollback.** Missing acknowledgements remain explicitly unknown.
The bridge never silently retries a partially admitted event.

`translate_batch` and `submit_batch` accept at most 16 events and therefore at
most 32 component sources. They validate all events and reject duplicate IDs
within the batch before any target call. Runtime admission remains sequential
and can still be partial. The caller owns event delivery and deduplication
across batches: repeating a humidity event repeats its dose, while repeating an
active named plume/thermal encounters the component's identity refusal. No
unbounded global event journal or per-engine bridge state is introduced.

Focused tests cover exact one-cell horizontal and vertical advection, calm
phase-exchange accounting, condensation, dry evaporation, diffusion, merging,
falling precipitation, spray, invalid configuration/source/callback refusal,
clock semantics, copied configuration, overlap retention, distant source
refusal, eviction/revisit behaviour, boundary continuity and a mirrored
300-update high-churn route across an 8,192-wide world. The route checks finite
bounded values, constant 640-cell storage and identical scalar digests. Timing
receipts are advisory cloud-host measurements and include other test work;
the principal laboratory report owns the final measured performance envelope.

Stage a fresh native-independent project with
`python3 tools/atmosphere_lab/stage.py /tmp/atmosphere-cloud-check`, then invoke
the pinned Godot 4.7 executable with
`--headless --path /tmp/atmosphere-cloud-check --script res://tests/atmosphere_lab/test_clouds.gd`.
The machine summary is `ATMOSPHERE_TEST:` JSON. Final source-bound integrated,
graphical and hosted platform evidence belongs to the principal mission.

This module is useful without aircraft integration: consumers can query local
extinction, humidity and cloud structure, and seed trails or evaporative sources.
Aircraft force interpretation, persistent weather ownership, native Water
feedback, physical Windows flight feel and production acceptance remain outside
this component's evidence.
