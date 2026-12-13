# Production physics integration handover

**Disposition: Draft/HOLD. Physical Windows owner acceptance remains required.**

This is the reusable foundation in PR #863, not an admission of its feature consumers. The selected architecture remains Godot 4.7, Godot Rapier addon 0.35.2 and Rapier2D 0.35.1, with cooperative deferred-BVH joining, main-thread mechanical ownership, and separate native and Rapier worker pools. The 0.36.1 programme remains separate in #855.

## Evidence and dependency boundary

The retained [Git map](consumer-git-map.json) identifies exact consumer heads, trees, merge bases, changed-file intersections and virtual merge conflicts at the declared physics checkpoint. A virtual merge is a source comparison, not a runtime qualification. No downstream feature branch was merged into #863.

The intake accepted main is `7b991938a2b66e3d82e062873eac654eada02282`, already an ancestor of the cumulative physics branch. Each recorded consumer also contains that accepted main. Neither the physics checkpoint nor these consumer heads is an ancestor of the other. Admitting the foundation first is recommended architectural sequencing; it is not a claim that the current donor branches already contain it.

Three dependencies are established by actual Git ancestry: #850's chemistry head and #852's dynamics head are both inside #851's cumulative ObjectShard head; #862's recorded head is inside #864's performance successor. Do not merge those same changes a second time under a new interpretation of the programme order. #838 is an issue coordinating convergence, not a pull request to merge.

## Recommended integration sequence

| Consumer | Integration work after foundation acceptance | Fresh evidence still required |
|---|---|---|
| ObjectShard cumulative #851, programme #797, donors #850/#852 | Reconcile Main's actor lifecycle with ObjectShard's raw-RID custody. Keep one stepping authority for a borrowed Main space. Rebuild native libraries from the combined source. | Full native material ownership, fragment separation, structural mutation, scene/save compatibility, replacement and physical owner evaluation of the combined application. |
| Material Renaissance / Megaflora #862/#864 | Preserve the verified #862→#864 ancestry and review shared prepared-liquid, Main and capacity-test changes. Keep material identities and public saves stable. | Material regressions, exact quantity/accounting, renderer/presentation behavior, combined performance and native builds. A documentation-only textual conflict set does not certify behavior. |
| PixelTanks #860, programme #847 | Adopt the common owner and native response frontiers; preserve COM-relative geometry, ballast and actuator semantics. Resolve the native header and granular-coupling intersections deliberately. | Full tank-native feature integration, terrain excavation/engineering, dynamic mass/COM updates, tracked contacts, repeated replacement and matched performance. |
| PixelFlyers #861, programme #844 | Reconcile the native/Workbench bridge and aircraft structure hooks with the common owner. Reassess local inertia-readiness workarounds against the selected repaired backend. | Full AircraftRig and aircraft-native population, atmosphere/structure/destruction interaction, powered flight and restart/reconstruction after combined-source builds. |
| PixelBoats and future hydromechanics | Use the same admitted native sample, body-origin/COM and application-point conventions. The small Water specimen is a bounded demonstration of this route. | Consumer-specific fluid forces, propulsion, stability, hull mutation and sustained performance; no general buoyancy or reciprocal-energy result transfers automatically. |
| Mainline convergence #838 | Keep the foundation and each feature admission independently attributable. Recheck accepted main, documentation, provenance and all affected runtime inputs at every integration boundary. | Combined-source desktop qualification, actual committed runtime-byte verification and explicit owner acceptance before any merge decision. |

The ordering between independently scoped feature programmes is a recommendation to reduce repeated bridge changes. It does not authorize their admission, rewrite their histories or resolve their feature-specific acceptance requirements.

## Shared files requiring deliberate reconciliation

ObjectShard overlaps fourteen Godot/native implementation paths at the recorded checkpoint. Actual textual conflicts include `godot/scripts/main.gd` and the native binary/provenance pairs, in addition to programme documents. PixelTanks overlaps five implementation paths; its substantive conflicts include `cyber_native_cell_world.hpp` and `workbench_granular_coupling.inc`. PixelFlyers overlaps thirteen implementation paths; its substantive conflicts include `workbench_physics_bridge.gd`, the native World and prepared-liquid headers, granular coupling and native binary/provenance pairs. Megaflora overlaps Main, the prepared-liquid header and the capacity test even though its recorded conflict set is documentary.

For binary/provenance conflicts, build the resulting source. Selecting either parent's library and editing its provenance would break the source-to-runtime contract. Generated Godot cache intersections are not permission to replace application source or retain a donor's stale class inventory.

## Common mechanical contract

Acquire ownership on the main thread for bodies that actually belong to the declared space. A lease has a generation; a reused logical body ID is not authority to command a successor. Retain the explicit compatibility route for matched diagnosis. The evaluator's ordinary Workbench launcher selects production ownership explicitly; this mission does not silently switch accepted main's default.

Submit bounded value commands through `submit_commands`, carrying the current generation, sequence and target completed-step frontier. The owner supports central and application-point forces/impulses, torque, velocity and sleep controls within its admitted domain. Treat admission, dispatch and completed observation as distinct facts. An accepted command envelope is not proof that a physical effect occurred. Check the advance receipt and, when physical effect matters, inspect the detached completed observation or a meaningful mechanical witness.

Only the admitted owner advances its space. Borrowing a shared Main space must not create another private stepping loop. The ObjectShard raw-RID route needs explicit custody alongside Main's stepping authority; it cannot be silently presented as a Node-based cohort registered in the ordinary body roster.

Native samples belong to the body, generation, geometry and mass-property frontier that produced them. Preserve body-origin versus COM transforms and application-point conventions. A delayed response must not apply to changed geometry, authored mass, inertia, mode or local COM merely because an ID still exists. Valid zero-effect responses are consumed normally; the scalar affected-body count is not an admission-row count. Preserve refusal diagnostics and quarantine after partial delivery.

Prepare complete rosters and geometry in detached local storage before committing them. A refused late member must not poison a corrected retry. Retain copied caller-owned arrays rather than allowing later caller mutation to change admitted geometry. Check provider callouts and reentrancy before committing prepared state.

For semantic reconstruction, prepare a fresh compatible owner under one lease, validate the source completed frontier again, and activate only a complete candidate. Retire or explicitly retain custody of every replaced resource. Restoration followed by continued native and mechanical activity is the relevant witness. This is semantic continuation, not bitwise serialization of solver caches, and it does not change existing public save schemas.

## Corrections that supersede local workarounds

The selected backend already carries explicit shape-replacement ownership, retired-object shape-owner handling, query/mass-property readiness and the cooperative deferred-BVH join correction. The completion work adds a same-World fence to pair-contact impulse queries. Consumers must not interpret an impulse from a different World merely because local Rapier handles coincide.

Reassess historical inertia toggles or zero-impulse wake workarounds using the corrected backend and actual first-wrench controls before removing them. A donor test that passes with its workaround still enabled does not establish that removal is safe. CCD experimental branches remain separately attributable until selected, and their supported domain must be carried into each consumer's high-speed fixtures.

## Scope of donor execution

Isolated donor-derived fixtures preserve the original donor assertions while substituting the selected foundation. They are useful mechanical compatibility evidence, with exact source and runtime custody retained by the qualification lane. They do not qualify the wholesale feature programme or supply absent native classes. In particular, the selected foundation does not contain the full `CyberAircraftStructure` population required by the complete aircraft application.

The final admission register is authoritative about which exact source/runtime campaigns passed, failed, remained incomplete or remained unsupported. Hosted Linux and Windows execution do not establish acceptance on the owner's Windows 11, Ryzen 5 5600X and TITAN RTX machine.
