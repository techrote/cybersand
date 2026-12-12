# Mission 010C: PixelTanks recovery checkpoint

Status: recovered source with executed final common-module application diagnostics. The [source-bound audit](../audits/cumulative-development-baseline-010c/pixeltanks/README.md) preserves exact source/runtime identities, original fixture and log hashes, failures and corrected reruns. Cumulative admission and the final owner executable remain Mission 010A's responsibility; this is not a runtime promotion or mainline merge.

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

Native additions are adapter methods on the existing `CyberNativeCellWorld`: conservative terrain command/snapshot/probe/cargo restore, bounded terramechanics configure/step/save/restore, fleet soil projection, occupancy preview and coupling refresh. The sole World remains the cumulative adapter's existing `world_`. Ordinary core operation uses existing 009 World APIs; 010B supplies the optional restore-observation interface described below.

Cumulative protections retained: generation/serial fences; raw physics properties and local COM; immutable ordinary Workbench geometry; bounded high-water storage; shard/owned-interval mutation refusal; existing native reset custody checks. Tank mass and COM may change only between complete samples through its explicit MechanicalTerrain owner. The tank bridge now uses the cumulative base bridge's detached COM-relative geometry instead of rewriting the retained geometry.

`TerrainLab` borrows the World. Reset/demo/diagnostic and physical-import swaps retire it before swapping World ownership. Mission 010C root also owns the corresponding prepared-liquid swap hook in `cyber_prepared_liquid_world.hpp`. Native build scripts add the original `native/experiments/terramechanics/lab.cpp`; no shipped binary is promoted.

The tank hydro v1 helper needs no new World APIs. The final common module retains its original sampler under the dedicated MechanicalTerrain owner, while ordinary maritime consumers use the coordinated CP13 path. The common bridge retains strict receipt validation; the tank subclass declares its bounded hydro profile inside initial roster configuration, before any native sample exists.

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

The constructor parity adapter validates the same existing native bounds and dependencies as the cumulative prepared builder, before constructing or retiring a World. It does not edit a live solver or change native Water transport. The original FreeMass profile remains the default. Tank continuation now includes its Water configuration. The recovered tank continuation format explicitly refuses Wave and preserves any previous save; this is a limitation of that tank path. The admitted 010B native CYPS6 format and boat voyage path support Wave. This recovery does not extend the older tank continuation format to use that new state.

Changing a transport profile retains independently selected gas and scheduling settings. Turning spill off withdraws its parcel/full-face requests; re-enabling spill parcels also enables their existing ballistic prerequisite. Turning face release off removes its previously staged face-only tuning. All twelve profile values remain the shared cumulative references. Mission 010A's restored Fast Lip staging order (`045d852ed`) does not change these values: the tank fresh-world constructor already applies Gameplay first, then coast 256, three substeps, launch speed 512 and launch budget 1024.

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

The original `test_terrain.gd` initially passed 122 of 123 checks. Its failure identified the shared interface `World::restore_physical_state(execution, bytes, transient_granular_arrivals=false)`, which rebuilds optional granular arrival observation on the unexposed tick-zero candidate before restoring its saved tick. 010B supplied and root admitted this bounded option as `d4401d863d6015855b6a4d98a51bf798cdd268ea`; that failure is resolved. The final unchanged test remains 123 checks / one different legacy expectation: it denies the explicit ordinary-Workbench hydro request now supported for recovered boats. All physical assertions pass. The audit preserves both failures separately; no original predicate was weakened.

The Workshop now exposes the existing **Bearing V4 (next build)** selection, separate from the stable default. It selects the donor's pressure-consolidation, gravity-bounded-berm and bearing-redistribution bundle; the tooltip explicitly retains the strict held-load failure reproduced below. Ordinary Menu/F2 and Shared Workbench navigation retire the tank owner before scene removal.

### Executed Water integration diagnostics

The focused native module built from tank source `cf142f6f2669042e7ba7c768f3e1746f42cc0c38` has SHA-256 `6ecb6b84a036c3217cfad8f08694a6d4261f6fbae5421f2b9890f57271730905` (8,833,120 bytes). It uses the same pinned godot-cpp source, GCC 14.2 and GNU ld 2.44, with explicit diagnostic toolchain drift, two compile jobs, and Godot 4.7.2. It is a diagnostic module for the existing application, not a separate evaluator or a promoted executable. The tests include the accompanying tank-only UI dependency and lifecycle checks.

| Fixture | Executed result | Actual scope |
| --- | --- | --- |
| `test_cumulative_water_configuration.gd` | 428 checks, zero failures | All twelve historical profiles construct, report the expected native solver/settings and conserve Water through eight native ticks each. Three solver families complete 180 additional coupled tank turns. Invalid admission leaves the prior World/tick/generation intact. Reset, original map change and restore retire prior native World references and renew command generations. |
| `test_cumulative_water_workshop.gd` | 116 checks, zero failures, graphical | The ordinary Workshop exposes all twelve profiles and applies each to the original wet Excavation Laboratory. The real Apply/Step paths complete 96 coupled turns; native readback and separate cost/clock labels are visible. Stale confirmations refuse, hidden tuning is withdrawn when disabled, independent settings survive profile changes, and final navigation retires the native World. Two actual Water-window screenshots were inspected. |
| `test_cumulative_water_coupling.gd` | 21 checks, zero failures | The same original amphibian and Amphibious Transition Laboratory complete 1,500 actual force-driven native/Rapier turns under each of FreeMass, PF standard and Fast Lip Wave. All enter native Water progressively, sustain wet propulsion, remain finite and conserve the complete Water inventory. |

The wet comparison used one native worker and a 1024 × 512 original course. Its results describe this hosted diagnostic run, with no presentation-FPS inference:

| Applied reference | Native turns | First wet tick | Wet propulsion turns | Observed supported-floating turns | Mean native / coupled cost |
| --- | --- | --- | --- | --- | --- |
| FreeMass original | 1,500 | 327 | 1,096 | 1,051 | 3.60 / 5.89 ms |
| PF standard | 1,500 | 327 | 1,097 | 797 | 6.43 / 9.00 ms |
| Fast Lip Wave | 1,500 | 327 | 1,085 | 374 | 14.55 / 17.50 ms |

All three began and ended with exactly 9,720,600 units of native Water. These are different solver trajectories, not a claim of equivalent buoyancy, identical travel time or full dry-return qualification for every profile. The original full amphibian regression above establishes dry return for its original FreeMass reference. The graphical fixture synchronously rebuilds and steps Worlds; its recorded presentation FPS is unsuitable for a play-performance comparison.

Tank map/reset/Water paths construct a private candidate, close the previous compatibility bridge and World, then adopt the candidate. They do not bind the native full/compact material owner: the tests explicitly read `mechanical_interval_status().owner_bound == false`. Final reruns against the admitted 010B custody/schema guards and the combined tank/boat module pass the actual reset, Apply, restore and retirement checks. No shared custody guard is bypassed.

### Final common-module qualification

The final executed application is local `0be0eaf1a7a30e714e8d55819696434d829f5d13`, public tree-equivalent `431c0d0e7fe7ef28ec139e006e36e25464e055cb`, tree `5aa5b592751945f944e4b65aab0417165069de1e`. Its native implementation is local `cb00a33e008fc418bbbf1ccf28edb7c203925adb`, public tree-equivalent `544f9aa195d28358c225623be6dbe22d734a9eb7`, SHA-256 `2ad7566c69252155834033b91b1fb8347fb009acf2a0c5298cf580c430f439a8` (9,070,960 bytes). The application adds only a verified portable class registry after the native build. Full receipt, exact source trees and fixture/log hashes are in the audit.

On this final common module: full original amphibian **33/0**, frame restore **537/0**, cumulative Water configuration/lifecycle **428/0**, wet three-solver comparison **21/0**, original engineering work cycles **195/0**, graphical ordinary Workshop **25/0**, graphical twelve-profile Water Workshop **116/0**. These seven fixtures have no script/engine errors. The original terrain's single superseded denial remains explicitly failed. The original full amphibian completes 2,575 coupled turns, dry return at 2,541 and exact Water conservation at 9,720,600. Its eight-turn trajectory difference from the initial tank-only run is recorded rather than claimed bit-identical.

Engineering work completes **7,487 actual coupled turns**. The dozer performs 221 acknowledged pushes and 392 native relocations over 79.80 cells, retaining all 1,040 Sand cells. The loader transports and deposits all 30 captured cells with physical mass 14.49 → 15.24 → 14.49; the precision excavator does the same for 27 cells and mass 8.25 → 8.925 → 8.25. Both stall on the original unaided loaded grade and complete with existing finite winch assistance; the reports retain that fact. The recovery crawler pulls a physical peer 30.23 cells across wet contacts while retaining all 850 Sand cells. Full phases and native/physical measurements are attached in the audit.

### Executed loaded bearing comparison and retained failure

The unchanged `test_loaded_traffic_bearing.gd` passed 266 checks with zero failures on the same focused module, with pressure consolidation, gravity-bounded berms and Bearing V4 explicitly enabled. It executed 13,380 native/Rapier turns under the original force and power bounds:

| Original case | Turns | Actual result | Material / Water result |
| --- | --- | --- | --- |
| Packed Earth | 3,600 | Six completed 40-cell passes; 5,159 material relocations, including 2,819 bearing moves. | Exactly 16,256 material cells retained. |
| Dry sand | 3,600 | Six completed passes; 4,798 relocations, including 3,773 bearing moves. | Exactly 16,256 sand cells retained. |
| Wet sand | 3,600 | Six completed passes across actual shallow native Water. This run recorded zero soil relocations; it does not establish deforming saturated-soil behaviour. | Exactly 16,256 sand cells and 1,036,320 Water units retained. |
| Loaded grade | 2,580 | Original crest reached: 639.15 cells forward, 31.51 cells rise, zero hard-hull-contact turns. 3,964 relocations, including 2,179 bearing moves. | Exactly 6,336 material cells retained. |

The unchanged `test_pressure_support_strict_restart.gd` remains **failed: 21 checks, two failures, 10,314 actual turns**. The current Linux diagnostic reproduces the historical Windows outcome exactly: the loaded lead advances only 0.2685546875 cells after its sustained hold; the follower stops at x=462.9339 rather than x=540; reverse reaches x=139.8888 and passes. All 16,256 Packed Earth cells remain conserved, with 14,678 actual relocations including 8,065 bearing moves. The fixture and native force/terrain predicates were not altered. This is a preserved physical limitation, not evidence that V4 is fully accepted or that cumulative integration repaired it.

No M5 compact/debris completion, standalone evaluator, soil redesign, Water numerical change, runtime promotion, unrelated feature mergedown or mainline merge is part of this checkpoint. Hosted software rendering cannot establish owner hardware ocean or tank performance.
