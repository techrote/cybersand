---
title: Running Mixed Actor Workshop graphical trials
status: Current
document-kind: evidence
scope: Four local Windows and NVIDIA graphical trials of ordinary actor visibility, including three candidate application deltas
canonical-for: []
last-reviewed: 2026-11-28
related-documents: [actor-workshop-rendered-trials.json, actor-workshop-owner-incident.md, delivery-custody-final.md]
---

# Running Mixed Actor Workshop graphical trials

**Physical acceptance remains on hold.** Three candidate source changes improved Workshop visibility in these local trials. The extended third trial still recorded 77 transitions from a partly or fully drawn actor to that actor having no parts in the next frame. All six actors experienced at least one such transition.

## Running observations

| Trial | Running post-draw observations | Frames with all 24 parts | Missing part-frames | Hidden with reason `shared_budget` | Longest series of incomplete frames |
| --- | ---: | ---: | ---: | ---: | ---: |
| A621 baseline | 811 | 14 | 8,095 | 7,841 | 456 |
| Candidate 1 | 793 | 752 | 202 | 164 | 3 |
| Candidate 2 | 837 | 834 | 6 | 4 | 2 |
| Candidate 3 | 12,008 | 11,790 | 728 | 639 | 3 |

The first three running trials each used 14 seconds of fresh simulation. Candidate 3 ran for 204.126 seconds of observed wall time. Its physical step advanced from 0 to 12,129 before the subsequent pause at 12,130. On physical steps 9,257–11,907, corresponding to the numeric range in the owner's running capture, 22 of 2,648 frames had missing parts. Those 64 missing part-frames included 59 shared-budget refusals, three expired held observations, one expired time-budget hold and one swept-material refusal. Ten whole-actor disappearances occurred within this interval. A fresh scene and its own physics progression underpin every trial. [Original owner observation](actor-workshop-owner-incident.md)

All four trials started with 79 of 79 complete paused observations. After each running trial, 78 of 79 observations in the subsequent pause had all parts. Every observed draw ordinal across the three phases of each trial increased by exactly one. Physical samples could repeat or advance by two between callbacks. The machine-readable counts retain those differences and report the full-run and step-interval denominators. [Source identities and observation statistics](actor-workshop-rendered-trials.json)

## Source and observation scope

Each trial used its own fresh profile, the package's official Godot 4.7 engine, published Windows native and Rapier libraries, selected renderer policies, recording on and the normal six-actor Workshop load action. A private Windows desktop kept the graphical run separate from the input desktop. The observer read the actual selected overlay part slots at `RenderingServer.frame_post_draw`. It also read the application draw clock and the engine's drawn-frame ordinal. This measures the geometry submitted to the renderer. Physical scanout, framebuffer pixels and subjective appearance require separate evidence.

A 2,481-input project file comparison found the baseline identical to the packaged project. Each candidate differed only in `scripts/main.gd`. Baseline and candidate 1 inventories were computed retrospectively from their retained trial copies. Candidate 1 had run with the baseline source label. The retained source hash identifies its actual modification. Candidates 2 and 3 used a pre-launch project inventory and a source label derived from the delta. The JSON records exact source, observer, log, desktop assignment and raw observation SHA-256 identities. These are local trial results. A corrected evaluator still needs source-bound qualification before a new physical owner review.
