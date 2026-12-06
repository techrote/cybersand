# Native wet Sand (opt-in): evidence record, 2026-12-05

Status: **experimental, opt-in, default off.** A port of the wet-Sand behaviour first built for Salva particle Water (draft PR #923, `docs/audits/2026-12-05-salva-core/`) to the **standard native Water solvers**. It is solver-agnostic: Sand reads its four neighbours, so it works with Wave flow, PressureFlow, CellularYield or any other law that moves Water cells.

## General absorption mechanism (fourth round)
Wet Sand is now the demonstrator of a general powder/liquid absorption table, `native/include/cybersand/absorption.hpp` (owner decision, 2026-12-05). Each row is a (powder, liquid) profile with:
- a liquid slot (0-3 per powder, picks the tint);
- per-direction wicking costs (down, sideways, up);
- wetting and drying chances and the drying step;
- how rarely damp powder slides sideways;
- the soaked threshold for slower sinking.

The Sand kernel runs one shared rule over the table. Rows:
- **Sand + Water (slot 0)** is exactly the owner-approved round-3 behaviour.
- **Sand + Brine (slot 1)** proves the table is general: it wicks less far and has a greyer, salt-crusted tint.

**Storage.** `state_a` bits 0-7 hold wetness and bits 8-9 the slot. The visual byte packs the slot (bits 6-7) and wetness / 4 (bits 0-5). Tints live in `absorption_tint` in `material_palette.gdshader`.

**Deliberately absent:**
- consuming liquid quantity (it would need quantity-ledger accounting);
- weight or density change;
- effects on chemistry;
- mixing liquids within one cell;
- catalogue integration (Codex).

**Adding a pair.** The powder's `state_a` must be otherwise unused, and its kernel must call the absorption step. Today only the Sand kernel does; it also runs Salt, Sodium and Rust, but they have no rows.

**Workbench.** A "Wet Sand" switch next to "Thruster fire" toggles absorption live, through the simulation worker between ticks. `--sand-wetting` sets its start state.

## ENDAMPEN mechanisms (fifth round)
The owner named the absorption system "ENDAMPEN". Four optional mechanisms were added. Each is opt-in twice: a table row must list it, and the World mask `World::set_absorption_mechanisms` (default 0) must enable it. They act only while absorption itself is on.

| Bit | Mechanism | What it does | Exemplar row |
|---|---|---|---|
| 1 | Damp cohesion | A grain whose wetness is inside its row's band, bound to a same-powder neighbour in the band at its side, does not slide. Over a gap, it holds only if one of the next two bound grains sideways rests on something, so ledges overhang by up to two cells and nothing floats. Leaving the band (drying out or soaking through) releases grains; that is the crumble. | Sand + Water, band 48-230 |
| 2 | Heat drying | A Fire, Lava, Spark or MoltenGlass neighbour removes 8 wetness per update and blocks wicking into that cell. A cell touching the liquid is immune, so the liquid wins at direct contact. | all rows |
| 4 | Damp quench | Wetness at or above the row's threshold refuses ignition from the powder's own kernel, from Fire's `ignite`, and from hot pair-contact reactions such as `int.pair.fire-gunpowder.ignite.v1`. | Gunpowder + Water and Dust + Water, threshold 96 |
| 8 | Mud slurry | Soaked powder (at or above `soaked_threshold`) no longer clumps or sinks slowly. It slumps diagonally and spreads sideways on half of its updates. | Dust + Water, threshold 160 |

**New rows:** Gunpowder + Water (dull, cool tint) and Dust + Water (brown mud tint). Dust's own fall moves were replaced with the identical `fall_as_powder`, so Dust is unchanged with absorption off. Dust and Gunpowder now project `state_a` as their visual byte; it is 0 unless absorption writes it.

**Known limits:**
- A cohesive ledge near Water keeps its wetness steady, so it can rest and hold indefinitely, even floating, until disturbed.
- Dust is lighter than Water, so mud forms on the surface or beside pools, not under them.
- Heat drying makes no Steam. As before, no liquid quantity is consumed.

**Owner test, sixth round (2026-12-06).** Canvas: `setup-wet-test.json` in the owner's Workbench user data, not committed. Three findings, now fixed:
- **Soaked, nearly submerged Gunpowder flared instantly.** Cause: the generic Fire+Gunpowder pair reaction bypassed quench, and heat drying at 48 per update dried grains in four updates. Fix: quench vetoes hot pair reactions, heat drying is 8 per update, and grains touching liquid are immune.
- **Lava against wet Sand by Water: Water won easily.** Lava now dries the Sand it touches and stops wicking into it. Sand that touches Water stays wet.
- **Floating temporary micro-platforms.** Cause: cohesion held any damp row. It now needs support within two grains, and bound grains on a surface no longer slide.

**Seventh round (2026-12-06): floating diagonal planks fixed.** Grains counted each other as support, so a brushed diagonal damp plank floated. Damp cohesion now uses the ground-traced support distance from draft PR #963's Lattice primitive. It is stored in Sand `state_a` bits 10-15, which wetness writes preserve while the grain stays damp.
- **How support is counted:**
  - 0 on non-cohesive ground;
  - the value below when resting on a cohesive grain;
  - otherwise 1 + the best cohesive side or top neighbour.
- **What holds:** a grain over a gap holds only within 2 of ground-traced support. Clusters without ground count upwards and fall, diagonal planks included. Beams standing on real ground, and two-cell ledges off a post, still hold.
- **Kept elsewhere:** the owner-liked crumbling-beam look is preserved separately as #963's Cling sand.
- **Regression:** `absorption mechanisms` now also seeds a floating 2-thick diagonal plank and requires it to fall. The core suite passes 197 tests.

Note: in the cohesion band, damp Sand piles hold near-vertical faces, like sandcastles. Soaked Sand (above 230) is unaffected.

**Controls.** In the Workbench, "Endampen ▾" next to "Wet Sand" holds a checkbox per mechanism; changes apply live. Launching with `--endampen-all` starts with all four on.

**Evidence.** `test_absorption_mechanisms` covers:
- damp Gunpowder beside Lava staying put under quench;
- the same Gunpowder igniting with heat drying, or with no mechanisms;
- a floating damp Sand ledge holding with cohesion and falling without;
- a soaked Dust column slumping wider with slurry.

The core suite passes: 197 tests (sixth round: the ledge, floating-row and submerged-Gunpowder cases were added). The Workbench launches without script or shader errors, headless and windowed (gl_compatibility).

## Behaviour
- **Soaking.** Sand with a Water cell above, below, left or right becomes soaked (`state_a` = 255) when it updates.
- **Soaked Sand** (`state_a` ≥ 200) skips a random half of its fall updates. Per-column parity and global parity both left a strobing slug when Sand was brushed over Water. The owner should check whether that strobe also happens with the switch off, in which case it is not caused by wet Sand. so it sinks slowly through Water. A lone grain is never quiet long enough for its chunk to fall asleep mid-fall.
- **Wet Sand** (`state_a` > 0) slides sideways only 1 time in 16, so it clumps and holds steeper banks.
- **Drying.** Away from Water, each update has a 1-in-64 chance to lower `state_a` by 8, so fully soaked Sand dries in about 2,000 updates (owner feedback). The first rate, 1 in 16 by 16, dried too quickly. A Sand cell whose wetness differs from its target keeps its activity block awake, so settled piles keep drying (third round: before this, resting piles fell asleep and never dried). Once every cell matches its target the block sleeps again.
- **Graded dampness** (second and third owner rounds). Water contact sets 255. Otherwise a Sand cell takes its dampest Sand neighbour's wetness minus a distance cost: 12 from above, 16 from the side, 40 from below. Dampness reaches about 20 cells down, 15 sideways and 6 upwards from Water, and a damp cluster with no Water decays to dry.
  - Wetting rises with a 1-in-4 chance per update.
  - The second round only passed dampness downwards. The owner saw horizontal spread crippled and piles not drying, so the third round added sideways and upward spread and the awake rule above.
  - The owner found that ungraded seeping spread far too fast, and that one partly filled Water cell kept a whole pile damp. Grading bounds both.
- **Rendering.** Sand's visual state byte now carries `state_a`, and the palette shader darkens wet Sand.

## Switch and ownership
- Core: `World::set_sand_wetting_enabled(bool)`, default false. With it off, every Sand rule is unchanged, so existing fixtures and determinism checks are untouched. The visual-state projection reads Sand `state_a`, which is 0 in all existing content.
- GDExtension: `CyberNativeCellWorld.set_sand_wetting_enabled` and `get_sand_wetting_enabled`. The adapter re-applies the flag before every tick, so prepared and rebuilt Worlds keep it.
- Launch: `--sand-wetting`, applied by `simulation_worker.gd` with the other World settings.

## Evidence
- Native: `test_wet_sand_opt_in` checks that Sand under a Water pool soaks when the switch is on and keeps state 0 when off. `test_wet_sand_spreads_sideways_and_dries` and `test_absorption_profiles_are_general` cover rounds 3 and 4. The core suite passes: 196 tests.
- `wet-on-off-tick500.jpg`: the owner's Sand canvas (the blocky water-silly-adv2 copy plus a Sand bed) with native Wave Water at tick 500, windowed. Top: `--sand-wetting` (a dark wet band down the drain funnel and along the Water edges). Bottom: off.
- Sampled every 2nd cell: about 310 wet of 6,661 Sand samples at tick 500, and 187 at tick 900 as exposed Sand dries; 0 with the switch off.
- Worker tick time was 5.7–9.0 ms against 6.6–8.0 ms, the same within noise.

## Not yet (for an integrator)
- Workbench switch exists (fourth round). Not wired into level saves or gameplay presets.
- Only `Material::Sand` has rows, wetted by Water or Brine. Further powders and liquids are table rows plus a shader tint.
- Washing (fast Water carrying Sand) and the Salva-specific coupling are not ported. They depend on particle velocities.

## Owner observations on the first build (2026-12-05), for an integrator
Owner screenshots and a [comment on #955](https://github.com/techrote/cybersand/pull/955). The owner described the drying as "amazing". Per-solver sinking behaviour:
- **Wave flow:** only a tiny trickle of Sand sinks into standing Water (isolated grains inside the pool). Brushing Sand over Water made a flickering, strobing slug until it landed. The per-column alternate-tick fall was the suspected cause of the stripes; it now uses one parity for all columns. Not re-verified.
- **PressureFlow:** Sand does not sink at all. It only reaches the pool floor by falling into voids and cavitation made by waves and sloshing. Tall wet Sand spires stand in and above the Water.
- **FreeMass:** roughly the same as Wave flow, with the same flicker.

**Unverified hypothesis:** these come mostly from each Water law's density exchange with powders, and soaked Sand's alternate-tick fall may add to it. First check: compare the same scene with `--sand-wetting` off. If the limits persist, sinking needs a per-law fix in how Water yields cells to falling powder.

## Test canvas
`water-silly-sandex.json` is the owner's Sand-and-Water test canvas (Load start in the Workbench, then launch with `--sand-wetting`).
