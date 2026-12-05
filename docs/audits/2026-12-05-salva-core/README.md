# Salva core: evidence record (2026-12-05)

Status: **experimental, Draft.** Evidence for draft PR techrote/cybersand#923 (branch `claude/salva-core-big-particles`, stacked on #893): Salva as the Workbench's core liquid solver. The design, every measurement and the handover notes are in [docs/architecture/workbench-salva.md](../../architecture/workbench-salva.md) (sections dated 2026-12-05, ending with "Handover"). This folder keeps the **visual evidence**, because pictures describe the desired behaviour better than numbers do, plus the prompt for the follow-up work in the two public forks.

- Integration tracking issue: techrote/cybersand#954 ("Integrate Salva core (PR #923): handover").
- Follow-up work outside this repository: [codex-handover-salva-forks.md](codex-handover-salva-forks.md) (techrote/salvaformance#10 and #11, techrote/godot-rapier-physics-pixelmod#11 and #12).
- To reproduce a shot: run `godot/tests/probe_workbench_salva_timing.gd` windowed, with a canvas from `godot/tests/fixtures/salva_canvases/` (`--shot=` and `--out=`).

## Screenshots

Numbers 01–15 were captured by the probe, windowed, with the packaged launch settings. Numbers 20–27 are the owner's own Workbench screenshots, and the owner's description is quoted where it shaped the work.

| File | What it shows or tests |
|---|---|
| 01-phase1-surface-r8 | Phase 1: big particles (radius 8) drawn as one interpolated pixel surface on the blocky adv2 canvas. The baseline "one body of pixel Water, not discs" look. |
| 02-sizes-steps-grid | The particle size against steps-per-tick comparison that led the owner to choose **size 5 at 2 steps** (it looked like size 4 at 4 steps at a fraction of the cost). |
| 03-oil-landing-t150 | Salva Oil (darker, density 600) landing on Salva Water in the tank: Oil stays on top while both slosh. |
| 04-oil-layer-t600 | Later: the Oil forms a separate floating layer in the lower basin. The desired oil/water layering. |
| 05-coarse-boundary-brushed | The owner's **brush-stroke** canvas with the coarse block boundary. Water rests on sloped strokes, pours over the lip and drains through the hole. Physics step 56 → 10 ms against exact terrain. |
| 06-coupling-jet-sand-pool | Cell-coupling test scene. A Water jet hits a settled Sand bank (left; wets and washes Sand) and particle Water lands on a native Water pool (right; the pool is absorbed into particles). |
| 07-coupling-sand-zoom | Zoom of 06: the darker crust on the bank top is **wet Sand** where the jet hit; the bank holds the Water back. |
| 08-sand-bed-waterfall-t300 | A Sand bed under the adv2 waterfall: Water lands on Sand, wets it, and Sand drains through the floor hole in the native solver. |
| 09-sand-bed-settled-t880 | The same scene settled: Water rests on the Sand bed. It shows the dark gap between liquid and ground that was later fixed (see 10 and 12). |
| 10-surface-gap-before-after | Top: the gap between the Water surface and the Sand. Bottom: after the first fix (kernels drawn lower), Water meets flat Sand; slopes keep a thin line. |
| 11-small-sizes-5-4-3-2 | The owner asked whether sizes 4, 3 or 2 were now affordable. Size 5/2 steps 10.9 ms, 4/2 12.8 ms, 3/2 14.6 ms, 2/4 39.8 ms (before the thread cap). Smaller sizes give finer droplets and spray. |
| 12-terrain-clip-skirt-r12-r3 | The final surface. Fuller field plus a "skirt" kernel, clipped against native walls and Sand: at radius 12 (top) and 3 (bottom) the liquid meets floors and Sand without covering terrain. |
| 13-sand-canvas-r3-final | Radius 3 on the Sand canvas: fine Water over a wet Sand bed (darker top band) in the lower basin. |
| 14-actors-canvas | `water-silly-adv2-clean-actors`. Passive physical actors (rocker, acrobat, gyrocrate, barrel) dropped into the tank ride the Salva Water; the Salva waterwheel sits in the waterfall. |
| 15-patched-salva-r2-wave | Radius 2 at 4 steps with the experimental patched Salva (`tools/salva_patches`). The rich breaking and splashing behaviour is unchanged by the patch. |
| 20-owner-big-particles-a | Owner screenshot from the "bigger Salva particles" phase. Big-particle Salva Water sweeping through the adv2 canvas, cited as the organic, sloshy look to aim for. |
| 21-owner-big-particles-b | Owner screenshot, same phase: big-particle Water spreading through the lower canvas. |
| 22-owner-r2-clipthrough | Size 2, 1 step. Tiny particles **clip through thin walls** and fill the lower reservoir. Owner: an interesting unusual behaviour worth keeping as a toggle (a "radiation" or "macroquantum" look). |
| 23-owner-r12-globules | Size 12. Huge particles form **organic globules** that join and split. Owner: "feels very organic and kinetic"; keep as a style. |
| 24-owner-r12-barrel-gap | Size 12 (orange circle): the barrel floats about a particle size above the drawn surface. The owner accepts this offset at large sizes. |
| 25-owner-r3-barrel-gap | Size 3 (red circle): the same body/surface gap, much smaller at small sizes. |
| 26-owner-nondeterminism-burst | **Known issue.** Actors canvas, size 5 / 2 steps. On some loads the gyrocrate is bumped into a swirl with Water overhead, twitches, and throws a burst or shower of particles. |
| 27-owner-nondeterminism-calm | The same start on another load: no burst; the gyrocrate floats calmly with the other actors. Runs are not deterministic (see the architecture doc's known-issue section). |

### Owner screenshots described but not saved as files
- **Wave breaking (size 2, 4 steps).** A plunging breaker formed naturally on the tank surface. The owner called it the most significant emergent behaviour at size 2 and asked to explore it.
- **Size 2 through the pipe (red circle).** Size 2 particles are small enough to flow through the narrow pipe into the lower reservoir. For this reason size 2 at 4 steps must be part of every Salva test set.

## Desired behaviours (from the owner, for anyone reworking this)
- A **fun emulation**, not a rigorous simulation. Bulk Water reads as one pixel liquid. Big particles are acceptable and even liked.
- Oil floats on Water. Water wets Sand (darker, clumpy, holds steep banks) and washes it away when fast. Sand sinks slowly through Water and dries afterwards.
- Native and particle liquids interact: native Water and Oil join particle liquids; Lava quenches to Stone with Steam; Fire is put out; particle Oil burns.
- Keep emergent or "wrong" behaviours as toggles, never delete them: per-area settle ping-pong, clip-through at tiny sizes, globules at huge sizes, wave breaking at size 2.
- Every real 10–20% speed gain matters; gains stack towards bigger worlds.
