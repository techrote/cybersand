---
title: Physical owner observation of running Mixed Actor Workshop strobing
status: Current
document-kind: evidence
scope: Target Windows evaluator, running and paused actor overlay selection, physical evaluation blocker
canonical-for: []
last-reviewed: 2026-11-28
related-documents: [actor-workshop-owner-observation.json, delivery-custody-final.md, residual-correctness-review.md, owner-evaluation-and-promotion.md]
---

# Physical owner observation on 28 November 2026

**Owner evaluation is on hold.** The owner reported severe actor strobing in Mixed Actor Workshop and stopped looking at the display. The running actor overlay discarded and restored parts hundreds of times on the physical Windows 11 / NVIDIA TITAN RTX machine. Keep PR #767 in Draft/HOLD. The owner can leave this scene paused and skip further visual reproduction on this evaluator.

The ordinary Workbench launcher used Godot 4.7, OpenGL compatibility, the Safe render thread, and recording on. The launch receipt binds the package manifest to application `a621611baeb6ff442954e402300c6e576b8a010c`. The observed scene had the Workshop extent of 1,024 × 512 cells and the six authored actors with 1, 6, 4, 4, 8 and 1 parts each. [Evaluator custody](delivery-custody-final.md)

## Observation

| Sample | Local presentation serials | Physical steps | Complete cast |
| --- | --- | --- | --- |
| Paused before running | 22,883–24,405 | 9,257 | 1,523 of 1,523 |
| Running | 25,228–27,851 | 9,257–11,907 | 5 of 2,624 |
| Later paused check | 34,932–34,933 | 12,130 | 2 of 2 |

Every serial within each sampled interval is present. The running interval lasted 44.285 seconds. Every running frame passed whole-frame validation. Its 62,976 individual part selections included **31,808 hidden for `shared_budget`**, 14 for `time_budget`, four for `material_in_swept_mask` and one for `hold_expired:shared_budget`. A further 1,609 selections tagged `held / shared_budget` remained visible. Individual parts switched between selected and missing 382–495 times across consecutive frames. All six actors disappeared entirely at some point. The single-part pilot was absent on 1,371 frames.

The running counters describe the completed `stock_overlay_applied` decision for the current local presentation serial. The owner supplied the direct observation of visible flashing. Per-frame display scanout and framebuffer pixel readback were unavailable in this recording. The public statistics include byte lengths and SHA-256 identities for the locally retained recorder samples. [Machine-readable observation](actor-workshop-owner-observation.json)

## Budget diagnosis and repair gate

The source gives the resolver a shared allowance of 24,000 scanned cells and 2,000 microseconds. Either limit can return `shared_budget`. Within the 1,371 hidden pilot samples carrying contact-guard timing, 1,340 entered the guard with zero or negative time remaining. The guard recorded a maximum 4,414 cells at entry in this subset. The other 30,437 hidden `shared_budget` selections lack this timing detail. The resolver took a median 3,515.5 microseconds and a maximum 7,196 microseconds across the running sample. Rotation changes which parts receive service first. These observations tie the running visibility loss to ordinary shared-budget refusals and show deadline exhaustion directly for the measured subset. [Qualified resolver source](https://github.com/techrote/cybersand/blob/a621611baeb6ff442954e402300c6e576b8a010c/godot/scripts/main.gd#L4528)

Before asking the owner to view this scene again, exercise the complete six-actor Workshop in an unattended, off-screen run. Count each visible part across consecutive running presentations and verify legitimate material occlusion, actor and material identity, the endpoint deadline and accepted-frame picking on the corrected source. A changed application requires a newly bound evaluator, a fresh independent extraction and a separate owner decision. The original extraction continues to establish delivery and portable authoring for A621. The deliberate 2,056-publication history-exhaustion adversary has its own evidence. [Residual correctness review](residual-correctness-review.md)
