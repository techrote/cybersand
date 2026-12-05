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
3. **Cheaper boundaries** (the biggest lever; implemented 2026-12-05, see "Coarse liquid boundary with packed Sand" below). Build the hard-surface colliders from a terrain mask snapped to small blocks, or from simplified outlines, instead of exact row runs. Native cells stay exact; only collision shapes coarsen, by a few cells, which suits a fun emulation. The blocky adv2 copy shows the expected gain: 5× fewer shapes, 9× cheaper.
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
- **Chemistry.** Originally Salva Oil had no native chemistry. The cell coupling below now hands particle Oil that touches Fire or Lava back to native Oil cells, which burn, and absorbs native Oil cells that touch particle Oil.
- **Regression.** `godot/tests/test_workbench_salva_oil.gd` starts Oil under Water, converts both with Load start as particles, and requires both populations kept and drawn, saves blocked, and Oil risen at least 10 cells above Water after 600 ticks.

### Coarse liquid boundary with packed Sand (phase 3, 2026-12-05)

Status: **experimental, Draft**. The owner asked for Salva liquid to interact with Sand, with performance in mind.

- **What it is.** Salva samples every terrain collider shape near a particle. Exact terrain (one rectangle per merged pixel run) made brush-stroke canvases several times slower than blocky ones. `CyberNativeCellWorld.get_fluid_boundary_chunk_rectangles(block, tile_budget, trim_tops)` builds a second, coarse terrain on a block grid:
  - A block is solid when it holds any hard cell, or when at least half its cells are granular (packed Sand, Salt, Coal and the other `supports_granular_load` powders). Loose falling grains do not count.
  - Each horizontal run of solid blocks starts at its highest solid row, so flat floors and Sand surfaces stay cell-accurate. Walls keep at least block thickness.
  - The packet uses the hard-surface chunk format (64×64 tiles).
  - Each call rescans at most `tile_budget` (64) tiles. Tiles whose native chunk has slept since their last scan are skipped. A per-call wake check, plus any hard-surface revision change, marks tiles for rescan.
- **Ownership.** The simulation worker builds the packet when `set_fluid_boundary(block, budget, trim)` asks for it and publishes it on each snapshot (`fluid_boundary_chunk_rectangles`). `workbench_salva_boundary.gd` installs changed chunks as Salva-only static bodies in the Workbench physics space: at most 64 chunks per frame after the first complete install, which Salva steps wait for. Native cells are never changed by it.
- **Collision groups** (measured): Salva pairs a fluid and a boundary when `(fluid.mask & body.mask)` or `(body.layer & fluid.layer)` is non-zero.
  - Exact terrain stays on layer 1 / mask 1.
  - The coarse bodies use layer 2 / mask 4.
  - Every particle population uses layer 6 / mask 4, so it sees the coarse blocks and the other particle liquids, but not exact terrain.
  - Bodies in the bridge roster gain layer 2, so liquid still pushes actors. Rapier keeps actors (mask 1) and the coarse blocks apart.
- **Lift and clearance.** A particle that starts inside a boundary is blasted out by the solver, often through the floor. So:
  - Newly solid rectangles lift covered particles to their top (Sand landing on Water displaces it upward).
  - Admission keeps a full particle radius of clearance from the blocks.
- **Choices** (radius 5, 2 steps):
  - **Block size.** Default 4 cells (`--salva-boundary=N`, 0 = exact terrain). 8-cell blocks pinned part of an Oil layer under Water. 4-cell blocks did not.
  - **Run-level trims.** Per-block trims cost 70% more Salva time on brush strokes, because they split diagonal runs.
- **Measured** (windowed, packaged launch settings, radius 5, 2 steps):

  | Canvas | Salva sees | Shapes | Physics step |
  |---|---|---|---|
  | water-silly-adv2 (brush strokes) | exact terrain | 1,223 | 56 ms |
  | water-silly-adv2 | 4-cell blocks, per-block trims | 639 | 17.8–22 ms |
  | water-silly-adv2 | 4-cell blocks, run trims (default) | 376 | 10.0–10.6 ms |
  | water-silly-adv2 | 8-cell blocks, run trims | 234 | 8.7 ms |
  | blocky adv2 copy | exact terrain | 233 | 8.5 ms |
  | blocky adv2 copy | 4-cell blocks (default) | 233 | 8.2 ms |

  The worker-side packet costs about 0.04 ms per tick with sleeping-tile skipping (0.4–1.0 ms before it).
- **Sand bank.** On a settled Sand bank, no particle centre entered the bank's core in 630 samples over 300 ticks with 4- or 8-cell blocks. With exact terrain, 117 of 720 samples did (`godot/tests/test_workbench_salva_sand_boundary.gd`).
- **Known look.** Particles rest about a radius above the boundary, which showed as a dark gap under the surface. The presentation now draws each kernel 0.6 r lower and 10% wider. Flat floors and Sand beds touch; Sand slopes keep a thin line.

### Small particle sizes (2026-12-05)

The owner asked whether the boundary savings allow particle sizes 4, 3 or 2. Sizes 2 and 3 were added (Particle size picker, `--salva-radius=N`); Steps per tick now offers up to 8 (`--salva-segments=N`).

Measured on water-silly-adv2 (brush strokes), coarse boundary, windowed, packaged launch settings, calm steps off, 600 ticks. "Escaped" counts particles that left the canvas through a wall.

| Size | Steps | Particles | Physics step | Escaped |
|---|---|---|---|---|
| 5 | 2 | 1,135 | 10.9 ms | 0 |
| 4 | 2 | 1,786 | 12.8 ms | 1 |
| 4 | 4 | 1,786 | 25.1 ms | 1 |
| 3 | 2 | 3,172 | 14.6 ms | 1 |
| 3 | 3 | 3,172 | 20.6 ms | 1 |
| 3 | 4 | 3,172 | 27.3 ms | 0 |
| 3 | 6 | 3,172 | 42.3 ms | 0 |
| 2 | 2 | 7,169 | 24.8 ms | 70 |
| 2 | 3 | 7,169 | 33.8 ms | 9 |
| 2 | 4 | 7,169 | 39.8 ms | 5 |
| 2 | 6 | 7,169 | 54.5 ms | 3 |

Automatic steps: size 2 → 4, size 3 → 2, size 4 → 4 (the qualified profile the physics tests use; 2 can be chosen by hand), sizes 5–6 → 2, 7 and above → 1. Size 3 at 2 steps gives visibly finer droplets and spray for about a third more cost than size 5. Size 2 costs 2–4× more and leaks through thin brush-stroke walls.

### Cell coupling: wet and washed Sand, native liquids, Lava and Fire (2026-12-05)

Status: **experimental, Draft**. The owner asked for Water pushing or washing Sand away, wet Sand, and native liquids meeting Salva liquids.

- **Mechanism.**
  - After each completed Salva step, the host posts the completed particle positions and velocities of Water and Oil to the simulation worker (`post_salva_coupling`). Only the newest input is kept.
  - Between ticks the worker calls `CyberNativeCellWorld.apply_salva_coupling` once (`salva_cell_coupling.inc`). Each particle probes 8 cells just beyond its radius, and Sand probes look one block further.
  - The result rides the next snapshot (`salva_coupling`, with a serial). The host consumes it once.
  - Particles are skipped when the boundary scan's per-tile flags show no granular or liquid/fire cells nearby. Sand work runs only next to a solid block.
- **Effects** (each with a per-call budget):
  - **Wet Sand.** Sand touched by particle Water is soaked (`state_a` 255). The Sand kernel lets wet Sand slide sideways only 1 time in 16, so it holds steep banks. The render state byte now projects Sand `state_a`, and the palette shader darkens wet Sand.
  - **Sinking.** Soaked Sand falls on alternate ticks, so it drifts down through the liquid. Strict tick-parity alternation (not a random skip) never leaves a lone grain quiet long enough for its chunk to sleep mid-fall.
    - A 40×10 Sand drop settled after 165 ticks through air and 237–264 through particle Water.
    - Newly packed Sand lifts the covered particles, so Water rises above the bed.
  - **Drying** (per 64×64 tile, because soaked grains keep sinking and cell positions go stale). A tile records the tick it last soaked a cell. After `soaked_ticks` (120) without new contact, its soaked Sand turns damp (160): still dark and clumping, no longer slow. After `damp_ticks` (1,800) more, it is dry.
    - At most 4 tile passes per call.
    - Sand still touching particle Water is re-soaked (anything under 200).
    - With no particles left, the host keeps posting empty coupling inputs once per native tick until no tile is wet.
  - **Washing.** A particle faster than `erode_speed` (45 cells/s) that touches a movable granular cell lifts it. With probability rising to certain at twice the threshold, the grain moves downstream and up, else straight up, else back. Native gravity resettles it where the stream lets it fall. Contact is by shear: grains usually lie along the stream, not ahead of it.
  - **Absorption.** Native Water or Oil cells touching their particle liquid are removed and reported per 2r bucket. The host pools them into 4r buckets. Every (2r)² cells become one particle, placed on top of the local particle column.
  - **Lava.** Particle Water touching Lava turns every touched Lava cell to Stone, releases Steam and is consumed.
  - **Fire.** Particle Water turns touching Fire into Steam.
  - **Ignition.** Particle Oil touching Fire or Lava is deposited back as 24 native Oil cells with Fire. The particle is retired.
- **Cost.** On water-silly-adv2, 1,135 particles, about 33 µs per tick on the worker (1.2 ms before per-tile gating). Physics step time is unchanged. `--salva-no-coupling` turns it off.
- **Measured** (`godot/tests/test_workbench_salva_cell_coupling.gd`, headless, radius 5):
  - Scene A, a jet against a Sand bank plus a native Water pool: 176 Sand cells wetted, 236 washed, 3,578 native Water cells absorbed into 29 particles.
  - Scene B, Water and Oil dropped on Lava pools: 40 of 40 Water particles quenched about 80–230 Lava cells, and 30 of 30 Oil particles ignited.
- **Calm water.** The coupling result also reports the fastest particle speed. After 45 completed steps with every particle below 24 cells/s, Water and Oil run 1 solver step per tick. Any faster particle restores the configured steps on the next result. Hybrid Water keeps its own segments. `--salva-no-calm-steps` turns it off.
  - In a resting basin it engaged at about 800 ticks and cut the physics step from about 1.4 to 1.0 ms (headless).
  - On water-silly-adv2 it never engages, because the canvas keeps draining. It is a small win for settled worlds only.
- **Lift is a relocation.** The backend has no in-place move: `set_points_and_velocities` and `set_points` append (measured), and `delete_points` takes effect at the next step. Lifted copies are therefore added immediately, and the covered originals are retired through the ordinary deferred retirement. A population with a retirement still awaiting its step keeps the rectangles for the next frame.
  - The first lift implementation called `set_points_and_velocities`. It duplicated the lifted particles and tripped the `completed_particle_population_mismatch` quarantine when Sand sank into Water. `godot/tests/test_workbench_salva_wet_sand.gd` covers this path.
- **Final cost** (windowed, packaged launch settings, 900 ticks, worker-side coupling and boundary times in parentheses):
  - Blocky adv2 copy with a Sand bed (`setup-water-silly-adv2-clean-sand.json`): radius 5 at 10.6 ms (coupling 0.25 ms, boundary scan 0.42 ms); radius 3 at 14.1 ms (0.38 ms, 0.49 ms).
  - Brushed water-silly-adv2: radius 5 at 12.2 ms; radius 3 at 15.6 ms.
  - Moving and soaking Sand keeps its chunks awake, so the boundary scan costs more on Sand canvases than on bare terrain.
- **Not yet.**
  - A wet grain that leaves its tile without being re-soaked stays wet.
  - Absorption remainders below one particle per 4r bucket stay pending.
  - Native Water touching a particle body is drained into it rather than balanced by pressure.

The baseline still applies: production defaults, native liquid laws, save schemas and ADR-009 authority are unchanged. Salva Flow stays opt-in.

### Sizes 1–20, fuller clipped surface, settled handoff (2026-12-05)

- **Sizes.** Every whole particle size from 1 to 20 is available (picker and `--salva-radius`). The owner wants small sizes for clip-through effects such as "radiation", and large ones for organic globules. Size 1 and 2 lattices from Load start as particles are capped at 8,192 particles.
- **Sand probes scale with size.** Big particles rest about two radii off the boundary, so the far Sand probe reaches `max(r + 1.5, 2.2 r) + 4` cells. Radius 12 previously never wetted Sand.
- **Surface.**
  - The field threshold is now 0.3, with no downward offset. A second kernel per particle, 1.2 r lower (the "skirt"), fills the band between resting particles and the ground.
  - The threshold shader discards texels whose native cell is a hard surface or granular-support material, read from the presented material image. The fuller surface therefore never covers walls or Sand.
  - Floors and Sand beds now meet the liquid at radius 3 and 12.
  - The drawn surface reaches about 1.8 r above particle centres (it was about 0.8 r), which narrows the gap under floating bodies. The owner accepts some offset at large sizes.
- **Settled handoff.**
  - A connected particle body whose 64×64 tiles have all stayed under 20 cells/s for 180 coupling results is handed back to native Water. Its particles retire, and `(2r)²` native Water cells are deposited around each position, lowest rows first.
  - Settled tiles do not absorb native Water. Any particle entering a settled tile, or a particle faster than 60 cells/s next to one, wakes it, and contact absorption then pulls the pool back into particles locally.
  - Settling one tile at a time ping-ponged: deposited Water leaked into particle-holding neighbours, which absorbed it, dropped new particles and woke the pool. Hence the whole-body rule.
  - `godot/tests/test_workbench_salva_settle.gd`: 135 resting particles become 12,714 native cells (94% of 13,500), and a splash wakes the pool and re-absorbs 48–96 particles (3 of 3 runs).
  - On water-silly-adv2 the lower pool is always fed by the waterfall, so it never settles (21 particles in 30 s; 12.1 ms per step either way). The gain is for worlds that come to rest.
  - `--salva-no-settle` turns it off.

### Owner toggles for emergent behaviour, kernel reach, actors canvas (2026-12-05)

- **Settle mode** (Salva Flow page; `--salva-settle-tiles`, `--salva-no-settle`):
  - *Whole bodies* is the default.
  - *Per area (ping-pong)* keeps the per-tile settling the owner asked to preserve as an intentional behaviour. Deposited native Water leaks into neighbouring particle tiles, which absorb it back. In a resting basin, one area handed 33 particles to native Water and neighbours pulled 29 back within about 600 ticks.
  - *Off* disables settling.
- **Kernel reach** (`physics/rapier/fluid/fluid_smoothing_factor`, default 2.0 particle radii; Salva Flow page or `--salva-smoothing=F`). It is read when a physics space is created. Windowed, brushed water-silly-adv2, 600 ticks (the owner's Godot was also running, so compare within a row):

  | Size / steps | 2.0 | 1.75 | 1.5 | XSPH viscosity off (2.0) |
  |---|---|---|---|---|
  | 2 / 4 | 59.9 ms | 48.2 ms | 49.9 ms | 59.9 ms |
  | 5 / 2 | 18.1 ms | — | 14.7 ms | 19.3 ms |

  A shorter reach saves about 20%. Water's XSPH viscosity (0.1, `--salva-xsph=V`) costs nothing measurable. Per the owner, size 2 at 4 steps is part of the benchmark set: it fits through the narrow pipe into the lower reservoir and shows wave breaking.
- **Actors canvas.** `setup-water-silly-adv2-clean-actors.json` is the Sand canvas plus passive physical actors dropped into the tank: reference barrel, gyrocrate, acrobat (6 articulated parts), rocker, and the Salva waterwheel in the tank's waterfall. PixelBoats are not Workbench catalog models; they use their own controller (`pixelboat_profile.gd`, `pixelboat_controller.gd`) and would need catalog integration first.

### Salva solver experiment (2026-12-05)

Profiling a locally built godot-rapier 0.35.2 showed two things. Per-boundary parallel loops cost about 5 ms per Salva step, because godot-rapier registers one boundary per collider. Pressure tolerance and substep settings had no measurable effect. A reviewable, unshipped salva2d patch, its build steps and the measurements are in [tools/salva_patches](../../tools/salva_patches/README.md). It brings size 5 from 18.3 to 7.7 ms and size 2 at 4 steps from 52.4 to 34.9 ms. Adopting it means replacing the pinned runtime (an owner decision) or upstreaming the change.

### Stock-runtime speed-ups: thread cap and wall packing (2026-12-05)

These work with the shipped godot-rapier 0.35.2, without the Salva patch.

**Thread cap (adopted, on by default).** Salva's parallel loops use Rayon's global pool, which defaults to every logical core and competes with the native simulation's workers. `WorkbenchSalvaHost.configure` sets `RAYON_NUM_THREADS` before any Salva step to about a third of the logical cores (minimum 2, maximum 4). `--salva-threads=N` overrides it (0 = no cap), and an explicit environment value wins.

Measured windowed (6 cores / 12 threads, brushed water-silly-adv2, three interleaved repeats each):

| Size / steps | Default pool | 4 threads | Change |
|---|---|---|---|
| 5 / 2 | 9.0–9.3 ms | 5.5–5.9 ms | −39% |
| 3 / 2 | 15.6–16.7 ms | 10.8–10.9 ms | −33% |
| 2 / 4 | 38.2 ms | 35.1 ms | −8% |

In-game check with the automatic cap at size 5: 5.8–5.9 ms, against 8.6–8.8 ms with `--salva-threads=0`.

**Wall packing (experiments, off by default).** Godot-rapier 0.35.2 makes every collision shape its own Salva boundary; it has no static-body compound merging. Ways to give Salva fewer pieces, measured on the same canvas:

| Salva walls | Pieces | Size 3 step | Particles escaped (600 ticks) |
|---|---|---|---|
| Rectangles (default) | 376 | 27.3 ms | 0 |
| `--salva-boundary-packed`: one segment outline per 64×64 chunk | 110 | 13.9 ms | 22–25 |
| Packed plus native rescue of buried particles | 110 | 13.5 ms | 194 |
| `--salva-boundary-oriented`: packed with Rapier's one-sided outlines | 110 | 13.0 ms | 18 |
| `--salva-boundary-convex`: traced outlines split into convex pieces | 349–408 | 18.6–20.4 ms | 1–3 |

- Segment outlines are hollow. A particle that crosses one is not pushed back, so Water leaks through floors.
- Rapier's oriented (solid-sided) polylines need one closed index loop per shape, and Godot's segment-pair data never forms one, so "not a closed loop".
- Convex decomposition of blocky outlines makes about as many pieces as there are rectangles.
- The leak-free route is godot-rapier main (0.36.1), which merges a static body's shapes into one compound collider: one solid boundary per chunk body. See the next section.

**Godot-rapier main (0.36.1, Salva 0.11.0, stock, local build).** Measured in a benchmark-only project copy; not shipped.

- **Integration.** `test_workbench_salva_session` passes. The plain dam case of `test_workbench_salva_physics` holds. Everything that relies on CyberSand's custom fluid collision groups fails:
  - particle Water falls through the coarse boundary;
  - Oil no longer floats on Water;
  - liquid no longer drives the waterwheel.
- **Speed and leaks with exact walls** (`--salva-boundary=0`, no custom groups; each static chunk body becomes one compound collider and one Salva boundary), 400 ticks, auto thread cap:

  | Size / steps | Physics step | Particles escaped |
  |---|---|---|
  | 5 / 2 | 3.6 ms | 1 |
  | 3 / 2 | 8.4 ms | 74 |
  | 2 / 4 | 25.3 ms | 142 |

- **Conclusion.** Compound merging gives the boundary-count win, but merged walls leak like hollow outlines, and the fluid group behaviour differs. Adopting 0.36.1 needs both investigated first. This is recorded for techrote/godot-rapier-physics-pixelmod#11.

### Known issue: non-deterministic runs (owner report, 2026-12-05; not investigated)

The owner observed this on `water-silly-adv2-clean-actors` at particle size 5 with 2 steps (thread cap on, stock runtime). Repeated loads of the same start diverge:

- **Common outcome on the first or second load:** the gyrocrate is bumped sideways early, lands in a swirl of Water with Water overhead, then twitches and throws a burst or shower of particles across the canvas. At least three slightly different variants of this were seen.
- **Other loads:** the gyrocrate falls a little later, produces no burst, and floats on the surface with the other actors. Several minor variants were seen.

At the owner's request (limited quota) this was not investigated. Likely contributors, all unverified:

1. Salva's Rayon-parallel loops, which accumulate floats in a thread-dependent order; the thread cap changes the scheduling.
2. The cell coupling's asynchronous mailbox. The worker applies the newest posted observation when it captures a snapshot, so which tick an absorption, erosion or rescue lands on depends on timing.
3. Lift and relocation (add plus deferred retire), which depends on when a sand or boundary change is installed. The boundary installs at most 64 chunks per frame.
4. Main-thread frame pacing relative to the native worker.

The burst itself looks like the "particle starting inside a boundary is blasted out" effect. A body or block appearing over particles, or a relocation landing inside a moving body, would trigger it. Strict deterministic replay of Salva Flow is not claimed anywhere; the repository's determinism contracts cover native cells and fixtures, not this experimental mode.

### Handover (2026-12-05)

Status: **experimental, Draft** (PR techrote/cybersand#923, stacked on #893). It is ready for rework, integration and reconciliation by another agent.

**Branch contents.** Commits `6f8cf9d56` to the head of `claude/salva-core-big-particles`. Each commit message carries its measurements. In order:
- big particles and the pixel surface;
- sizes and steps;
- Oil;
- the coarse block boundary with packed Sand;
- cell coupling (wet and washed Sand, absorption, Lava, Fire, Oil ignition);
- soaked and drying Sand, and the add-then-retire lift;
- sizes 1–20, the terrain-clipped surface and settled handoff;
- settle-mode and kernel-reach toggles;
- the thread cap;
- the wall-packing experiments;
- the Salva patch notes.

**Native changes** (GDExtension DLL not committed; built locally with `rebuild_and_test.sh`):
- `get_fluid_boundary_chunk_rectangles` and `diagnostic_fluid_boundary_stats` in `cyber_native_cell_world.*`;
- `apply_salva_coupling` in `salva_cell_coupling.inc`;
- `World::chunk_awake_at`;
- the Sand kernel's wet and soaked rules in `world.cpp`;
- Sand's visual state in `material_appearance.hpp`.

Native core tests (192) pass. A runtime publication still has to follow the repository's normal publication path.

**GDScript:**
- `workbench_salva_host.gd`, `_session.gd`, `_controls.gd` and `_presentation.gd`;
- new `workbench_salva_boundary.gd`;
- `simulation_worker.gd` and `simulation_snapshot.gd` (boundary packet, coupling mailbox);
- `main.gd` accessors;
- the palette shader's wet Sand tint.

**Tests** (all pass on the stock runtime): `test_workbench_salva_big_particles`, `_oil`, `_sand_boundary`, `_cell_coupling`, `_wet_sand`, `_settle`, plus the existing `_session`, `_ui`, `_physics` and `test_workbench_hybrid_water`.

**Evidence and tooling:**
- `godot/tests/probe_workbench_salva_timing.gd` (windowed timing probe);
- the canvases in `godot/tests/fixtures/salva_canvases/` (the owner's brushed water-silly-adv2, its blocky copy and the Oil, Sand and actor variants);
- `tools/salva_patches/` (unshipped Salva 0.10.0 patch and measurements).

**Launch flags** (all opt-in except the thread cap):
- `--salva-flow`, `--salva-radius=1..20`, `--salva-segments=1..8`;
- `--salva-boundary=-1|0|2|4|8|16`, `--salva-boundary-untrimmed|-packed|-oriented|-convex`;
- `--salva-no-coupling`, `--salva-no-calm-steps`, `--salva-no-settle`, `--salva-settle-tiles`;
- `--salva-smoothing=F`, `--salva-xsph=V`, `--salva-threads=N`.

**Reconciliation notes for the integrator:**
- **Base and publication.** PR #923 is stacked on #893 (Salva Workbench integration) and touches the shared worker, snapshot and native world adapter. Rebase it onto whatever #893 becomes. Runtime publication is required for the native changes.
- **Collision-group convention.** The convention here (fluids layer 6 / mask 4, Salva-only boundary layer 2 / mask 4, actors gain layer 2) is tuned to godot-rapier 0.35.2. On 0.36.1 it breaks (see the trial above and techrote/godot-rapier-physics-pixelmod#11).
- **Determinism.** See the known issue above. Any qualification or replay claim for Salva Flow needs a decision on synchronous coupling and on single-threaded or fixed-order Salva first.
- **Owner preferences** to preserve as toggles: per-area settle ping-pong, tiny-particle clip-through, huge-particle globules, wave breaking at size 2 with 4 steps, and short kernel reach. Always include size 2 at 4 steps in test sets.
- **Off-repo work.** Salva and godot-rapier performance work is planned in techrote/salvaformance#10 and #11 and techrote/godot-rapier-physics-pixelmod#11 and #12.
