---
title: Pinned e098 Windows botanical qualification failure
status: Current
document-kind: evidence
scope: MEGAFLORA-002 hosted Windows candidate e098bbf6, failed botanical scene completion
canonical-for: [megaflora002-hosted-windows-e098-failure]
last-reviewed: 2026-12-02
related-documents: [../../../botanical-renaissance-mission.md, ../linux/README.md]
---

# Pinned e098 Windows botanical qualification failure

**FAILED: Tropical Megaforest did not reach its full target within the scene watchdog. Draft/HOLD remains.** The candidate is `e098bbf679189432328120f0b064029af3fe7bc0`, independent of later documentation and evidence commits. [Original Windows job](https://github.com/techrote/cybersand/actions/runs/46812216516/job/143263933043) failed at approximately **07:06:26 UTC on 2 December 2026**. No owner evaluator ZIP was produced.

## Exact failure

The [original native readback](original/windows-botanical/frames/megaflora-app-readback.json) records **667 checks and three failures**. The decisive assertion is `ordinary Play evolves 4096 native ticks: megaflora002-tropical-megaforest`. Tropical reached **3,702 / 4,096 ticks in 600.189898 seconds** against the unchanged **600-second scene watchdog**, at **6.1680478 semantic ticks/s**. Its median rendered frame was 483.217 ms, p95 505.594 ms, and maximum 1,413.39 ms across 1,243 frames. These are hosted Workbench observations, not isolated native benchmark timings.

The application [process receipt](original/windows-botanical/app.receipt.json) records exit code **1** after **1,758.907 seconds**, with an outer process limit of **7,200 seconds**. This is an inner scene-completion failure; the outer process timeout was not reached. The two other failed assertions report incomplete scene coverage and missing before/after frame pairs. No threshold was weakened and no rerun was requested.

| Scene | Native ticks | Window seconds | Result |
| --- | ---: | ---: | --- |
| Redwood Forest | 4,097 / 4,096 | 511.269826 | Complete |
| Giant Tree Sanctuary | 4,098 / 4,096 | 163.186720 | Complete |
| Temperate Woodland | 4,098 / 4,096 | 303.453124 | Complete |
| Tropical Megaforest | 3,702 / 4,096 | 600.189898 | Failed watchdog |

The remaining **nine landscapes were not reached**. Three completed scenes have full before/after captures; Tropical has only its initial frame. **All seven original PNGs are retained directly**, at 1600 × 900 and a combined 2,583,129 bytes, without resizing or recompression. Their hashes, dimensions and native publication witnesses are preserved in [source-inventory.json](source-inventory.json).

- Redwood Forest: [before](original/windows-botanical/frames/megaflora002-redwood-forest-before.png) · [after](original/windows-botanical/frames/megaflora002-redwood-forest.png).
- Giant Tree Sanctuary: [before](original/windows-botanical/frames/megaflora002-tree-sanctuary-before.png) · [after](original/windows-botanical/frames/megaflora002-tree-sanctuary.png).
- Temperate Woodland: [before](original/windows-botanical/frames/megaflora002-temperate-woodland-before.png) · [after](original/windows-botanical/frames/megaflora002-temperate-woodland.png).
- Tropical Megaforest: [before only](original/windows-botanical/frames/megaflora002-tropical-megaforest-before.png); no completed after-frame exists.

## What passed, and what did not run

Windows source-candidate installation, expanded native consumer tests, Renaissance native tests, and inherited graphical current-scene qualification passed before the botanical failure. Their original text receipts and logs are retained under `original/`. The separate [retained-tuple probe](original/windows-botanical-retained/retained-botany.json) passed **28 checks**, preserving the exact 262,144-cell tuple hash `5fe6bf7b7cf7d35ce9cae8b78602e44718f7d66646d1a234d7564598ad58399b`, 15,300 water units, and one successful post-install tick with Wave Flow disabled. This does not establish exact scheduler or full Wave Flow continuation.

The later **198-slot Windows presentation**, redistributable/notice staging, **offline evaluator build and execution**, and owner artifact upload stages were **skipped**. Consequently no package inventory or three independent fresh-extraction acceptance is claimed. Physical Windows owner acceptance remains false/pending.

## Source and preservation

The actual Windows run used Godot `4.7.stable.official.5b4e0cb0f`, native DLL SHA-256 `87b4f39b0a3576610f4705d8a1666c69ac77bf674988af5969c844ee747b709f`, and source tree `973b987d7da27c566d779cdf88815c8c56eb869a`. The loaded DLL matches the expected candidate hash; the source identity explicitly records Windows and the complete scene selection. The [failed execution report](original/windows-botanical/execution.json), [source inventory](source-inventory.json), and [failure summary](failure-summary.json) retain those boundaries.

[Artifact 15578718576](https://github.com/techrote/cybersand/actions/runs/46812216516/artifacts/15578718576) was downloaded and verified at **26,036,402 bytes**, SHA-256 `24b7ccb71f5f0b6685ed4550ae76846dc42d39f94dee0ff0699460bf8aa1e42a`. [receipt-inventory.json](receipt-inventory.json) maps retained files to exact original members and hashes. Logs use lossless gzip wrappers; original JSON bytes remain unchanged, including CRLF where present. Local attributes prevent newline conversion. No engine or executable payload is copied into this evidence directory. The authenticated ZIP remains the authority for omitted userdata.
