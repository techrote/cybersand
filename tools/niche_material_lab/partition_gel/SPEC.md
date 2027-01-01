# 031 Partition Gel — drainable non-exchanging whole-cell liquid

**Status:** provisional, source-grounded descriptor experiment; no native implementation, no shader, no production ID. Fictional game material only. Current main e05f658fb41845a35e2cb6573b4443c8fce071ca; exact research parent 8949c2b2b374731ec40bf3a0687a84a709e8c012.

## Authoring niche

A pourable non-fuel gel that fills a real vacant pocket, but neither sinks through nor is displaced by generic density exchanges with an already occupied material. It combines liquid-like draping/pooling and ordinary vacancy drainage with a qualitatively different layer interaction. The intended level-design use is a temporary visual divider in a narrow junction or trap: keep two existing charge streams separated until one actual empty drain route opens, then allow the gel itself to leave. The gel is not a rigid door, one-way transfer port, pressure seal, buoyant material, chemical protection or heat insulator. Author retaining lips so other stock cannot simply go around it.

Actual shadow catalogue `materials/catalogue/catalogue.json` blob 52a7283b9db598717fcbda2884d9023bc49f19d7, and native definition `native/include/cybersand/material.hpp` 30bb93fa33b1a875a1ba3600050f703f64095dc9: 329 slots, 16 valid liquids, all with Down density motion and accept density exchange = true. Paste and Slush are heap-capable but still exchange; Oil uses its special fuel kernel; Resin/MorphGel/RepairGel/GreyGoo have exotic recipes. Skim Fluid deliberately exchanges by density; Cling Mastic changes vertical wall pacing; Raft Foam is buoyant/finite; Hydrolatch is fixed and wet-dose triggered; Settling Slurry becomes other material. No earlier lab candidate combines ordinary vacancy flow with refusal in *both* sides of generic density exchange. A density of 1100 alone would not suffice.

## Minimal descriptor proposal

| Field | Provisional value |
| --- | --- |
| State / kernel / lateral flow | Liquid (3), ordinary YieldingLiquid (18), CellularYield (2) |
| Density | 1100; not a claim of real density or key to swap refusal |
| Density motion / accepts density exchange | None (0) / false |
| Movable, write radius | true, stock radius 1 |
| Viscosity | 80; nominal 176/256 lateral rolls accepted |
| A/B | 0/0; no conserved Water payload or retained signal/age |
| Appearance | 170, 128, 202, 255; nonemissive provisional swatch only |
| Other capabilities | No special pair recipes, combustion, curing, conductivity, structural hardness/support, or damage immunity |

No new kernel, time counter, state bit, actor-control action, fan-out, or material ID. Reuse ordinary YieldingLiquid path. This is a **whole-cell** liquid, not a Water quantity. Count cells; do not convert units to real volume or claim pressure compatibility.

## Source-grounded mechanism

- `native/src/material_rules.cpp` (bcbb0e7917abf505671c228d480fdaa8873465e4), MaterialRules::can_density_exchange: target must accept exchange; moving source must select Down for positive vertical delta or Up for negative, with strict density inequality. These two independent controls are necessary: None alone allows heavier stock to enter the candidate; accepts=false alone allows candidate to sink through lighter stock.
- `native/include/cybersand/material.hpp` explicitly separates DensityMotion from MaterialState to support gels/pastes that decline exchange. The actual YieldingLiquid movement lambda (`native/src/world_rule_prelude.inc`, ae4807c14f1985007fdeded56fea4dee1c781283) attempts down and both diagonals using try_move, then nominal viscosity gate, cadence and actual sideways vacancy. Its movement does not depend on DensityMotion when the target is truly empty: World::try_move (`native/src/world.cpp` blob 2c7745837fb37daae131765a6672269cb09e64e9) checks obstacle and absent-chunk conditions, then performs ordinary empty-target move *before* the material-audition density-exchange path. Occupied target swaps additionally require exchange_permitted. An empty gravity outlet therefore remains a legitimate proposal even with DensityMotion::None.
- Existing YieldingLiquid BrineSeal branch names Brine specifically (`native/src/world_base_kernels.inc`, a132c64e80ed17317bb99a877df4e9d3ac011103). New identity does not add any interaction_rules.hpp entries. This is not universal resistance to direct tooling, acid, thermal changes, native rigid-body displacement, legacy special cases or experimental Water/pressure/audition rules. No assumption a pressurized liquid can't push it aside.
- Existing LCB generated catalogue `native/include/cybersand/liquid_policy_catalogue.hpp` 17acf8b4b84d3c1203da5dcac9351168d78a7211 has 16 rows. Eventual admission must audit material-mechanical completeness and authored liquid solver capability matrix for one ordinary family2/variant0 default row, regenerate identities at the live head, and validate native policies. Do not hand-edit generated artifacts, assign an ID here or change existing solver defaults.

## Small descriptor-law witness (symbolic only)

`node oracle.js` transcribes the actual generic exchange decision using the sixteen reviewed liquid rows plus Sand/Smoke/Wall. Checks both orderings, all three vertical directions, positive stock controls, both broken single-flag proposals, and the ordinary Empty-target-before-exchange/obstacle policy. Executed Node PASS: 16 liquid rows, 19 stock rows, 114 two-order exchange probes, 141 focused assertions, and nominal 176 accepted lateral-roll values. The script checks the descriptor law distinction, not actual timing, fluid motion, stock transformation, solver interaction, shape stability or gameplay.

## Native acceptance to pursue if requested

Use identical tiny enclosed columns with one flat gel patch between actual Water/Oil/Brine and a separate Sand/Smoke probe. Compare normal Paste to this candidate at matched charge/nominal visitation (no substitute shader). Test both orders. A genuine open **empty** lateral drain should admit finite candidate stock after a door is removed; closed and body-masked controls retain own stock. Keep exit clear so passing adjacent fluid isn't mistaken for penetration. Count exact candidate and stock cells, preserve actual Water quantities separately; show a supported default family2 run, representative supported Water family comparisons and cross-chunk/1-vs-4-worker checks. Explicitly reject the proposal if real shared policies permit unsupported leakage or forbid ordinary empty-target drainage; mark unsupported alternate solvers instead of bypassing policy. Preserve visual readout, native activity/wake behavior, state/save/reset, actual attenuation/heat and generic tool scope only after measurement. No native proof or pressure-seal claim here.
