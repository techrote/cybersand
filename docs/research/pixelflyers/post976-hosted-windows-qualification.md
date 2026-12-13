---
title: PixelFlyers frozen post-976 Windows qualification
status: Current
document-kind: reference
scope: Frozen portable Windows application execution and physical evidence with retained Pelican failure
canonical-for: [pixelflyers-post976-windows-evidence]
last-reviewed: 2026-12-13
related-documents: [../../operations/pixelflyers-post976-atmospheric-recovery-001/README.md]
---

# PixelFlyers Windows physical qualification review

Frozen application: ae8e0fe99842be0162051645bd6e3809d9cc5853. Native DLL: 301f179a6ac90282115ce3ef919bca4240b0a47a236e1a063b40e8a1553fb78f.

## Disposition

**36 of 37 application processes passed.** The original Pelican damage-attitude assertion remains failed. The portable evaluator remains Experimental / Draft / HOLD; no owner physical acceptance or merge approval is implied. Later Windows takeoff/landing, original rendering, atmosphere/destruction/Water gallery, six-expedition gallery, live Lab and continuous-recording gates all report PASS with matching log/receipt/source custody. Visual interpretation is owned separately by Specialist C.

## Application population and custody

| Population | Passed | Total |
|---|---:|---:|
| original | 28 | 29 |
| preservation | 7 | 7 |
| post976_aircraft | 1 | 1 |

All 37 fixture hashes match the audited package; all 37 recorded log hashes match actual files. Later verification records bind their actual logs, receipts and fixture/source maps to the same source and native runtime. 87 embedded source-hash bindings covering 25 distinct members also match. No engine, build, CI or whole-archive hash was rerun.

## Retained Pelican result

All nine actual native Water cases completed, with 31,726 checks and one failure. Intact final centre y=119.786956787, angle=0.085375272; damaged y=128.312271118, angle=0.254782528. The depth increase is 8.525314331 cells, satisfying >5. The attitude difference is **0.169407256 rad**, failing the unchanged **>0.2 rad** requirement. All 352 removed pontoon cells remain accounted for in the transfer outbox. The integer Water quantity is conserved across the recorded cases. Powered entry/exit completed at 734 ticks, with 685 wet steps and 30 final dry steps. Dry and legacy-floor controls, ballast, Unweight and fully immersed area/impulse comparisons retain their successful original assertions.

## Actual Workbench, persistence and routes

Workbench completed **277 checks**, zero failures/diagnostics, in 189.101211 receipt wall seconds. The mixed operation completed 6,000 physical steps / 6,001 native steps, 100 simulated seconds, in 100.068981 wall seconds, with five physical bodies, stable ownership and no missing pose observations. Native terrain CCD includes clear controls and one-cell barriers in both axes.

Both principal worlds—8192×1024 and 4096×2048—reopened with exact native material-plane byte equality. Each contains 8,388,608 cells and 16,777,216 packed material bytes; this is the admitted 8M canvas capacity, not a 16M-cell canvas. Aircraft structure, pending ownership and payload persistence also matched.

| Actual native-world route | Aircraft / assistance | Steps | Wall s | Steps/s | Peak speed (cells/s) | Reached |
|---|---|---:|---:|---:|---:|---|
| skyline_horizontal | pxf_kestrel / manual | 1812 | 49.527 | 36.586 | 266.135 | yes |
| skyline_stock_high_speed | pxf_kestrel / altitude | 561 | 14.496 | 38.701 | 846.857 | yes |
| stratos_vertical | pxf_helix / attitude | 270 | 7.050 | 38.297 | 548.895 | yes |

These are actual Main/worker/native/Rapier traversals with authored starting conditions and forces. SKYLINE manual calibration explicitly uses thrust 210; the separate stock-thrust route uses 2100 plus altitude assistance. STRATOS uses attitude assistance. All report zero missing pose observations. Native timing profiles have incomplete sample coverage, retained in JSON; do not present their sampled percentiles as exhaustive tick timings.

## Measured takeoff, landing and ordinary actor contact

Manual calm Wisp takeoff/landing passed **7,127 checks**, with **790 consecutive physical samples** from ticks 4–793 and no unobserved steps. It established 60 steps of measured ground support, 183 airborne steps and a 90-step stable hold. Maximum clearance was 88.566101 cells. Touchdown was the first nonzero support impulse at tick **733**, impulse **16.16344347 reported solver units**, preceded by speed **6.15696383**, below the unchanged limit of 16. Sixty settled support steps followed; final support impulse was 6.49999821. The wrapper took 22.656 seconds; receipt wall duration was 18.586598 seconds. Only ordinary P/W keys and bounded feedback acted after authored setup; headless focus was the sole focus override.

The Wisp/ordinary passive-barrel encounter separately passed **1,302 checks**, with 129 observed samples, actual pair contact and finite continuation. It is not a structural-damage or controlled recovery claim.

## Continuous metrics and limits

The hosted continuous gate passed 373 checks and recorded 163 actual frames. Its 10.080039-second uncaptured calm reference measured **10.019803 render frames/s**, **28.372906 native ticks/s** and **28.075288 physical ticks/s**. Captured render-FPS samples had median 6 and maximum 10; PNG/readback overhead is included. Uncaptured medians were native processing 3,917.4 µs, mechanical step 88 µs and atmosphere update 6 µs. These hosted measurements do not predict owner hardware performance.

**Memory correction:** the sampler reads Popen.pid, which is the official console wrapper. The pinned official wrapper launches the GUI engine as another process. Thus the reported 4,939,776-byte working set does not measure engine/process-tree RSS. Godot tracked-static bytes (uncaptured median 183,526,105; captured median 199,307,321) and render-memory counters remain separately scoped. No new runtime changes were made.

Evidence: Windows run 49109616496, job 151066140158, artifact 16675695239; root-verified artifact SHA256 dbb7a4ff5bf1cf69793d18a602f14d8efef850317403cb7bd2d8c1117eccf6ee. Package custody was independently audited in run 49111131016. The companion JSON retains exact test/log/receipt hashes, measurements and review checks.
