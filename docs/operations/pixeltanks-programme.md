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

GENESIS contains a shared mechanical runtime, articulated machinery and native environmental modification. Implementation and qualification remain distinct. Source `797d72b4341bec2b1a8e122191d004664a9aba5e` passed every Linux focused case except the anchored-load experiment: its controls approached the anchor and correctly left the cable slack. Candidate `3cc2881d744ca4e4e1ad0e4d6bda86c66b0e9403` corrects that shared schedule and extends continuation, material-loading and failure qualification. Its results must be read before claiming those additions passed.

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
| Worlds | Eight canvas choices, twelve-region Traverse, terraced Ascent, six compact labs and amphibious course | Both principal eight-million-cell worlds driven for 2,580 actual ticks each; complete routes remain unqualified |
| Workshop | Native painting, selection, camera/map, object/fleet placement, versioned JSON authoring | Exclusive manually stepped World; does not migrate an open asynchronous Workbench session |
| Physics Lab | Sixteen shared input schedules, observations, bounded graph/history, pause/step/slow/reset and export | Effects asserted separately from completion; unavailable reaction forces not fabricated |
| Continuation | Native cells/cargo, fleet/selection, loose/detached bodies, mass properties, equipment targets and camera | Fresh-owner adoption; live hooks/tethers release and solver caches are not serialized |
| Evaluation | Exact source-built Linux/Windows native binaries, retained regressions, portable launcher and extraction gate | Packaging requires passing Windows evidence; physical owner acceptance remains mandatory |

## Established evidence

- [Mobility contract](../systems/pixeltanks-mobility.md), [track witnesses](../audits/2026-11-30-pixeltanks-genesis/tracks-established.json), [native amphibian record](../audits/2026-11-30-pixeltanks-genesis/amphibian-native.json).
- [Native terrain/hydro/cargo evidence](../../evidence/pixeltanks/genesis-terrain-hydro-cargo-797d72b.json), [earlier Windows population evidence](../../evidence/pixeltanks/genesis-terrain-population-d490698.json), [terrain contract](../systems/pixeltanks-terrain.md).
- [Equipment contract](../systems/pixeltanks-equipment.md) and [development evidence](../research/pixeltanks-genesis-001/equipment-development-evidence.json).
- [Source3 campaign](https://github.com/techrote/cybersand/actions/runs/46537128064): 192 native core tests, 4,328 mechanical assertions each in release/sanitizer, 117 pure hydro checks. Linux runtime 160 checks/13,328 ticks, fleet 49/1,201, native amphibian 33/2,547 and two loaded-excavator custody 74/720.
- [Candidate4 campaign](https://github.com/techrote/cybersand/actions/runs/46539914702): additional offscreen machines, complete principal-world save/reopen, loading/rut trials, support-loss crane stress, maximum authored mass continuation and rendered machinery views. Outcome is not predeclared.

The source3 Traverse drive progressed 819.69 cells in 2,400 driven ticks, with Linux semantic-step p50/p95/p99 of 11.484/11.914/12.775 ms. The revised lower Ascent progressed 772.90 cells and passed an actual vertical-rise gate, with 1.039/1.096/1.245 ms. These are hosted transaction timings, not owner GPU performance or complete-route qualification.

## Engineering lanes and execution

The principal owns integration, runtime, Workshop, worlds/camera/persistence, programme, hosted qualification and evaluator. A owns tracks/suspension/drivetrain/mass controls. B owns native material/cargo/conservation/regional terrain integration. C owns powered equipment/constraints/recovery/apparatus.

Exactly three actual concurrent subagents were launched and retained. Initial local cloning encountered full storage and the executor became unavailable before implementation writes. Connector-backed Git development and hosted execution recovered the mission. Every result names the source actually executed; local execution is not claimed.

## Architecture decisions

The [mechanical contract](../systems/pixeltanks.md) defines ownership, step ordering and persistence. The [baseline manifest](../../tools/pixeltanks/baseline.json) records inherited facilities, concurrent programmes and narrow hydro reuse.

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

**Dependencies/qualification:** Runtime/tools and owner performance budget; complete route logs, remote edits, full principal-size continuation, offscreen machines and memory/timing trends. Current drive evidence covers an initial segment, not complete traversability.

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

Principal Draft PR: [#818](https://github.com/techrote/cybersand/pull/818). No automatic merge is authorized. Closeout must distinguish implemented, automatically qualified, physically qualified, experimental, partial and absent capabilities. Owner Windows evaluation remains required even if all hosted checks pass.
