# 014 Sink Mist — finite downward non-fuel vapor

**Status:** draft, executed standalone local-lifecycle oracle only. No live native material. All mechanics and values are fictional game rules. Inspected main `2637f3f918acc20fa4a2419dce1502eefa1b90ab`, cumulative lab `63956aeb78e06673f52b0975da18777a7428041c`. Registry 329 slots. Six valid gas-phase identities: Smoke4 density20 Up, Fire6 density5 Up, Steam22 density12 Up, Foam37 density6 Up, FuelGas132 density8 Up, FlammableVapour133 density34 Down. Only current downward gas is explicitly combustible.

## Authoring niche

A finite, dense-looking descending vapor explores lower pits, drains, shafts and connected ceiling-to-floor ducts without supplying fuel, signals or Steam Water inventory. Use in an advanced material exhibit to show two actual gas movement families or release a counted pouch down a multi-level shaft to reveal connected passages. Matched stock Smoke should move upward; use an actual open lower lateral branch and blocked arm to observe a transient floor-level cloud instead of a texture. No promises of actor damage, visibility occlusion, automatic sensors, pressure, real gas chemistry or shader volumetrics. FlammableVapour already descends but heat can turn it to Fire. Loft Ash is an upward dry-powder carrier with conserved Ash payload and terminal deposition; Sink Mist is downward ephemeral gas with no product or carried Water. Ember Drip is falling incendiary grain, not spreading gas; Raft Foam floats cohesively. Passive material, not a new smart subsystem.

## Proposed properties and narrow transition

| Field | Setting |
| --- | --- |
| Family/state | Gas (4), symbolic identity |
| Density/motion | 40, Down; movable; accepts density exchange (existing allowed denser flows may displace it) |
| Movement | Try actual vacant cell below, then down-diagonal alternatives, then one ordinary deterministic horizontal candidate, through checked try_move; allow_swap=false for own motion |
| Initial A/B | A32 remaining life, B0 local age (3 useful bits) |
| Lateral flow/viscosity | none; existing gas-style one-cell sideways drift, not Liquid solver |
| Cohesion / thermal / conductive | no special cohesion, fuel, heat production, quench, signal, pressure, liquid/Water inventory, hard or granular support |
| Max write locality | radius1; own-cell lifecycle plus existing motion, no extra scan |
| Placeholder RGBA | 123,142,153,255 (cool neutral, no shader claim) |

At each accepted owned rule update local B advances modulo8. On wrap debit A by 1 if enclosed (<3 actual Empty Moore neighbours), 2 if ventilated (≥3), 4 if direct existing is_hot neighbour; heat takes priority. A<=debit becomes Empty with zero A/B, no other mutation. A0 on actual candidate terminal on first accepted evaluation, never reset. Carry A/B with actual moved tuple; age even when movement blocked, retain only existing active/wake until expiry. Rejected self write or lacking World ownership must not spend A, reset state, move stale payload or mutate others. Use checked atomic existing native mutation semantics and revalidate ownership before transport, no move after expiry. Max 256 accepted updates for normally painted A32 even with coordinate changes; no elapsed clock/frames guarantee if valid update delayed. No life extension, spontaneous creation, Water return, Fire production/consumption or secondary effect. Generic blasts/deletion/chemical paths authoritative, non-fuel not immune or fire suppressant. Other stock may initiate legal density exchanges; no static interface or forced displacement guarantee. One narrow new branch needed; neither stock gas rule suitable unmodified.

## Source audit / integration risks

- `native/src/world_base_kernels.inc`, RuleKernel::Gas explicitly tries (x,y-1), upper diagonals and side, so DensityMotion alone won't reverse Empty movement. It uses material_lifecycle::smoke_lifetime, whose lifecycle can reinitialize zero; Sink Mist must never reset zero.
- `native/src/material_renaissance_exotic.inc`, FuelGas/FlammableVapour branch checks hot contact and converts to Fire. FlammableVapour uses carried modulo8 B age and finite A debit, moves down/diagonal/side with swaps. Its local age is precedent, not an identity to reuse. Coordinate-keyed slow lifecycle lanes may change phase as gas moves, so carry B to prevent spatial phase starvation. No broad gas rewrite.
- `native/src/material_rules.cpp` can_density_exchange plus World try_move/exchange_permitted own identity swaps and obstacle checks. No-swap own attempts prevent mist seeking another occupied gas/liquid by arbitrary swaps, but accepted target density allows existing denser stock to displace it. Steam tracks carried Water and returns Water or Empty on expiry; Sink Mist carries none. No Water accounting claim.
- `native/src/world_expansion_kernels.inc::GasVent` exact whitelist Smoke, Steam, FuelGas, Foam, FlammableVapour and byte B incoming identity after removal. Never widen automatically for proposed ID >255. Do not route through existing GasVent, SmokeBaffle, SmokeEye or SteamBell by family assumptions. Physically open ducts; future specific sensor/transfer only with full tuple-safe storage separately. Preserve stock capabilities, signal rules, renderer. No structural capture or strata mechanics; prove actual Play vs body/strata overlays; no decorative pixel transitions or actor exemption.

## Executed local lifecycle oracle

`node oracle.js` or V8 checks A0..32, B0..7, 0..8 open neighbours, heat, ownership, accepted mutation and four self identities (candidate, Smoke, Water, Fire). 76,032 combinations, 228,547 assertions including finite arms. At A32/B0 sealed/vented/hot expiry exactly 256/128/64 accepted local updates. Rejected/foreign states unchanged. Integrator recomputed all counts. Model does not simulate movement, hot classification, ownership, interactions, native scheduling, graphics/temperature or performance.

## Native qualification (not executed)

1. Identical dry closed shaft fixtures with equal finite candidate/Smoke; counts per upper/lower band and receiver t0/16/32/64/128/256 or accepted-update samples. Lower branch candidate should progress while Smoke moves opposite; blocked lower route no receiver transfer, no cell recreation or through-solid crossing. Heat-facing/cold comparison: expires faster without Fire, steam/Water or extra cells; independent Fire control remains stock. No real material claim.
2. Moving tuple across chunk edges, A/B persists each move; bounded terminal after accepted local updates, no phase starvation. Refused mutation/owned overlay/transport contention must not duplicate, move unowned or lose except legitimate generic/self-expiry. Cold blocked candidate still expires in normal running world; stock Smoke/Steam/FuelGas/FlammableVapour unchanged. Existing liquid displaces only if permitted and actual geometry supports; no Water mass. Save/load/flatten/reset and state width preserve life; no high ID GasVent deletion.
3. Allocate then-live identity, register explicit rule/capabilities and regenerate compatible artifacts as required. Measure bounded mist cloud vs stock vapour and Smoke; B writes can add activity, so no speedup/general substitution claims. Placeholder palette only, not bespoke shader. If visual utility/native motion fails, document rather than expand. No production files, IDs, shader or serialization change in this draft.

**WIP conclusion:** passive low-going vapor is a distinct authoring gap. Existing local age precedent offers a small testable implementation, but candidate movement/non-fuel semantics need rule admission, not merely descriptor.
