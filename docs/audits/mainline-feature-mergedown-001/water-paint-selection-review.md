---
title: Retained Water Apply — native paint selection correction
status: Planned
document-kind: evidence
scope: Bounded correction and exact-source Linux graphical reproduction of native-only paint material reset during retained ownership replacement
canonical-for: []
last-reviewed: 2026-12-06
related-documents: [water-control-accessibility.md, water-review.md, ../../operations/mainline-feature-evaluation.md]
---

# Retained Water Apply — native paint selection correction

**Experimental / Draft / HOLD.** This record qualifies one bounded correction
on the provisional foundation. Final cumulative Linux, Windows and portable
qualification still requires the completed foundation from main and the final
integration source. Hosted software rendering is not physical owner acceptance.

## Cause and affected contract

The real native material picker admits Concrete, ID 31. The strict authored
setup's older `material` field does not admit that ID. The ordinary picker
therefore updates `paint_editor.material_id` while retaining the existing valid
`applied.material` value. Before this correction, `shared_workbench.installed()`
unconditionally selected `applied.material` after every acknowledged native owner
installation, including retained-cell Water Apply. The result was a silent paint
selection change when the owner returned from Water Lab.

The same callback and unconditional restoration are present by source inspection
in accepted main `05e8049054bc3b7ef8c87a809ffd1c57fcba972e`, selected Water
`54f5c6262127045820db8b59e403685b62487d77`, and the frozen foundation
`8a1c235842dc52fdd2929f631d81820d4d37348d`. This is an inherited usability defect
exposed by cumulative interaction review. The actual before/after execution below
uses isolated cumulative snapshots; it is not an execution claim for those three
historical sources.

Product commit `dc52f4afc83f60f2fee5a28ef7893859d15b6d2d` changes only
`shared_workbench.gd`. At `installed()` entry it captures the current admitted
native paint material only when `_pending_retain_generated` is true and the
existing positive request serial matches the acknowledged host request. It
restores that editor and picker selection after installation. The retained
request and failure cleanup remain the existing ownership boundary; no extra
pending state or parallel editor authority is introduced. Fresh Load and Restore
continue to select `candidate.material`. The setup codec, catalogue, defaults,
native physics, capacities and history invalidation are unchanged.

## Controlled graphical reproduction

The identical committed fixture
`godot/tests/test_mainline_feature_water_selection.gd` ran in fresh user-data
directories at 1920×1080 with the real primary `--workbench` entry policy.
It opens the native palette using actual mouse and keyboard events, selects
Concrete, saves through the ordinary button, stages a PF standard profile with
the admitted cached variant, and clicks Water Apply. It then checks the retained
selection, a refused invalid authored request, explicit Restore and ordinary Load.
Only the invalid-candidate negative control uses the existing application API;
the material picker, Water controls and Save/Restore/Load are real UI actions.

| Boundary | Unfixed editor/picker | Corrected editor/picker | Authored field, both |
| --- | --- | --- | --- |
| Real Concrete selection | 31 / 31 | 31 / 31 | 2 |
| Acknowledged retained Water Apply | **2 / 2** | **31 / 31** | 2 |
| Refused invalid authored request | 2 / 2 | 31 / 31 | 2 |
| Explicit fresh Restore | 2 / 2 | 2 / 2 | 2 |
| Fresh Load of the saved start | 2 / 2 | 2 / 2 | 2 |

Native owner generations were 2, 3, 3, 4 and 5 respectively in both executions.
The refusal did not itself alter the selection; the unfixed run had already lost
Concrete at the preceding Apply. Fresh Load/Restore retain the existing authored
selection semantics rather than serializing a newly expanded material field.

The unfixed control is `4d713d03f3464c0688315ee769e33c4ca2dc9054`, tree
`5a3a0761dc7125cf3c252bb6d3f0fddb07595f11`. It exited naturally with code 1 and
two failed predicates out of 69. It is deliberately retained as failure evidence.
The corrected execution is `916fab04b761a656e5015df72cd0ba7bb7f46e3e`, tree
`309167217a1d24d54943e57036294e13fdcc6443`: 69 checks, zero failures, natural
exit 0. The entire tracked-tree difference between those snapshots is the
13-line production patch in `shared_workbench.gd`; the test bytes are identical.

## Affected-scope renewal

All corrected runs below used that same frozen `916fab04` source, source-matched
development native library, the authenticated Godot 4.7 engine and X11/llvmpipe.
The original 1,200-second graphical watchdog was retained; no rows or thresholds
were removed. Only import is headless. Every corrected process exited naturally
with code 0 and no skipped population.

| Process | Result | Elapsed seconds |
| --- | --- | ---: |
| Fresh project import | Passed | 6.786 |
| Native selection / refusal / Restore / Load GUI | 69 checks; one actual framebuffer | 41.043 |
| Full cumulative Water B/C/E GUI, native-burst | 242 checks; all seven witness keys; four captures | 57.354 |
| Retained ordinary Water graphical regression | 716 terminal checks; all 15 starts plus two views; 17 captures | 62.808 |

The corrected process sum is 167.991 seconds. The unfixed import and negative
control took 62.143 seconds. These are execution costs, not comparative
performance results: functional runs overlapped, and no physical GPU measurement
is claimed. RSS was available for corrected B/C/E (1,564,495,872 bytes); missing
RSS values remain null. The retained graphical JSON serializes 715 checks before
its final successful receipt-write assertion; its terminal result is 716. Both
original values are preserved.

The existing B/C/E checks still exercise Strata Water edits, real native parameter
application, exact inert Water quantity, three static decorative owners,
confirmation/cancellation/stale-owner refusal and continued native simulation.
The selection-only fixture uses a blank primary World. The direct first canvas
gesture after closing Water Lab and complete four-plane fresh-process policy
persistence belong to Specialist A's separate renewed A/F witness.

## Runtime custody and evidence

The [complete qualification ledger](water-paint-selection-qualification.json)
contains exact commands, both source/tree identities, fixture hash, complete
receipts, raw-log and framebuffer hashes, failures and archive member ledger.
The native input manifest has 153 entries, all verified before and after both
arms; the two runtime binaries also match in both worktrees.

| Runtime | Identity |
| --- | --- |
| Godot | `4.7.stable.official.5b4e0cb0f` |
| Godot executable SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Native ELF SHA-256 | `e00e5dd377ebb6fe05bb5471ca91dcb62a9807c74f81d1cfacd9fed08eed4329` |
| Rapier ELF SHA-256 | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| Native compiler | Local GCC 14.2 development build; not the final pinned production compiler |

Raw evidence is retained at
`build/mainline-water/water-paint-selection-evidence.tar.gz`: 18,458,982 bytes,
278 members, SHA-256
`1ea566bc7b1a505264e3e6c8d8bdf500c5119769a729eabcf57c859be14a95c6`.
Every archive member was reread and compared with its original size and SHA-256.
The archive includes both drivers, original logs, actual captures and user-data;
it is development evidence, not a portable Windows distribution.

The product commit remains separately reviewable for cumulative integration;
Specialist A has adopted it for strict A/F renewal. This scoped evidence
does not replace final merged-source qualification or the earlier complete
retained Water campaign documented in
[its own source-bound record](water-retained-application-qualification.md).

Documentation checking passed with 266 canonical documents, 5,652 links and no
errors or warnings; all 15 local links in these two new/updated evidence pages
were also resolved directly. The separate historical M11 check passed 18 records
and 28 source hashes. Retrieval evaluation completed with 31/33 canonical hits
within its retrieval limit and 19/33 at rank one; those metrics do not assert
answer correctness. The repository artifact-identity gate remains **failed**:
the retained published production provenance does not describe the cumulative
native source, and this local development ELF intentionally differs from the
committed production LFS identity. All 62 reported errors are preserved in the
ledger. The verified 153-input development build is scoped evidence, not a
substitute for the final source-matched runtime publication and qualification.
