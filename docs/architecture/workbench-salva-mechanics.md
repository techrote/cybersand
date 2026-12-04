---
title: Workbench Salva mechanical qualification register
status: Current
document-kind: reference
scope: Experimental shared-space mechanics, measured native terrain response and retained physical limitations; Draft/HOLD
canonical-for: [workbench-salva-mechanical-qualification]
last-reviewed: 2026-12-04
related-documents: [workbench-salva.md, workbench-hybrid-water.md, ../operations/workbench-salva-evaluation.md]
---

# Workbench Salva mechanical qualification register

Status: **Draft/HOLD**. The numerical gates below execute ordinary Workbench or explicitly identified component fixtures. They do not establish Windows owner acceptance. The integrated application and its native/mechanical runtimes still require the candidate's independent hosted and archive qualification.

## Selected implementation and ownership

The integration keeps Godot 4.7, Godot Rapier 0.35.2, Rapier2D 0.35.1 and Salva2D 0.10.0. The selected addon starts at `172c66f5a88bf1164c2b8cf2d775ed889edefd75` with the existing source-locked production repairs. Reapplying those repairs reproduced the hashes recorded by the selected runtime:

| Patched addon source | SHA-256 |
| --- | --- |
| `src/rapier_wrapper/physics_world.rs` | `1f881b82283d578390977b8e2bd125b6c469543baf3bf295ebb07fceabc06977` |
| `src/bodies/rapier_body.rs` | `1f2037149b0783888903565816eadd7ed41775f3e000f6a4ce72237c450d651b` |
| `src/servers/rapier_physics_server_extra.rs` | `eb066477000594b17476ba7a80097a1195968c56253985f83b9e3b0e5045a44e` |
| `src/servers/rapier_physics_server_impl.rs` | `be71d8b64a4f85dedf92e2b00cceb158c8a6002b61e76d8ac4dc6b2460593c3d` |

The Linux mechanical binary used for these measurements is `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`. Local native tests used the explicitly diagnostic GCC 14.2 extension with the mission's native transaction changes, hash `10e9db18e0ba9f9b4886a6dc58a6b21a99377b43c2d3c47dc504e4060b161bdc`; these runs are not publication custody for the final native DLL or SO.

`workbench_salva_session.gd` is a material owner with no timer or physics process. Its single Fluid2D node belongs to the actual prepared mechanical Workbench World2D. Main admits the native terrain frontier, preflights each coexisting fluid owner, prepares the owners, advances the existing Rapier owner, then publishes completed fluid observations. An actor-free Workbench uses an empty cohort in that same authored native environment. It does not run an independent laboratory World.

The existing native hard-surface chunk rectangles remain the terrain authority. Their original collider bodies and incremental replacement path automatically provide Salva boundaries: the selected addon registers `DynamicContactSampling` for every solid collider. No second terrain collider inventory, per-particle scene nodes or global native-cell layout changes are introduced.

The Salva space constructor scopes the radius setting to creation of that World2D and restores the prior project value immediately. Radius is copied when the backend space is created; changing Fluid2D's presentation property cannot retune an already-created liquid pipeline. Native-only Workbench construction retains its original backend settings and ownership route.

## Timing, forces and the bounded Water profile

Salva 0.10.0's `TimestepManager::compute_substep` returns the whole supplied step. Its CFL subdivision is commented out. The SHA-256 of the authenticated crate is `4192bc60c2e206b7514738fbfbddc2246113442327ffed375c6c1a08032943be`. An assumption that this runtime automatically adapts particle timesteps would be incorrect.

The admitted experimental particle Water profile uses radius **4 native pixels**, reference density **1000**, XSPH viscosity **0.1**, boundary adhesion **0**, and **four shared solver segments per existing 1/60-second interval**. The actual FluidEffect2DViscosityXSPH resource supplies dissipation. Eight-segment and inviscid controls remain reproducible; additional physical material presets are not advertised from these measurements.

The existing exclusive bridge subdivides its interval into equal segments, using a final remainder to preserve duration. The native semantic tick, queued command dispatch, completed mechanical interval counter and detached publication remain at the interval boundaries. Every Rapier body and every Salva population in the space advances through those same segments. There is no second automatic step route. Per-owner segment claims are combined by maximum, so retiring one population cannot remove another population's requirement. Removing the last fluid returns ordinary intervals to one solver call; actor-free Workbench can omit unused mechanical intervals entirely.

Telemetry distinguishes `steps` and `advanced_seconds` from `solver_segment_count`, `solver_segments`, and `particle_segment_requirement`. Four segments do not report four native ticks or four times the elapsed simulation time. `can_prepare_step` reads all service admission predicates without changing counters or prepared frontiers; the host checks both external and hybrid populations before preparing either.

The selected backend advances rigid-body mechanics first and the fluid pipeline second. Fluid forces are transmitted as body impulses after each segment's rigid solve. Their velocity effect is observable at that completion; their pose effect proceeds in the next shared segment. The selected addon also implements convenience `body_apply_force` and `body_apply_torque` as immediate impulses using the **project tick duration**, not the previous supplied segment duration. Dispatching each command once therefore preserves its original full-interval impulse. The matched 1/4/8-segment force fixture verifies this: the same central force produces velocity 1, the offset force then produces velocity 2 and angular velocity -1, and the final impulse produces velocity 3 and angular velocity approximately -0.666667. Each sequence advances exactly 0.05 seconds and consumes each command once.

The selected World's fluid-to-body force coefficient remains **0.00001**. It scales transmitted reaction, rather than static collision sampling. Radius 4 gives nominal particle area `3.2 × 4² = 51.2` native cells. These settings do not establish SI units, native-material physical mass equivalence, or conservative momentum exchange. The hybrid quantity/volume lattice is a separate contract.

## Physical and application evidence

Full numeric receipts, adverse outcomes and raw-log digests are retained in [mechanics-evidence.json](../audits/salva-workbench-integration-001/mechanics-evidence.json). The following tests report scope separately:

| Witness | Scope and outcome |
| --- | --- |
| `test_workbench_salva_session.gd` | Real native geometry plus shared-space component lifecycle: 2,984 checks passed with XSPH 0.1 under both the selected four-segment profile and the eight-segment control. Covers gravity, deferred deletion, exact counts, pending-mutation refusal, value handoff, rebind, complete retirement, native shelf removal and matched dry/wet rotor. Selected-four gravity displacement was 123.521 pixels per half second; all 64 particles crossed below the removed shelf; dry angular velocity stayed zero and wet peak was 4.78657 radians/second. |
| `test_workbench_salva_force_segments.gd` | 113 checks passed. Same force, offset force and impulse effects at 1, 4 and 8 segments; explicit backend-call counts and unchanged duration. |
| `probe_workbench_salva_thin_terrain.gd` | Exact 60-particle owner-action lattice in a native 9-pixel basin. With four segments and XSPH 0.1, all particles remained contained for 600 intervals / 10 simulated seconds. Final Y range 148.75–164.34; late RMS speed 0.521 pixels/second. |
| Closed high-speed control | The same basin with an authored native roof retained all 60 particles for 180 intervals after admission at `(600,600)`, the maximum visible velocity components. Four segments, XSPH 0.1, observed peak speed approximately 1494 pixels/second. |
| Actual Workbench dam | The ordinary environment selector installed native terrain, 272 externally authored particles and an ordinary mechanical barrel. All particles remained upstream for 181 intervals. Erasing 1,740 native gate cells changed terrain revision 10288→12028. After 181 further intervals, 181 particles were downstream; the population remained 272. |
| Actual Workbench waterwheel | The ordinary catalogue's passive, pinned wheel stayed still in both a dry control and a retained upstream-water control. Erasing 736 native gate cells changed terrain revision 9632→10368. The released 120-particle flow produced peak angular velocity 4.684793 radians/second; pin position error was zero and all 120 particles remained owned. |
| Eight-segment application control | Same ordinary dam and wheel passed 99 checks. The wet wheel peak was 5.884096 radians/second, with both zero-drive controls at zero. This retained control does not promise timestep-independent motion. |

The four-segment integrated run passed 105 checks and used `RAYON_NUM_THREADS=1`, recorded explicitly. Both application runs ended naturally with code zero and retired all physics-space leases. They were **headless**: the receipts prove application ownership and mechanics, not framebuffer presentation. The same script has real-display capture points for the retained dam, released dam and driven wheel. The separate routed-input UI test owns camera and pointer gates.

### Retained adverse evidence

The initial inviscid, one-segment shelf specimen did not retain every particle. The exact open owner-action basin also ejected one particle with eight segments and no viscosity. The detailed crossing was above the wall: at interval 64, particle 59 crossed X=40 while Y was approximately -31. It subsequently fell outside the basin. This distinguishes that escape from a demonstrated through-floor failure; it does not establish that all ejecta energy was physically accurate. No failed retention predicate was reclassified as a pass.

Matched genuine XSPH 0.1 retained the unchanged open fixture for 600 intervals at both four and eight segments. The eight-segment late RMS speed was 1.133 pixels/second. The product-facing choice is one measured experimental Water profile, not a catalogue of differentiated physical liquids.

An early mass comparison found that both mass-2 and mass-20 16×16 bodies floated under the selected coefficient and gravity. It **failed** its intended sinking gate and remains adverse calibration evidence. It cannot support a floating-versus-sinking or native physical-mass claim. Any later actual Workbench specimen needs its own completed receipt.

The subsequent **actual Workbench** load probe retained the sinking-to-floor failure. Two ordinary 8×14 passive barrels used the existing mass multipliers 1 and 64, a native removable support and a 704-particle reservoir. Their existing `reference_barrel` gravity scale remained **0.094**; the probe did not replace that model's gravity or add buoyancy. The particle population uses its space gravity, so these bodies do not provide a matched-gravity density calibration. After removing 1,408 native support cells, the light barrel settled near Y=301.25 and the heavier barrel near Y=396.42 after 16 simulated seconds. The native floor began at Y=420; the heavy barrel's expected contact centre was about Y=413. It remained above the floor, so deep immersion was observed but the intended floor-contact gate failed. A matched confirmed-fluid-retirement control then let both bodies fall onto that same native floor (centres Y=416.001 and Y=413.000). All 704 particles remained owned until explicit retirement; after retirement the backend returned to one segment per ordinary interval. This establishes actual fluid support and load-dependent immersion, **not qualified sinking, calibrated density, or a completed vessel model**. `probe_workbench_salva_floating_loads.gd` retains the failed assertion and is deliberately not part of a required passing CI suite. Its ordinary Workbench receipts are preserved alongside the earlier component adverse evidence.

One immediate post-Pause gate plan was invalidated because the native authoring frontier changed before planning completed; no cells were edited. The qualified sequence uses the existing pause-request/acknowledgement serial and a native copy receipt before gate erasure. Invalidated and interrupted exploratory runs remain unqualified. The first force apparatus omitted dynamic roster revision and was correctly refused; the corrected test supplies the field without relaxing production validation.

## Worker participation and practical limits

The authenticated addon places only its rigid-body pipeline inside a dedicated Rayon pool explicitly sized from physical cores. Salva executes outside that pool and its enabled parallel implementation uses the process global Rayon pool. The native cellular worker pool remains separate.

Rayon-core 1.13.0 was recovered with lock-matching checksum `22e18b0f0062d30d4230b2e85ff77fdfe4326feb054b9783a3460d8435c8ab91`. Its builder uses explicit positive `num_threads` before consulting `RAYON_NUM_THREADS`; the environment variable configures a default/global pool. This bounds Salva/global work without changing the explicit Rapier pool size or native workers. Any future unscoped Rayon consumer could also be affected, so the variable is not an exclusively Salva-named setting.

The commander's matched 64-particle diagnostic measured 38.924 ms median whole-space intervals under the default global pool and 10.410 ms with one global Rayon thread, using eight segments and equal physical time. Shared host activity makes these **diagnostic**, not a final envelope. Larger populations, final four-segment timings, hosted distributions and the evaluator profile require their own qualification. Do not infer physical-owner frame rate from these values.

The boundary path covers the native catalogue's **hard-surface capability**. It does not provide reciprocal particle interaction with mobile Sand, Stone or other granular/soft matter merely because those cells are rendered alongside it. Native chemistry, heat and phase changes are not inherited by particle Water. Ordinary non-Salva behavior remains unchanged.

Arbitrary one-cell barriers, extreme jets, unbounded falls, calibrated hydraulic pressure, adaptive regions, enclosed-hull displacement, ObjectShard fragmentation and complete PixelBoats/PixelTanks/PixelFlyers consumers remain outside these mechanics receipts. No invisible buoyancy or rotor-drive force compensates for those gaps. Empty-fluid retirement releases the actual Fluid2D node and its solver-segment claim. Saving authoritative particles still requires a supported contract or useful refusal; these receipts add no persistence.

Authentication is reproducible through selected runtime provenance and `research/rapier-backend-repair-001/build.py`. Relevant upstream files are [physics_world.rs](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/physics_world.rs), [collider.rs](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/collider.rs), [rapier_body.rs](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs), and the exact Salva/Rayon crate archives named by the lock. Production patches alter other behavior in those files; their resulting hashes above, not the unpatched tag alone, identify the tested mechanical implementation.
