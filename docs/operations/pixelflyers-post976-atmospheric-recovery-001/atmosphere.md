---
title: PixelFlyers post-976 atmospheric recovery
status: Current
document-kind: guide
scope: Recovered atmospheric source, shared host ownership, approximations and focused verification
canonical-for: [pixelflyers-post976-atmosphere-recovery]
last-reviewed: 2026-12-13
related-documents: [../documentation-maintenance.md, ../cybersand-codex-development-handover.md]
---

# PixelFlyers post-976 atmospheric recovery

**Experimental / Draft / HOLD.** This atmospheric increment starts from admitted
main `bd060b2c8da15a69c1f00b68fdb26e88c92591c5`. It restores existing PixelFlyers
components without replacing any native World, gas/liquid solver, renderer,
mechanical owner, material identity, Cell representation or runtime binary.
Application integration and source-matched hosted qualification remain separate
obligations of the enclosing recovery mission.

## Selected source and historical evidence

The principal donor is [PR #952](https://github.com/techrote/cybersand/pull/952).
Its first checkpoint is `a76dcbf993a14251582c9fc86a59ad205bfa5019`.

| Source | Disposition in this increment |
| --- | --- |
| `b0acff0546d80acf076e965ea610720314e5f2bc`, tree `19dd59444afb317bb3f6b6701c69370837e0c02c` | Source of atmosphere runtime/view, engine proxy bridge, seven atmosphere-lab components and retained atmospheric tests. The recovered native-timing observer modules have identical b0/latest blobs. |
| `9d65055d4f515b40e05c8f0c385404a5360da72d` | Source of `atmosphere.gd`, whose only difference from b0 in this write set is exact reuse of position-independent legacy phases at the same semantic time. |
| `e78ee70b03696f8a9e49b1afb11f7ac25b20463a` | #861 predecessor; retained as historical context, not wholesale merged. |

The `atmosphere.gd` reference blob is
`f9bfefdf64f0074eea6cb1c4a156fcb4c63dcaab`; selected blob is
`54714ffa79884507df5c08fb969a20e5775fa76d`. Other recovered atmosphere components
are byte-identical between b0 and latest #952. The optional standalone
`atmosphere_lab/atmosphere_world.gd` is retained because the unchanged original
source-bridge test preloads it. The ordinary host uses `atmosphere_runtime.gd`;
the standalone composition helper does not register or run an additional global
solver.

The original [b0 campaign](https://github.com/techrote/cybersand/actions/runs/47537562689)
passed Linux qualification, Windows build, and extracted Windows application,
Wind Lab comparison and galleries. Its PR continuation records 29/29 application
cases on each platform, Linux native 10/10, and an independently checked portable
archive. Those results remain historical source evidence.

Live inspection on 13 December also recovered the terminal results of the
[latest campaign](https://github.com/techrote/cybersand/actions/runs/47592741517):
the three original jobs passed; both added endurance jobs failed. Linux sustained
routes passed Canyon Descent, Thermal Archipelago, Industrial Airlift and Mountain
Wave; Alpine Soaring was inconclusive and Storm Corridor failed an owner or
continuity predicate. The separate boundary witness passed. Windows sustained
routes, including the boundary witness, all timed out at 420 seconds. The
[focused comparison](https://github.com/techrote/cybersand/actions/runs/47592738556)
passed Linux and failed Windows second-impact repetitions for qualified b0,
optimized and latest source alike. These adverse results are retained and are
not closed by atmospheric sample equality.

## Runtime ownership and recovered behavior

[`atmosphere.gd`](../../../godot/scripts/pixelflyers/atmosphere.gd) provides
pointwise ambient world velocity and density in authored cells/second and
positive-down coordinates. The aircraft force owner computes relative airflow
from sampled ambient wind and the velocity of each body point. A wind sample is
never an assignment to body velocity.

The field restores calm air, altitude shear, seeded gusts and spatial turbulence,
bounded elliptical thermals, authored vortices, ridge/valley/sea-breeze/canopy
approximations and the compact alternating mountain-wave proxy. These are
deliberate gameplay models. Ridge and mountain-wave terms are authored fields;
they do not solve meteorology or derive a flow solution from live terrain.

[`atmosphere_runtime.gd`](../../../godot/scripts/pixelflyers/atmosphere_runtime.gd)
is the ordinary host's shared weather owner. The host calls `advance` once per
completed semantic step, with a finite delta from zero through 0.05 seconds.
Individual aircraft and presentation do not advance time. Zero delta is a strict
no-op. All aircraft query the same accepted seconds. Wind Lab's 30 Hz field is
sampled by interpolation at that clock; no competing wall-clock simulation is
introduced.

Fresh legacy configurations without a `transport` dictionary preserve the light
analytical field. Expedition presets explicitly enable bounded cloud and plume
transport. Current snapshots record the effective decision. Historical shared
weather snapshots whose absent dictionary meant transport enabled retain that
meaning when reopened. Version 2 snapshots retain active cloud/plume/source/cache
state and an exact IEEE754 semantic-clock representation.

The ordinary runtime uses 512 cloud cells, a default 512-puff pool, 32 source
emitters and a 19 by 11 cached transport lattice. Cloud/puff state outside the
active region is deliberately retired without catch-up. Accepted reconfiguration
restarts local procedural transport at the retained weather epoch. A rejected
configuration keeps the accepted state. This is bounded regional weather
persistence, not complete remote-weather history.

[`atmosphere_view.gd`](../../../godot/scripts/pixelflyers/atmosphere_view.gd)
draws cloud/puff diagnostics through the ordinary camera projection, ignores
mouse input, caches same-tick cloud textures and can show a bounded sixty-point
wind vector overlay. It consumes snapshots without advancing weather.

## Material and propulsion coupling

[`source_bridge.gd`](../../../godot/scripts/atmosphere_lab/source_bridge.gd)
translates at most sixteen copied events per batch, with at most two finite
atmospheric sources per event. Supported event kinds are fire, evaporation,
spray, dry disturbance, damaged/clean engine and canopy shedding. Native owners
remain responsible for observing real events, conservation and deduplication.
The bridge has no native-cell reader, polling loop or material write authority.

[`flight_source_bridge.gd`](../../../godot/scripts/pixelflyers/flight_source_bridge.gd)
uses actual copied propulsion observations to emit finite exhaust and
damage-dependent smoke proxies. Puff residual velocity inherits the engine
application-point velocity relative to ambient wind and is bounded to 320
cells/second. It does not consume fuel or transfer native heat or matter.
Successful parts of a partially admitted source batch remain acknowledged; no
rollback is claimed.

These interfaces make bounded environmental coupling feasible without adding
a second gas solver. Additional automatic native Smoke/Dust/Water transfer,
aircraft wake/wash, terrain-derived wind and conserved thermodynamics remain
deferred. The recovered APIs and smoke/cloud visuals do not establish those
features.

## Focused verification and reproducible cost measurement

Run the exact source-equivalence probe using the selected engine:

```text
python tools/pixelflyers/post976_atmosphere_probe.py --godot PATH_TO_GODOT --output OUTPUT_DIRECTORY
```

The runner materializes a minimal temporary project, authenticates the exact b0
reference Git blob, records current file and engine SHA-256 identities, and runs
8,192 full-output comparisons across calm/legacy/Wind Lab fields. It removes only
the wall-time observation from comparisons. Repeated and backwards semantic
epochs, same-time retunes, transport/full-query parity, finite input refusal,
calm control and spatial/temporal gust effects are covered. The optional
`--reference` argument accepts an explicitly supplied copy only when its Git
blob identity matches the same qualified reference.

The final local component rerun used the exact pinned **Godot
4.7.stable.official.5b4e0cb0f**, binary SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`, recovered by
read-only inspection and copied into this mission's runtime directory. All
20,032 new probe checks and all 4,832 retained checks across nine processes
passed, with no captured errors. Probe JSON SHA-256 is
`9efe5f4f68e34fc3c2429bfe43e140bc199de5118aa2c8f76eea8e7ab3282aec`; retained-suite
summary SHA-256 is
`3244a7e844f723c14cefc8d90bcf2e3f81cc1007d6d1af897c1967222511c0dd`.
These are Linux component results; they do not qualify the combined application,
native runtime, Windows delivery or owner flight feel.

| Pinned 4.7 condition | Consumers | Query batch median | Query batch p99 | Weather update p99 |
| --- | ---: | ---: | ---: | ---: |
| Calm, transport off | 1 | 0.052 ms | 0.159 ms | 0.034 ms |
| Calm, transport off | 4 | 0.206 ms | 0.760 ms | 0.070 ms |
| Calm, transport off | 16 | 0.830 ms | 1.480 ms | 0.024 ms |
| Storm Corridor, transport off | 1 | 0.447 ms | 1.619 ms | 0.039 ms |
| Storm Corridor, transport off | 4 | 1.849 ms | 2.716 ms | 0.028 ms |
| Storm Corridor, transport off | 16 | 7.157 ms | 12.775 ms | 0.062 ms |
| Storm Corridor, transport on | 4 | 2.331 ms | 3.323 ms | 8.456 ms |

The restored [`timing_observation.gd`](../../../godot/scripts/pixelflyers/timing_observation.gd)
copies existing native publication identities and durations. The bounded
[`native_timing_profile.gd`](../../../godot/scripts/pixelflyers/native_timing_profile.gd)
counts duplicate/stale/unavailable samples, observed and missing ticks, interval
histogram tails and at most sixteen slow contexts. They own no simulation clock
and do not mistake rendered frame rate or repeated native receipts for new native
work.

On 13 December the local Linux diagnostic engine was **Godot 4.7.2**, hash
`ed1daf0bf001b61586d9930840f2f1394092c079`, rather than the pinned Godot 4.7
admission engine. All 20,032 probe checks passed. The retained runtime, flight
source, weather-continuity, weather-population and weather-view tests passed
1,823/82/1,208/1,086/90 checks respectively. Cloud/plume/source-bridge/cache tests
passed 150/212/134/47 checks. An initial source-bridge parse failure exposed the
missing standalone helper preload; recovering that unchanged dependency repaired
the test, and the original failed log was retained. This is useful diagnostic
evidence, not final pinned-engine, native, graphical-flight or Windows acceptance.

The following advisory costs come from that same diagnostic engine and a shared
Linux host. Each consumer requests nine spatial samples per 1/60-second host
step. The first sixty steps warm up the profile; the following three hundred
are measured. These are atmosphere consumers, not complete aircraft bodies.

| Condition | Consumers | Query batch median | Query batch p99 | Weather update p99 |
| --- | ---: | ---: | ---: | ---: |
| Calm, transport off | 1 | 0.056 ms | 0.362 ms | 0.145 ms |
| Calm, transport off | 4 | 0.206 ms | 0.352 ms | 0.027 ms |
| Calm, transport off | 16 | 0.838 ms | 1.161 ms | 0.011 ms |
| Storm Corridor, transport off | 1 | 0.463 ms | 2.121 ms | 0.013 ms |
| Storm Corridor, transport off | 4 | 2.191 ms | 7.501 ms | 0.061 ms |
| Storm Corridor, transport off | 16 | 8.206 ms | 14.108 ms | 0.041 ms |
| Storm Corridor, transport on | 4 | 2.643 ms | 5.417 ms | 11.946 ms |

The standard runtime's packed buffers total 45,192 bytes in this fixture.
Dictionary metadata, snapshots, engine allocations, textures and process memory
are excluded. Render FPS, native tickrate, force calculation and Rapier processing
are outside this isolated probe and must be measured in the integrated
application. The heavy sixteen-consumer Storm Corridor and scalar-update tails
remain visible; no performance target or speedup is claimed from these numbers.

## Integration handoff

Preserve exactly one ordinary shared weather owner, pass it to aircraft
consumers, advance only after accepted native/mechanical semantic progress, and
restore it through the ordinary session's authored-state contract. Keep calm air,
the explicit transport switch and current Water controls accessible. Wire the
recovered atmospheric tests and isolated probe into the source-bound hosted
qualification, then assess actual wind response, progressive damage and
playable routes in the final application. Root integration owns shared-file
adapters, public controls, retrieval routes, final receipts and portable delivery.
