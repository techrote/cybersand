# Native wet Sand (opt-in): evidence record, 2026-12-05

Status: **experimental, opt-in, default off.** A port of the wet-Sand behaviour first built for Salva particle Water (draft PR #923, `docs/audits/2026-12-05-salva-core/`) to the **standard native Water solvers**. It is solver-agnostic: Sand reads its four neighbours, so it works with Wave flow, PressureFlow, CellularYield or any other law that moves Water cells.

## Behaviour
- **Soaking.** Sand with a Water cell above, below, left or right becomes soaked (`state_a` = 255) when it updates.
- **Soaked Sand** (`state_a` ≥ 200) falls only on alternate ticks, using one tick parity for all columns (per-column parity striped a falling slug), so it sinks slowly through Water. A lone grain is never quiet long enough for its chunk to fall asleep mid-fall.
- **Wet Sand** (`state_a` > 0) slides sideways only 1 time in 16, so it clumps and holds steeper banks.
- **Drying.** Away from Water, each update has a 1-in-64 chance to lower `state_a` by 8, so fully soaked Sand dries in about 2,000 updates (owner feedback). The first rate, 1 in 16 by 16, dried too quickly. Sand only updates while its chunk is awake, so resting wet Sand stays wet and costs nothing.
- **Submerged piles stay wet.** Sand under soaked Sand also soaks, so wetness seeps down through a pile under Water and its buried base never dries while Water covers the top.
- **Rendering.** Sand's visual state byte now carries `state_a`, and the palette shader darkens wet Sand.

## Switch and ownership
- Core: `World::set_sand_wetting_enabled(bool)`, default false. With it off, every Sand rule is unchanged, so existing fixtures and determinism checks are untouched. The visual-state projection reads Sand `state_a`, which is 0 in all existing content.
- GDExtension: `CyberNativeCellWorld.set_sand_wetting_enabled` and `get_sand_wetting_enabled`. The adapter re-applies the flag before every tick, so prepared and rebuilt Worlds keep it.
- Launch: `--sand-wetting`, applied by `simulation_worker.gd` with the other World settings.

## Evidence
- Native: `test_wet_sand_opt_in` checks that Sand under a Water pool soaks when the switch is on and keeps state 0 when off. The core suite passes: 194 tests.
- `wet-on-off-tick500.jpg`: the owner's Sand canvas (the blocky water-silly-adv2 copy plus a Sand bed) with native Wave Water at tick 500, windowed. Top: `--sand-wetting` (a dark wet band down the drain funnel and along the Water edges). Bottom: off.
- Sampled every 2nd cell: about 310 wet of 6,661 Sand samples at tick 500, and 187 at tick 900 as exposed Sand dries; 0 with the switch off.
- Worker tick time was 5.7–9.0 ms against 6.6–8.0 ms, the same within noise.

## Not yet (for an integrator)
- No Workbench UI toggle yet; launch flag only. Not wired into level saves or gameplay presets.
- Only `Material::Sand` takes part (not Dust, Salt and the like), and only native Water wets it (not Brine or other liquids).
- Washing (fast Water carrying Sand) and the Salva-specific coupling are not ported. They depend on particle velocities.

## Owner observations on the first build (2026-12-05), for an integrator
Owner screenshots and a [comment on #955](https://github.com/techrote/cybersand/pull/955). The owner described the drying as "amazing". Per-solver sinking behaviour:
- **Wave flow:** only a tiny trickle of Sand sinks into standing Water (isolated grains inside the pool). Brushing Sand over Water made a flickering, strobing slug until it landed. The per-column alternate-tick fall was the suspected cause of the stripes; it now uses one parity for all columns. Not re-verified.
- **PressureFlow:** Sand does not sink at all. It only reaches the pool floor by falling into voids and cavitation made by waves and sloshing. Tall wet Sand spires stand in and above the Water.
- **FreeMass:** roughly the same as Wave flow, with the same flicker.

**Unverified hypothesis:** these come mostly from each Water law's density exchange with powders, and soaked Sand's alternate-tick fall may add to it. First check: compare the same scene with `--sand-wetting` off. If the limits persist, sinking needs a per-law fix in how Water yields cells to falling powder.
