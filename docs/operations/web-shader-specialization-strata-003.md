# WEB-SHADER-SPECIALIZATION-AND-STRATA-CLOSURE-003
Disposition: Draft/HOLD, implementation checkpoint; no mainline merge, no deployment.
PR #1021 stacked on #1019. Portfolio #997.

## Exact source identities
- Predecessor review: bbda97baed41a7904b2a6532abc4c496482f04cf / 74fe595a8800d256d552954d9b60deb9b2b70d97.
- Predecessor sealed app: a88b7b18062135e12979887fb9cb937e4aab1728 / 9c757f1660c7f841f56e9077b5007b6b81d43ada, run 49167975823.
- Corrective app source: 80d5c55998736affcb6ccff377518d4c2e5294ae / fb9df895e411389392870c951caf220de2628c58.
- Candidate producer run: https://github.com/techrote/cybersand/actions/runs/49181987406.
- This handoff and matched harness are review-only successors; do not label sealed packages with the successor review SHA.

## Retained evidence
All eight owner-specified ZIPs downloaded and JSON reports inspected. The 4 original Workbench cases each passed 21 checks. STRATA failed: Firefox compat 16698932979 and threaded 16699311718 after 12 checks, 30-second original frame progress gate (scenario line 98); Chromium compat 16699508511 and threaded 16699869482 after 21 checks, total scenario deadline exhausted at lines 143 and 141 respectively, after actual rear paint and export. No warm restoration qualification.

Diagnostic artifacts 16699159331 (Firefox) and 16699723926 (Chromium), run 49168871177. Firefox predecessor/candidate cumulative program-query wall time 184097.08/179524.76 ms, max 75634.94/72052.70 ms; total diagnostic 231.02/222.67 s. Candidate activation process frame187 has two LINK_STATUS waits 70681.80 and 72052.70 ms; shader bind 780 us; no recorded global post-draw callback at failure. Texture call wall total 98.28 ms, instanced draw submission 9.66 ms; 3 x 524288 bytes avoided, three first bakes retained. Chromium predecessor/candidate shader-status queries total 4802.01/4541.18 ms, program queries 34.08/40.15 ms; candidate global post-draw callback 3401.365 ms; both instrumented arms fail at exhausted deadline line115. Distinguish synchronous CPU/driver waits from GPU execution. Cumulative RAF gaps include startup and are not activation-only durations.

Paired ordinary visible workloads, 16699174768 Firefox and 16700955859 Chromium, run 49167975823. Both arms pass 37 checks. Relative candidate minus predecessor percent (RAF/s and native ticks/s, respectively):
| workload | Firefox RAF | Firefox ticks | Chromium RAF | Chromium ticks |
|---|---:|---:|---:|---:|
| empty | -1.18 | -6.42 | +2.52 | -1.82 |
| sparse | -2.05 | +3.91 | +2.29 | +1.50 |
| mixed | +3.09 | -0.47 | -2.83 | -9.35 |
| water-granular | -1.49 | -0.71 | +3.99 | +11.47 |
| living | -0.26 | -0.65 | -0.89 | -0.89 |
Fixed predecessor-first order and single matched host per browser limit inference. No consistent ordinary acceleration. Hosted software renderer observations are not owner hardware evidence.

## Integration / rollback manifest
Application files changed:
- godot/scripts/palette_shader_selector.gd: exact existing opacity seam centralized, bounded wrapper cache (36), compatible base resource reuse. Desktop shader bytes/default selection remain unchanged; wrapper cache is shared by desktop and Web.
- godot/scripts/palette_material_domain_certificate.gd: opt-in validated opacity wrapper binding, same owned publication records, synchronous full wrapper fallback, status strata_opacity flag. No use of a rear owner's mask for Play.
- godot/scripts/main.gd: allow existing full publication certificate during Web STRATA custody; only authenticated live wrapper can bind when composition borrows Play. Existing strict pending/flat pin and desktop owner rules remain.
- godot/scripts/depth/depth_layer_surface.gd: one independent native classifier-backed complete texture proof per Web frozen plane; exact duplicate route retains existing gates and verifies record. Restore full shader before incompatible upload, select independently certified mask after admission.
- godot/scripts/depth/workbench_strata_presentation.gd: explicit Web-only decorative opt-in; exact private shader seam delegation and diagnostics.
- godot/tests/test_web_strata_presentation_contract.gd: additional native-backed owner isolation, sharing, new generation/new family, and wrapper invalidation witnesses. Not yet executed at publication.
- .github/workflows/web-shader-specialization-strata-003.yml: focused source builds and original acceptance matrix; matched ordinary workloads against 002.
- .github/workflows/web-strata-matched-003.yml: review-only same-host predecessor/candidate original STRATA runs, two browsers and profiles. Each keeps the exact original scenario/timeout; warm authored restoration only comparable when both reach it.

Revert the corrective application commit as a unit or restore exact predecessor application source; do not independently cherry-pick the Main and certificate changes without the selector and presentation seam. The other Web runtime branch is excluded. No native source, canonical palette bytes, material identities, Cell layout, rectangle capacity, world extent or simulation laws edited. No gate was loosened.

## Open work
Check producer run, then all source-matched host and browser cases. Verify actual selected Play wrapper and all independently admitted decorative masks, exact pixels, generation/revision transitions and fallback. Existing host witness is not a GPU or browser pixel test. Full private shaders can still be necessary for unproved or all-family domains; pending/flat handoff can still select full source; wrapper identity checks and cold compilation of additional masks require measurement. Candidate screenshots, sealed evaluators and warm qualification are not yet available. Do not assume the two large link stalls were assigned to specific program IDs; timing identifies phase and call type, not program-source identity. If a candidate still fails, retain both reports and source identity and address first causal failure. No owner accelerated measurements. Owner evaluation: Windows 11 / Ryzen 5 5600X / TITAN RTX / Firefox.
