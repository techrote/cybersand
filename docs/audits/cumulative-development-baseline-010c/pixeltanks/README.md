# PixelTanks: source-bound Mission 010C audit

The recovered tank and engineering programme operates in the actual cumulative tank-and-boat application. The final common-module lane passes the original full amphibian, frame restore, engineering work cycles and graphical Workshop fixtures, plus cumulative Water configuration, wet comparison and graphical controls. One original terrain assertion remains failed because it forbids the explicit ordinary-Workbench hydro opt-in required by the recovered boats. That original fixture is unchanged.

This audit preserves original physical failures, integration failures and corrected reruns. It contains text logs, structured receipts and hashes. No runtime binary is promoted or owner-hardware acceptance claimed.

## Exact execution identities

| Item | Identity |
| --- | --- |
| Tank donor | `8928d12b9f106515f797bdd6bb443a140a67756b`, branch `renaissance/pixeltanks-mechanical-002` |
| Donor implementation parent | `27595024e200898742512ac5514aec152a056b38` |
| Executed application | Local `0be0eaf1a7a30e714e8d55819696434d829f5d13`; public tree-equivalent `431c0d0e7fe7ef28ec139e006e36e25464e055cb` |
| Application tree | `5aa5b592751945f944e4b65aab0417165069de1e` |
| Native build | Local `cb00a33e008fc418bbbf1ccf28edb7c203925adb`; public tree-equivalent `544f9aa195d28358c225623be6dbe22d734a9eb7` |
| Native source tree | `db0b0c0d320190829f09a2ed63ca705cda24f415` |
| Native SHA-256 | `2ad7566c69252155834033b91b1fb8347fb009acf2a0c5298cf580c430f439a8` — 9,070,960 bytes |
| Application delta from native build | Portable class registry only; native implementation unchanged. |
| Godot | `4.7.2.stable.official.ed1daf0bf` |
| godot-cpp | `101ae38034304346a46ea9ea84ae156d3e860496` |
| Rapier library SHA-256 | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| Toolchain | GCC 14.2 / GNU ld 2.44; explicit diagnostic drift. |

The [native receipt](receipts/final-common-native.json) identifies admitted 010B marine, restore-observation, custody, schema and optional accounting commits, and hashes successful compilation/linking/import evidence. Graphical cases use Xorg/OpenGL llvmpipe; each process has separate user data. The original runner's pinned Godot 4.7 gate was not weakened.

[manifest.json](manifest.json) records implementation commits, fixture SHA-256 values and every attached log/receipt hash. All eleven recovered original fixtures listed there are byte-for-byte identical to the selected donor. The copy-only wording change delivered with this audit scopes Wave save messages to the tank format; it changes no refusal or serialization behavior. Earlier provenance limits, including one reused raw-log path, are explicit in the manifest.

## Final common-module results

Paths are relative to `godot/tests/pixeltanks/`. Complete reports are in [headless results](receipts/final-headless.json) and [graphical results](receipts/final-graphical.json).

| Fixture | Checks / failures | Actual execution |
| --- | --- | --- |
| `test_terrain.gd` | 123 / **1** | Material, restored observation and v1 force assertions pass; the remaining ordinary-hydro denial is described below. |
| `test_amphibian.gd` | 33 / 0 | 2,575 native/Rapier turns, full dry–wet–dry travel and release/fleet/save-reopen lifecycle. |
| `test_mechanogenesis_frame_restore.gd` | 537 / 0 | 872 coupled turns, real file reconstruction, loaded equipment motion and later process/physics frames. |
| `test_cumulative_water_configuration.gd` | 428 / 0 | Twelve profiles, 96 native Water ticks, 180 further coupled turns, reset/map/restore retirement and generation checks. |
| `test_cumulative_water_coupling.gd` | 21 / 0 | 4,500 coupled turns on the original amphibian course under FreeMass, PF and Fast Lip Wave. |
| `test_engineering_work_cycles.gd` | 195 / 0 | 7,487 coupled turns of grading, native cargo capture/haul/deposition and recovery. |
| `test_mechanogenesis_workshop.gd` | 25 / 0 | Actual graphical Workshop, ordinary drive/pause/equipment controls, Expedition and Quarry Works, real frame captures. |
| `test_cumulative_water_workshop.gd` | 116 / 0 | All twelve profiles applied through the ordinary Water window on wet Excavation Laboratory, 96 coupled turns, native readback and retirement. |

The seven passing fixtures have no script or engine errors. The unchanged terrain result is retained as a failed legacy expectation, rather than reported as a passed untouched fixture.

### Real engineering quantities

[final-engineering_work-01.log](logs/final-engineering_work-01.log) retains full phases, physical mass, native material census, equipment positions, force/power bounds and completed clocks.

| Machine | Actual work | Material and loading |
| --- | --- | --- |
| Grading dozer | 1,572 turns; 221 acknowledged pushes; 392 native relocations; 79.80 cells of working travel. | All 1,040 Sand cells retained; peak drive-power ratio 0.3854 and force ratio 0.9635. |
| Front loader | 2,187 turns; captures, lifts, hauls and deposits all 30 cells into the receiver. | World Sand 1,040 → 1,010 while carrying 30 → 1,040. Physical mass 14.49 → 15.24 → 14.49 model units. |
| Precision excavator | 3,188 turns; captures, lifts, hauls and deposits all 27 cells into the receiver. | World Sand 1,040 → 1,013 while carrying 27 → 1,040. Physical mass 8.25 → 8.925 → 8.25 model units. |
| Recovery crawler | 540 turns; powered line moves a physical peer 30.2275 cells, with eight wet contact rows. | All 850 Sand cells retained. Peak force 611.6931 and motor power 9,787.0897 in model units, not SI. |

The loader and precision excavator both stall on the original unaided loaded grade. They finish using existing finite winch assistance: one segment for the loader, two for the precision excavator. Reports retain `unassisted: false`. No terrain repaint, transform driving, increased force or relaxed predicate converts these into unaided successes.

### Actual Water coupling

The full original amphibian reaches wet contact at tick 327, supported flotation at 417 and dry return at 2,541. It records 1,578 supported-floating, 1,960 wet-thrust and 2,063 partial-immersion turns. Pump/Unweight, ballast release, a second amphibian, stale receipt rejection and save/reopen pass. Water is exactly **9,720,600 before and after**. This is eight turns shorter than the initial tank-only module; identical trajectories are not claimed.

| Applied reference | Coupled turns | First wet tick | Wet-thrust turns | Supported-floating observations | Water before / after |
| --- | --- | --- | --- | --- | --- |
| FreeMass original | 1,500 | 327 | 1,096 | 1,051 | 9,720,600 / 9,720,600 |
| PF standard | 1,500 | 327 | 1,097 | 797 | 9,720,600 / 9,720,600 |
| Fast Lip Wave | 1,500 | 325 | 1,080 | 402 | 9,720,600 / 9,720,600 |

These are actual native Water and force-driven motion. The comparison establishes progressive entry, finite state, wet-probe propulsion and conservation, not full dry-return qualification for every profile. Final mean native/coupled costs are FreeMass 5.17/7.93 ms, PF 6.43/9.08 ms and Fast Lip Wave 19.84/23.79 ms. Other qualification overlapped these runs: they are observed simulation costs, not a controlled regression benchmark. Presentation FPS is separately recorded and is not inferred from tick cost.

## Preserved failures and corrections

**Bearing V4 remains opt-in and has a real limitation.** On the focused module, unchanged loaded traffic passes 266 checks over 13,380 turns. Packed Earth, dry Sand and wet Sand each complete six 40-cell passes. The loaded grade reaches its original crest: 639.15 cells forward, 31.51 cells rise, zero hard-hull-contact turns. Material census is exact. Wet Sand retains 16,256 Sand cells and 1,036,320 Water units, but records zero soil relocations; deforming saturated soil is not qualified.

The unchanged strict restart remains **21 checks / two failures over 10,314 turns**. After sustained load, the lead advances only 0.2685546875 cells and the follower stops at x=462.9339 instead of x=540; reverse reaches x=139.8888 and passes. All 16,256 Packed Earth cells remain, with 14,678 native relocations including 8,065 bearing moves. This exactly reproduces the historical Windows result. The [historical log](logs/historical-windows-strict-restart.log), [reviewed receipt](receipts/historical-windows-v4-reviewed.json), [current strict log](logs/bearing-strict-restart-failure.log) and [loaded traffic](logs/bearing-loaded-traffic.log) remain separate. The default does not enable V4.

**Loaded motion restoration was corrected.** Initial frame restore has ten failures in 537 checks. A stale sleeping flag on reconstructed moving equipment erased restored motion. The tank-only correction clears that flag before restoring velocity and reacquiring the common bridge. The unchanged fixture then passes 537 checks on both corrected core and final common module. Both logs are attached.

**Optional arrival observation is restored.** The initial core terrain failure concerned observation after nonzero-tick physical restore. 010B's admitted optional restore flag initializes the transient observer on the private candidate before restoring its clock. That failure no longer occurs in the combined runs.

**The remaining terrain failure is a changed supported contract.** The original test explicitly supplies bounded v1 hydro metadata to an ordinary Workbench and expects refusal without `mechanical_world`. CP05/CP13 boats intentionally use that opt-in, including v1 hulls without dynamic flood mass. Non-opted-in bodies still receive no hydro. The original denial remains failed; independent original boat fixtures provide positive contract evidence. No extra identity gate was added to force this old test green.

**The common response roster seam was corrected.** Initially, tank hydro appeared only in a detached outgoing sample, so the shared validator correctly refused the undeclared receipt. An initial fix wrote the roster before it existed and refused construction. The corrected tank `_prepare_instance_roster` override completes prevalidated declarations before configuration returns and before any sample exists. Reentrancy and receipt checks stay strict. The unchanged full amphibian then passes 33 checks on the combined core and final module. Structured failures and corrected logs are attached; the manifest discloses the first raw-log retention limit.

## Ordinary routes and controls

Choose **PixelTanks** in the cumulative launcher: feature metadata `pixeltanks` opens `res://pixeltanks.tscn`; `--pixeltanks-mechanogenesis` is its existing CLI counterpart. The mature default is Excavator on **Mechanogenesis Expedition**, 8192 × 1024, with virtual tracks. The direct scene without the metadata/argument retains historical Genesis behavior for original tests.

The selector preserves Scout, Mammoth, Terraformer, Excavator, Atlas, Proteus, Centipede and Amphibian, plus Grading Dozer, Front Loader, Precision Excavator and Recovery Crawler. All 23 original map names and shared interfaces are in the [checkpoint guide](../../../checkpoints/cumulative-development-baseline-010c-pixeltanks.md).

| Action | Existing control |
| --- | --- |
| Drive / brake | A/D or Left/Right; S or Down to brake. Precision drive and Terrain assist remain available. |
| Assistance | Ctrl Pump, Space Unweight, Shift Brace, Q/E trim, R/T ride height, F Kick, G release fitted ballast. |
| Equipment | Tab switches mode; W/S boom, A/D stick/telescope, Q/E bucket; Down holds the chassis in either mode. |
| Material work | M excavates/blades/hooks; N deposits/releases; O outriggers; L sets blade grade. Carry/Cut/Place remain finite powered targets. |
| Recovery | Aim + X passive anchor, aim + C powered winch, V/Z retract/extend; repeat X/C to release. |
| Operation | P play/pause; period one coupled step; Escape pause/cancel; F1 full controls, F3 Engineering, F2 launcher. |
| Water | Header **Water settings** exposes all twelve profiles and solver/Wave/spill/applied-native tabs. Apply rebuilds the current original map and explicitly replaces edits, cargo, added fleet and poses; confirmation is World-fenced. |
| Continuation | Save/Reopen retains native material/cargo and mechanical poses, releases tethers/hooks. The older tank format refuses Wave while preserving prior saves. Native CYPS6 and boat voyages support Wave separately. |

Reset, map, Apply, restore and navigation retire old World references and renew command generations. The dedicated tank route does not bind a second full/compact material owner; final tests read `owner_bound == false`. Ordinary tanks do not require unfinished M5 destruction transitions.

## Reproduction markers

Run headless fixtures with `godot --headless --path godot --script res://tests/pixeltanks/<fixture>.gd`. Graphical fixtures require a desktop, `--rendering-method gl_compatibility --audio-driver Dummy`; the original Workshop also receives `-- --pixeltanks-mechanogenesis`. Use separate user-data directories and the recorded matching runtime dependencies.

| Fixture family | Terminal marker |
| --- | --- |
| Terrain / amphibian | `PIXELTANKS_TERRAIN_RESULT` / `PIXELTANKS_AMPHIBIAN_RESULT` |
| Frame restore / engineering work | `MECHANOGENESIS_FRAME_RESTORE` / `ENGINEERING_WORK_CYCLES` |
| Graphical Workshop | `PIXELTANKS_MECHANOGENESIS_WORKSHOP` |
| Native Water / wet comparison | `PIXELTANKS_CUMULATIVE_WATER` / `PIXELTANKS_CUMULATIVE_WATER_COUPLING` |
| Graphical Water | `PIXELTANKS_CUMULATIVE_WATER_WORKSHOP` |
| Loaded bearing / strict restart | `LOADED_TRAFFIC` / `STRICT_RESTART_RESULT` |

No new soil mechanics, Water transport, vehicle architecture, persistence format, runtime promotion or mainline merge is included. Mission 010A retains cumulative admission and the owner executable.
