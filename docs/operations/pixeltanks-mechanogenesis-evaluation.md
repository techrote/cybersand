---
title: PixelTanks Mechanogenesis owner guide
status: Current
document-kind: guide
scope: Ordinary second-generation tracked machinery, operator controls and physical owner evaluation
canonical-for: [pixeltanks-mechanogenesis-owner-guide]
last-reviewed: 2026-12-02
related-documents: [pixeltanks-evaluation.md, ../research/pixeltanks-mechanogenesis-001/locomotion.md]
---

# PixelTanks Mechanogenesis — owner guide

Status: **Draft/HOLD. Physical Windows acceptance is outstanding.**

The selected locomotion uses raycast suspension and finite virtual traction. It does not simulate a continuous physical track belt. Native World owns cells, terrain changes and cargo; the retained repaired Rapier runtime owns rigid bodies and articulated mechanisms.

## Start

Extract the entire archive into a new directory. Double-click **Open PixelTanks.cmd**. No Python, Godot installation, development toolchain or predecessor evaluator is needed. Keep the files together. The launcher verifies the sealed payload, makes an isolated runnable copy and puts saves and logs in a source-specific Windows profile. Existing CyberSand saves are not modified.

The Expedition opens paused. Press **P** to run. **F1** opens the operator reference and pauses; close it and press P to resume. Other launchers open Quarry Works, Floodplain, Vertical Frontier, Mechanical Proving Ground, Open Sandbox, Track Lab and Machinery Lab. These scenario and vehicle choices are also inside the Workshop. **Build selected world** replaces the scene; save a valued landscape first.

## First environmental job

1. Start the Expedition with the Excavator. Drive right with D toward the borrow bank; brake with S in drive mode or Down in either mode.
2. Stop near the bank and press O to deploy the physical outriggers. Let the feet settle. An unbraced machine can pitch under a loaded boom.
3. Press Tab for equipment control. W/S moves the boom, A/D the stick and Q/E the bucket. Select equipment camera framing and use mouse-wheel zoom.
4. Lower the cutting mouth into loose matter. Hold M to collect. The HUD counts native cargo; the bucket acquires corresponding physical mass.
5. Raise the load, stow supports before driving, and move to the receiving area. N deposits the carried cells at the mouth. A blocked destination can delay unloading; move into clear space.
6. Pause and save. Reopen to inspect the altered terrain, cargo, equipment configuration and soil history. Reconstruction resumes paused.

Actuator and support efforts are finite. Saturated equipment can stall; stability remains an operating constraint. The blade relocates admitted loose material and does not silently delete rock.

## Controls

| Action | Control |
| --- | --- |
| Forward / reverse | D / A, or right / left arrows |
| Brake and hill hold | S in drive mode; down arrow in either mode |
| Pump / Unweight | Ctrl / Space |
| Brace | Shift |
| Suspension trim | Q / E in drive mode |
| Raise / lower ride height | R / T |
| Bounded suspension Kick | F |
| Release fitted ballast | G, when carried |
| Drive / equipment mode | Tab |
| Boom / stick / bucket | W/S, A/D, Q/E in equipment mode |
| Dig, blade work or hook | M |
| Deposit cargo or release hook | N |
| Deploy / stow outriggers | O |
| Recenter blade grade plane | L |
| Terrain anchor / object winch | Aim mouse + X / C |
| Retract / extend tether | V / Z |
| Release active tether | Repeat X or C |
| Pause / one coupled step | P / period |
| Cancel placement and pause | Escape |
| Zoom / free inspection | Wheel / middle drag |
| Return to chassis camera | Home |
| Equipment framing | Camera menu |
| Engineering readings | F3 |
| Operator reference | F1 |

Suspension manoeuvres do not grant airborne traction. Legacy laboratory ballast cycling is not a mass source in raycast mode. A drawn tether presents a finite force law; it is not a segmented physical rope.

## Landscapes and fleet

| Landscape | Recommended canvas, height × width | Work |
| --- | --- | --- |
| Mechanogenesis Expedition | 1024 × 8192 | Long continuous foothills, loose banks, quarry, crossing and far works |
| Quarry Works | 1024 × 4096 | Digging, carrying, deposition and haul ramps |
| Floodplain Engineering | 1024 × 4096 | Sediment approaches, real water and machinery support |
| Vertical Frontier | 2048 × 4096 | Long climbs, terraces and visible anchor surfaces |
| Mechanical Proving Ground | 512 × 1024 | Controlled steps, loose beds and braking surfaces |
| Open Sandbox | 1024 × 2048 | Native material painting and individual challenges |

Use **Add chosen vehicle**, then click enough clear space for its complete equipment. Four active machines share one World. The fleet picker changes the controlled machine; unattended machines remain physically present. Place object adds an independent crate or girder for recovery and lifting. The map strip changes camera position without teleporting a machine.

The established Scout, Mammoth, Terraformer, Excavator, Atlas, Proteus, Centipede and Amphibian names remain. They differ in mass, geometry, suspension, speed, drive capacity and equipment. Scout explores; Terraformer moves loose material; Excavator owns native cargo; Atlas provides lifting and supports. Amphibious operation remains experimental.

## Continuity and diagnostic meaning

Save/reopen retains native material and cargo, mechanical poses and motion, equipment targets, support deployment and bounded soil history. Constraint reconstruction releases live recovery tethers and hooks. Rapier solver caches are not serialized; identical future trajectories are not promised. Invalid native/soil bindings are refused instead of silently discarding history.

The native terrain transaction admits at most four assemblies and six stations per assembly, with a shared ceiling of 24,576 examinations and 48 cell moves per turn. Soil history is sparse and bounded. Budget-limited observations are identified as incomplete; they are not full traction estimates. The World remains resident and no per-machine World copies are created.

Use F3 for native, physical and complete-step costs, contact/slip estimates, actuator states, cargo and traces. Rendered FPS is distinct from simulation progress. Hosted software rendering does not predict the owner's TITAN RTX performance. Pressure, torque and power are authored game-unit models, not SI-calibrated engineering predictions.

## Owner evaluation

Check cold launch from a folder containing spaces, responsive controls at 1920×1080 Compatibility rendering, terrain traversal, supported excavation, cargo transport and deposition, self-recovery, multiple machines, save/reopen and repeated scene replacement. Try both precise low-speed work and energetic suspension manoeuvres. Record the source shown by the launcher, scenario, machine, controls and exported session log for a defect.

Only the owner can supply physical Windows acceptance. Keep this candidate Draft/HOLD until that evaluation is complete. Do not treat hosted execution or these instructions as acceptance.
