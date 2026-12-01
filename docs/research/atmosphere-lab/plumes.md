---
title: Atmosphere Lab smoke, dust, ash and exhaust
document-kind: reference
canonical-for: [atmosphere-lab-plume-research]
status: Current
scope: Draft-HOLD bounded atmospheric puff implementation, local qualification and explicit material/visibility limits
last-reviewed: 2026-12-01
related-documents: [../../architecture/data-ownership-and-lifetimes.md, ../../systems/strata-environments.md]
---

# Atmosphere Lab smoke, dust, ash and exhaust

## Implemented component and disposition

The independent [plume field](../../../godot/scripts/atmosphere_lab/plume_field.gd)
supplies evolving smoke, dust, ash, exhaust and transparent hot exhaust through a
fixed-capacity pool. Its [component tests](../../../godot/tests/atmosphere_lab/test_plumes.gd)
execute the actual GDScript implementation. It owns no native cells, aircraft,
Rapier object, terrain collision surface or frame clock. **Research / Draft-HOLD.**
These local cloud-host results do not establish owner flight feel, Windows/NVIDIA
appearance, combined-application performance or production acceptance.

Unlike Strata's presentation motifs, these puffs retain advected state and expose
local particulate density, heat and sightline attenuation to downstream owners.
They remain environmental proxies: creating one never withdraws native material,
and their dissipation or off-window retirement never deposits native material.
Actual material accounting belongs to a later owner-controlled adapter.

## Representation and alternatives

| Representation | Useful property | Cost or limit in this lane |
| --- | --- | --- |
| Whole-world smoke scalar grid | Straightforward local sampling | Recurring work and storage scale with the world; duplicates the cloud transport grid |
| Native smoke cells | Existing authoritative material behavior | Would alter material/cellular ownership and cannot represent a broad sparse sky cheaply |
| Pure procedural sprite trail | Very cheap appearance | Cannot retain source history or expose transported density |
| Bounded expanding puffs, implemented here | Source history, finite support, wind transport and exact per-puff sightline integral | Queries scan the bounded pool; overlapping puffs combine without fluid pressure or physical mixing |

The selected layer uses packed numeric arrays and one compact active prefix.
Retirement swaps the last live slot into the vacated slot. There is no Node per
puff and no independent random tick forcing. Every puffy source shares the same
upstream wind callback as cloud transport. The callback can be the direct field
or the integration owner's bounded derived velocity cache.

The model borrows the reusable procedural-flow approach described by
[Bridson, Hourihan and Nordenstam (2007)](https://www.cs.ubc.ca/~rbridson/docs/bridson-siggraph2007-curlnoise.pdf).
The plume component itself adds no curl noise: coherent eddies belong to the wind
provider. The density/temperature/buoyancy decomposition in
[Fedkiw, Stam and Jensen's smoke research](https://www.research.autodesk.com/publications/visual-simulation-of-smoke/)
is a modeling reference. This implementation does not reproduce that paper's
Euler solve, pressure projection, vorticity confinement or moving-solid handling.

## Evolution and visibility

The owner advances exactly one integer tick at 30 Hz. For each puff:

- Shared wind, a decaying source velocity, settling and a heat-dependent upward
  velocity move its center. Up is negative y. This is prescribed transport,
  not a pressure-derived acceleration or an aircraft force.
- Radius squared increases linearly with a kind-specific diffusion proxy, up to
  radius 256. Optical mass and heat decay exponentially.
- The compact kernel is `density = mass / radius² × (1 - distance²/radius²)²`
  inside the radius and zero outside. Expansion dilutes the center instead of
  making an ever-denser smoke disk.
- Age limits and active-window retirement independently remove puffs. Dust and
  ash have downward settling proxies; hot smoke and exhaust gain buoyant rise.
  Cold smoke follows the supplied air without an invented permanent lift.

`sample(position)` returns `valid`, the five kind densities, `heat`, `extinction`
and contributing-puff count. `amount` is initial center-density strength and
`mass` is a two-dimensional kernel bookkeeping quantity. Neither is native
material mass. `clean_exhaust` transports and cools heat while its optical
coefficient is zero; a renderer may visualize it diagnostically without turning
it into opaque smoke.

`transmittance(start,end)` returns `exp(-optical_depth)`. This uses the usual
extinction/transmittance relationship described in
[Physically Based Rendering, fourth edition, section 11.2](https://www.pbr-book.org/4ed/Volume_Scattering/Transmittance).
The atmospheric coefficients remain authored gameplay proxies, and there is no
multiple scattering, spectral radiometry or calibrated visibility distance.

For each intersected puff, the method integrates its finite polynomial kernel
analytically over the clipped line/disk chord. In normalized chord coordinate u,
the integrand is `(a - u²)²`; its antiderivative is
`a²u - 2a u³/3 + u⁵/5`. It therefore detects a narrow plume even on an 8192-cell
sightline without relying on a fixed set of ray sample points. Empty segments
return one. Invalid endpoint queries return zero and record a refusal. Only
resident puffs contribute; this is not a global guarantee about discarded smoke.

## Configuration and source contract

`configure(config)` validates a complete replacement before discarding current
state. Failed configuration preserves accepted particles, sources and clock.
`default_config()` and `configuration()` supply copied effective configuration.
String and StringName dictionary keys are accepted because ordinary GDScript
property assignment can create StringName keys; unknown fields are refused.

| Configuration key | Default | Bound |
| --- | --- | --- |
| `version` | 1 | Exactly 1 |
| `seed` | 1 | Integer 0–2,147,483,646 |
| `capacity` | 1024 | Integer 1–2048 puffs |
| `max_sources` | 32 | Integer 1–64 persistent sources |
| `active_extent` | Vector2(2048,1536) | Each dimension 64–8192 cells |

The clock starts at zero. `emit(source,tick)` accepts only the current tick.
`advance(wind_velocity,tick)` requires current tick plus one; its callback takes
`(Vector2 position, int tick)` and returns a finite Vector2 in cells per second.
Existing puff velocities are all checked before any particle/source/clock
mutation. A bad later sample therefore cannot leave an earlier puff advanced.
Finite velocity above 1024 cells/second is limited and counted.

| Source key | Meaning and default | Bound |
| --- | --- | --- |
| `id` | Required event/source name | String of 1–64 characters |
| `kind` | Required | `smoke`, `dust`, `ash`, `exhaust`, `clean_exhaust` |
| `position` | Required center | Finite Vector2 or two-number array, each coordinate within ±10,000,000 |
| `velocity` | Initial advective impulse, default zero | Finite Vector2/two-number array, speed at most 1024 |
| `radius` | Initial puff radius, default 8 | 1–64 cells |
| `amount` | Initial center-density proxy, default 1 | 0.001–64 |
| `heat` | Initial heat proxy, default 0 | 0–4 |
| `burst` | Immediate puff count; default 1 for zero rate, otherwise 0 | Integer 0–128 |
| `rate` | Persistent puffs per second, default 0 | 0–120 |
| `lifetime_ticks` | Persistent source duration, default 300 | Integer 1–3600 |
| `puff_lifetime_ticks` | Individual puff age limit | Integer 1–3600; kind defaults below |

Default puff ages are smoke 720, dust 360, ash 900, exhaust 240 and clean exhaust
120 ticks. A fire plume uses `kind="smoke"` with positive heat. A downstream
source adapter can separately admit a thermal to the wind provider; this puff
layer does not silently apply an aircraft force or alter shared wind authority.
Vapour, humidity, clouds, mist, spray and precipitation belong to the cloud layer.

A burst is admitted atomically: insufficient capacity or an off-window burst
refuses the whole event, including any requested persistent registration. A
persistent source emits at the end of each subsequent accepted tick and retires
on its final emitting tick. Fractional rate credit is bounded below one puff.
New puffs first move on the following tick. Sorted persistent IDs determine
capacity-pressure order. Duplicate active persistent IDs are refused.
`stop_source(id)` retires an emitter while already emitted puffs continue.
One-shot IDs are labels, not a deduplication ledger: the owning event producer
must not replay an event unless repeated emission is intended.

## Residency and bounded cost

`focus(position)` changes the active rectangle and immediately retires puffs
whose finite support no longer overlaps it. Persistent emitters remain bounded
metadata; their age still progresses, while distant emission is counted and
discarded. Returning to a source resumes its current emission without replaying
missed ticks or resurrecting earlier smoke. A renderer should keep this residency
window larger than the view; hard eviction is an explicit approximation.

Every update, point query and sightline query is bounded by the configured pool.
Persistent emission is bounded by 64 sources and 120 puffs/second/source, or 256
candidate puffs per step at the hard maximum. The packed pool contains position,
source velocity, wind scratch, radius, optical mass, heat, age, TTL, a 64-bit
particle identity and kind. On pinned standard Godot 4.7 it occupies 53 bytes per
slot: **54,272 bytes at default capacity and 108,544 at maximum capacity**.
Element widths are measured once when configuring, so alternate real widths
do not inherit that fixed assumption. Source Dictionaries, array headers,
diagnostic results and copied render snapshots are additional bounded memory.

No pool memory grows during emission. Per-step bookkeeping and caller callbacks
can allocate bounded temporary values; this is not a zero-allocation claim.
`snapshot_particles()` and `snapshot_sources()` are copied inspection outputs.
The former exposes `id`, `kind`, `position`, `radius`, `density`, `heat`, `mass`,
age/lifetime in seconds and a presentation opacity hint. Visibility consumers
should use the density or transmittance contract rather than sprite opacity.

Diagnostics distinguish emitted puffs, capacity drops, distant suppression,
age retirement, residency retirement, source expiry, wind queries/clamping,
sample/visibility queries, refusals, current tick, pool size and last-step time.
No historical cloud state or saved puff continuation is promised.

## Component qualification and measured envelope

On 2026-12-01, the real implementation passed **212 checks** with pinned
`4.7.stable.official.5b4e0cb0f` on the Linux x86_64 cloud host. The staged project
contained repository source and no native extension or Rapier dependency.
The exact command was the following, with a fresh empty staging destination:

```bash
python tools/atmosphere_lab/stage.py /tmp/atmosphere-plumes-test-v4
/tmp/pixelflyers-godot47/Godot_v4.7-stable_linux.x86_64 --headless \
  --path /tmp/atmosphere-plumes-test-v4 \
  --script res://tests/atmosphere_lab/test_plumes.gd
```

Coverage includes admission/ownership, invalid-data retention, rejection of a
second bad callback before any mutation, coherent wind transport, buoyant rise,
dust settling, cooling/diffusion/age, exact fractional source counts, atomic
burst refusal, 64 simultaneous sources saturating the 2048-puff cap with exactly
256 counted drops, disappearance without backlog, 900-tick deterministic repeat,
8192-cell focus jumps, distant source suppression, an independent central-chord
formula and a 4096-point numerical quadrature of a partial off-axis chord.

The first development run exposed StringName key rejection after dot assignment;
the validator was corrected. A subsequent fixture had incorrectly expected 144
admitted puffs from a pool of 128; the correct witnessed outcome is 128 admitted
and 16 explicit capacity drops. These failed development attempts do not count
as passing evidence. The final strict component summary reported no failures.

An isolated advisory timing probe used the same component source, a constant
wind callback, 60 warm-up steps, 300 measured steps and 200 queries of each kind.
It performed no rendering, native cell work or actual aircraft simulation.
Shared-host timing variation is visible in the maximum; these are observations,
not target-PC budgets or a guarantee about the integration owner's callback.

| Resident puffs | Update median | Update p95 | Update max | Point query mean | Sightline query mean |
| --- | --- | --- | --- | --- | --- |
| 0 | 1 µs | 1 µs | 228 µs | 1.155 µs | 0.650 µs |
| 128 | 101 µs | 120 µs | 192 µs | 11.795 µs | 40.880 µs |
| 1024 | 829 µs | 1017 µs | 1390 µs | 83.440 µs | 325.725 µs |
| 2048 | 1727 µs | 2793 µs | 3456 µs | 161.385 µs | 629.980 µs |

These timings identify plume source SHA-256
`0b3b7bdfa110784452b01dcd5c0a2134dcd9eece6adb68166731116558b0e1b6`.
The 212-check fixture SHA-256 is
`9c5c872bae77699fba24e383bee7c8962f4dd73d4023569b522e94b6f0c6d72c`.
The root mission's resulting-source receipts own combined field, graphical,
large-world and later platform qualification. No dense per-screen-pixel density
sampling is recommended: render bounded copied puffs and reserve O(pool) queries
for a small number of actual environmental consumers.
