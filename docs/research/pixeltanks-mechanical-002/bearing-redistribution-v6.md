# Bearing redistribution V6 — per-assembly productive-material ownership

**Experimental / Draft / HOLD. No merge, Ready promotion, default change, Windows qualification or owner acceptance.**

V3 established the requested same-station/full-footprint redistribution and passed the recovered immutable mobility gate with the minimal `bearing` profile. V4 separated track bearing from explicit productive tool work, but used one global boolean for the complete fleet.

That global gate is mechanically over-broad: if one Dozer, Loader or Excavator owns a native material transaction, an unrelated loaded vehicle in the same fleet must not lose its own track-bearing redistribution for that tick.

V6 makes the arbitration per assembly.

The PixelTanks runtime constructs a four-bit material-owner mask from actual equipment requests after equipment actuation and before the shared native fleet transaction. The native fleet uses the bit belonging to each admitted assembly ID independently. A matching explicit equipment owner suppresses only that assembly's optional bearing-redistribution destination rewrite. Other assemblies retain full bearing mechanics. Pressure, shear, gravity-bounded deposition, global examination/move budgets, recovery protection and material custody remain shared and unchanged.

The previous three-argument and V4 boolean native APIs remain compatibility wrappers. The application uses the new bounded owner-mask call. Mask values outside the four admitted PixelTanks assembly slots are refused.

The focused native ownership witness compares identical rutted geometry:
- ordinary track-owned assembly: real conservative deformation plus nonzero bearing fills;
- same assembly marked as productive material owner: identical ordinary deformation remains, bearing fills are zero;
- different assembly while the first assembly owns material: bearing fills remain equal to the ordinary track-owned case.

This closes a multi-vehicle ownership defect without granting additional support, force, work, traction, suspension travel, deformation credit or storage.

Selected experimental candidate remains the minimal pressure + gravity-bounded berm + bearing profile. The recovered immutable predicates and all productive machinery gates remain unchanged. Fresh exact-source hosted qualification is required. Failure remains FAIL.
