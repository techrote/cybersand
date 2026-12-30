# 011 Ballast Pearl — passive density sorting powder

**Status:** source-grounded data-only draft; no native addition or playable proof. Values describe fictional engine classes, not real substances. Inspected main `f5157e6c9bf47019e4b216ef262b88daa18004f6`; catalogue shadow confirms 329 slots, reserved 10, and no valid Powder with density strictly between Water (1000) and Brine (1120). Lab predecessor `4e797646db9b526009b9963fde6dbb18edb10d7d`.

## Niche and authoring payoff

A finite inert granular charge that settles through Water and Oil but rests on Brine and can be displaced upward by Brine flowing down over it. Compact wash/sort columns and branch-dependent catch trays become possible without a smart sensor, actuated gate or chemical conversion. Feed a measured charge into two visually identical pools, one Water and one Brine. A bottom tray should catch pearls in the fresh-water arm and a lip should capture those on the brine surface. Author a subsequent physically separate outlet from either collection point to the next exhibit; no automatic signal or invented sorting machine. A lower catch tray and upper lip must have real voids; do not claim buoyant rise through Empty or forced lateral levelling. Use stock Sand as the heavier control. This differs from Raft Foam (ephemeral cohesive floating bubbles), Pore Grit (stores and drains Water) and Loft Ash (upward gas with an Ash expiry). Sodium970 has the wrong boundary and explicit Water/Brine conversion; Seed680 has growth behaviour, Ash420 floats on both, NanoFeed1300 sinks through both. No existing powder sits in the desired passive exchange band.

## Proposed descriptor (symbolic identity only)

| Field | Proposed value |
| --- | --- |
| Parent/state | Sand family / Powder (2) |
| Density | 1060 in existing descriptor units |
| Kernel | Sand (1), ordinary falling powder |
| Motion and swap | Down (1), movable, accepts density exchange |
| A/B initial state | 0/0, no payload, timer or persistent special state |
| Maximum write radius | 1, as Sand |
| Lateral flow / viscosity index | None (0) / 0, ordinary diagonal fall; no liquid viscosity |
| Suggested placeholder RGBA | 184, 195, 162, 255 (matte pale olive); no shader |
| Cohesion | Dry loose grains only, no absorption profile or wet cohesion row |
| Thermal/conductive/strength | No special heat generation, signal, charge, hard-surface/structural strength, living behaviour or special immunity; ordinary loose granular load support where capability registry assigns it |

No active material number. On adoption use the then-live open allocation; do not reuse 10 or assume 329 from earlier independent experiments. Ordinary generic damage/removal may destroy the grains as other loose powder; this adds no acid, heat, wetness or repair pair and no immunity. No stored liquid quantity, extra spawned particles, periodic timer, deletion or source regeneration. Density exchanges move complete existing tuples; existing water-quantity accounting remains authoritative. Termination is ordinary settled granular motion; no own active lifecycle. No special ObjectShard conversion or support, no geometry topology changes; ensure detached terrain and strata retain ordinary ownership boundaries.

## Source audit and narrowly specified mechanics

- `native/src/material_rules.cpp`, `MaterialRules::can_density_exchange`: no horizontal exchange, no powder-powder density swap; Oil cannot initiate a swap into powder; valid accepting target required. A downward-moving source must be strictly denser, upward-moving source strictly lighter. Use DensityMotion::Down, not a new rising mode.
- `native/src/world_rule_prelude.inc`, fall_as_powder: tries down then diagonal alternatives with existing try_move semantics; `world_base_kernels.inc`, RuleKernel::Sand invokes absorption then falling. No absorption profile requested, so standard dry fall remains. World::try_move in native/src/world.cpp rejects obstacles, checks exchange law and exchange_permitted; permeability delays, endpoint epoch and existing wake restrictions still apply. Brine's existing YieldingLiquid case uses ordinary yielding except its opposed BrineSeal mineralisation case. Place no BrineSeal in the witness.
- `world_water_rule.inc` chooses actual Water family; FreeMass World::update_water uses whole-cell exchange against non-Water distinct from fractional Water transfer, while PressureFlow/inertial paths have their own transport laws. Descriptor ordering is necessary but not sufficient to prove a tank result in all modes. A submerged grain cannot initiate upward motion itself. Brine may elevate it by downward exchange; a static blocked pool, policy restriction, chunk scheduling and geometry can inhibit this. Do not advertise a measured salinity threshold: only material-class identities are recognised, and Water mass is not salinity.
- `native/include/cybersand/interaction_rules.hpp`: Sodium has explicit Water and Brine reactions; those are not inherited by using the common Sand kernel. Do not add a partner rule. Comparison should not use Sodium in a mixed witness, since its reaction changes the liquid.

### Executed descriptor-law inspection

V8 evaluated a direct transcription of the existing can_density_exchange conditions against the published catalogue rows and candidate descriptor. This is **not native simulation evidence**. Independent integrator recomputation agreed. All grain-initiated upward or horizontal attempts in six cases were false. Downward grain/source and liquid/source pair permissions:

| Other | Pearl→other | Other→Pearl |
| --- | --- | --- |
| Water | true | false |
| Brine | false | true |
| Oil | true | false |
| Mercury | false | true |
| Sand | false | false |
| Wall | false | false |

Audited valid Powder density band (1000,1120): zero existing candidates. Current all Powder IDs ≤255. A new ID may exceed 255; PowderSieve uses byte B to store transit ID, so it must not accept Ballast Pearl before wider identity transfer is explicitly qualified. Verify the source isn't deleted on unsupported transit; do not broaden runtime carrier format here.

## Native adoption witness (not executed)

1. Use the exact same two-pool geometry and count of Pearl cells; solid boundaries and isolated collector openings. Drop the same finite charge from above; use current Workbench WaveFlow/FreeMass first. Record actual Pearl ID counts below and above specified datum at t0/32/128/512, liquid inventory, stock control. Aim for at least 75% Pearl below fresh-water datum and at least 75% above Brine datum after settling, zero cross-pool escape. If blocked, adjust geometry not density until mechanism demonstrated. Preserve all charge and closed-pool liquid inventory. Native positive and negative must use the same number of cells and scale, not a pre-placed layer compared with a falling charge.
2. Submerged Pearls under a finite Brine column: demonstrate genuine upward displacement from descending liquid or record a limitation if current policy will not displace. Fresh-water same geometry should not elevate through reciprocal exchange. Obstructed arm leaves charge separate and unchanged. Dry arm falls normally; other powder cannot exchange solely by density. Repeat Oil and Mercury as ancillary, not to gate the initial Water/Brine use case.
3. Mixed fresh/brine interface must be reported as actual material identity transport, not salt concentration interpolation; separate runs for optional pressure/inertial/transport policies. Check loaded authoring save/reset preserving new ID and no active timer; test mobile tuple conservation across chunk edges and deterministic workers. Negative involving closed screen or unsupported high-ID sieve must verify the actual same material identity remains above, not merely global count or unrelated lower grain. Existing IDs, stock Sand behaviour, Water ledger and standard performance must be unchanged. Profile comparable dry dense charge versus Sand; descriptor-only no bespoke hot-path expected, but report native result only after measurement.

## WIP notes

Prior reversible FusiblePlate/Beads already perform melt-and-recast, so a generic wax-style thermal gate was rejected as duplicate. Ordinary Powder density gap is demonstrable from registry and existing directional swap law; selecting an inert grain requires no new special scheduler or kernel. Full Workbench/solver behaviour, capability registration, actual palette integration, save compatibility and authored map value remain adoption tasks. No active IDs, native files, shader, resource or production serialization modified. Potential next niche: a different useful missing ordinary-family material.
