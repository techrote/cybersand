---
title: Experimental Salva in ordinary Workbench
status: Current
document-kind: reference
scope: Opt-in Workbench particle ownership, shared mechanics and integration boundaries
canonical-for: [workbench-salva-integration]
last-reviewed: 2026-12-04
related-documents: [workbench-hybrid-water.md, workbench-salva-mechanics.md, ../operations/workbench-salva-evaluation.md]
---

# Experimental Salva in ordinary Workbench

SALVA-WORKBENCH-INTEGRATION-001 is an implementation candidate, Draft/HOLD.
It starts from mechanical consumer source `d52688eb2e49079019db66ac81abf7cedc80ed3e`
(PR #886), whose accepted-main ancestor is `7b991938a2b66e3d82e062873eac654eada02282`.
Genesis source `4385f1e16f613d5e1930ac7b32f3848f93ff27f5` (PR #888) is a
technical donor; its standalone application does not qualify this integration.

## Authority and application

Native C++ remains the sole cellular World owner. Selecting Salva changes the
Water authoring destination to a bounded particle population. Existing native
Water retains its native law. External particle authoring is not native-to-fluid
conversion. The option is in ordinary Workbench's Water Lab, alongside native
solver controls. Brush, line, rectangle and eraser routing use the existing
editor. Particle positions use native-cell coordinates and the existing camera.

Main owns physical callbacks. A particle session attaches to the same adopted
World2D as Workbench bodies and reuses the owner's native hard-surface collider
inventory. Actor-free Workbench acquires an empty owned mechanical cohort only
when selected. No independent timer or automatic second stepping route exists.
Committed terrain revisions fence advancement. An empty particle population
does not allocate a Fluid2D node. Rendering uses one batched presentation.

## Representation and replacement

The selected addon fixes particle radius when constructing its physical World.
The experimental owner scopes radius 4 to its World construction and restores
the global setting immediately. Existing actor owners are rebuilt through the
ordinary retained-native preparation route. Ordinary application defaults are
unchanged. The selected Godot 4.7/addon 0.35.2/Rapier 0.35.1 backend is retained.

Native-preserving actor changes capture particle positions and velocities at a
completed boundary into explicit sidecar custody, then restore them in the new
mechanical owner. Pending particle erasure refuses that operation until an
actual completed step acknowledges retirement. Backend solver caches are not
part of this semantic handoff. Explicit World reset discards externally authored particle liquid. Native-owned hybrid quantity or unresolved transfers refuse replacement until conservatively returned.
Save refuses while particle or handoff ownership remains; accepted save schemas
are unchanged. Coexistence alone is never described as Hybrid Flow. The separately labelled experimental Hybrid Waterworks performs actual conservative exchange through the [native transfer contract](workbench-hybrid-water.md).

## Supported mechanical profile

Particle Water uses radius 4 native-coordinate units, reference density 1000,
actual XSPH viscosity 0.1, and four bounded mechanical solver segments per
existing interval. Each interval still advances exactly 1/60 second. The
selected Salva dependency does not internally subdivide that timestep.
The [mechanics qualification record](workbench-salva-mechanics.md) retains
inviscid and eight-segment controls, force delivery, real dam release and
passive waterwheel measurements. Solver mass is not calibrated SI mass.

The portable evaluator requests one global Rayon worker when no explicit
worker environment is provided. The selected dedicated Rapier pool and native
worker pool retain their existing independent configuration. This is an
experimental evaluator profile; project defaults and accepted runtime
provenance remain unchanged. Exact application and compiled native identities
are recorded separately in the sealed candidate inventory.

## User controls and retained evidence

Use the [Workbench owner guide](../operations/workbench-salva-evaluation.md).
The [hybrid register](../qualification/salva-workbench/hybrid/README.md) retains
successful and adverse original receipts. All active populations share the
actual Workbench space. Native Water preserves its selected native authority;
transfer currently admits only mass8 FreeMass and refuses other native laws.
The persistent Cell representation and existing save schemas are unchanged.

## Qualification status

Implementation and cumulative qualification are in progress. The unchanged
mechanical foundation passed its ordinary owned Workbench 30-check test locally
using the exact pinned Godot 4.7 engine before integration. That baseline is not
an integration pass. Linux graphical, Windows, extracted portable delivery,
physical liquid behavior and owner-action evidence require their own receipts.
No physical owner acceptance, Ready promotion, mainline merge or default
selection is claimed.
