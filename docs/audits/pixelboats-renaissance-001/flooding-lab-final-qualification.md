---
title: Pixelboats flooding and Physics Lab final qualification
status: Current
document-kind: audit
scope: Source-specific qualification of cellular flooding, environments, Physics Lab, and live voyage persistence
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../systems/pixelboats.md, ../../systems/pixelboats-flooding-lab.md, ../../operations/pixelboats-evaluation.md, flooding-lab-qualification-map-candidate4.md]
---

# Flooding, environments, Physics Lab and persistence

**Candidate 8 has clean complete-source application passes on Linux and Windows and a successful independently extracted Windows application campaign.** The exact source is [4a86ff073231651fb3a0a6db94e360dbc68f5d6f](https://github.com/techrote/cybersand/commit/4a86ff073231651fb3a0a6db94e360dbc68f5d6f), qualified in [run 46567484613](https://github.com/techrote/cybersand/actions/runs/46567484613). This audit was finalized on 2026-12-01 at 04:45 UTC after the original independently extracted Windows receipts became available. Owner physical evaluation on Windows 11 / Ryzen 5600X / TITAN RTX has not been performed. The integration remains Draft/HOLD with no automatic merge.

All canvas dimensions below are **height × width**. A completed source process, a packaged application process, and the owner's physical evaluation are separate evidence classes.

## Final source and evidence identity

| Item | Exact evidence |
| --- | --- |
| Linux complete-source job | [142377275303](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142377275303), success |
| Windows complete-source job | [142377275328](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142377275328), success |
| Independently extracted Windows job | [142393321044](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142393321044), success |
| Native and sanitizer job | [142369996092](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142369996092), success |
| Linux native SHA-256 | `911644a787cb5c0f90989cb0859ca99d56cd11d8da3ad04712eea562c00c8a98` |
| Windows native SHA-256 | `75370a089a1bbc66ac9296fb6e3d654197e3fe3e521d4b1f1a843c551fa33b14` |
| Pinned engine | `4.7.stable.official.5b4e0cb0f`; retained Rapier2D 0.35.2 |
| Final Lab panel / UI fixture Git blobs | `8ef0ea559f75af8fb9e2851714d30cb74a4c69f3` / `fcc2fa85a90e6ff02c4a0a62264406c946cea1dc` |
| Linux original artifact | `15452146418`, 17,073,775 bytes; ZIP SHA-256 `a18f29b50ff10b4b79529eb2b6aa4214cd6b2270db9012ebc792f8f3713d09ff` |
| Windows original source artifact | `15451148900`, 20,313,423 bytes; ZIP SHA-256 `22fec993b2d03b676304572fd36fb5eb7eab4757f31016a1e821947bada59b9c` |
| Windows original extracted artifact | `15453736248`, 20,103,360 bytes; ZIP SHA-256 `6a5088e7f2a9390788f545e1bbde419316de4ce686fec47c2412bffcdf369696` |
| Extracted qualification report | `extracted/qualification.json`, SHA-256 `bc140198d593732aa407642e464ec0203f81c70e29cfbb7ab2e2c9ec989ace9d` |

Both original `qualification.json` reports state `completed:true`, `status:passed` and `qualification_scope:complete_source`. All 30 original log members in each ZIP were independently hashed against that report. The relevant application processes naturally exit 0 with `diagnostic_error:false`; their passing footers are not being taken out of an otherwise failed process.

| Final witness | Completed result on each source platform | Meaning |
| --- | --- | --- |
| Workbench and Physics Lab | 265 checks, zero failures | Actual controls, selected-vessel ownership, paused selection, timing controls, scheduler, defaults, draft preservation, telemetry, plots/history and CSV |
| Native flooding adapter | 8,025 checks, zero failures; 1,141 native semantic ticks | Actual adapter ownership, transfer, receipts and restore validation |
| Moving Workbench flooding | 47 checks, zero failures; 670 native and 670 physical ticks | Anchored ingress under Pump, closed-valve loading, Unweight, Brace and bilge recovery |
| Renaissance mechanics | 435 checks, zero failures; 7,679 physical semantic steps | Real mass/equipment/constraint interactions, including full flooding, sinking and recovery |
| Native checkpoint | 501 checks, zero failures | 33 unchanged paused publications, three changed-physical-state counterexamples, retained state and resumed material interaction |
| Compact live voyage | Creator 30 / fresh reopener 76 checks | Ordinary UI save/open with wet loading, equipment, detached payload and continued physics |
| Principal live voyage | Creator 33 / fresh reopener 79 checks | The same workflow over 1024×8192 with confirmed distant authoring and exact native state |

The standalone C++ compartment suite separately passes **78,020 checks, 12,600 relaxation ticks and 10,000 transfer cycles**, both normally and under sanitizers. These are local compartment operations, **not** Rapier or full-World soak ticks. Its original native artifact is `15450436662`, ZIP SHA-256 `bd8019a657e75dc9ea76b59587e83756cd16ee4953de3a8fbe9c8c56b9d33cdd`.

## Independent extracted Windows qualification

The final original report states `completed:true`, `status:passed` and `qualification_scope:packaged_application`, bound to the same candidate 8 source and Windows native SHA-256 above. Its **28 original process logs** were independently hashed against the report. All have natural zero exit, passing status and `diagnostic_error:false`.

The extracted application repeats **265 Lab/UI checks**, **8,025 native flooding checks**, **47 moving-Workbench flooding checks over 670 native/physical ticks**, **501 checkpoint checks**, and the **30+76 compact / 33+79 principal** voyage chains without failures. It also retains the principal graphical witness and other packaged application/regression gates. The full headless coast journey and repeated all-canvas native campaign remain separate completed source witnesses; they are not claimed as rerun inside this packaged matrix.

The actual distributed owner entry launches successfully **twice**. Original launcher logs show source/native verification before and after each isolated execution. The loaded-module receipt verifies the packaged engine, native extension, Rapier library and Visual C++ runtime. That separate inspection probe is deliberately terminated after collecting evidence; it is not counted as a naturally completed gameplay case. The deliberately altered controller source is refused, and restored bytes pass seal verification again.

## Implementation and qualification matrix

“Qualified” below means the completed automatic source and extracted-application witnesses above. It does not imply physical owner acceptance or complete execution of every possible setting combination.

| Capability | Implemented and automatically qualified | Partial or unqualified boundary |
| --- | --- | --- |
| Cellular flooding and valves | Two vessel-local 14×6 grids own 168 integer Water quantities. Bounded fore/aft exchange removes accepted external Water before internal admission. Native and moving-Workbench witnesses pass. | Fixed compartment geometry; no general moving cellular world, authored hull damage or PressureFlow transfer. |
| Bilge and mass consequences | Bilge returns material only where the external World accepts it. Absolute Water mass/COM/inertia receipts update the real loaded hull. Sinking and bilge recovery are exercised in the mechanical campaign. | Quantity ownership is exact at the configured quantum. Flow velocity/application points are estimates; exact momentum/energy transport or pump-jet work is not claimed. |
| Free surface | Conservative gravity-potential redistribution changes internal COM and inertia; conservation and loading are tested. | No internal velocity field, pressure CFD, trapped air, thermal model or resolved slosh momentum. |
| Ownership and lifecycle | Wet configuration replacement/deletion that would discard compartment ownership is refused. Explicit complete reset retires both owners. Live checkpoint restores both together. | No automatic conservative spill on arbitrary wet-vessel destruction. The user must bilge before the refused preserve-World operations. |
| Owned-Water display | HUD quantity plus bounded rendering of the actual 168-byte occupancy receipt. The visual has no independent fluid state or full-World scan. | Cells are hidden below 0.65 screen pixels per cell. A dedicated rendered witness of **nonempty** compartment cells has not been captured. |
| Environments and apparatus | Six modern environments plus legacy definitions. Long Coast has ten reaches, changing depth, reefs, docks, an industrial reservoir and arch. Native wave/current forcing preserves its phase. Principal native, graphical and full physical-route witnesses pass. | Some reaches differ mainly through bathymetry/apparatus. The waterfall reservoir is finite. No new general source/sink/gate/variable-level controller is delivered. |
| Navigation and objectives | Position strip-map, nearby landmark discovery and persisted visited state. | No scored mission system, traversal timer or alternative-route network. |
| Lab controls | Actual force, mass, tether, equipment, flood and environmental controls; normal pause/step and callback-rate settings. Selected-vessel changes revoke schedules. All 25 numeric default grids and ordinary untouched-default Apply are exercised. | Live control safety follows the existing runtime's bounded settings. Full owner interaction under physical Windows focus/DPI/input conditions remains required. |
| Lab measurements | Loaded hull mass/inertia/COM, attached assembly mass, independent clocks, owned body/shape/joint counts and Water/timing receipts. | Loaded-hull labels do not claim whole-assembly inertia/COM. Missing data remains unavailable; buoyancy/flow estimates and CPU upload submission timing keep those qualifications. |
| History, plots and export | Bounded history of 900 observations; vertical-position and anchor-load plots; explicit CSV containing additional values. Real runtime/export assertions pass. | UI polling does not sample every semantic tick. Not every CSV quantity has a plot. CSV `mass` means loaded hull mass. |
| Eleven experimental schedules | Normal runtime commands driven by completed physical ticks; visible reset/precondition guidance. Actual UI exercises portions of Pump Oscillation and Ballast Redistribution, plus selection-stop behavior. | **Complete end-to-end runtime execution of all eleven presets is unproven.** Schedule contract tests and separate component tests do not establish that entire suite. |
| Live voyage and authoring | Ordinary UI save/open preserves the full World, wet loading, five body states, configuration, detached grace/equipment, camera, visited landmarks and driver phase. Held inputs reopen neutral. Both canvas sizes pass independent-process replay. | Wave-specific live voyage. Rapier solver warm-start caches are reconstructed, not persisted; exact subsequent cross-process trajectories are not claimed. |

The eleven presets are Static Equilibrium, Pump Oscillation, Unweight Re-entry, Anchored Thrust, Constraint Overload, Ballast Redistribution, Payload Release, Drogue Stability, Progressive Flooding, Flooding Recovery and Compound Excitation. The sinking guidance explicitly selects the Flooding Test Vessel with 0.5 ballast.

Runtime sources: [compartment model](../../../native/include/cybersand/pixelboat_compartments.hpp), [native transfer](../../../godot/native_extension/pixelboat_flooding.inc), [scenes](../../../godot/scripts/pixelboats_scenes.gd), [scheduler/recorder](../../../godot/scripts/pixelboats_lab.gd), [Lab panel](../../../godot/scripts/pixelboats_lab_panel.gd), [owned-Water visual](../../../godot/scripts/pixelboats_compartment_visual.gd), and [live persistence](../../../godot/scripts/pixelboats_persistence.gd). Force versus mass, fixed-origin redistribution and estimated flow semantics are documented in [Pixelboats](../../systems/pixelboats.md) and [flooding/Lab](../../systems/pixelboats-flooding-lab.md).

## Exact final save/reopen evidence

Each creator exits before its reopener starts. Original voyage/witness hashes, source/runtime identity, process nonces and captured clocks bind the two processes. Wet mass, pose/velocity, ballast/trim, equipment, remaining payload, collision grace, neutral held weight and continued simulation are checked. Principal cases also confirm the far-edge paint both before saving and after opening.

| Platform / canvas | Exact native capsule bytes | Saved native / physical tick | Resumed native / fresh physical steps | Creator / reopener fixture seconds | Actual save / resave seconds |
| --- | --- | --- | --- | --- | --- |
| Windows source / 512×512 | 10,061,990 | 332 / 332 | 451 / 120 | 9.691184 / 6.431754 | 0.271601 / 0.255207 |
| Windows source / 1024×8192 | 184,104,238 | 333 / 332 | 453 / 120 | 31.243296 / 22.909834 | 3.483366 / 3.438516 |
| Linux source / 512×512 | 10,062,017 | 333 / 332 | 452 / 120 | 9.844685 / 6.396002 | 0.463243 / 0.199417 |
| Linux source / 1024×8192 | 184,104,998 | 333 / 332 | 452 / 120 | 38.277197 / 27.662989 | 4.320991 / 4.222624 |
| Windows extracted / 512×512 | 10,061,990 | 332 / 332 | 451 / 120 | 10.637640 / 7.416690 | 0.302153 / 0.356930 |
| Windows extracted / 1024×8192 | 184,104,238 | 333 / 332 | 453 / 120 | 39.799351 / 27.773421 | 3.973479 / 3.889768 |

Every reopener reports `bytes_equal:true` and `physical_state_equal:true` **before** resuming. Native continuation is 119–120 ticks; new-process physical continuation is 120 steps. Actual save duration comes from `elapsed_usec` in the save receipt. Isolated restore-only timing is unavailable. Whole fixture time includes initialization, experiments, assertions and cleanup.

| Capsule | Retained SHA-256 / physical hash |
| --- | --- |
| Windows compact | `999be5ba05f67b16dcdf5d21d9586d52b5fd5ca8ae15439ebd28622cb37852d3` / `b61faeba46614374` |
| Windows principal | `6a1bb787628ce137ce185cd5a10d53e0a3a6ff1525e33c3036eeafe3f08a4743` / `dc2720a6ca375b55` |
| Linux compact | `8d617c343c91e91853b069cb0512f52d41dc5d61a8c51e546efe380129ccb535` / `6bd53cc923cad038` |
| Linux principal | `8cc9aa521faa6b27fc944947b80618ae75271db749ea624d08c8a93a91a8f5a5` / `bdfea507e6096254` |

The extracted Windows compact and principal cases independently retain the same native hash pairs shown in the corresponding Windows source rows, each through its own creator/reopener comparison. These comparisons prove platform-local retained native state and the specified body/owner semantics. They do not assert identical outer `.cyboat` container bytes, identical initial states across independent runs/platforms, or end-to-end traversal from this bounded persistence witness. The full physical journey is a separate required source case.

## Actual Lab images and repaired defects

Both final source artifacts and the final extracted artifact contain the actual native **Lab Window**, not merely the main World viewport:

| Platform | Original member | Dimensions | PNG SHA-256 |
| --- | --- | --- | --- |
| Windows | `windows/test_pixelboats_workbench-data/02b-physics-lab.png` | 972×728 | `b4521f87a76352ff83eba7679a79d2d6a8062a21afcb10ee4c150b35bceebddc` |
| Linux | `linux/test_pixelboats_workbench-data/02b-physics-lab.png` | 1020×760 | `97fb58532bae2df7c15057c80aa39f224dc15c5aaafea772328a10f682841ff1` |
| Windows extracted | `extracted/test_pixelboats_workbench-data/02b-physics-lab.png` | 972×728 | `b4521f87a76352ff83eba7679a79d2d6a8062a21afcb10ee4c150b35bceebddc` |

Independent visual review finds legible layout with no observed clipped or overlapping controls. The **visible Vessel tab** shows gravity ramp **10.0**, ballast **1.5**, trim **−0.9**, Kick **49**, and **Parameters applied to the selected vessel**. Tether stiffness **180** is on a different tab; it is qualified by the actual all-fields default/Apply assertions, not by this image. The earlier stopped scheduler/status and focused/unapplied draft behavior are likewise actual UI assertions; the final screenshot correctly represents the subsequent Apply.

Historical failures remain part of the record:

| Candidate | Finding and disposition |
| --- | --- |
| C3 `fb608a49` | UI assertions executed amid eager-import parse diagnostics, so they were not clean-process acceptance. Exact native replay also failed independently. |
| C4 `56314259` | Clean individual UI, flooding, route and display cases; campaign still failed compact/principal exact-state retention. Actual Lab image exposed stale Running text and stale loaded parameter fields. |
| C5 `c01e5b57` | Unchanged paused sample re-rasterization was repaired. Both platform source campaigns passed exact compact/principal replay. Separately extracted owner launch failed because `Get-FileHash` was unavailable. |
| C6 `15ca37b2` | Both source campaigns passed 262 UI checks and both replay chains. Actual images confirm the status/draft repair but expose two default-grid rounding defects. The inherited extracted-launch failure remains. |
| C7 `39c844be` | Replaces the launcher hashing command with .NET streaming SHA-256. Both source campaigns and the complete independently extracted campaign pass; original job [142387383020](https://github.com/techrote/cybersand/actions/runs/46564670288/job/142387383020) is successful. |
| C8 `4a86ff07` | Retains the launcher repair; changes only two editor steps, preserving runtime defaults/bounds. Both source campaigns and the final extracted application pass 265 UI checks, including opening/accepted Apply/unchanged complete settings. Both exact replay chains pass again in the extracted evaluator. |

The exact-state defect changed only three CYPS6 payload fields—Wave `woken` and `dry_reset[0/1]`, each 0→1—plus checksum bytes. Private restore was exact; an unchanged paused body sample unnecessarily cleared/reinstalled the same mask. The repair preserves that native mask, reconstructs bounded adapter scratch read-only and retains the original path for actual physical changes/steps. Strict byte/hash assertions were kept. The old runtime produced 34 intended failures in the negative control; the repaired 501-check checkpoint campaign and final application replay now pass.

The Lab repair passively reflects accepted values while preserving focused raw text, changed-but-unapplied drafts and open option menus. Explicit Apply commits drafts. Final precision changes are only gravity-ramp step 0.5→0.1 and tether-stiffness step 5→1; all 25 numeric default/bound grids then align. No force, mass, native physics or runtime default is retuned by those UI repairs.

## Remaining acceptance boundary

The [final independently extracted Windows job 142393321044](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142393321044) has completed successfully, including actual entrypoint, graphical application and compact/principal save/reopen execution. The original artifact and report identities above bind that result to this evaluator rather than relying on archive construction alone.

Physical evaluation on the specified Windows 11 hardware remains mandatory. The partial models and the complete-eleven-preset evidence gap above remain explicit even if every automated gate passes. No automatic mainline merge is authorized.
