---
title: Experimental Salva in ordinary Workbench
status: Current
document-kind: reference
scope: Opt-in Workbench particle ownership, shared mechanics and integration boundaries
canonical-for: [workbench-salva-integration]
last-reviewed: 2026-12-04
related-documents: [workbench-hybrid-water.md, workbench-salva-mechanics.md, ../operations/workbench-salva-evaluation.md]
---

# Experimental Salva in ordinary Workbench

SALVA-WORKBENCH-INTEGRATION-001 is an implementation candidate, Draft/HOLD.
It starts from mechanical consumer source `d52688eb2e49079019db66ac81abf7cedc80ed3e`
(PR #886), whose accepted-main ancestor is `7b991938a2b66e3d82e062873eac654eada02282`.
Genesis source `4385f1e16f613d5e1930ac7b32f3848f93ff27f5` (PR #888) is a
technical donor; its standalone application does not qualify this integration.

## Authority and application

Native C++ remains the sole cellular World owner. Selecting Salva changes the
Water authoring destination to a bounded particle population. Existing native
Water retains its native law. External particle authoring is not native-to-fluid
conversion. The option is in ordinary Workbench's Water Lab, alongside native
solver controls. Brush, line, rectangle and eraser routing use the existing
editor. Particle positions use native-cell coordinates and the existing camera.

Main owns physical callbacks. A particle session attaches to the same adopted
World2D as Workbench bodies and reuses the owner's native hard-surface collider
inventory. Actor-free Workbench acquires an empty owned mechanical cohort only
when selected. No independent timer or automatic second stepping route exists.
Committed terrain revisions fence advancement. An empty particle population
does not allocate a Fluid2D node. Rendering uses one batched presentation.

## Representation and replacement

The selected addon fixes particle radius when constructing its physical World.
The experimental owner scopes radius 4 to its World construction and restores
the global setting immediately. Existing actor owners are rebuilt through the
ordinary retained-native preparation route. Ordinary application defaults are
unchanged. The selected Godot 4.7/addon 0.35.2/Rapier 0.35.1 backend is retained.

Native-preserving actor changes capture particle positions and velocities at a
completed boundary into explicit sidecar custody, then restore them in the new
mechanical owner. Pending particle erasure refuses that operation until an
actual completed step acknowledges retirement. Backend solver caches are not
part of this semantic handoff. Explicit World reset discards externally authored particle liquid. Native-owned hybrid quantity or unresolved transfers refuse replacement until conservatively returned.
Save refuses while particle or handoff ownership remains; accepted save schemas
are unchanged. Coexistence alone is never described as Hybrid Flow. The separately labelled experimental Hybrid Waterworks performs actual conservative exchange through the [native transfer contract](workbench-hybrid-water.md).

## Supported mechanical profile

Particle Water uses radius 4 native-coordinate units, reference density 1000,
actual XSPH viscosity 0.1, and four bounded mechanical solver segments per
existing interval. Each interval still advances exactly 1/60 second. The
selected Salva dependency does not internally subdivide that timestep.
The [mechanics qualification record](workbench-salva-mechanics.md) retains
inviscid and eight-segment controls, force delivery, real dam release and
passive waterwheel measurements. Solver mass is not calibrated SI mass.

The portable evaluator requests one global Rayon worker when no explicit
worker environment is provided. The selected dedicated Rapier pool and native
worker pool retain their existing independent configuration. This is an
experimental evaluator profile; project defaults and accepted runtime
provenance remain unchanged. Exact application and compiled native identities
are recorded separately in the sealed candidate inventory.

## User controls and retained evidence

Use the [Workbench owner guide](../operations/workbench-salva-evaluation.md).
The [hybrid register](../qualification/salva-workbench/hybrid/README.md) retains
successful and adverse original receipts. All active populations share the
actual Workbench space. Native Water preserves its selected native authority;
transfer currently admits only mass8 FreeMass and refuses other native laws.
The persistent Cell representation and existing save schemas are unchanged.

## Qualification status

Implementation and cumulative qualification are in progress. The unchanged
mechanical foundation passed its ordinary owned Workbench 30-check test locally
using the exact pinned Godot 4.7 engine before integration. That baseline is not
an integration pass. Linux graphical, Windows, extracted portable delivery,
physical liquid behavior and owner-action evidence require their own receipts.
No physical owner acceptance, Ready promotion, mainline merge or default
selection is claimed.

## Salva core with big particles (plan and phase 1, 2026-12-05)

Status: **experimental, Draft**. The owner asked for Salva as the core liquid solver, with existing native solvers at boundaries, surfaces and interaction zones "as and when required". The engine's aim is a fun emulation of physics, not a rigorous simulation.

**Measured cost** (AMD Ryzen 5 5600X; Workbench physics step time from `rapier_physics_bridge.last_step_time_ms()`, which includes Salva; owner canvases water-silly and water-silly-adv2 with native Water replaced by a particle lattice at spacing 2r):

| Radius | Steps per tick | water-silly | water-silly-adv2 |
|---|---|---|---|
| 4 | 4 | 1,490 particles: 44 ms | — |
| 8 | 2 | 378 particles: 20 ms | 459 particles: 48 ms |
| 16 | 1 | 100 particles: 13 ms | 119 particles: 32 ms |

- Headless runs are about 2.5× slower than windowed runs for the same work. Measure in a window.
- A particle's cost grows with its reach (each boundary sample within the kernel counts). So the same Water area costs roughly the same at any radius and segment count.
- The savings come from fewer solver segments per tick, which a big particle tolerates.
- **Terrain shape count dominates.** Each particle samples every hard-surface collider shape within its kernel, and the bridge merges only identical row runs. A diagonal or curved stroke therefore becomes a stack of one-row rectangles. Measured on three canvases:

  | Canvas | Terrain shapes | Radius 8, 2 steps | Radius 16, 1 step |
  |---|---|---|---|
  | water-silly | 190 | 20 ms | 13 ms |
  | water-silly-adv2 (brush strokes) | 1,223 | 48–68 ms | 32–53 ms |
  | Blocky copy of adv2 (8×8 blocks, `setup-water-silly-adv2-clean.json`) | 233 | 7.5 ms | 4.3 ms |

  The blocky copy has the same layout and Water and behaves the same: slosh, pour over the lip, drain through the tank hole, fill the lower basin. It runs cheaper than native Wave (about 9 ms) and PF bulk (about 19 ms) on the original. With the packaged launch settings (compatibility renderer, `--rapier-production-owned`) the blocky copy at radius 8 runs at 6.8 ms.
- For comparison, native Wave runs water-silly-adv2 in about 9 ms per tick and PF bulk in about 19 ms.

**Design** (phases):

1. **Big particles and one pixel surface** (this change).
   - Particle radius 4, 5, 6, 7, 8, 12 or 16 (Water Lab → Salva Flow → Particle size, or `--salva-radius=N`).
   - Solver segments follow the radius: 4 for radius 4 (the qualified profile), 2 for radius 5–6 and 1 for radius 7 and above.
   - **Steps per tick** (or `--salva-segments=N`) overrides the segments, 1–4, from the next tick.
   - Steps per tick on the blocky adv2 copy (packaged launch settings, windowed, 10 s; "escaped" counts particles that left the canvas through a wall):

     | Radius | Particles | 4 steps | 3 steps | 2 steps | 1 step |
     |---|---|---|---|---|---|
     | 4 | 1,807 | 18.3 ms | 13.6 ms | 9.7 ms (1 escaped) | 6.7 ms (50 escaped) |
     | 5 | 1,153 | — | 11.4 ms | 7.6 ms | 4.7 ms (5 escaped) |
     | 6 | 806 | — | 9.4 ms | 5.9 ms | 3.8 ms |
     | 7 | 581 | — | — | 6.5 ms | 3.8 ms |

     Cost falls almost in proportion to steps. The look stays close to radius 4 at 4 steps down to radius 5 at 2 steps; radius 6–7 at 1 step gives slightly bigger droplets.
   - The surface mesh has fixed, very large bounds. Godot's bounds for it did not follow the moving particles, and with a camera offset the whole surface was culled at times.
   - The presentation adds each particle's (1−d²)² kernel, reach 2r, into a world-pixel field (one texel per cell). A threshold shader draws every texel above half density as Water, with a lighter band just inside the free surface.
   - The body reads as one pixel liquid rather than discs. **Inspect individual particles** still shows the discs.
   - Hybrid native exchange keeps the qualified radius-4 lattice and refuses other sizes.
   - **Load start as particles** (Salva Flow page) reloads the current start with every native Water cell turned into particle Water on one 2r lattice. If a size change is still rebuilding the owner, it is queued.
2. **Automatic cell handoff.**
   - Particles that rest in a pool for a while return to native Water through the hybrid journal, where cells are cheap and sleep.
   - Particles that touch non-solid native matter (Sand, Lava, Oil, gas pockets) deposit locally, so native rules apply.
   - Large native bodies set in motion (an opened gate, a broken wall) convert to particles within an active zone.
   - Needs the journal's quantity lattice generalised beyond radius 4.
3. **Cheaper boundaries** (the biggest lever). Build the hard-surface colliders from a terrain mask snapped to small blocks, or from simplified outlines, instead of exact row runs. Native cells stay exact; only collision shapes coarsen, by a few cells, which suits a fun emulation. The blocky adv2 copy shows the expected gain: 5× fewer shapes, 9× cheaper.
4. **Persistence.** Saving converts particles to cells (or refuses, as now). Fall back to native particles if Salva limits bite.

### Salva Oil: the first liquid interaction (2026-12-05)

Status: **experimental, Draft**. The owner chose radius 5 at 2 steps and asked for interactions with Sand and other liquids, starting with Oil.

- **What it is.** A second particle population (`WorkbenchSalvaHost._oil_fluid`, one more `workbench_salva_session.gd` owner) in the same Salva space and solver as particle Water. Its reference density is 600 (Water 1000) and its XSPH viscosity 0.3 (Water 0.1). The two liquids push on each other inside one pressure solve, so Oil floats, layers and sloshes with Water. No new native exchange or bridge change is involved.
- **Ownership.** Oil follows the Water population's lifecycle in the host: it binds after Water in the same parent and radius, shares its step preflight and admission, takes and restores its own value handoff on a preserved replacement, and shuts down on explicit replacement, disable or close. Admission keeps the existing cross-owner occupancy check, so Oil and Water particles are never placed on top of each other. Any Oil particle blocks authored saves, like particle Water.
- **Authoring.** Water Lab → Salva Flow → **Choose Oil brush**, or the Oil material, paints Oil particles. The Eraser retires both liquids. **Load start as particles** converts native Oil cells to Oil particles on the same 2r lattice as Water.
- **Presentation.** A second interpolated surface (`SalvaOilPresentation`) in native Oil's palette colour (`4b4348`) with a lighter crest, drawn above Water.
- **Density choice** (radius 5, 2 steps; 120 × 40 Oil under 120 × 40 Water in a basin; share of Oil particles above the Water median height; headless, so only the tick counts matter):

  | Oil density | XSPH | Oil above the Water median |
  |---|---|---|
  | 800 (real oil) | 0.3 | 38% at 600 ticks, 54% at 1,500 |
  | 700 | 0.3 | 81% at 600, 92% at 900 |
  | 600 | 0.1 | 88% at 600, 94% at 900 |
  | **600** | **0.3** | **96% at 300, 98% from 450** |
  | 600 | 0.6 | 67% at 600 (stuck) |
  | 400 | 0.3 | 100% at 450 |

  In this solver a realistic 800 separates too slowly to read as floating; 600 reads as Oil within a few seconds.
- **Cost.** Windowed, packaged launch settings, radius 5 at 2 steps, blocky adv2 copy with its top 16 Water blocks as Oil (`setup-water-silly-adv2-clean-oil.json`): 947 Water + 206 Oil particles run at 7.9 ms per physics step, against 7.0 ms for the same 1,153 particles as Water only. The Oil lands on the Water in the tank and stays a layer on top in the lower basin.
- **Not yet.** Salva Oil has no native chemistry: it does not burn, and native Fire, Lava or Acid do not see it. Native Oil cells that were not converted do not interact with particles. Both need phase 2 (local deposit back to cells at interaction zones).
- **Regression.** `godot/tests/test_workbench_salva_oil.gd` starts Oil under Water, converts both with Load start as particles, and requires both populations kept and drawn, saves blocked, and Oil risen at least 10 cells above Water after 600 ticks.

The baseline still applies: production defaults, native liquid laws, save schemas and ADR-009 authority are unchanged. Salva Flow stays opt-in.
