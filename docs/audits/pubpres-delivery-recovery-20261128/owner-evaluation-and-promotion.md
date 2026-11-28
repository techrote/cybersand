---
title: PUBPRES owner evaluation and promotion route
status: Current
document-kind: evidence
scope: Physical owner evaluation instructions and promotion checklist; this guide is not runtime qualification evidence
canonical-for: []
last-reviewed: 2026-11-28
related-documents: [ordinary-and-fire-resulting-source-audit.json, ../pubpres-mainline-convergence-20261128/independent-delivery-custody.md]
---

# PUBPRES owner evaluation and promotion route

## Current evaluator and physical check

**The shipped A621 Mixed Actor Workshop caused severe visible strobing on the owner's TITAN RTX. Skip that preset in the A621 archive.** The corrected application is `cc82ceaf38d666233cd24918279dbdbd5e2af4b2`. In unattended checks on the same machine, all 24 parts remained submitted for 12,181 consecutive running draws. A separate rendered-pixel check kept the pilot visible on every one of 359 consecutive draws. The owner authorized promotion after correction. The corrected Windows archive passed independent execution. The PR is Ready and its remaining release checks are recorded separately. [Framebuffer and ownership evidence](actor-workshop-physical-owner-local.md) · [Delivery and extraction](https://github.com/techrote/cybersand/actions/runs/46194007106) · [PR status](https://github.com/techrote/cybersand/pull/767)

Download the Actions artifact, extract its one inner ZIP into a new writable folder, and keep the files together. [Download corrected Windows evaluator](https://github.com/techrote/cybersand/actions/runs/46194007106/artifacts/15284188672) · [Independent Windows qualification](https://github.com/techrote/cybersand/actions/runs/46194007106/job/141143319925) `Verify Evaluator.cmd` checks the installation. `Open Workbench.cmd` starts the ordinary application. The expected actor authority is `physical_owner` and ordinary actors appear in front of material, including Water. The owner can exercise the other routes independently of the Workshop preset.

1. Launch **Open Wave 512.cmd** and compare the first and second Needle spawns. Fly, use Thruster fire, switch Follow and Free cameras, and paint or erase material during ordinary play.
2. Launch **Open Mixed 2048.cmd**, pilot through contact, select and manipulate a visible part, pause, Step and resume. Record any unresponsive interval. Use **Open Persistent Areas.cmd** to restore an area, then open Strata Theatre in the Workbench.
3. Save a named authored start. Close normally, reopen the same launcher and load that start. In Materials Lab, **Make editable copy** and **Build + run comparison** should produce a real candidate World. Close and reopen the Lab copy.
4. For matched recording checks, use the same start, scene, resolution and controls in fresh processes. Check the HUD, use **F10** to select the desired state, then repeat with recording OFF and ON. After the recording finishes and the Workbench closes, run **Collect Results.cmd**.

## Historical A621 qualification and promotion record

The following sections preserve the source identities, measurements and decisions recorded before the physical incident.

**Disposition: Draft / HOLD.** This guide prepares physical evaluation of the resulting-source Windows package. Hosted passes do not equal NVIDIA owner acceptance, and neither is authorization to merge.

## Candidate package status

The exact-source evaluator artifact is [run 46175797719, artifact 15276792408](https://github.com/techrote/cybersand/actions/runs/46175797719/artifacts/15276792408). Its inner ZIP is **1,480,354,691 bytes**, SHA-256 `407a2de491af081bc7542fab0a1ff32fa6c9e3291fd744e5e35ba0e121a00d13`; package manifest SHA-256 `e79c9de8c1e94debfe1d599afc79046d3f5d8a1f8e2e278647de86e5e47ef89a`. It binds application commit `a621611baeb6ff442954e402300c6e576b8a010c`, tree `b138e9361826ec6f7e0f73196c08021ed2540f9b`.

**This artifact passed complete independent extracted-package qualification** in
[run 46182063990](https://github.com/techrote/cybersand/actions/runs/46182063990),
including the real Lab Build + run comparison and fresh-process reopen. The
[final custody ledger](delivery-custody-final.md) binds source, manifest, archive,
raw receipts and the separate qualification driver. It is ready for physical
owner evaluation; physical acceptance and mainline promotion remain HOLD.

## Physical evaluation route

Run this route on Windows 11 with the requested Ryzen 5 5600X and NVIDIA TITAN RTX. Extract the entire ZIP into a new writable directory; ordinary paths with spaces, parentheses, nesting and Unicode are supported by the delivery objective. Start `Open Workbench.cmd`. Record the printed source, engine, native runtime, renderer, full two-slot policy and Water readback. Record Windows build, NVIDIA driver, display resolution/refresh, window mode and actual adapter. A hosted ANGLE/Basic Render Driver result is not a physical-device result.

Use the same authored start and input sequence in two fresh-process passes:

1. **Recording OFF:** confirm the Workbench HUD says `rec off`. Run the chosen workload and log stalls, physical movement, stale poses, trails, lost edits and input response.
2. **Recording ON:** reopen the same start, press **F10** (`Start Recording / F10`), wait for recording to leave its priming state, then repeat the same workload. Press **F10** to stop and wait for finalization before closing. Note recording state and any drops shown by the HUD.

Keep resolution, renderer, profile, Water readback, scene, camera, controls and duration matched. Treat the two runs as separate observations. After closing Workbench, run `Collect Results.cmd`, keep its ZIP and SHA-256, and retain files named as omitted by its index. The F10 recording is diagnostic evidence; it does not replace direct observation of physical movement or responsiveness.

Record every row as **PASS**, **FAIL** or **NOT RUN** in a separate owner-results note beside the extracted package (for example, `OWNER-RESULTS.md`). Do not assume `Runs/OWNER-ACCEPTANCE.md` exists in the shipped manifest. Include the shortest reproduction and approximate duration for every freeze or stale pose. Do not use FPS, clean logs or CPU-side draw callbacks as proof of physical presentation.

| Workload | Owner actions |
|---|---|
| Cold and warm spawning | Launch from the ordinary Workbench, spawn the Needle, then repeat after initial use. Note request-to-physical-motion and first coherent draw separately. |
| Needle flight and fire | Open Wave512, press **P**, pilot the Needle, use Thruster fire, and exercise Follow and Free cameras. Fly and paint/erase for at least five minutes. |
| Wave1024 and Wave2048 | Check all actors, fluid contact, picking, zoom and rotation. In Wave2048, make a large fill followed by repeated small edits and continue flight. |
| Mixed2048 | Exercise Water/Sand contact and obstacles. Switch controlled actors; pause, **Step**, resume, reset selected and Restore start. Confirm picking matches the rendered actor. |
| Actor manipulation | Select visible parts and drag/manipulate them while the simulation runs. Include dry/wet transitions, partial/full submersion and moving Water. Never erase or replace opaque material to reveal an actor. |
| Persistence | Save a named authored start, close normally, reopen the same command/profile and Load start. Check materials, actors, equipment and settings. Evolved Water and live velocities are not saved state. |
| Materials Lab | In the extracted package, make an editable copy and run **Build + run comparison**. Confirm real compile and candidate execution complete with the packaged toolchain; record any dependency or network use observed. The separate focused firewall control is offline evidence for its own scope. |
| RAMCACHE and Strata | Exercise restoration and Strata Theatre presentation from the extracted evaluator; record any stale or missing presentation. |
| Sustained ordinary play | Continue the preferred scene beyond five minutes. Watch whether freezes, memory use or stale histories accumulate. |
| Diagnostics export | Close Workbench and collect results. Preserve the ZIP, checksum, omissions index, screenshots/stills and any opted-in recording. |

The [package acceptance checklist](https://github.com/techrote/cybersand/blob/a621611baeb6ff442954e402300c6e576b8a010c/tools/pubpres_recovery_windows/ACCEPTANCE.md) contains the detailed per-row evidence requirements. The Stock Safe fallback disables Water composition; if used, record it as a separate profile and do not substitute it for the selected configuration. Label any experimental profile separately.

## Known adverse results to review

- The resulting-source hosted 300-second Wave512 and Mixed2048 workloads completed without registered execution failures, but they ran under ANGLE with Microsoft's Basic Render Driver, not on the TITAN RTX.
- Sustained measured throughput was 32.05 Rapier physical steps/s (0.534 simulated seconds/wall second) on Wave512 and 15.56 steps/s (0.259) on Mixed2048. Both include a deliberate approximately 20-second pause and accepted manual step.
- Exact-adjacent observed completion-gap p95 was 65.22 ms on Wave512 and 136.04 ms on Mixed2048. Mixed2048's observed whole-run p95 exceeds the approximately 100 ms reference. The observer missed 5,902 Wave512 and 2,252 Mixed2048 completed steps between observation rows; the observed maxima therefore do not establish an all-interval maximum. Mixed2048 last-minute p95 was 92.64 ms, which does not replace its whole-run result.
- Needle flight samples were visible throughout the 90-second hosted fire runs, but no complete flight completion-gap percentile distribution is recorded. The Mixed2048 short contact witness records ten `repeat_while_moving` events; it also records zero `stale_moving_draws` and passes its contact checks. Review this as a residual observation, not as a sustained-workload failure.
- These results do not close a matched accepted-main / previously owner-evaluated PUBPRES / candidate (M/P/C) cohort. Do not make a comparative non-regression claim from them.

## Promotion checklist

1. **Completed:** full independent extraction and execution of artifact 15276792408 passed in run 46182063990, including real Materials Lab compile/run, save and fresh-process reopen, diagnostics, verifier and payload/source checks. Preserve this exact ZIP and receipts. The focused firewall result remains separate offline evidence; a changed application or payload needs appropriate new qualification.
2. Complete the physical NVIDIA rows above on the exact resulting-source package. Return the collected ZIP/checksum and an owner decision on the performance deficits and residual observations.
3. Keep PR #767 **Draft / HOLD** until the owner explicitly authorizes promotion. Physical evaluation alone does not grant permission to change PR readiness or merge.
4. After explicit authorization, move to Ready only with exact-head Documentation/provenance checks and every applicable Native C++, GDExtension/Godot, scoped Water and other promotion gate completed or explicitly dispositioned. Never report a gate skipped by Draft suppression as passing; run its exact-head equivalent where allowed.
5. Merge only after the authorized review and all required gates pass. Record the exact merged commit and refreshed evaluator identity. Until then, do not promote or merge to main.

| Acceptance layer | Current status |
|---|---|
| Implemented corrective candidate | Present at `a621611baeb6ff442954e402300c6e576b8a010c` |
| Resulting-source hosted sustained/fire execution | Passed for the named workloads; performance acceptance remains open |
| Complete independent extraction of artifact 15276792408 | **Passed — run 46182063990; physical acceptance remains separate** |
| Physical owner evaluation on NVIDIA TITAN RTX | **Not run / HOLD** |
| Explicit authorization to Ready or merge | **Not granted** |
| Authorized for merge / actually merged | **No / no** |
