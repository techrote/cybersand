---
title: Admission 003 owned zero-source vapour certificate
status: Planned
document-kind: audit
scope: Isolated K-based source candidate; original effects, runtime gates and Draft/HOLD remain
canonical-for: []
last-reviewed: 2026-12-07
related-documents: [README.md, ../../systems/material-appearance-and-rendering.md]
---

# Owned zero-source vapour candidate — 2026-12-07

This isolated source candidate is based on K
`f48f890ed729fc280094c6e318bb9cda239e2142`, tree
`c0bf426660a3f42c82275b1ccc7f4233bdc58888`. It is unselected and has no engine,
pixel, timing or admission result. The local branch is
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

The new proof alone is capped at 4,194,304 pixels and 8,388,608 source bytes.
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

## Required qualification, not yet executed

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
resume remain covered. These controls are unexecuted at this source checkpoint;
their presence is not a pass.

## Source-only correction scope

The resource-lifecycle correction is limited to `godot/scripts/main.gd`, the
new private `godot/scripts/vapour_source_certificate.gd`, these two new test
scripts and this audit. Native authority, shaders and their arithmetic,
dependency/runtime pins, original fixtures, runners, scientific pixel limits,
watchdogs, admission populations and original failure artifacts remain intact.
No engine, compiler or build executes at this checkpoint. The tests have not
been parsed by Godot, executed or visually qualified.

| Documentation/checklist surface | Source-candidate disposition |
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

Independent source review must precede any engine run. Subsequent validation
must retain the byte-unchanged original vapour pipeline, material presentation,
native camera/effects, liquid 86-assertion case and repeated load-only shutdown
controls. Final application/native/provenance/startup/Mature and other applicable
gates remain separate and must bind the eventual exact source. There is no
registry/tolerance/fixture change or inherited final-source pass. Sparse source
preparation does not supply complete-tree documentation/repository checks;
canonical rendering documentation/index routes must be reconciled if selected.
