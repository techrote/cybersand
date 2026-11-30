---
title: Rapier Renaissance upstream source atlas
status: Current
document-kind: research
scope: Draft/HOLD foundational research; no production selection
canonical-for:
  - rapier-renaissance-001-upstream-source-atlas
last-reviewed: 2026-11-30
related-documents:
  - static-compound-lifecycle.md
  - ../../../operations/rapier-2d-migration-runbook.md
---

# Upstream source atlas

**Draft/HOLD.** This dossier separates upstream implementation, enabled build
features, addon public APIs, and actual CyberSand consumers. Source availability
does not establish runtime qualification or expose every capability through Godot.

The asserted dependency interval is correct: addon 0.35.2 resolves Rapier 0.35.1,
Parry 0.30.2 and Salva 0.10.0; addon 0.36.1 resolves Rapier 0.36.1, Parry 0.31.1 and
Salva 0.11.0. There are exactly **33 addon commits** between those tags. Both
lockfiles resolve gdext 0.5.5, Rayon 1.12.0 and rayon-core 1.13.0. The manifest's
`godot = "0.5.4"` is a compatible requirement, not the resolved version. The
[source snapshot](../../../audits/2026-11-30-rapier-renaissance-001/upstream/source-snapshot.json)
and [complete commit inventory](../../../audits/2026-11-30-rapier-renaissance-001/upstream/addon-33-commits.json)
retain exact source, tree, lockfile and crate-checksum evidence.

CyberSand's accepted baseline binary includes its separately qualified cooperative
BVH join patch. Neither upstream tag contains that CyberSand patch. Preserve the
difference between upstream source and the accepted binary in every comparison.

## Exposure vocabulary

| Label | Meaning |
|---|---|
| Core | Implemented in pinned Rapier, Parry or Salva source. |
| Build | Included by the selected dependencies and features; not necessarily callable. |
| Addon public | Exposed through a Godot-facing server, class or extra method. |
| CyberSand used | Invoked by a source-inspected gameplay consumer; diagnostic probes are separate. |
| Modest extension | A bounded wrapper or batching addition appears sufficient, subject to validation. |
| Substantial work | New ownership, topology, persistence, coupling, scheduling or presentation contracts. |

The main inventory contains 163 **lexical** callsites across 17 scripts, including
characterisation, worker benchmarks and availability probes. It is not a runtime
frequency profile or 163 executed gameplay calls. See the
[API inventory](../../../audits/2026-11-30-rapier-renaissance-001/physics-api-main.json).

## Immutable inspected versions

| Component | Reference | Commit |
|---|---|---|
| addon | v0.35.2 | [172c66f5a88b](https://github.com/appsinacup/godot-rapier-physics/tree/172c66f5a88bf1164c2b8cf2d775ed889edefd75) |
| addon | v0.36.1 | [7bd25b62de20](https://github.com/appsinacup/godot-rapier-physics/tree/7bd25b62de20078419f059e6a157df5ded350902) |
| rapier | v0.35.1 | [3e12c2679cb1](https://github.com/dimforge/rapier/tree/3e12c2679cb1940a876bde93af9cec0cf2f57944) |
| rapier | v0.36.1 | [3406750a3828](https://github.com/dimforge/rapier/tree/3406750a38286a0d3c7d0f4be2f9d53153e81d90) |
| parry | v0.30.2 | [1be4b1a7cd0a](https://github.com/dimforge/parry/tree/1be4b1a7cd0a090bd7efb1207b7bc0d453f4132e) |
| parry | v0.31.1 | [3383f51cbbe9](https://github.com/dimforge/parry/tree/3383f51cbbe9af70565427e7a66c605e1557c1fc) |
| salva | v0.10.0 | [51c153e05974](https://github.com/dimforge/salva/tree/51c153e05974836eea17db445e30f1ff64bb5b32) |
| salva | v0.11.0 | [3a99a932ffee](https://github.com/dimforge/salva/tree/3a99a932ffee3db15de8f0b8d326fe295721fcaf) |
| gdext | v0.5.5 | [e7b3a4a7dc96](https://github.com/godot-rust/gdext/tree/e7b3a4a7dc9678a5502dc8432c258c702ff89429) |
| rayon | v1.12.0 | [c9ced185ae35](https://github.com/rayon-rs/rayon/tree/c9ced185ae3508246a9eb70c8407a1199bb1b77f) |
| godot | 4.7-stable | [5b4e0cb0fd27](https://github.com/godotengine/godot/tree/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88) |
