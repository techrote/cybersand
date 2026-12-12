# Mission 010C: PixelTanks recovery checkpoint

Status: source integration checkpoint; application qualification is recorded separately after a matching native build. This is a donor for Mission 010A, not a runtime promotion or mainline merge.

## Selected source and evidence

- Cumulative base: `b9c2bce5da53e061b402cc9865c7cfef3d58e0b7`.
- Tank donor: `8928d12b9f106515f797bdd6bb443a140a67756b`, branch `renaissance/pixeltanks-mechanical-002`, [PR #943](https://github.com/techrote/cybersand/pull/943). Native/application implementation parent: `27595024e200898742512ac5514aec152a056b38`; the final head tightens the original restart test and its qualification request.
- Earlier qualified renaissance application: `231d9d1e38cd620bc2ecc6aaec1d323579e826b7`, [campaign 47529996398](https://github.com/techrote/cybersand/actions/runs/47529996398), seven jobs and 51 extracted cases passed. Retained as reference rather than a rollback.
- Historical Genesis application from [PR #860](https://github.com/techrote/cybersand/pull/860): `a75947578d2f3127b1eef6538b440aa7ae5d13aa`, tree `e9fed09123dfc41311de6ec38ca45f69a53b9e84`, seven jobs and 48 source/extracted cases passed. The supplied identity ending `e5d2f5` was not the authenticated commit; the actual commit ends `e5d13aa`.
- [Programme #841](https://github.com/techrote/cybersand/issues/841) is an issue. Its selected production representation is raycast suspension with finite virtual traction. The imported Track Lab and soil experiments support the historical programme; no alternative track architecture is commissioned here.

The selected head preserves stable default soil behaviour and later explicit pressure/bearing options. A newer head alone is not used as acceptance evidence.

### Historical failures remain visible

[Owner observation 7451871682](https://github.com/techrote/cybersand/pull/943#issuecomment-7451871682) makes the unaided extended Cargo Route non-blocking: the Mammoth reached 23.6069% in 30,000 turns with zero hard-hull-contact turns; the original 22% waypoint passed. No terrain simplification, force increase or weakened predicate is included.

Linux [47603515519](https://github.com/techrote/cybersand/actions/runs/47603515519) passed its three jobs. Windows [47603515402](https://github.com/techrote/cybersand/actions/runs/47603515402) remains failed. Its downloaded source artifact 15971330825 was inspected directly: 54 cases passed and one failed, `pressure_support_strict_restart`. The 21-check case had two failures over 10,314 actual coupled turns: after its 360-turn hold the lead advanced only 0.26855 cells rather than reaching x=760; the follower reached x=462.9339 rather than x=540. Reverse passed. Material was conserved (16,256 cells; 14,678 material moves, including 8,065 bearing moves). This was a physical held-load/restart failure, not merely a packaging failure. Extracted Windows qualification was skipped. Separate stale-input retirement attestation also failed; fresh-source retirement cases passed.

Windows artifact SHA-256: `5641b8fca5ec195770355f43d7594c9bac886222d7d5d89967be518890411b11`. No owner hardware acceptance or Ready/merge status is inferred.

## Integration boundary

The recovered source includes the existing tank Workshop, machinery runtime, differentiated vehicles, authored terrain recipes, virtual tracks, cargo and conservative tool transfers, native bounded soil history, amphibian hydro coupling, controls, persistence, and original regressions. The native World and Water transport implementation are unchanged.

Native additions are adapter methods on the existing `CyberNativeCellWorld`: conservative terrain command/snapshot/probe/cargo restore, bounded terramechanics configure/step/save/restore, fleet soil projection, occupancy preview and coupling refresh. The sole World remains the cumulative adapter's existing `world_`. All helpers use existing 009 World APIs.

Cumulative protections retained: generation/serial fences; raw physics properties and local COM; immutable ordinary Workbench geometry; bounded high-water storage; shard/owned-interval mutation refusal; existing native reset custody checks. Tank mass and COM may change only between complete samples through its explicit MechanicalTerrain owner. The tank bridge now uses the cumulative base bridge's detached COM-relative geometry instead of rewriting the retained geometry.

`TerrainLab` borrows the World. Reset/demo/diagnostic and physical-import swaps retire it before swapping World ownership. Mission 010C root also owns the corresponding prepared-liquid swap hook in `cyber_prepared_liquid_world.hpp`. Native build scripts add the original `native/experiments/terramechanics/lab.cpp`; no shipped binary is promoted.

The tank hydro v1 helper needs no new World APIs. Maritime CP13 may supply its compatible v1-preserving superset separately; its optional maritime v2 requirements belong to the coordinated boat/native change.

## Ordinary entry and controls

The cumulative launcher selects feature `pixeltanks` and opens `res://pixeltanks.tscn`; that metadata, or the existing `--pixeltanks-mechanogenesis` argument, enables the mature machinery/virtual-track programme. The direct scene without either retains the historical Genesis entry for its original tests.

The Workshop already exposes vehicle, environment and canvas selectors; Pause/Step; drive and equipment input; precision driving; terrain assistance; original experiment controls; fleet and cargo tools; material painting; save/load; and vehicle-definition authoring. F1 opens Controls, F3 Engineering, F2 returns to the ordinary launcher. Scene exit retires the bridge and vehicle/equipment bodies, frees the private physics viewport, and releases the native World.

Original environment names recovered:

- Suspension Laboratory; Traction Laboratory; Granular Laboratory; Constraint Laboratory.
- Excavation Laboratory; Articulation Laboratory; The Traverse; The Ascent.
- Amphibious Transition Laboratory; Mechanogenesis Tracked Excavation; Mechanogenesis Expedition.
- Quarry Works; Floodplain Engineering; Vertical Frontier; Mechanical Proving Ground; Open Sandbox.
- Mountain Excavation; Floodplain Works; Deep Quarry; Swamp Recovery; Alpine Expedition; Industrial Construction; Long-distance Cargo Route.

The original metric panel separates presentation FPS from native tickrate, Rapier steps, coupled steps, native/physics/material costs and motion. The header's **Water settings** button opens the in-scene Water panel. It retains all twelve cumulative Water profiles and the shared Wave, spill and face-release parameter definitions. Applicable PressureFlow bulk/pour/inertia/gas controls are available alongside actual native readback. Staging does not change the running World. **Apply / rebuild current environment** explicitly recreates the current original tank map and selected vehicle definition; it replaces terrain edits, cargo and added fleet members. The confirmation is fenced by native World identity.

The constructor parity adapter validates the same existing native bounds and dependencies as the cumulative prepared builder, before constructing or retiring a World. It does not edit a live solver or change native Water transport. The original FreeMass profile remains the default. Tank continuation now includes its Water configuration; native Wave's lack of exact continuation remains an explicit refusal, preserving any previous save.

## Checkpoint validation and limits

The integrated GDExtension translation unit passed GCC 14 C++20 syntax validation against the repository's exact pinned godot-cpp source. Existing narrowing warnings remain. Application tests require the matching source-built extension; syntax success is not an application pass.

The Water parity translation unit passed the same native syntax check. The Water panel, runtime and Workshop passed Godot 4.7.2 check-only parsing. The original pure hydromechanics test passed 117 checks with zero failures. These checks do not substitute for the original coupled application corpus or source-pinned official 4.7 qualification.

The original `tools/pixeltanks/qualify.py` and Machinery qualification runner are retained, including their source/runtime/dependency/engine attestations and strong original predicates. Local execution on a different Godot patch build must be reported as diagnostic qualification and must not silently weaken those official gates.

### Executed core application qualification

The first source-built cumulative tank module is root commit `7a4e7fbe1`, SHA-256 `3fe93f69d235d8dc313bf9210d1cd9382a631c0070bf166386aa2de1bd84483c` (8,816,256 bytes). These runs used Godot `4.7.2.stable.official.ed1daf0bf`, GCC 14.2, pinned godot-cpp `101ae38034304346a46ea9ea84ae156d3e860496`, and the retained Linux Rapier SHA-256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`. This is hosted diagnostic evidence, separate from the original pinned-4.7 campaign.

| Original fixture | Executed result | Actual progression / scope |
| --- | --- | --- |
| `equipment_native_terrain.gd` | 53 checks, zero failures | Real Rapier equipment and native cargo transfers with the cellular clock intentionally paused. |
| `test_mechanogenesis_locomotion.gd` | 128 checks, zero failures | 10,326 coupled native/Rapier turns. |
| `test_mechanogenesis.gd` | 26 checks, zero failures | 657 coupled turns; 202 conservative track relocations. Original bounded telemetry reported 639 incomplete metric turns; this is retained, not recast as complete soil measurement. |
| `test_amphibian.gd` | 33 checks, zero failures | 2,583 coupled turns; wet contact begins at 327, supported floating at 417, dry return at 2,549. 1,578 supported floating turns and 1,966 wet-thrust turns. Native Water quantity remains exactly 9,720,600. |
| `test_fleet.gd` | 49 checks, zero failures | 1,201 coupled turns in one native World with multiple physical assemblies. |
| `test_mechanogenesis_frame_restore.gd` | Corrected run: 537 checks, zero failures | 872 coupled turns, real file reconstruction, subsequent process/physics frames and retirement. The initial run had ten loaded-equipment velocity failures. Clearing a reconstructed moving part's stale sleep flag before cumulative bridge reacquisition fixes the cause; original checks are unchanged. |
| `test_mechanogenesis_workshop.gd` | 25 checks, zero failures, graphical | Actual ordinary Workshop, drive/pause/equipment controls, Expedition and Quarry Works, four real frame captures; Xorg/OpenGL llvmpipe software rendering. |
| `test_cumulative_navigation.gd` | Passed | F2 after 12 coupled turns returns to the ordinary launcher; the native World weak reference expires and active Rapier objects are zero. |

The original `test_terrain.gd` initially passed 122 of 123 checks. Its remaining failure identifies a required shared mechanical interface: `World::restore_physical_state(execution, bytes, transient_granular_arrivals=false)` must rebuild optional granular arrival observation on the unexposed tick-zero candidate, before restoring the saved tick. The donor supplies this exact bounded option; 010C root/010B own admission. Enabling observation after restoring a nonzero tick is correctly refused by the existing World. No test predicate is weakened.

The Workshop now exposes the existing **Bearing V4 (next build)** selection, separate from the stable default. It selects the donor's pressure-consolidation, gravity-bounded-berm and bearing-redistribution bundle; the tooltip retains the historical Windows strict held-load failure. Ordinary Menu/F2 and Shared Workbench navigation retire the tank owner before scene removal.

No M5 compact/debris completion, standalone evaluator, soil redesign, Water numerical change, runtime promotion, unrelated feature mergedown or mainline merge is part of this checkpoint. Hosted software rendering cannot establish owner hardware ocean or tank performance.
