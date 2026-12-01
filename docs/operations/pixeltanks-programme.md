---
title: PixelTanks programme
status: Approved design
document-kind: design
scope: PIXELTANKS-GENESIS-001 and evidence-backed continuation
canonical-for: [pixeltanks-programme]
last-reviewed: 2026-12-01
related-documents: [../systems/pixeltanks.md]
---

# PixelTanks

Canonical epic: [#817](https://github.com/techrote/cybersand/issues/817).

## Mandate

Establish PixelTanks as a CyberSand programme for mechanically expressive tracked vehicles and articulated environmental machinery operating on authoritative mutable cellular terrain.

**Mission:** PIXELTANKS-GENESIS-001. **Integration:** `integration/pixeltanks-genesis-001`. **Disposition:** Draft/HOLD; no automatic merge; owner physical Windows evaluation required.

**Accepted baseline:** `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
**Owner target:** Windows 11, Ryzen 5 5600X, TITAN RTX, 1920×1080, compatibility renderer.
**Principal canvases (height × width):** 1024×8192 and 2048×4096.

## Integrated GENESIS scope

GENESIS has an integrated mechanical runtime, native environmental manipulation, articulated equipment and shared laboratories. Application candidate `0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8` passes native, Linux and Windows source qualification. The original portable archive fails before Godot because its launcher requires an unavailable Windows PowerShell Get-FileHash command. Committed launcher revision `1ed1368d6423bff1a1f5d0aeee7d26766a871707` replaces that dependency with the existing verifier's streaming .NET hashing pattern. Its new sealed archive passes independent extraction, actual command launch, cold continuation, all twenty focused cases plus four Workbench regressions/import, dependency resolution and deliberate tamper refusal/restoration. [Download the qualified evaluator](https://github.com/techrote/cybersand/actions/runs/46561020220/artifacts/15446150531).

The [integrated qualification audit](../audits/2026-12-01-pixeltanks-genesis.md) records exact source identities, measured results, route limits and the separate owner gate.

| Domain | Implemented behaviour | Boundary |
|---|---|---|
| Mobility | Sampled spring/damper contact propulsion, physical-wheel and 24-link alternatives, braking, slip/load models, active ride height | Sampled production selected from measured tests; unfinished wheel/link obstacle passages retained as experimental limits |
| Controls | Pump, Unweight, ballast, trim, Brace, Kick, Drop Weight and suspension adjustment | Actual assembly forces/mass properties; no global gravity or transform propulsion |
| Machines | SCOUT, MAMMOTH, TERRAFORMER, EXCAVATOR, ATLAS, AMPHIBIAN, PROTEUS and hinge-connected CENTIPEDE | Distinct geometry, mass, equipment or mechanics |
| Native material | Conservative pushing, native cargo collection/release, persistent redistribution and rut work | Real material/state/temperature custody; no density-compaction or calibrated soil law |
| Equipment | Physical blade, boom/stick/bucket, lifting hook and outriggers | Complete native excavation custody and independent six-mass-unit crane load have executed |
| Recovery | Slack anchor/winch, reel/pay-out, force cap, overload and support-loss lifecycle | Real constraints and two-vehicle recovery; no guaranteed automatic self-righting |
| Shared fleet | Four independent machines and sixteen loose crates/girders in one native World | Continuation, selection and vehicle winching qualified; individual machine deletion not exposed |
| Land/water | Native occupancy-derived hydro force/torque and receipt-gated water thrust | Actual dry–wet–dry passage passed; continuous fluid momentum feedback remains absent |
| Worlds | Eight canvas choices, twelve-region Traverse, terraced Ascent, six compact labs and amphibious course | Both principal eight-million-cell worlds complete 7,440 ticks, including 7,200 uninterrupted drive ticks, remote support and full save/reopen; observed route limits remain explicit |
| Workshop | Native painting, selection, camera/map, object/fleet placement, versioned JSON authoring | Exclusive manually stepped World; does not migrate an open asynchronous Workbench session |
| Physics Lab | Sixteen shared input schedules, six bounded graph modes, observations, pause/step/slow/reset and export | Effects asserted separately from completion; unavailable reaction forces not fabricated |
| Continuation | Native cells/cargo, fleet/selection, loose/detached bodies, mass properties, equipment targets and camera | Fresh-owner adoption and worker-budget persistence; live hooks/tethers release and solver caches are not serialized |
| Evaluation | Exact source-built Linux/Windows native binaries, retained regressions, portable launcher and extraction gate | Packaging requires passing Windows evidence; physical owner acceptance remains mandatory |

## Established evidence

- [Final source campaign](https://github.com/techrote/cybersand/actions/runs/46553340580): native core 192; mechanical terrain 4,328 assertions each release/sanitizer; hydro 117. Both source platforms pass twenty focused application cases, four retained Workbench regressions and import.
- Runtime 190 checks / 23,048 coupled ticks, tracks 365 / 29,917 bare-Rapier ticks, laboratory schedules 81 / 16,080, active four-machine endurance 400 / 18,240 and worker equivalence/continuation 29 / 1,380 pass on both platforms.
- [Final terrain/conservation evidence](../../evidence/pixeltanks/genesis-terrain-final-0d33fd5.json), [mobility](../systems/pixeltanks-mobility.md), [equipment qualification](../research/pixeltanks-genesis-001/equipment-qualification.md) and [complete audit](../audits/2026-12-01-pixeltanks-genesis.md) state original observations and limits.
- Endurance conserves the complete initial Sand inventory on each host: Linux 7,058 grains with 196 collection/release cell transfers and 5,187 relocations; Windows 7,051 with 200 collection/release cell transfers and 3,884 relocations. Midpoint retirement/reconstruction preserves exact CYPS bytes and cargo; scheduled dumps leave the endurance checkpoint's cargo empty, while separate loaded fleet and excavator witnesses cover loaded continuation.
- Each principal world completes 7,440 actual ticks and complete save/reopen. Sampled SCOUT driving at 0.8 with Brace held stalls near x=1,480 Traverse and x=977 Ascent. These are retained route limits, not full-route passes.
- Actual normal rendered callbacks at 1920×1080: Linux compact/Traverse/Ascent 19.09/5.32/18.29 FPS with 60.03/41.98/59.97 semantic steps/s; Windows software ANGLE 31.13/19.41/30.88 FPS with 60.01/59.86/59.90 steps/s. Hosted software values do not predict owner GPU performance.
- Paired one/four-worker native medians change 13.668→8.539 ms on Linux and 7.992→4.852 ms on Windows, with matching live state/pose and exact 50,455,172-byte CYPS/cargo reopening. One remains the default.
- [Launcher revision qualification](https://github.com/techrote/cybersand/actions/runs/46561020220) preserves runtime build identity and records the committed launcher byte delta. The freshly extracted package passes every listed gate; exact digests and the separate result are retained in the integrated audit.

## Engineering lanes and execution

The principal owns integration, runtime, Workshop, worlds/camera/persistence, programme, hosted qualification and evaluator. A owns tracks/suspension/drivetrain/mass controls. B owns native material/cargo/conservation/regional terrain integration. C owns powered equipment/constraints/recovery/apparatus.

Exactly three actual concurrent subagents were launched and retained. Initial local cloning encountered full storage and the executor became unavailable before implementation writes. Connector-backed Git development and hosted execution recovered the mission. Every result names the source actually executed; local execution is not claimed.

## Architecture decisions

The [mechanical contract](https://github.com/techrote/cybersand/blob/integration/pixeltanks-genesis-001/docs/systems/pixeltanks.md) defines ownership, step ordering and persistence. The [baseline manifest](https://github.com/techrote/cybersand/blob/integration/pixeltanks-genesis-001/tools/pixeltanks/baseline.json) records inherited facilities, concurrent programmes and narrow hydro reuse.

Native cells remain authoritative. Physics stays on the main thread. Regional collider changes preserve unchanged chunks. Equipment cargo has explicit native bank identity. Four machines share the actual World and clock; only the selected machine receives transient user input. Parked machinery continues physical simulation.

Production uses sampled suspension because current witnesses show useful braking/obstacle progress at low body and constraint cost. Physical wheels and linked tracks remain comparison/stress tiers with observed deficits documented. The linked belt does not claim toothed sprocket contact.

A narrow stateless hydro accumulator/sampling path was reused from Pixelboats source `13b63bd868f63c13fa109b9868dae105249ae80e`, integrated behind mechanical-only admission and source-built conservation/receipt tests. The wider framework and concurrent research branches were not imported.

## Continuation programme

The missions below retain work remaining after GENESIS. Existing systems are inputs, not tasks to recreate.

### PIXELTANKS-TERRAMECHANICS-001

**Existing/context:** `pixeltanks_terrain.gd`, `pixeltanks_terrain_adapter.inc`, `workbench_granular_coupling.inc`; real conservative material transfer, loading-dependent bounded displacement, cargo banks, replay rejection and regional invalidation.

**Remaining objective/value:** Calibrate support, ground pressure/sinkage and persistent rut depth across documented granular classes. Add cohesive/wet soil and compaction only with explicit native state/custody. RawClay currently supplies hard support, not mud.

**Dependencies/qualification:** Material Renaissance state/codec decisions and sampled contact loads. Require matched same-seed loading/traversal trials, World-plus-cargo conservation, profiles, repeated passes and timing distributions. Existing redistribution evidence does not establish a calibrated soil law.

### PIXELTANKS-MANOEUVRES-001

**Existing/context:** vehicle controller, articulated wrapper and equipment tethers implement all primary loading/mass controls and recovery actions.

**Remaining objective/value:** Tune response on owner hardware, establish repeatable self-righting techniques and add low-speed/freewheel modes only where mechanically distinct. Improve payload/trim authoring beyond preset ballast increments.

**Dependencies/qualification:** Stable controller/material evidence; repeated slopes, overturned starts, maximum admitted mass/trim, loaded recovery and held-input lifecycle. Actual winching passes, but universal self-righting and target-hardware handling do not.

### PIXELTANKS-ARTICULATION-001

**Existing/context:** `pixeltanks_equipment.gd` and `pixeltanks_articulated_vehicle.gd` provide limited joints, bounded motor effort, load-aware machinery and CENTIPEDE.

**Remaining objective/value:** Derive reusable attachment/actuator composition from those concrete systems; extend chassis sections and prismatic mechanisms. Expose true solver reactions if the pinned backend offers a stable API.

**Dependencies/qualification:** Rapier capability and ownership contracts; combined gravity/load changes, joint-limit reach, payloads, support failure and exact body/joint retirement. Current applied-effort telemetry is not a solver reaction measurement.

### PIXELTANKS-ENGINEERING-001

**Existing/context:** functional bulldozer, complete native excavation cycle, lifting hook, loose girders and a terrain-water drainage witness.

**Remaining objective/value:** Improve reach and operating ergonomics; implement contact-based grapple jaws, dedicated trencher and transported/deployed bridge apparatus. A loose girder is not a bridge-layer vehicle.

**Dependencies/qualification:** Powered equipment and bounded native custody; complete dig/carry/release, route preparation followed by traversal, drainage with conserved Water, payload stability and lifecycle. Those additional apparatus have no implementation claim yet.

### PIXELTANKS-WORLD-001

**Existing/context:** selectable canvases, Traverse/Ascent, local render/collider updates, navigation and native saved terrain.

**Remaining objective/value:** Complete both principal routes, refine engineering opportunities/recovery landmarks, qualify the 16,777,216-position stretch world and sustain remote-region operation. Preserve intentional challenges while removing accidental impassable starts.

**Dependencies/qualification:** Runtime/tools and owner performance budget; complete route logs, remote edits, full principal-size continuation, offscreen machines and memory/timing trends. Current unassisted drive evidence stops at the Traverse block beginning x=1,500 and the Ascent grade change near x=980. Qualify route preparation and available recovery controls there, then complete the remaining route.

### PIXELTANKS-PHYSLAB-001

**Existing/context:** three fidelity tiers, sixteen shared experiments, effect assertions, observations/overlays and export.

**Remaining objective/value:** Improve physical wheel/track climbing, tension/slack and sprocket engagement; add available contact/constraint measurements and comparative plotting. Keep linked cost optional.

**Dependencies/qualification:** Pinned Rapier APIs and current baselines; identical geometry/input trials for drive/brake/stair/gap/slope/drop, body/joint/contact cost and prolonged stability. Current unfinished wheel/link obstacle passages and differing cost are retained evidence motivating the work; an unfinished timed climb is not necessarily a stationary stall.

### PIXELTANKS-AMPHIBIOUS-001

**Existing/context:** actual AMPHIBIAN land–water–land passage, occupancy buoyancy/drag, gated thrust, fixed fluid gravity under Pump and Water conservation through topology/continuation.

**Remaining objective/value:** Improve hull pitch and shore control; cross-check hydro calibration with Pixelboats; add reciprocal fluid momentum exchange only if Water gains that representation. Expand to loaded/flowing-water passages.

**Dependencies/qualification:** Water/Pixelboats semantics and COM conventions; matched immersion/load, currents/shores, inventory, force/torque balance and receipt/session fencing. Current zero-flow proxy and visible bobbing remain limits.

### PIXELTANKS-AUTHORING-001

**Existing/context:** versioned validated JSON, rebuild controls, safe fleet/object spawning and native painting.

**Remaining objective/value:** Visual component/attachment editor, equipment attach/detach and individual machine removal; connect with ordinary Workbench tooling. An open asynchronous World needs an explicit ownership handoff.

**Dependencies/qualification:** Composition and transactional reconstruction; malformed definitions, bounds, repeated rebuild, compatibility and no orphaned constraints. Current configuration editor is useful but is not a general mechanical graph editor.

### PIXELTANKS-RENAISSANCE-001

**Existing/context:** integrated Draft PR, source/native identity, Linux/Windows qualification and portable evaluator gate.

**Remaining objective/value:** Incorporate owner feedback, optimize measured native/collider/render bottlenecks, polish operation/visuals and close release/lifecycle gaps.

**Dependencies/qualification:** Actual sealed-candidate owner assessment; target-hardware semantic/render throughput, packaged execution, sustained fleet sessions and regressions. Hosted execution cannot substitute for owner physical acceptance.

## Disposition

**Recommendation: GENESIS ACCEPTABLE WITH LIMITATIONS.** The integrated runtime and independently extracted Windows evaluator are suitable for owner evaluation. Principal route completion, alternative-track obstacle handling, calibrated terramechanics, full energy/momentum coupling and owner hardware performance remain explicit limitations.

Principal Draft PR: [#818](https://github.com/techrote/cybersand/pull/818). No automatic merge is authorized. Closeout must distinguish implemented, automatically qualified, physically qualified, experimental, partial and absent capabilities. Owner Windows evaluation remains required even if all hosted checks pass.
