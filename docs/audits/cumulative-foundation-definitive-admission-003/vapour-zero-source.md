---
title: Admission 003 owned zero-source vapour certificate
status: Current
document-kind: audit
scope: Isolated K-based source candidate; original effects, runtime gates and Draft/HOLD remain
canonical-for: []
last-reviewed: 2026-12-07
related-documents: [README.md, ../../systems/material-appearance-and-rendering.md]
---

# Owned zero-source vapour candidate — 2026-12-07

The first source-only checkpoint of this isolated candidate was based on K
`f48f890ed729fc280094c6e318bb9cda239e2142`, tree
`c0bf426660a3f42c82275b1ccc7f4233bdc58888`. It had no engine, pixel, timing or
admission result at that checkpoint. The subsequent qualification section below
records actual local outcomes; the candidate remains unselected. The local branch is
`codex/admission-003-vapour-zero-source`. Principal source, all prior failures
and Draft/HOLD are preserved. The shader, native payload/pins, botanical work,
cadence, caps, original fixtures/runners/tolerances/watchdogs are unchanged.
The five-file first draft remains identified by the sibling checksum ledger
`../evidence/vapour-zero-source-implementation-001/CHECKPOINT.json`, SHA-256
`d72553b87efabd9664d5335162c6536b6d7ecfc7231ca056147f32cc2edb7662`.
That checkpoint records the earlier draft, not qualification of this correction.

## Source contract

The unchanged vapour shader seeds only current material IDs 4 (Smoke) and 22
(Steam). With logically invalid history, a current plane containing neither
cannot contribute vapour. A new private certificate classifies actual R8/RG8
material-ID bytes, independently from the optional four-ID ambient-particle
proof and its environment control. Partial patches only revoke an existing
full-plane absence proof; they never create one. The immutable image actually
submitted is checked for source absence. A held publication retains its identity
through a WeakRef and compares both its bytes and the distinct CPU plane's bytes
with the captured bytes at completion. Mutating the upload payload after begin,
even with the CPU plane unchanged and exactly one texture change, refuses the
proof. A CPU plane cannot serve as its own upload payload. This adds CPU
scanning/copy/equality work whose cost requires measurement; no speedup is claimed.

Each image admitted by the proof is capped at 4,194,304 pixels and 8,388,608 source bytes.
These limits do not cap aggregate scan/copy traffic or total publication memory.
The dimension-only `within_budget(extent, channels)` query admits only positive
R8/RG8 dimensions and checks each dimension before multiplication. Refusal
preserves normal texture publication and rendering; these are not World limits
or changes to existing rendering capacities. Native, unscripted, non-mipmapped
Images are required for both the CPU plane and immutable upload payload.

Eligibility is deliberately narrow: ordinary Main Workbench, selected full
publication, actual rendering, built-in Main-created ImageTextures, no
actual-submission mode, blit/ring or foreign resource. Headless Main retains
the normal path. A certificate binds the exact current texture,
CPU image identity/shape/format and successful publication mutation epoch.
Full source/extent validation is separate from shader selection. Both actual
trail viewport children/materials must be unscripted and retain the canonical
trail program and the same current texture. The palette material must also be
unscripted, with actual current trail strength exactly zero. Its shader code
must match one of K's three exact raw, bounded or full-history palette programs
whose zero-strength branch precedes trail sampling. Edited/custom code, a
scripted source/viewport/material, nonzero strength or binding changes refuse
the skip. A custom palette that declares zero strength but consumes the trail
texture has no proof. Other effects and palette parameters are not changed.

## Ownership, mutation and shutdown

The helper holds WeakRefs to CPU image, held upload payload, texture and the
two Main-created texture identities. The palette guard retains one weak shader
identity and one exact-code result, with no source-file reads or growing cache.
Retargeting disconnects the old texture signal; Main exit and pair
recreation explicitly retire the watcher. It holds no native/Rapier object and
performs no texture `get_image`, GPU query or render synchronization.

Pinned official Godot `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`
`scene/resources/image_texture.cpp` implements `create_from_image` as instance
creation followed by `set_image`. Both `set_image` and `update` synchronously
emit `Resource.changed` exactly once. The candidate exposes that same built-in
initialization as `new`/`set_image` only when a valid creation token lets the
watcher precede the event; otherwise the original static factory runs. Existing
updates keep the original immutable image duplicate. Exactly one expected
mutation is required; zero, extra, nested or unexpected updates, replacement,
reentrant owner operations, CPU-image drift, payload mutation or loss refuse
certification. Failure changes only proof availability and preserves the normal
rendering path.

## History remains sticky

The proof never clears `_vapour_history_possible`. Source removal, full
transport refresh, camera/visibility or backend switches cannot erase an
afterimage. Only the existing real reset invalidates history. That reset sets
palette strength zero and latest/frame=-1; it does not physically clear GPU
buffers. A subsequent external change to nonzero strength revokes eligibility
and schedules the normal path. A later gas source resumes the existing
zero-delta first pass and two-buffer resize handling, which ignore stale
contents. Original nonzero history behavior and quality controls remain intact.

## Initial qualification plan

New `test_vapour_zero_source_certificate.gd` contains positive and adverse
publication, R8/RG8 ID/condition, patch, foreign-write, epoch/reentrancy,
CPU-image drift, upload-payload mutation/alias/lifetime, scripted Image refusal,
shader identity and WeakRef/signal-retirement controls. Exact/over-cap and
hostile dimension cases call the pure budget query without giant allocations.
Epoch/reentrancy and CPU-drift controls retain their upload Image until finish,
so those failures cannot be satisfied merely by a lost temporary payload.
The Main headless control now checks conservative fallback; it supplies no
positive rendering claim.
New `test_vapour_zero_source_render.gd` contrasts certified skips with actual
unchanged zero-output rendering, then exercises scripted source/viewport/trail
and palette materials, post-reset nonzero strength, and a custom trail-consuming
palette that declares strength zero. Each adverse resource control starts from
a certified zero-source publication and must schedule the ordinary pass.
Nonzero history, same-generation gas removal, offscreen source
introduction/camera movement, stale-target reset, resize and quality-toggle
resume remain covered. These controls were unexecuted at the first source
checkpoint; their presence alone was not a pass.

## Source-only correction scope

The resource-lifecycle correction is limited to `godot/scripts/main.gd`, the
new private `godot/scripts/vapour_source_certificate.gd`, these two new test
scripts and this audit. Native authority, shaders and their arithmetic,
dependency/runtime pins, original fixtures, runners, scientific pixel limits,
watchdogs, admission populations and original failure artifacts remain intact.
No engine, compiler or build executed at the first source checkpoint. At that
point the tests had not been parsed by Godot, executed or visually qualified.

| Documentation/checklist surface | First source-checkpoint disposition |
|---|---|
| Rendering subsystem and interfaces | `main.gd` publication/skip hooks and the private helper are recorded here; canonical rendering claims remain unchanged while the candidate is unselected. |
| Ownership/lifetime and invariants | Weak identity, distinct payload, one expected synchronous texture mutation, sticky history and conservative refusal are the proposed contract above. |
| Configuration/capacity and user controls | Only the optional proof budget is new; no user control, material ID, World limit, quality setting or default changes. |
| ADR, roadmap, corpus/index/retrieval routes | No new architectural choice or programme ordering; canonical routes require reconciliation if this isolated candidate is selected. |
| Build/tests and evidence | Only source inspection, checksum and whitespace review are available here; all original runtime, startup, provenance and application gates stay pending at the eventual exact source. |

The checkout is sparse. Required onboarding and rendering documents absent on
disk were read from K with `git show HEAD:<path>` without expanding the sparse
tree or changing the index. Complete-tree documentation, M11, repository and
retrieval checks remain outstanding; sparse source review cannot supply them.
On 2026-12-07, `git diff --check` and `git diff --no-index --check -- /dev/null
<new-file>` passed for the owned additions. `git hash-object --no-filters`
matched K's blobs for the untouched original `test_material_vapour_pipeline_render.gd`
and `test_native_camera_effects_render.gd`. These are source/whitespace checks,
not GDScript parsing or runtime results.

Independent source review was required before any engine run. Subsequent validation
must retain the byte-unchanged original vapour pipeline, material presentation,
native camera/effects, liquid 86-assertion case and repeated load-only shutdown
controls. Final application/native/provenance/startup/Mature and other applicable
gates remain separate and must bind the eventual exact source. There is no
registry/tolerance/fixture change or inherited final-source pass. Sparse source
preparation does not supply complete-tree documentation/repository checks;
canonical rendering documentation/index routes must be reconciled if selected.

## Subsequent local qualification — 7 December 2026

The tested code is recoverable at local commit
`cae065c59ee864e45bd051ba9c745e6aa5f64043`, tree
`a1a58886265cafa4601bd13942b73dfd65abb80a`, descended from K
`f48f890ed729fc280094c6e318bb9cda239e2142`. The first source checkpoint above
remains a source-only record. Two later annotation corrections preserve their
actual failed trials: runtime 001 rejected three inferred WeakRef declarations
in the new test; runtime 002 rejected the helper's inferred `accepted` type.
Import passed in both, and their full cases were unreached. Commit `bf57bd812`
adds explicit test WeakRef types; `cae065c59` adds only an explicit bool type to
the unchanged helper predicate. Neither changes the production logic or guard.

The runtime 003 invocation reused unchanged `Case`/`run_case`, execution policy,
process supervision and cleanup, with the existing seven-variable fresh-profile
adapter. It ran from new owned project/profile/temporary directories. The
official Godot ZIP was copied and authenticated by size, SHA-256, SHA-512 and ZIP
CRC before any extraction/version call. Raw Git blobs, original supervisor
bytes, staged inputs, engine binaries, native/Rapier runtime and invocation
inputs were authenticated before and after; all checks passed. The command was
`python -B run_cases.py --execute`; each full case retained its original
1,200-second watchdog. Separate 60-second `--check-only` diagnostics supplied
parsing evidence only. Graphical cases explicitly selected `opengl3_angle`,
Compatibility and Dummy audio, and their logs identified TITAN RTX / D3D11.
No original fixture, oracle, dependency pin or watchdog changed.

| Local control | Actual result and scope |
|---|---|
| New certificate | 62 assertions, zero failures; natural exit 0, headless protocol evidence. |
| New rendered zero-source control | 59 assertions, zero failures; natural exit 0 on physical TITAN/ANGLE. |
| Unchanged vapour pipeline | 26 assertions, zero failures; natural exit 0 on physical TITAN/ANGLE. |
| Unchanged camera/effects under supplemental explicit ANGLE | Natural exit 1; 66 checks and five glow-translation failures, maximum error 0.435294 against the unchanged 2/255 limit. Its vapour error is zero. |
| Unchanged material presentation, independent runtime 005 | Natural exit 0 in 66.000 seconds under its original 1,200-second limit; physical TITAN/ANGLE, all custody checks passed. |
| Unchanged liquid desktop host, runtime 006 | 20/20 natural exits 0 with all 86 assertions; no post-footer abnormal exit. |
| Committed liquid load/release regression, runtime 006 | 20/20 natural exits 0 with all 11 assertions; no simulation instance is substituted for the load-only population. |

The finite headless repetitions used each original discovered case's exact
3,940-second policy guard, flags and monitor name. Parent policy scale 1 and the
two original case contracts were checked before engine preparation. Each raw
supervisor outcome was retained before footer processing; a footer could not
override failure or an unnatural exit. An actual original timeout would stop
later launches with explicit unreached rows. All 40 ran here, with zero failures,
zero unreached repetitions and all custody/invocation/observer checks passing.
This is finite regression evidence, not an intermittent-failure probability
guarantee or a whole-application result.

The camera fixture normally belongs to the original Linux software-OpenGL
population; this local run added ANGLE. An independently staged, unchanged K
control in runtime 004 reproduced all five failure strings and the complete
pixel-error records exactly, including zero vapour error. Both runs remain
failed. This establishes that the observed ANGLE negative predates the new
component; it neither identifies the renderer cause nor waives the original
Linux gate. Source review also shows its manually created textures and absent
SharedWorkbench keep this new certificate in conservative fallback.

External, retained local evidence is scoped explicitly:

- The failed runtime 001 and 002 core manifests are respectively
  `7bc2bb354ff9ca9a9e23cf269f5faa90b671bd89ddb9f7dfb4fc76c7fdcf0655`
  (21 files / 4,756,477 bytes) and
  `28ec5d8a54628514766ca9b6ec01135095304eb791dd152928985759f4488a6b`
  (14 files / 4,139,838 bytes). Their setup/source revisions, parser logs and
  actual failed outcomes remain retained with reopened membership/hash checks;
  their original full case populations were unreached.
- Runtime 003 core manifest
  `133b88e101508d344db688a4cbddf10066652884d050b1a1b06bfba6f32fa455`
  covers 113 files / 8,526,045 bytes, including owned logs, profiles/caches,
  invocation and preparation records.
- Runtime 004 camera core manifest
  `dc3ba56582fd35b72c1a0506b32f38c972ec7c6c687336fae20653053aefd57e`
  covers 55 files / 6,387,613 bytes. Both core manifests were reopened and every
  member/hash checked; staged project/runtime/engine/ZIP materializations remain
  outside those core seals and are bound through preparation and afterchecks.
- Runtime 005 material-presentation core manifest
  `4512d57520fd0c467105196c0dc9aa8865400bef694255d2fe503403042e4f59`
  covers 46 files / 6,265,083 bytes with the same explicit scope and reopened
  membership/all-hash verification.
- Runtime 006 shutdown core manifest
  `2cbc5320b419a3c1876a6144b4c7239b4916fe9702ef708b934729bad777fb7d`
  covers 139 files / 4,617,191 bytes, reopened with complete core membership and
  hash verification. Its independent reduction is
  `6b7cc63dc6b0c634d1e04a76e69e1c016313593644e00697af5bf20238d75062`.
- The exact camera baseline comparison is
  `9a6a75d1cc0238c80414b9d3e0f5e59889b66624ab965cf6a7bce5d0474a2cad`;
  independent source/context review is `191672b2779c6676d53c52a899967d56ca41c6026689dc89f7c7add481616a34`,
  and its separately retained runtime addendum is
  `988b481a8863acfec0548a4f522c7d87641a9106e915d0e470c795da59ac7659`.

The runtime identity is Godot 4.7 / `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`,
GUI SHA-256 `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8`,
console `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`,
native `659b414a156a330d450c6f32235cb8c8e45afc90fd31ea37c4ff600c1e958b66`,
and Rapier `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.

An independent source trace of the unchanged original Mature setup found a
route to eligibility after its actual recipe-generation install: full RG8
publication, owned pair/binding update and real generation reset precede the
next shader update. Runtime 007 then exercised that partial ordinary route on
physical TITAN/ANGLE. A separately hashed external subclass reused the original
launcher, native readiness, `install_fixture()` with the unchanged 195-row
2048×1024 recipe, and ordinary shutdown. It performed no Play, Step, proof
query/reset, classification, publication or rebinding of its own. It read
already computed state after exactly three `frame_post_draw` signals.

The diagnostic passed 43 checks and exited naturally. All three rows bound
expected, uploaded, snapshot and native generations to 3, retained healthy
paused full-mode RG8/two-channel state, and advanced both process and rendered
frame counters (102, 103, 104). The actual certificate and palette cache were
already accepted; current image/texture bindings and mutation epochs matched,
history remained impossible, strength remained zero, latest target stayed -1,
and both targets remained disabled. All original source, staged/overlay,
runtime, engine, supervisor, invocation and profile checks passed.

This is an actual ordinary-installation eligibility witness, not completion of
the Mature population. The external observer
`6dfaf12f1cd82d86656d9236600e99ef61d0eb218e0fe989d2ec98e27be7817d`
was the sole explicitly classified addition to the 2,294 authenticated staged
Git source entries. It emitted only its own diagnostic result, with
`original_mature_qualified=false`. Core manifest v2
`a7d9c344380b7ea1f3aa71500d5215c6723f3311bb517e3211fe652a293e95af`
covers 61 files / 7,080,933 bytes with reopened membership/all-hash verification;
the first core record remains retained. Independent raw-predicate reduction
`fc171132e12539de0d73e632e1e7a71a4fb2747453b6c9c7504dd9bc9e7532a9`
does not transfer a growth, recovery, timing or admission result.

Hosted startup/Mature completion, final application/runtime publication and all
other original gates remain pending. These local component outcomes establish
no performance benefit, promotion or whole-application admission.

## Complete-tree checkpoint checks

The reviewed component was fast-forwarded locally onto the owned integration
checkout, then the reviewed canonical documentation was applied. At code
`cae065c59` plus that documentation delta, `check_docs.py`,
`check_m11_consistency.py`, `check_repository.py`, `check_ci_provider_policy.py`
and the original retrieval evaluator all exited 0. Repository identity is not
execution or fresh application/provenance qualification; M11 checked the
retained historical revisions without rewriting their hashes.

The lexical evaluation retained 33 questions: 20 canonical hits at rank 1,
31 in the top five, MRR 0.7449. A raw-Git K corpus comparison using the unchanged
evaluator and fixed questions reproduced every canonical rank exactly. Q15
remains rank 3, with its immutable lifetime, validation/ACK and rejected-patch
facts supported by the returned source contexts. Q19 and Q32 remain misses in
both sources. These retained retrieval gaps are not a perfect-answer claim.
The first evaluator JSON was accidentally replaced by its command receipt;
stdout and full contexts were retained, and a disclosed evaluator-only rerun
preserved the complete report at a distinct path. No corpus, question, ranking
threshold or original gate was weakened. Final diff/structural checks follow
this audit append; all joined/final execution gates remain separate.
