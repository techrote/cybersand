---
title: WEB-RENAISSANCE-001 delivery handover
status: Current
document-kind: guide
scope: Web convergence mission source, implementation, qualification and continuation
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [docs/operations/web-threading.md, docs/operations/local-build-and-validation.md]
---

# WEB-RENAISSANCE-001

**Draft/HOLD. Owner browser evaluation and explicit acceptance are required before merge.**

This is the working delivery checkpoint for the Web restoration mission. The
final delivery section will be completed after integrated browser qualification;
an implementation or export alone is not a browser pass.

## Accepted baseline and admission

The mission starts from accepted `main` at
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`, tree
`9a4b712956c51bed0d918cc4e8acac57206ab904`, verified against the live GitHub
branch on 30 November 2026. The sole integration branch is
`integration/web-renaissance-001`.

Accepted main already includes PUBPRES #767, RAMCACHE #745, Strata #785,
Art/Architecture #780, Goblin #781 and Ambient #779. ObjectShard M4 #797,
Workbench Ergonomics #796 and Art Workflow 003 #798 are still open Draft/HOLD
at mission start and are not imported. Their later acceptance is a separate
admission decision; source presence is not inferred from a plan.

The recovery evidence is the actual October source
`dd00e49ac5b766cec970f8a23c3cc26830de4223` and the
[source-bound Web record](docs/audits/2026-10-25-lcb003-web-common-water.md).
The old `web-demo-m11` branch is not the baseline.

## Implementation decisions

- Use the current shared launcher and Workbench. Keep the historical Web
  controller available as an explicitly separate reference apparatus.
- Reuse `CyberSimulationWorker`'s complete command, replacement, painting,
  native tick and immutable-publication path. On Web, Main grants one
  synchronous owner turn per physics callback. Holds return to the browser;
  no Godot pacing Thread or busy wait is created. Native threaded builds
  still parallelize eligible cellular work inside that turn.
- Retain the ordinary desktop pacing Thread and all native authority,
  ownership, quarantine, publication and actor/terrain fences.
- The browser starts a 512 × 512 Workbench. Larger existing sizes remain
  explicit choices. This bounds startup on software-rendered and low-memory
  browsers without modifying the desktop default.
- Model-service credentials, subprocess compilation and external executables
  require explicit browser capability handling. No private desktop credential
  may enter the browser export.

## Qualification in progress

The pinned environment is Godot 4.7, Emscripten 4.0.20, SCons 4.10.1,
godot-cpp `101ae38034304346a46ea9ea84ae156d3e860496`, and Rapier2D 0.35.2.
Compiler, export, native semantic checks, actual browser execution and owner
Windows/Firefox evaluation are separate evidence classes.

The initial local native synchronous-owner regression passed 64 checks,
including exact physical-state comparison with an independently stepped native
control, paused edits, one tick per callback and stopped-owner refusal.
The unchanged desktop interest-ownership regression passed 57 assertions.
These are preliminary modified-source Linux observations, not final-source
release qualification or owner acceptance.

## Continuation checkpoint

The principal owns integration and final qualification. The three specialist
lanes own native/build convergence, shared application convergence, and browser
platform/CI/delivery respectively. Keep one branch; no feature donor is admitted
solely to make a parity table look complete.

Before final delivery, bind the exact committed application and native inputs
to both exports, run ordinary Firefox and Chromium interaction, retain visual
and performance evidence, package the complete exports with an isolated local
preview server, and replace this working section with concrete artifacts,
feature dispositions and independently executable remaining tasks.
