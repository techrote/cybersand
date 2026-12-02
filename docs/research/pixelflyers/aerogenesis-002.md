---
title: PixelFlyers Aerogenesis II integration
status: Current
document-kind: report
scope: Source-bound integration choices, intake evidence and qualification of atmospheric cellular flight; Draft/HOLD
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [../../systems/pixelflyers.md, ../../systems/pixelflyers-flight.md, ../../operations/pixelflyers-programme.md, ../../operations/pixelflyers-evaluation.md, aerogenesis-preflight-001.md]
---

# PixelFlyers Aerogenesis II

Issue [#842](https://github.com/techrote/cybersand/issues/842) integrates the
ordinary PixelFlyers application, spatial atmosphere and native structural
support. The candidate remains Draft/HOLD pending physical owner Windows
acceptance. No backend upgrade, mainline merge or Ready promotion is authorized.

## Intake on 2 December 2026

| Source | Frozen identity | Adoption |
|---|---|---|
| Accepted main | `7b991938a2b66e3d82e062873eac654eada02282` | Gardening, build maintenance and rerun artifact custody merged without conflicts |
| #820 Aerogenesis | `807b1756fbacfca257a6ee7120e61f70b06b3bf7` | Preserved ancestor; qualified application source `1e7a15181c68348c081015ee47a1e123494d92b3` |
| #844 preflight | `32ed89dbc178ee402b84eaa68f14ca0d87d9d7f0` | Integration starting head; implementation `9c200488980481aa3cd864c8a7e26815ed1527f9` |
| #828 atmosphere | `0de20eb8f9fe10a4347bb39a6935f4e1b6f2db78` | Selective bounded field, transport and presentation adoption |
| #833 airframe | `91bf50c5aacf6b1bb03afe262fd7c210b0fee6b4` | Selective topology and custody value contracts; executable checkpoint `0bc0b6e9d70fe225113280188385c3a494a1f6b8` |

The actual [preflight run 46763512029](https://github.com/techrote/cybersand/actions/runs/46763512029)
was inspected at intake. Linux qualification (`143058000115`), the Windows source
build (`143058000768`) and the extracted Windows evaluator (`143060725920`) each
completed successfully. Runtime publication (`143066754535`) was skipped by its
branch guard. Those results qualify that preflight source only, not this union.

## Integration choices

The existing native AircraftStructure remains the sole aircraft-cell authority.
The airframe donor's bounded support/linkage connectivity is adapted into its
revision cache; a parallel material store is not introduced. The existing
ordinary Workbench retains world transfers, physical adoption and presentation.

The ordinary physical session owns advancement of one shared weather object.
Every aircraft samples that environment, including local aerodynamic application
points. There is no render-driven or per-aircraft weather clock. Native thermal
laws remain separate from atmospheric humidity and heat proxies.

The original three force models, ten aircraft, exact local colliders and native
cargo mechanisms remain the foundation. Uniform explicit surface samples must
reproduce the earlier force/torque result. Point rotation and COM handling were
already implemented and are retained.

## Lifecycle correction

Experiment continuation is bound to an admitted scripted structural replacement
request and the same aircraft instance/model. An arbitrary epoch change stops
the script. Manual world, aircraft and pilot replacement revoke the script and
held-input lease. Refused Prepare requests do not leave staged metadata.
Retained rigid motion seeds the acceleration derivative after restoration.

## Qualification boundary

The local environment supplies pinned Godot 4.7 (`5b4e0cb0f`) and the selected
repaired Rapier 0.35.2 dependency. Local native compilation uses the available
compiler with explicit toolchain-drift labeling; release evidence must come from
the original pinned hosted Linux and Windows build paths. The dedicated Draft
workflow now also admits this integration branch, while runtime publication
remains guarded to the original Aerogenesis branch.

Implementation and qualification are in progress. Donor passes and authored
fixtures do not establish combined success. Exact candidate evidence, extracted
Windows archive identity, comparative performance, inspected captures and
remaining limitations will be recorded before delivery.
