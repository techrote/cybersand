---
title: PressureFlow production downstream reconciliation register
status: Current
document-kind: audit
scope: Prepublication source-overlap handover for authorised PR 920; no downstream admission authority
canonical-for: []
last-reviewed: 2026-12-04
related-documents: [../architecture/pressure-optimization.md, ../operations/github-development-and-release.md]
---

# PressureFlow production downstream reconciliation register

This is a read-only source snapshot for PRESSUREFLOW-PRODUCTION-RECONCILIATION-MERGEDOWN-001, authenticated on 4 December 2026. PR #920 is owner-authorised for admission after source-matched publication and all applicable gates. At this checkpoint it is a candidate, not accepted main. The actual publication, final qualifying head and merge receipt belong to [PR #920](https://github.com/techrote/cybersand/pull/920); late results must not rewrite frozen build inputs.

Accepted main at inspection is `7b991938a2b66e3d82e062873eac654eada02282`, tree `0b031d490a90845bc3b0fa5c71f26d0eb70d3ec3`. Claude's selected source is `7c961abb5f1d6fc29d73e3267c596a4baf72cd04`; handed-over head `568159cffe399e75d92832d42d15ff65a6bbbcfe` preserves its native implementation. The later comment/help cleanup is authenticated at `fac5e44a38f7f2dcef4794e362ba37478fd80e0b` (tree `81b8a777a133715e6e87c4f5e0c0c6ebd5bb69df`) and changes no simulation law. This is byte-identical to the reviewed local precursor; the admission audit records the authenticated delivery mapping.

## Required inheritance

After #920 actually merges, subsequent cumulative missions should inherit its accepted mainline history and verified native runtime provenance. Do not reconstruct the selected implementation from isolated optimisation commits. Reauthenticate every head below at adoption time; they are moving programmes.

Keep five distinct domains: exact ordinary PressureFlow O1/O1b/O2/P2a; opt-in approximate Fast PF gas; opt-in B2 bulk Water; existing other liquid modes; and separate experimental Salva work. The owner-specific `--workbench` launch selects PressureFlow cached_dormant, B2, ballistic pour 8, inertia and Ballistic Water capacity 32,768. Other production entry points retain their defaults. The terrain-rectangle presentation bound is independently 32,768.

## Source snapshots and overlap

The table lists **incremental PR changed-path overlap**, not a proof of cumulative or semantic independence. Several PRs target another development branch; their recorded bases are therefore included. Paths shared only through an inherited parent still require reconciliation.

| Programme | Head at inspection | PR base at inspection | Shared paths with #920 |
|---|---|---|---|
| [#878](https://github.com/techrote/cybersand/pull/878) | `ac0c0da661f56ed017243e214742b74e287bd3d5` | `7b991938a2b66e3d82e062873eac654eada02282` | `Makefile`, `build_windows_msvc.bat`, `godot/native_extension/cyber_native_cell_world.cpp`, `godot/native_extension/cyber_prepared_liquid_world.hpp`, `godot/scripts/main.gd`, `godot/scripts/microscenario_host.gd`, `godot/scripts/shared_workbench.gd`, `native/include/cybersand/world.hpp`, `native/src/world.cpp`, `native/src/world_pressure.inc`, `native/src/world_quantity.inc`, `native/src/world_wave.inc`, `native/tests/test_world.cpp` |
| [#887](https://github.com/techrote/cybersand/pull/887) | `382be4d1f4459edb1d66ae48d7010be0e64c6ec6` | `58186571629d0eba0cd9616b14b04b60921c77a5` | `native/include/cybersand/world.hpp`, `native/src/world.cpp` |
| [#886](https://github.com/techrote/cybersand/pull/886) | `d52688eb2e49079019db66ac81abf7cedc80ed3e` | `44a31859e10d270505d17a78d099d6088328581c` | `Makefile`, `godot/native_extension/cyber_native_cell_world.cpp`, `godot/native_extension/cyber_prepared_liquid_world.hpp`, `native/include/cybersand/world.hpp`, `native/src/world.cpp`, `native/src/world_quantity.inc` |
| [#905](https://github.com/techrote/cybersand/pull/905) | `2268eb67ec2f0fff4c37d43e351a9c1c841c7e03` | `c35778c484d75c5224dd771217566db80700b88b` | None in incremental slice |
| [#917](https://github.com/techrote/cybersand/pull/917) | `bda44584009cabfb73322e5a21c763777b20d571` | `c6543a0c5f8f6eec92b6849c538b17449b23e058` | `godot/native_extension/cyber_native_cell_world.cpp`, `godot/native_extension/cyber_prepared_liquid_world.hpp` |
| [#916](https://github.com/techrote/cybersand/pull/916) | `73f4f44ea282f8e3a26b1757e5156f83d0ce0be2` | `b66022c6f51728bb08161d38f19b1850df67b26a` | None in incremental slice |
| [#912](https://github.com/techrote/cybersand/pull/912) | `2c3fefa21f1aa89136345b124afae6afa4ca45e3` | `108709eae594acf4dc91823b9cda23cdef262744` | `godot/scripts/shared_workbench.gd`, `native/include/cybersand/world.hpp`, `native/src/world.cpp`, `native/src/world_pressure.inc`, `native/src/world_quantity.inc`, `native/src/world_wave.inc` |
| [#900](https://github.com/techrote/cybersand/pull/900) | `2cbb44fbd18296e9693244963f42d0556655d760` | `ff7198a0ce2fde7735164baea28e4dbf5fdb3b86` | `native/include/cybersand/world.hpp`, `native/src/world.cpp` |
| [#816](https://github.com/techrote/cybersand/pull/816) | `e8fc96ad5ad2a585f0994c245be7c3b2c46e9da6` | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` | `Makefile`, `godot/native_extension/cyber_native_cell_world.cpp`, `godot/native_extension/cyber_prepared_liquid_world.hpp`, `godot/native_extension/workbench_retained_setup.hpp`, `godot/scripts/main.gd`, `godot/scripts/microscenario_host.gd`, `godot/scripts/shared_workbench.gd`, `native/include/cybersand/world.hpp`, `native/src/world_pressure.inc`, `native/src/world_wave.inc` |
| [#860](https://github.com/techrote/cybersand/pull/860) | `737ac2629abcef9ede532cee4adff15fa3a1b5e5` | `7b991938a2b66e3d82e062873eac654eada02282` | `Makefile`, `godot/native_extension/cyber_native_cell_world.cpp`, `godot/native_extension/cyber_prepared_liquid_world.hpp`, `godot/scripts/shared_workbench.gd`, `native/include/cybersand/world.hpp`, `native/src/world_pressure.inc` |
| [#861](https://github.com/techrote/cybersand/pull/861) | `e78ee70b03696f8a9e49b1afb11f7ac25b20463a` | `7b991938a2b66e3d82e062873eac654eada02282` | `godot/native_extension/cyber_native_cell_world.cpp`, `godot/native_extension/cyber_prepared_liquid_world.hpp`, `godot/native_extension/workbench_retained_setup.hpp`, `godot/scripts/main.gd`, `godot/scripts/shared_workbench.gd` |

## Adoption obligations by programme

- **#878:** Reconcile World lookup/ownership, quantity and PressureFlow changes with the selected exact O1/O1b/O2/P2a implementation. Preserve B2 as an opt-in alternate law. Rebuild the cumulative native extension and repeat ordinary-material, exact-hash, worker, restore and owner-canvas controls.
- **#887:** Retain append-only material identities and eight-byte Cell storage. Reconcile World entry points, invalidation and ordinary fast paths before rebuilding. The material branch's own botanical/ordinary-tail acceptance remains independently binding; PF admission does not waive it.
- **#886:** Preserve one native World authority, deferred mechanical commands and completed-step observations. Reconcile quantity and prepared-World boundaries; test moving masks, pressure-cache invalidation, conservative Water exchange and source-matched extension builds.
- **#905:** Its incremental PR slice has no shared path; its stacked parent still contains cumulative native inputs. Adopt accepted #920 ancestry into the cumulative source, then regenerate exact build inventories, transitions, runtimes and final qualification rather than reusing a predecessor binary.
- **#917:** The incremental slice shares native adapter and prepared-World construction. Keep fragment handoffs, debris ownership and quantity accounting consistent with visible/overfill/in-flight B2 Water. Preserve the separate 32,768 terrain-rectangle limit.
- **#916:** The incremental slice is CCD replay apparatus. Its selected mechanical parent still needs the #920 refresh. Preserve actual backend/consumer identities and independently complete CCD gates; PressureFlow admission supplies no CCD acceptance.
- **#912:** Reconcile the shared native World, PressureFlow, quantity and Wave implementations, plus the Workbench launch exception. Rebuild WebAssembly from the combined source; desktop publication does not qualify browser binaries, workers, memory or restore parity.
- **#900:** Thermal preflight currently supports bounded serial chambers and FreeMass transfers; PressureFlow, Wave and ballistic energy ownership are explicitly outside its qualified domain. Do not enable it for B2 until gross transfers, parcels and overfill carry an independently qualified energy contract.
- **#816:** Refresh native adapter/World, retained-setup and host controls. Requalify buoyancy, Water-relative drag, masks, interior Water and conservative exchange under each explicitly selected liquid law.
- **#860:** Refresh prepared/retained native construction, World and PressureFlow boundaries. Preserve actual mechanical consumer authority and repeat wet-terrain, cargo/excavation, mask and Water interaction witnesses on the combined source.
- **#861:** Refresh native construction, retained setup and host controls. Repeat water-contact, cargo and breakup interactions on the selected mechanical source; no thermal, fluid or vehicle defaults are promoted by #920.

## Backlog and ordinary Workbench coordination

- **[#911](https://github.com/techrote/cybersand/pull/911)**, head `9357417d6bc4076affc1a52ce6e17c7cfca26dfd`: No incremental path overlap at inspection.
- **[#877](https://github.com/techrote/cybersand/pull/877)**, head `ef21476c230d19fe900cec103e13ecbc981e5f1a`: No incremental path overlap at inspection.
- **[#880](https://github.com/techrote/cybersand/pull/880)**, head `f83ee60e89a096f49bc4670e3809772be2e04e92`: `godot/scripts/main.gd` and `godot/scripts/shared_workbench.gd` overlap.
- **[#913](https://github.com/techrote/cybersand/pull/913)**, head `c6b83434364faa40a1b27ab4f8f3927ee0492c48`: `godot/scripts/main.gd` and `godot/scripts/shared_workbench.gd` overlap.
- **[#914](https://github.com/techrote/cybersand/pull/914)**, head `979c18c9f14cfa49d890c793d241cdc53f1e43f6`: No incremental path overlap at inspection.

The #911 programme and its candidates remain separately owned. #880/#913 must preserve both their ordinary Workbench improvements and the explicit owner launch configuration during later reconciliation. A coordination checkpoint was posted on #920; their branches were not changed. An empty path intersection does not establish independence of workflow, build or publication contracts.

## Protected records, runtime and inherited failures

Preserve all existing reviewed transitions. Every changed protected source must bind its exact implementation commit and LF-normalised hashes before publication. Source-sensitive audit and publisher inputs must be frozen before the branch lease is armed. Any subsequent BUILD_EXACT change requires reassessing publication; provenance cannot be edited to relabel stale bytes.

Combined native inputs normally require a new native runtime build and matching manifests. A script-only or apparatus-only refresh may reuse bytes only when the actual repository input checker confirms equivalence. Do not rebuild Rapier solely because PressureFlow changed. WebAssembly has separate build and browser qualification.

Preserve each donor's failed, incomplete and unsupported populations. #920's original Windows link omission and missing protected transitions are admission corrections, not waivers. The local Q01/Q04/Q28/Q29/Q30 missing-source diagnostics reproduce on exact main without the companion workspace and are resolved by the existing hosted companion pin; no retrieval question or predicate is weakened. Material, mechanical, ObjectShard, Web, thermal and vehicle predecessor passes do not qualify a new cumulative source.

This register authorises no downstream merge, Ready promotion, new default or physical-owner acceptance. Final #920 qualification and admission status must be read from its exact merge receipt.
