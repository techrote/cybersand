# Bearing redistribution V3 — full-footprint loaded-station equalization

**Draft / HOLD; no default change, merge, owner acceptance or Windows qualification.**

Parent `6596ac4edba02d96834e5d4cdeecd43cb4d283aa` implemented V2 exact-berth routing below actual chassis occupancy. V2 corrected a real route-verification defect, but its redistribution search still explicitly rejected every depressed target column inside the current loaded station. That exclusion is mechanically inconsistent with the programme target: the loaded station is the footprint producing the rut, and conservative lateral soil flow must be able to equalize support inside it rather than only between stations.

V3 removes only that exclusion. An existing pressure/shear deformation request may now choose a measured depressed same-material/same-class column anywhere inside the authenticated assembly transport span, including the currently loaded station. The target must already have authoritative soil history, remain below its historical datum, be at least two cells below the source surface, have exact current support, admit the existing finite clear transfer route and pass transient occupancy checks. Each fill raises the depressed surface by one actual native cell only. No target above datum is legal. No extra movement credit, support force, normal reaction, traction, propulsion, suspension travel, cell storage, material inventory or transaction capacity is introduced. Exterior deposition remains the existing fallback. The profile receives a new continuation domain and reports as `bearing_redistribution_v3`; V2 checkpoints are not silently reinterpreted.

Local optimized native evidence from the exact parent source plus this delta:

- Pressure 1,289 assertions, shear 12 groups, materials 101 checks, track projection 32 checks and the full native lab all pass.
- Native integration population increases from 30 to 31 groups with a focused overhead-chassis / intra-station rut witness.
- Focused loaded-station witness: 8 real relocations, 4 conservative intra-station rut fills, exact tuple census retained.
- Six-pass repeated Packed Earth native sweep: V2 ended at 4-cell peak berm, 6-cell deepest rut, 233 integrated relief and 2,480 redistribution fills; V3 ends at 3-cell peak berm, 6-cell deepest rut, 204 integrated relief and 3,031 redistribution fills. V3 total real candidate relocations are 4,602 versus V2 4,050. This is redistribution of real deformation, not deformation suppression.
- Existing move/examination/history capacities are unchanged.

These are native-only results. The workflow trigger in this checkpoint requires fresh source-built application execution of the recovered immutable loaded-traffic population. Primary acceptance remains 6/6 original Packed Earth, 6/6 dry Sand, 6/6 wet Sand and the original loaded crest predicate, with nonzero Packed Earth redistribution and all conservation/force/work/capacity assertions intact. Failure remains FAIL.
