# Bearing redistribution V2 — actual chassis-clearance correction

**Draft / HOLD; not qualified for owner evaluation.**

V1 source 8ac5ceae2251e36b3930d91879d9040ea1a5b320 was built in hosted Linux run 47591545665. Runtime archive 15962927548 verified SHA-256 01b10aff35cb244415bf4c33e58bfd84b4f586bd4c1240750d1ba0784194e9d7; native library SHA-256 0617aba9a0e257940bdd6780c637cdf41e772d6010e8391db9714f202bb104fe. Original fixed controls restored in 40b2f25519aed9a2c33eec0e5fe6c2b8ba7436b1.

Actual Godot 4.7 repeated traffic, original fixed fixture, V1 extension:

| Profile | Packed Earth /6 | Dry Sand /6 | Wet Sand /6 | Crest | Internal redistribution moves |
|---|---:|---:|---:|---|---:|
| Berm only | 6 | 6 | 6 | FAIL | 0 |
| Pressure + berm | 2 | 6 | 6 | PASS | 0 |
| V1 bearing + pressure + berm | 1 | 6 | 6 | PASS | 0 |
| V1 bearing + berm | 2 | 6 | 6 | FAIL | 0 |
| V1 bearing + all | 1 | 6 | 6 | FAIL | 0 |

All 20 cases retained original checked invariants. V1 actual repeated Packed Earth mobility failed; the native witness alone must not be called vehicle qualification.

A read-only diagnostic instrumentation replay captured the real occupancy, terrain raster, admitted station wire and soil receipt every 10 turns (180–790) of the original Packed Earth test. Its same failure reproduced. At turn 200 the measured envelope spans columns 134–187; body mask occupies much of y354–361 while the actual soil surface is near y368–371. The known-destination transfer used the generic upward scan starting at source minus maximum lift (32). This rejects a target when the scan starts within the chassis even when a low actual source-to-target route is clear. The native low roof witness demonstrates the defect and correction directly. It is not a claim that every actual rejected transfer has this sole cause.

V2 directly verifies the *already observed exact destination* and its current supporting cell, with the original finite source, destination, clearance path, occupancy, movement and examination checks unchanged. Unknown berth search is unchanged. It does not pass through masks or remove actual barriers. New experimental checkpoint domain identity; old and V1 checkpoints are not silently reinterpreted. GDScript selection remains default-off.

Local native optimized tests: 12 shear groups including known berth below roof, occupied destination, blocked path and stale support refusals; 30 integration groups including 8/8 actual rut moves under a roof with zero moves into occupied berths. Six-pass native sweep retains all improvement gates, with 4050 total candidate movements, 2480 rut fills, peak berm 4 versus 7, rut depth 6 versus 13, integrated relief 233 versus 337. No new capacity or force. The native V2 fixture is not a V2 actual-engine pass.

The hosted job now runs the recovered original four-case fixtures across all seven named profiles. Primary pressure+berm+bearing must achieve 6/6 passes on each flat material, original crest x>=480 and rise>=28, and nonzero measured Packed Earth rut redistribution. All harness/ownership checks remain mandatory and all failure receipts are retained. Alternative profiles are reported rather than combined across cases. Full current source Windows and owner gates remain outstanding.
