# 043 Plumb Pebble — vacancy-only vertical granular stock

**Status:** source-grounded descriptor draft; no native implementation, production ID or shader. Fictional gameplay stock. Exact cumulative research parent `15e3117ae87bdac7fc1a13ee74a9363cf97c2629`.

## Niche and use

An ordinary masonry-derived loose pebble for visibly legible gravity-fed columns. Unlike Stone, it does not exchange into liquids and cannot be displaced by generic incoming density swaps; unlike Sand, it does not seek a diagonal bypass around a plug. Build a narrow vertical indicator on a wet floor, or a transparent chute where opening a real vacant bore is the decisive event. A row of ordinary stones or a blocked bore remains visibly occupied; the author need not rely on a signal or timed conversion. If liquid later drains and the cell directly below becomes truly vacant, the pebble can fall straight down. This is neither a universal liquid barrier nor a physical weight/sensor trigger.

The candidate is distinct from Partition Gel (whole-cell liquid with lateral yield), Repose Grit (restricted but still possible diagonal escape), Brine Key Grit (special exchange with Brine), Pinch Grit (captured throat followed by spent conversion), Ballast Pearl (density sorting), and stock Cullet/Sand (ordinary powder kernels). No new pair recipe, charge, timer, coupling or global witness.

## Draft descriptor

| Field | Value |
| --- | --- |
| State | Powder |
| Kernel | existing Stone |
| Density | 2400, same nominal game value as Stone |
| Movable; write radius | true; 1 |
| DensityMotion; accepts_density_exchange | None; false |
| Initial A/B | 0/0 |
| Lateral flow; viscosity | None; 0 (irrelevant) |
| Provisional swatch | RGBA 181, 171, 151, 255 |
| Other | No new hard-surface, support, force, signal, conductivity, damage or thermal privilege |

Keep the existing Stone kernel's canonical zero-state behavior, including its peculiar two *exact stock Stone* upper-diagonal retention condition. This is neither a new arch solver nor a guarantee of structural support. Do not assign the rubble B flag: it dispatches ordinary powder motion and would break straight-only behavior. If native generic effects can introduce that flag or other unintended state, the descriptor-only proposal fails unless separately reviewed; don't silently repurpose mutable state.

## Actual source distinction

- `native/include/cybersand/material.hpp` blob `30bb93fa33b1a875a1ba3600050f703f64095dc9`, 329 registry slots: Stone is the only reviewed row using Stone kernel. Stone is Powder, density 2400, movable, Down and accepts exchange, radius 1, zero initial state. The corresponding checked catalogue `materials/catalogue/catalogue.json` blob `52a7283b9db598717fcbda2884d9023bc49f19d7` remains authoritative.
- `native/src/world_base_kernels.inc` blob `a132c64e80ed17317bb99a877df4e9d3ac011103`: the Stone kernel uses ordinary powder fall only for the Stone rubble B state; canonical B=0 returns false when both upper diagonals visibly contain exact Stone, otherwise calls `try_move` for (x,y+1) with swaps allowed. No diagonal candidate at this dispatch. Preserve that inherited predicate, including mixed/non-Stone controls.
- `native/src/material_rules.cpp` blob `bcbb0e7917abf505671c228d480fdaa8873465e4`: generic density exchange rejects zero vertical delta, powder/powder and Oil-to-powder; otherwise the target must accept, and the source must have the correct motion and strict density relationship. Both proposed descriptor changes matter independently (ordinary Stone can sink through Water/Oil; Mercury can enter Stone, and rising Smoke can exchange upward with Stone under this generic permission).
- `native/src/world.cpp` blob `2c7745837fb37daae131765a6672269cb09e64e9`: `try_move` checks the obstacle first, then real vacancy (including missing chunk refusal in worker context), and only then queries occupied exchange policy. None/false therefore does not exclude ordinary vacancy motion. The empty movement path also invokes existing post-motion hooks; don't infer native behavior or suppress these hooks from the descriptor law alone.

## Focused standalone descriptor witness

`node oracle.js`: PASS 69 assertions, 54 directional exchange probes, one symbolic vacant-slot relocation. Includes actual-stock generic permission controls in both orders; both one-flag-only broken proposals; no diagonal proposal with a closed direct slot; modeled reopening, obstacle/missing-storage refusal; exact Stone upper-diagonal hold and mixed/candidate-identity non-hold. These are modeled generic permission and canonical kernel dispatch, **not** evidence of real movement, pressure, wake, terrain or physics.

## Native acceptance (before adoption)

Compare a dozen loose Stone, Sand and proposed pebbles in matched stored Play columns containing Water, Brine, Oil, Mercury and true vacant air, with a blocked direct slot and open diagonal shoulders; prove exact source/target tuples and no held stock loss. Open a door below only after the stock has settled and verify fresh direct descent, two-stationary-Stone upper-diagonal negative and removal of one upper witness; distinguish actual body masking from stored Empty. Measure native default and relevant alternative Water policies, cross-chunk/wake/worker parity, state B preservation including rubble, post-motion callbacks, save/reopen and explicit tools. Confirm ordinary author-facing powder mechanics and visual legibility, without expanding hard-surface/load capabilities, contact chemistry or detached ObjectShard/strata mutation. This isn't a structural support, pressure seal or claim against special bypasses. If any existing policy defeats vacancy-only motion or canonical B, retain this as rejected research rather than adding exceptions untested.
