---
title: ObjectShard M4 accepted-main material-consumer transitions
status: Historical record
document-kind: audit
scope: source compatibility review for the dedicated ObjectShard convergence branch
canonical-for: []
last-reviewed: 2026-11-29
related-documents:
  - ../../architecture/material-authoring-catalogue-plan.md
  - README.md
---

# Reviewed material-consumer transitions

Source commit: `ba1c448aeb9cc0a9b67c988adb1821b3eec78ac7`. Review: [Draft/HOLD PR #797](https://github.com/techrote/cybersand/pull/797).

The new source is an explicit integration of accepted main `ac17b84c269614e161a387eca255b3d8d199de12` and M4 intake `ccdfbfbe2ba12da2cdb6487efbf74bb3df303b0b`. Both are retained as merge parents. The active compatibility chain follows accepted main, then adds the two reviewed integrated consumers below. Historical M4 records and their original chain remain available through the second parent. No frozen compatibility-lock, catalogue identity input, material ID, quantity schema or descriptor byte changes are admitted.

| Protected consumer | Previous accepted LF SHA-256 | Integrated LF SHA-256 |
| --- | --- | --- |
| `native/src/world.cpp` | `9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10` | `cac855c750df5cc1c6e7e00692f6b60183303ffdd6074ad98f7740066d02ea52` |
| `godot/shaders/material_palette.gdshader` | `57053b4c0aab9b9c7a811c017e0df752bfd1388319d5f7dfd49ff65677330f36` | `3594ed50dee819728c66c60c033a474a127fc174c0ceba857160a61513966762` |

## Native review

The World integration retains accepted persistent worker/task completion and Wave publication behavior alongside M4 ownership, native transaction acknowledgements, exact quantity accounting, actor masks and structural destruction. Detached ownership is retired safely when the extension replaces its render exchange and World. The existing 16-body capacity and native material/geometric limits remain. The integrated coordinator now exercises actor composition, Wave, stale witnesses, cuts and sleeping-body ownership under both worker completion policies.

All six ObjectShard ASan/UBSan suites passed 141,169 checks; all 192 World cases passed. The separate persistent worker pool passed 509 checks, task-completion parity passed 124,055 checks, and empty-derived one/four-worker checkpoints agreed. These are local diagnostic-toolchain results, not source-matched release-binary acceptance; exact source digests and retained negative evidence are in [native review](native-review.md). Hosted pinned-toolchain requalification remains required.

## Shader review

The integration preserves the accepted palette, Strata presentation and PUBPRES rendering path while composing M4 owned foreground material and cut-preview inputs. Structural picking and preview use the actual submitted physical-pixel camera transform. Ordinary foreground ownership continues to protect obscured terrain. The fixture checks actual dispatch against an independent shader-coordinate oracle; its explicit headless viewport removes an unintended default 64-pixel test surface. No synthetic native or graphical success marker is substituted.

## Acceptance boundary

This record authorizes the documented source-compatibility checkpoint under the owner's integration mission. It does not transfer predecessor qualification, enable M4 by default, permit M5, or claim physical owner acceptance. The PR remains Draft/HOLD pending current hosted source/runtime and physical evaluation evidence.
