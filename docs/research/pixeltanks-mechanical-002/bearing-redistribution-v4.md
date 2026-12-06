# Bearing redistribution V4 — material-owner arbitration and converged mobility candidate

**Experimental / Draft / HOLD. No merge, Ready promotion, default change, Windows qualification or owner acceptance.**

Parent `22f790a1d97a1c75483f98f4c6c55e9b257135cb` introduced V3 full-footprint equalization. V4 addresses a separate ownership defect observed in exact-source V2 application evidence: track bearing redistribution remained active during explicit blade/bucket material transactions. In the Grading Dozer work cycle that changed 223 acknowledged blade pushes to zero and reduced grading travel to 19.21 cells.

The correction does not weaken bearing mechanics. The application now carries two independent booleans into the native fleet transaction: recovery safety and whether explicit equipment owns material relocation this semantic tick. When equipment has an outstanding native material request, only the optional bearing-redistribution destination rewrite is suppressed. Ordinary pressure/shear/gravity-bounded berm deformation remains active and conservative. On tool-idle traffic, braking and ascent, bearing redistribution remains unchanged. The historical three-argument native method is retained; a new ownership-aware method is used by the PixelTanks terrain adapter.

A focused optimized native witness from the exact V3 parent plus this delta reports `BEARING_TOOL_PRIORITY_NATIVE 8 4 8 0`: identical actual deformation demand performs four full-footprint bearing fills when track bearing owns the transaction, and zero bearing fills when explicit equipment owns it, while eight ordinary conservative native relocations still occur. Complete tuple census and existing examination/move budgets are preserved. The native integration population is 32 groups.

## Why the selected candidate is now bearing-all

The recovered immutable traffic gate at V2 source `6596ac4edba02d96834e5d4cdeecd43cb4d283aa`, run 47593054808, completed all 28 matched profile/case executions with exact conservation. Its fully combined `bearing_all` profile is the first observed profile to satisfy every central immutable mobility predicate simultaneously:

- Packed Earth repeated traffic: 6/6.
- Dry Sand repeated traffic: 6/6.
- Wet Sand repeated traffic: 6/6.
- Loaded 1:8 ascent: crest PASS, 636.45 cells horizontal travel and 31.36 cells elevation gain.
- Packed Earth redistribution: 1,597 actual internal bearing relocations.
- Loaded ascent chassis hard-contact ticks: zero.

By contrast the narrower pressure+berm+bearing profile passed all three repeated-traffic materials but failed the crest. The gate therefore selects `bearing_all` as the experimental primary without changing any original pass threshold.

V4 changes no traffic force, power, traction, geometry, payload, material inventory or acceptance predicate relative to V3; its ownership arbitration acts only when explicit productive equipment requests native material work.

Fresh exact-source optimized, sanitized and application qualification is required. The selected candidate must retain all four original mobility gates, productive machinery 195/195, native conservation, continuation identity and capacities. Failure remains FAIL.
