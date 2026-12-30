# 015 Brine Grille — gravity-facing selective liquid port

**Status:** source-grounded draft plus executed standalone full-tuple transaction oracle. No native implementation or active identity. Fictional in-game material; not real desalination or filtration. Main `2637f3f918acc20fa4a2419dce1502eefa1b90ab`; lab `1496e6563c93964a232af3c420c73a5fd67c3d50`; 329 catalogue slots, 10 reserved, 16 liquids.

## Ordinary authoring role

An actual stock Brine cell can fall through a fixed authored grille into a real Empty cell directly below. Water, Salt, Oil, Acid and other materials remain above unless their own stock rules move them through separate legitimate outlets. No conversion, salinity estimate, pumping, sensor, or forced discharge. Existing SaltScreen transfers dry Salt, CulletChute transfers Cullet, FilingsGrate transfers AlloyFilings, and OilWick transfers Oil upward. BrineSeal mineralises Brine and DesaltReed transforms it rather than transferring it unchanged. Pore Grit, Ballast Pearl and Skim Fluid address distinct roles. Useful fixtures include paired Brine/Water pools, mixed-material clarifiers and gravity-fed brine-responsive chambers. Actual access to an inlet depends on native movement; the grille doesn't create Brine or guarantee separation of arbitrary mixed pools.

## Descriptor and contract

| Field | Proposed setting |
| --- | --- |
| Parent/state | Fixed ceramic sorting aperture Solid (1), analogous to SaltScreen272 |
| Density | 4280, matching actual SaltScreen272 |
| Mobility/exchange | movable false; DensityMotion None; accepts exchange false |
| A/B | zero; no storage or timer |
| Conductive/thermal/structural | no fuel/signals; ordinary local damage; hard_surface true, ordinary structural capture eligibility; no special immunity |
| Lateral flow/viscosity | none / 0 |
| Locality | actual tile and direct above/below only; max radius1 relative to tile |
| Placeholder RGBA | 145,166,177,255; no shader |

At the existing local two-tick lifecycle cadence, evaluate actual World-owned stationary grille, inlet and outlet. Source above must be exact Brine24; outlet directly below must be real Empty (not overlay/body mask). Scope only the admitted discrete yielding family2; unsupported alternate policy retains source until qualification. Check both endpoints valid, unobstructed, still owned, no competing current-epoch movement, exact source unchanged, outlet vacant. An accepted conservative transaction transfers the entire stored source tuple (ID, state_a, state_b, temperature/other authoritative native state) to outlet and clears inlet, marks endpoints via normal movement bookkeeping and wake scheduling. On any failure leave both endpoints unchanged. No sideways/upward search, merge, overwrite, storage, hidden source or product ID. Stacked adjacent grilles cannot bridge because the outlet is not Empty; author a real empty break between ports. Product resumes stock Brine law; when blocked or empty use ordinary wake/active rules, no idle poll loop. Moves one discrete Brine cell, not Water mass, per qualified update. No new machinery system.

## Source grounding and integration

- `native/src/world_compound_kernels.inc`: ordinary `rising(inlet,up,outlet)` helper checks exact identities, Empty outlet and lifecycle_due; copies A/B, clears inlet, writes outlet and attempts restore on refusal. SaltScreen, CulletChute and FilingsGrate use downward pattern, OilWick/SmokeBaffle upward. Existing helper is local-port precedent, not proven atomic full-tuple transfer for a liquid. It reconstructs A/B through put without explicit temperature preservation; clearing and restoring cannot establish acceptance against all ownership/refusal races. Use existing checked whole-cell move only if it accounts for both endpoints and tuple; else implement a scoped transaction primitive or defer adoption. No raw mutations. Scheduler footprint radius1 about tile although endpoints are two cells apart; do not introduce generic teleportation.
- `world_base_kernels.inc`: Brine-specific BrineSeal mineralisation, not passage; `world_expansion_kernels.inc`: BrineSeal and DesaltReed separate reactions. Actual catalogue Brine24: Liquid, density1120, kernel18, viscosity32, A/B0/0; `native/include/cybersand/liquid_policy_catalogue.hpp` row24 admits family2 and separately experimental family4. Tile Solid needs no new liquid policy row; regenerate catalogue/capability digest on eventual allocation. Stock SaltScreen272 density4280, A/B0/0, kernel34, radius1, None motion, no exchanges; CulletChute273 density3860, FilingsGrate274 density6900.
- `material_mechanical_compat.hpp`: stationary hard Solid structurally capture-eligible. Detached grille must not operate on World neighbors. Require actual stationary ownership, test release/reattach; no changes to shard coordinator, support rules or serialization. No active ID assigned. Existing exact-ID Brine24 without payload buffering avoids broader >255 byte-carrier pitfalls; do not change other consumer paths.

## Executed independent oracle

`node oracle.js`: all 329 source IDs × 9 outlet types × 6 binary gate preconditions = 189,504 combinations, 379,073 assertions and 64 exact tuple transfers. Move iff Brine24 above, Empty below, all gate conditions true; exact tuple transferred, source empty, total Brine conservation, rejected pairs unchanged. The model assumes atomicity and abstract tuple values, not native-admissible payload ranges. Not evidence of native ownership, temperature, scheduling, collision or Water accounting.

## Native witness before admission

1. Equal vessels with 64 actual stock Brine or Water cells, one bottom aperture, otherwise identical. Positive actual Brine delivery, zero Water below; exact whole-cell conservation and Water ledger; reverse, Salt/Oil/Acid/other liquids retained. Acid may damage stock: separate generic-damage witness, no special resistance promise.
2. Identical blocked or already-Brine-filled outlet retains source; remove plug and require restart without new charge. Simultaneous adjacent apertures, source contention, wall or body-masked outlet, declined native mutation, overlay and ownership handoff controls. Exact source/inlet/outlet snapshots, no added/deleted stock, stale/partial writes or unjustified wake. Experimental policy negative retains source. If native temperature enabled, prove exact accepted tuple rather than color or total count. Cross chunk boundaries and worker counts; no route replay.
3. Save/reopen/reset with grille and measured inventory, default policy identities, break behavior, no detached pumping, unique future ID. Evaluate actual dense grille-bed idle/open/blocked cost compared to SaltScreen bed; no model-based performance claim. No unrelated machinery, shader, global fluid behavior or alternate policy support just to pass witness.

**WIP conclusion:** missing exact-ID selective liquid port has plausible small local extension, but full-tuple transfer is not established by existing helper. Actual native qualification pending. Next choose a different gameplay niche rather than superficial identity renaming.
