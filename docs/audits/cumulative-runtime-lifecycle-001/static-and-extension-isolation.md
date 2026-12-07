---
title: Reduced equipment static-state and extension shutdown investigation
document-kind: audit
status: Current
scope: Historical source inspection and preregistered Windows isolation campaign
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [README.md, qualification-and-handover.md]
---

# Static-state and extension shutdown isolation

**Draft/HOLD.** Diagnostic only. No production correction. The original reduced fixture is archived at commit c21987d0b760114c1759b78ccc303a63d556b7f5 (lifetime-script.gd). Application b1d33a18549adf03db7ae3b49a0c4180aa4e5382, tree dd8a5e226c541389075e87e08992013856463a0e. Historical process counts: script 1/16 AV, explicit World-retirement 3/16 AV, direct native World construction 0/16 AV. Both extensions were loaded in the original project. The historical fixture constructs no native World directly and starts no gameplay worker; no implication that project initialization is native-free.

## Static source audit

Followed literal preload and extends paths from simulation_worker.gd, rigid_body_coupling.gd, actor_rig_effects.gd, usable_runtime.gd, and physical_usable_runtime.gd at the exact historical source. Reviewed 79 distinct production scripts. Only one matching mutable static declaration was found: workbench_setup.gd line 554, static var _extra_stamp_materials: Dictionary = {}. It is a cache of boolean validity results obtained using a local CyberDemoBridge. No native object is stored there. No _static_init declaration was found in this literal graph. The fixture does not explicitly call the cache method. Static script methods, preloaded resources, typed class references and inner-class ownership are different mechanisms and remain candidates. Dynamic/class_name-only dependencies outside the traversed literal graph were not exhaustively inventoried. The historical FeatureNavigation autoload has no mutable static declaration.

A diagnostic-only overlay removes the static cache declaration and makes the cache dictionary local to _stamp_material. It changes no production file on this branch; the runner makes a disposable historical project copy. This alters cache lifetime and repeated lookup cost, not the bool validity decision for a fixed material catalogue. Not a proposed product patch.

## Engine and extension source observations

Pinned Godot source: 5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88.
[Main::cleanup](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/main/main.cpp#L5212) invokes extension shutdown callbacks before deleting MainLoop and finishing script languages. It subsequently deinitializes editor/scene extension levels, finalizes physics, then deinitializes server extensions. Shutdown callbacks and level deinitialization are different boundaries.
[Manager implementation](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/extension/gdextension_manager.cpp#L263) loads listed extensions sequentially but iterates its map for initialization, shutdown callbacks and deinitialization. Do not claim reverse list order equals actual callback order.
[GDScript::clear](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/modules/gdscript/gdscript.cpp#L1431) clears function/type references and static storage. GDScriptLanguage::finish at line 2228 clears the cache, walks script_list and calls clear; GDScript destructor line 1511 cancels pending functions and accesses the language singleton mutex.
[Upstream #120976](https://github.com/godotengine/godot/pull/120976) implements multiple ordered passes for static data, pending functions and internal script references. The pinned production engine uses the earlier implementation. Strong diagnostic candidate, not attribution of the observed Windows instruction.
[Rapier addon source](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/lib.rs) registers at Servers and Scene levels and has empty explicit on_stage_deinit. CyberSand native register_types.cpp registers at Scene level and has an empty explicit terminator. Binding-generated cleanup, early shutdown callbacks and engine-owned resources remain unproven; empty application-level terminators do not establish absence of cleanup.

## Registered campaign

One Windows host, independently imported private projects, fresh profile per execution, balanced alternating primary pair and reversed block order for other arms. Never stop on success.

| Arm | Count | Changed condition |
|---|---:|---|
| original | 100 | Historical archived reduced fixture, exact CRLF hash |
| no_static_cache | 100 | Only workbench_setup.gd overlay |
| no_worker_preload | 32 | Only unused explicit Worker preload removed; implicit dependencies may remain |
| empty | 32 | Minimal project, no extensions |
| native | 32 | Minimal project, native extension only |
| rapier | 32 | Minimal project, Rapier extension only |
| both | 32 | Minimal project, native then Rapier requested list |
| both_reverse | 32 | Same minimal project, reversed requested list |
| both_rapier_selected | 32 | Same minimal project, Rapier2D configured physics backend |

Total 424 ordinary processes; up to two separate bounded diagnostic CDB captures if AV reproduces in primary arms. Minimal controls are deliberately different apparatus from the full fixture; no direct pooling. The reverse arm records actual manager inventory order, not actual teardown callback traces. The selected physics backend setting is not an independent server-type witness. Imported extension lists, raw logs, script markers, complete unique indices, raw binary identities and source/config inventories are retained. All nonzero, timeout, missing/contradictory markers, import/inventory failures and detected errors remain non-passes. Partial cohorts are incomplete. A valid post-footer AV is not hidden by a successful footer. The 60 s reduced-fixture watchdog is registered for this new diagnostic, not a change to full production tests. Archived fixture entry-point path and host identity cannot be reconstructed exactly; this is a hosted reproduction attempt, not a literal replay of the owner's machine. The two DLL hashes are independently pinned to historical ledger/LFS pointer, and the official engine GUI and console hashes are pinned. Natural descendant census is not independently established by this runner.

## Verification and next causal step

Eight Python offline controls passed on Linux: successful footer, unsigned/signed AV, false/duplicate/missing footer, diagnostic errors/nonzero exits, timeout, wrong/missing extension inventory, guarded overlay and complete balanced schedule. These do not execute Godot or Windows. The committed runner blob matches the tested local Git blob 9a64ba5a0fec6b3ecd6f049529adeefac4a96297. No fresh runtime result at publication.

If a red historical control reproduces, compare the matched primary arms and distinguish any extension-only failure. If neither reproduces, do not infer resolution; extend controlled Windows runs or restore exact original host. Next engine experiment: source-matched 4.7 symbolized baseline and separately built #120976-compatible backport, same build configuration and application binaries, separate observer cohort, explicit traces at shutdown callback, script-language finish, Scene deinit and Servers deinit, without modifying release policy or publishing an engine. Verify actual applicability of upstream patch before building, no automatic Godot upgrade. Only a matched red control plus causal trace and qualified correction permits production action.

Historical source and upstream links above are review evidence, not an observed source frame.
