---
title: TRACK-LAB-001 mission and evidence
status: Current
document-kind: research
scope: Dated source, comparative results, architecture selection and delivery of the tracked locomotion laboratory
canonical-for: [track-lab-001-evidence]
last-reviewed: 2026-12-01
related-documents: [../../systems/pixeltanks-track-lab.md, raycast.md, wheels.md, continuous-articulated.md, articulated-repeatability-audit.md]
---

# TRACK-LAB-001 mission and evidence

**Draft/HOLD. Cloud engineering. Owner physical Windows evaluation unavailable.**

## Decision

Select **raycast suspension with virtual traction as the production candidate** for PixelTanks integration. It wins the tested balance of obstacle traversal, precise longitudinal control, low body/joint inventory, bounded traction and a usable contact-footprint seam. It is not the fastest measured implementation on every host, and it is not ready for unrestricted terrain or moving-support production use.

| Rank | Architecture | Classification | Evidence-based disposition |
|---|---|---|---|
| 1 | Raycast suspension and virtual traction | PRODUCTION CANDIDATE | Best general balance; accurate small moves/holds and stair/beveled-step traversal with one body and no joints |
| 2 | Sampled continuous footprint | SPECIALIST | Similar control/traversal with richer pressure samples and better bump progress; higher measured script/total cost |
| 3 | Physical suspended wheels and virtual belt | SPECIALIST | Serious lower-CPU alternative with real geometry and accurate flat positioning; current setup snags on stairs and the beveled step |
| 4 | Two-bogie physical hybrid | REJECT for current general PixelTanks configuration | More bump progress, but no extra baseline clearances, more parts and substantial backward drift during the precision/held-brake trial |
| 5 | Fully articulated physical belt | LAB/REFERENCE | Retain for contact/constraint/failure research; reject as the production default because of cost, poor progress, creep and damage instability |

The bogie rejection applies to this neutral-vehicle implementation and tune, not a claim that every possible bogie vehicle is unsuitable. Its prototype remains available for a separately justified heavy-crawler investigation. Earlier provisional placement of bogies as a specialist was narrowed after the common micro-positioning trial exposed pose drift.

## Source and ownership

Accepted main at intake: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Research branch: `research/pixeltanks-track-lab-001`. Delivery is [Draft PR #829](https://github.com/techrote/cybersand/pull/829); no automatic merge, default promotion or ready-for-review transition is authorized by this record.

Exactly three concurrent agents owned raycast, physical wheels/bogies, and continuous/articulated approaches. The principal owned common chassis/terrain/controls, metrics, integration, planar steering and selection. PixelTanks PR #818 and Rapier synthesis PR #825 were inspected as ownership references. The existing PixelTanks unequal assembly masses were not imported into this comparison.

PIXELTANKS-GENESIS-001 or its explicit successor owns final vehicle integration. RAPIER-RENAISSANCE-SYNTHESIS-001 or its accepted successor owns physics architecture. The lab leaves the selected bridge, scheduler, backend binaries and native matter authority unchanged. Terramechanics, materials, weapons and general vehicle gameplay are outside this implementation.

## Frozen comparative corpus

The first complete hosted scientific corpus is **Linux, source `95297ec2a4590893af3f6f3d1f19aa16eb0e48bd`**, [run 46558331392](https://github.com/techrote/cybersand/actions/runs/46558331392), Linux job 142338992368. It contains five architectures × 42 cases × two fresh processes: **420 complete case executions and 210 matching pairs of six-tick sampled traces**, with no common-run runtime fault, missing case or surviving body node.

[Original Linux artifact 15445670801](https://github.com/techrote/cybersand/actions/runs/46558331392/artifacts/15445670801), ZIP SHA256 `f26fd47fc6026d2a7dd0d500ce06a936007dd05b8b85c169de1c91d3972e8b49`, preserves the raw reports, source/project/runtime manifests, logs and five 1920×1080 rendered captures. Its configured retention is 30 days; the source, mechanism evidence and compact decision record remain versioned. [Receipt byte custody](evidence/receipt-byte-custody.json) records LF normalization of a Windows compact receipt and preserves the original-byte identity and Git revision; its JSON values are unchanged. The apparatus can regenerate the experiment after artifact expiry; regeneration is a new observation, not recovery of the old bytes.

Godot is `4.7.stable.official.5b4e0cb0f`; Linux executable SHA256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`. Accepted Rapier Linux SHA256 is `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`; Windows is `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7`. The standalone project does not load the native game extension.

Seven focused suites also completed: raycast 79 checks; wheels 60; wheel sensitivity 48 specimens/43,200 ticks; initial continuous/articulated 63; corrected footprint/damage 99; planar steering 32; evaluator 73. Passing the corrected articulated test includes correctly detecting and retiring an unstable opened-belt specimen; it does not relabel that reference as stable.

At successor source `f3f06c7170c4454b6aad5ede5bf67abc243ac993`, [run 46560422639](https://github.com/techrote/cybersand/actions/runs/46560422639) completed all seven focused suites and all ten full campaign processes on **both Linux and Windows**. Linux passed rendering as well. Windows rendering failed the image-size admission on all five captures, so its portable package was correctly withheld. This is a graphical delivery failure, not a failed mobility campaign. The final delivery checks and artifact links are recorded on PR #829; later qualification does not overwrite this failed attempt.

At source `7f36e9a24887308b05d267a475794eab9ab88d8f`, [run 46564175998](https://github.com/techrote/cybersand/actions/runs/46564175998) completed all seven focused suites, all 420 common case executions and all five 1920×1080 captures on each platform. Every one of the 210 repeated sampled traces matched within each platform. Linux qualified; Windows stopped later in VC-runtime staging because Windows PowerShell inherited incompatible PowerShell 7 module paths through Python. The package was withheld. The [environment negative](package-environment-negative.json), [earlier viewport negative](evidence/windows-viewport-negative.json) and [ten-image visual review](evidence/visual-review-46564175998.json) preserve those separate outcomes. The narrow correction removes `PSModulePath` only from the affected child environment; the pinned runtime, existing VC stager, licensing and signature gates remain unchanged.

## Matched experiment and useful contrasts

Every side-profile family uses the same 40×10 hull dimensions, assembly mass 6, initial COM and configured aggregate inertia 850, gravity 156, intended speed 46, force limit 220, power limit 8,000 and 60 Hz step. Auxiliary body mass is deducted from the hull. Exact terrain polygons, material, settings, tick-indexed commands, disturbance events and inventories accompany each result.

Baseline traversal uses 0.8/0.8 track command for 900 measured ticks after 180 settling ticks. The table below uses the source 95297 Linux corpus; distances are final net displacement after the full 15 seconds, and times are first goal crossing. A cleared course is not automatically a stable landing.

| Observation | Raycast | Physical wheels | Bogie | Continuous | Articulated |
|---|---:|---:|---:|---:|---:|
| Initial bodies / joints | 1 / 0 | 5 / 4 | 7 / 6 | 1 / 0 | 37 / 36 |
| Baseline terrain clearances | 4 / 11 | 3 / 11 | 3 / 11 | 4 / 11 | 0 / 11 |
| Flat net travel, cells | 526.770 | 519.260 | 514.461 | 526.791 | 42.631 |
| Flat goal time, seconds | 9.867 | 10.017 | 10.100 | 9.867 | Incomplete |
| Gentle-slope goal time, seconds | 10.183 | 10.633 | 10.817 | 10.183 | Incomplete |
| Four-cell stairs | Cleared | Stalled | Stalled | Cleared | Incomplete |
| Eight-cell step, rectangular hull | Stalled | Stalled | Stalled | Stalled | Incomplete |
| Eight-cell step, matched four-cell bevel | Cleared, 10.383 s | Stalled | Stalled | Cleared, 10.183 s | Incomplete |
| Alternating-bump net travel, cells | 104.286 | 103.096 | 233.701 | 226.256 | 42.631 |
| 24-cell drop peak pitch | 51.223° | 57.795° | 69.811° | 48.476° | 127.577° |
| 60-cell drop | Unrecovered overturn | Unrecovered overturn | Unrecovered overturn | Unrecovered overturn | Unrecovered severe rotation |
| Flat total-tick p50, two runs, microseconds | 330 / 331 | 288 / 282 | 283 / 283 | 525 / 517 | 1,165 / 1,168 |

The eleven baseline courses exclude the wall, engine-limited steep slope and deliberately oversized gap. Control, damage, tuning, material and hull-bevel cases are separate groups. Counting all generic `incomplete` results as mechanism failures would incorrectly fail successful short crawl/hold probes and the required wall refusal.

The bevel is a controlled geometry contrast, not a repair substituted into old results. It shows the rectangular nose contributes to the common eight-cell-step stall. It also leaves a real architecture distinction: only the sampled models cleared that step with the matched bevel. The real wheels/bogies remain informative losers under the shared geometry.

Physical wheels are about 13–15% cheaper than raycast in these flat total-tick medians. Raycast is selected for its combined terrain/control/inventory result, not a fictitious CPU victory. Continuous costs about 1.6 times raycast here without an additional baseline clearance; its richer footprint and additional bump progress justify a specialist role. Articulated is roughly 3.5 times raycast here, with 37 bodies/36 joints and no baseline clearance. Costs include fixture instrumentation and are advisory cloud observations, not production budgets or many-vehicle scaling proof.

## Small movement, stopping and suspension

The new micro script applies two opposite twelve-tick pulses at 2% command, separated by held braking. It exposes behavior that continuous low-speed travel alone did not establish.

| Source95297 Linux micro probe | Held forward displacement, cells | Final signed return error, cells | Last observed stop drift, cells |
|---|---:|---:|---:|
| Raycast | +0.171478 | −0.000153 | 0 |
| Physical wheels | +0.179245 | −0.000069 | 0 |
| Bogie | −0.762245 | −1.918610 | −0.192322 |
| Continuous | +0.171387 | −0.000122 | 0 |
| Articulated | −0.803078 | −2.174730 | −0.524506 |

The held-forward observation is at control tick 299; last-stop drift uses the sampled final stop interval. Bogie/articulated values are actual horizontal pose drift, not the separately identified vertical endpoint-velocity bias. No cells-per-metre mapping has been adopted, so this establishes fractional-cell control rather than centimetre calibration.

Focused raycast and continuous hill-hold specimens retained zero pose drift over 600 held ticks. Raycast's focused specimen uses a 10% plane and applies full brake from its first settling step; its subsequent neutral release establishes gravity response, not controlled descent. The common hill/descent case has 180 unbraked settling ticks: the sampled models reach the ramp foot before the hold, and its descent phase later runs on flat ground. Its late zero drift therefore establishes ramp-toe holding, not an equal full-grade hold/descent comparison. Physical wheels and bogies retain measurable rollback even there. Phase checkpoints distinguish braking distance from late hold drift. Physics execution success alone is not a hill-hold acceptance claim for every architecture.

Common sensitivity cases vary spring 66/176, damping 8/28.8, and travel 5/15, with unloaded extension reduced to 3.5 for short travel. The physical-wheel lane additionally executes 48 count/geometry/tuning specimens. Continuous sampling tests use 6/18/32 samples while holding total nominal footprint area 468. Nominal spring/damping matches do not make bump-stop laws and support caps identical between implementations.

## Matched full-grade follow-up

The [separate full-grade specimen](../../../godot/track_lab/tests/test_full_grade_control.gd) closes the common ramp-toe ambiguity without changing any model or the frozen 42-case catalogue. All five use the common chassis on one 3,600×24-cell support rotated to a 10% grade, with no flat toe. It applies 360 braked settling ticks, 300 held ticks, 180 ticks at left/right −0.05, 180 braked stopping ticks, 120 neutral-release ticks and 120 final stopping ticks. The requested downhill belt speed is 2.3 cells/s.

Two fresh local processes completed 61 assertions each and all 6,300 total steps, with byte-identical reports/logs, no fixture faults, no off-plane loaded contacts and no surviving bodies/joints. [Raw local report](evidence/full-grade-local-report.json) and [repeat receipt](evidence/full-grade-local-repeat.json) retain exact file hashes. Their source commit field is empty because the added test was not yet committed when those local processes ran; this is file-hash-bound development evidence. The hosted qualifier includes this as its eighth focused suite and binds its later result to the exact committed source.

Source `11efb435483335635d628b2d35f7be038dc5001e`, [run 46568520262](https://github.com/techrote/cybersand/actions/runs/46568520262), subsequently passed all eight focused suites, 420 common case executions, five captures and applicable package checks on each platform. The Documentation and provenance workflow also passed. Both full-grade reports passed 61 assertions, all five × 1,260 steps, zero occupancy violations and complete cleanup. Every post-settling tick retained full-grade loaded support. [Cross-platform grade audit](evidence/full-grade-hosted-11ef-audit.json) binds the source, reports and per-platform observations.

| Local full-grade observation, matching source 11ef Windows | Raycast | Physical wheels | Bogie | Continuous | Articulated |
|---|---:|---:|---:|---:|---:|
| Downhill displacement during five-second hold, cells | 0 | 14.184799 | 15.877634 | 0 | 4.441405 |
| Commanded-descent final-second mean, cells/s downhill | 3.708750 | 5.080462 | 5.424504 | 3.708751 | −0.414991 |
| After commanded descent: final-second mean absolute stopping speed, cells/s | 0.002724 | 2.837854 | 3.175063 | 0.002596 | 0.311545 |
| After neutral release: speed at two-second stopping deadline, cells/s | 0.036621 | 2.692385 | 3.142325 | 0.035706 | 0.478224 |

Linux confirms the same qualitative outcomes for raycast, physical wheels, bogie and continuous; small numerical differences remain. Articulated differs substantially: Linux holds drift 18.628525 cells, its commanded-descent tail is +5.499240 cells/s downhill, and its final stopping endpoint is 5.013829 cells/s. Windows records the values in the table. Both platform variants miss holding, tracking and stopping criteria. This additional discrepancy reinforces the existing articulated repeatability caveat without assigning a cause.

Raycast/continuous hold the uninterrupted grade and stop after the low-speed command. **All five miss the ±25% downhill target band.** Their traction speed regulation therefore needs explicit load/grade calibration before promotion. Articulated's negative signed tail is uphill drift, not successful downhill control.

After the faster neutral release, raycast/continuous fall below 0.05 cells/s at the final deadline, but their entire last second still averages 0.673/0.705 cells/s in absolute motion. The experiment distinguishes endpoint stopping from a settled final-second hold; it does not call those endpoint successes a fully settled window.

The current wheel/bogie brake is a bounded proportional motor targeting zero relative wheel angular velocity. A constant slope load can therefore require ongoing motion to generate braking torque. Its measured rollback is a limitation of this implemented controller, not proof that physical wheels inherently cannot hold a hill. The classification still includes the independent stair/step and flat micro-positioning evidence. No controller or model was retuned after observing these results.

## Preserved failures and validity boundaries

All tested families have serious remaining terrain limitations. The unmodified large step, ridge, rubble, narrow ledges and ditch were incomplete within the bounded trial. In the frozen source 95297 Linux corpus all overturned or failed to recover on the large drop. The Windows articulated reference does not reach that edge within the trial, so it is unexposed to that landing rather than a demonstrated landing failure. Rays can miss a thin ledge between stations; a two-cell ledge specimen perched on the hull while no suspension ray could deliver traction. None of this is hidden by a green execution check.

The articulated focused specimen opens the belt and removes a wheel after forced sleep/wake. The corrected local record detects severe separation by tick 35, with peak anchor gap about 139.6 cells. The test passes containment/retirement while `reference_stability_pass` remains false. Common damage trials separately preserve finite-motion derailment/chatter/contact observations.

The [articulated repeatability audit](articulated-repeatability-audit.md) preserves a substantial discrepancy: local flat repeats travelled 164.496 cells, while hosted source 95297 repeats travelled 42.631. Model, fixture, terrain, bridge, engine, addon and generated-project hashes match; complete harness revisions differ only in unrelated recorded event/micro additions. No configured flat-case mismatch was found, but unrecorded numerical/startup/host state prevents assigning a cause. The source 7f36 native Windows repeats also travel 164.496 cells while its hosted Linux repeats remain at 42.631; both platforms retain the same broad ranking. Each pair repeats its own sampled trace. This is not proof of cross-host or cross-platform lockstep, nor an adjudicated solver defect.

Model slip and common command-speed error remain separate. A stalled physical wheel can have little measured wheel slip while failing its commanded speed. Missing loaded contacts do not demonstrate zero slip; whole-trial averages must be read with contact continuity and the actual samples. Contact/manifold counts, nominal areas and damage severity are architecture-specific and must not be used as directly interchangeable quality scores.

The seven terrain names are authored friction coefficients, not calibrated soils. The pinned minimum-friction combine rule makes wheel/ground and link/ground coefficients comparable. Articulated internal wheel-to-link friction also changes with its link material, so material variation confounds ground traction with drive transmission in that reference.

Binary brake 0/1 is commonly qualified; fractional-brake laws differ. The planar case named `pivot` uses one powered and one unbraked coasting track; it is not evidence of a stationary pivot. The separate one-track-brake and opposed-track neutral-steer cases exercise tighter turning. Side-profile pitch is not yaw or roll. The eight-maneuver planar Rapier fixture is a shared steering feasibility result with authored loads, not a steering ranking of the five suspensions. Moving-platform/conveyor wake and nonzero-COM support velocity remain sampled-model integration blockers, documented in the raycast record.

## Startup and evidence custody

The initial local clone exhausted shared disk, and execution services were subsequently replaced. The original 180-case exploratory corpus was lost from transient storage; its remembered observations are not substituted for the retained hosted corpus. Durable commits, later focused reports and hosted artifacts establish the actual evidence used here.

The first hosted workflow stopped at source admission because repository-declared CRLF checkout bytes were compared directly to committed LF bytes. The correction permits only the exact declared conversion, records both committed and actual input hashes, and still rejects arbitrary edits and later byte drift.

A separate first-import failure was preserved on Linux and Windows. A minimal empty project containing only the accepted addon aborts during late editor discovery; predeclaring the same extension before startup makes the first import exit cleanly. [Startup controls](startup-import-evidence.json) and the [minimal reproduction](startup-minimal-reproduction.json) retain commands, runtime hashes and logs. The lab/package now bootstrap only the selected extension and an empty ignore marker before importing; no generated class/import cache, backend replacement or second bridge is used. The native fault location is not established; this is a scoped startup handoff to the Rapier owner, not a proven locomotion-solver defect.

All ten source 7f36 hosted images were visually reviewed, five on each platform, at 1920×1080. The continuous capsule is explicitly an unloaded nominal envelope and the charts cover the full 0–200% regularized slip range. Native Windows rendering remains distinct from physical owner judgement; the package must pass its actual launcher/import/render/refusal tests before being retained as qualified.

## Qualified portable package

The first qualified portable evaluator is source `832e0f0acaf0b0d399b0c801b4d3c6810b4180ba`, [run 46566458226](https://github.com/techrote/cybersand/actions/runs/46566458226). Both Linux and native Windows lab jobs passed, as did the Documentation and provenance workflow. [Package artifact 15449455082](https://github.com/techrote/cybersand/actions/runs/46566458226/artifacts/15449455082) contains `CyberSand-TrackLab-832e0f0acaf0.zip`, 87,420,767 bytes, SHA256 `48368469c4064b7f3b18b0522997d14fb6f36308f705d1a2f2d53401b6a61d6b`.

[Package qualification proof](package-832e0f0a-qualified.json) records actual fresh extraction to a path with spaces and launch from an unrelated working directory, manifest verification, headless smoke, 1920×1080 graphics, three corrupt/missing-payload refusals and child-exit propagation. All 49 listed payload hashes were independently checked; the app-local Microsoft runtime has a valid signature. The [package visual review](evidence/package-visual-review-46566458226.json) inspected that actual extracted-package capture.

Unzip the inner ZIP and run `Launch-Track-Lab.cmd`. Python is not required on the target machine. This first package precedes the added full-grade test; PR #829 records the later exact-source qualification and package identity. Artifacts expire under the configured 30-day retention; source and compact proof remain versioned. Native cloud Windows execution is not owner physical Windows acceptance.

## Reproduction and owner handoff

Use the exact source revision and accepted runtime pins. The dedicated workflow runs on GitHub-hosted ubuntu-24.04 and windows-2022. The ordinary Native/GDExtension jobs intentionally skip Draft PRs; those skips are not passes. Documentation/provenance source checks and applicable lab gates are recorded separately.

```text
python tools/track_lab/qualify.py --source EXACT_COMMIT --work NEW_DIRECTORY --output EVIDENCE_DIRECTORY --repeats 2 --graphics
python tools/track_lab/compare.py --input EVIDENCE_DIRECTORY --output COMPARISON_DIRECTORY --console-receipt
```

On Linux, graphics needs a display such as Xvfb. On Windows, add `--package-output PACKAGE_DIRECTORY` for the portable evaluator. Qualification materializes the pinned engine/addon and makes a sparse project; Python is required to build/qualify, not to launch the resulting Windows package. The package's generated PowerShell/CMD launcher verifies its payload before starting Godot and returns real child failures.

The evaluator switches 1–5 under one course/material/profile, supports pause/reset/manual/scripted control, suspension changes and bounded damage, and displays forces, contact counts, speed, slip and cost. The batch runner accepts `--architecture=raycast|wheels|bogie|continuous|articulated`, `--suite=full|smoke`, `--case=...` and `--output=...`. Each output records the exact inputs and terrain.

PixelTanks should consume the raycast model and contact-value semantics through its own vehicle adapter. `step()` already applies impulses: do not apply returned observations twice. Preserve finite load/friction/power limits, binary-brake scope, sleep/damage behavior, missing-measurement flags and value-only ownership. Resolve moving support, metre scale, combined steering, obstacle geometry and physical feel before production promotion.

TERRAMECHANICS-LAB receives contact position/normal/tangent, nominal footprint, normal load, traction demand, relative/belt speed, slip and availability/phase semantics. It owns deformation, sinkage, compaction and shear laws. Rapier receives the startup reproduction and unchanged main-thread ownership boundary. No system is silently absorbed into this lab.

Useful implementation commits separate the common apparatus, raycast model, wheel/bogie models, continuous/articulated models, evaluator, observer corrections and qualification tooling. They are reviewable/cherry-pickable through PR #829. The ranking is complete; production integration and owner physical judgement remain outside this research delivery.
