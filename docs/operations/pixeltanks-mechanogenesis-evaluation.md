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

Use **Open Quarry Works.cmd**, or choose Quarry Works and Excavator, then Build selected world. The first job uses the upper borrow bank and the level receiving area west of it. The deeper quarry and its loaded climbs remain harder routes.

1. Press **P**, hold **Down**, deploy **O** and choose **Carry pose**. Let the supported mechanism fold up, then press O again and wait for the feet to stow. Carry, Cut and Deep cut request finite actuator motion; they do not teleport equipment.
2. Press **Tab** for drive mode. Drive right toward the Borrow pit marker. Use **Precision drive** for the last approach and stop at approximately **x340**, with the bank in reach. F3 exposes position if you want to reproduce the qualification route precisely.
3. Hold **Down**, deploy **O**, and let both feet settle. Choose **Cut pose**, then hold **M** until the HUD reports a payload. The ordinary qualified route captured 48 actual native sand cells. Manual W/S, A/D and Q/E adjustment cancels a preset; Deep cut is intended for a lower working face.
4. Release M and choose **Carry pose**. Keep braking and supporting the chassis until the load clears the bank. The demonstrated lift raised the cutting mouth about 67 cells while retaining all cargo.
5. Stow the feet with O. Press Tab for drive, keep **Precision drive** on, and reverse with **A + Shift** to the open receiving area around **x130**. Shift braces the suspension during the slow loaded move. The demonstrated route transported the payload more than 210 cells. The depot wall farther left is an actual obstruction.
6. Stop with Down, deploy O, and wait for support, then choose **Place pose** to move the mouth clear of the chassis. Hold **N** to deposit. The demonstration returned every captured cell to the terrain: 39,943 sand cells before and after the full job. A blocked mouth delays unloading; move the mechanism to clear space instead of expecting matter to disappear.
7. Pause, choose **Save continuation**, then **Reopen**. The altered terrain, cargo custody, equipment configuration and soil history reconstruct paused. Live recovery tethers and hooks release during reconstruction.

This procedure was exercised through the ordinary graphical Workshop's input/control paths, with actual native and Rapier steps. It does not substitute for physical owner evaluation of handling or GPU performance.

The Scout now builds its requested track speed over one second, giving a controlled full-demand departure. **Precision drive** remains useful for deliberate positioning and difficult approaches. An intermediate faster-demand tipping failure remains in the development record. At the first loose bank, hold **Ctrl + D** from roughly x320 through x500 to crouch the real suspension, then release Ctrl once beyond the bank. Raising the ride height or driving without the manoeuvre can leave this lightweight chassis pitched against the face. The route remains a physical challenge.

Actuator and support efforts are finite. Saturated equipment can stall; stability remains an operating constraint. The blade relocates admitted loose material and does not silently delete rock.

## Blade work and independent lifting

For blade work, choose **Terraformer** in Quarry Works. Use Equipment mode and S to raise the blade before approaching the borrow bank around x355. Stop, use W to lower the blade into the working face, then press **L** to set a grade plane at its actual tip. Switch to Drive, enable Precision drive, and hold **D + M** to advance and move material. The grade plane stays in the World until you deliberately recenter it. The repeated ordinary control fixture advanced about 88 cells through this bank while acknowledging 193 native pushes. Blocked attempts remained explicit rather than silently removing material. All original material quantities survived work and continuation.

For a first crane lift, choose **Atlas** in Mechanical Proving Ground. Brake with Down, deploy O, and place an ordinary mass-2 cargo crate in clear space under the hook (approximately x220, y361 in the default scene). Use Equipment mode to lower the head with W; press **M** when the hook reaches the object. Raise with **S**, and use A/Q to fold the stick and head while keeping the feet down. The qualified compact target was approximately -1.35, 1.06, -0.79 on the three actuator readings, reached through the normal keys. The supported lift raised the crate about 28 cells. Press **N** to release: the same independent object falls under gravity and remains after crane retirement. Save/Reopen also retains the object but releases the live hook. This mass-2 witness does not rate every load up to the configurable hook limit.

## Recovery and longer exploration

For powered recovery, aim at a reachable firm surface with a useful pulling direction, press **C**, then hold **V** to shorten the line while applying careful drive. The mouse aims from the physical socket. Press C again to release, let the key up, then choose another attachment if needed. X deploys a passive terrain anchor; it does not operate the winch motor. A short line to ground immediately below an obstacle can pull the machine into the obstacle.

The deeper Quarry route has a qualified supported cut around x620, followed by a loaded climb to the upper bank around x400 using three actual powered terrain attachments. Use the compact Carry pose, stow supports for travel, Precision reverse plus Shift, and aim roughly 160 cells uphill. The operation carried 58 native cells, preserved all 39,943 sand cells and reached the winch's finite power limit during the last pull. Its unassisted version remains outside the demonstrated envelope. Stop, deploy supports and position the mouth clear of the chassis before unloading.

A Scout has also completed more than 3,440 cells of continuous Expedition travel, using Pump at the first borrow bank and powered terrain attachments around the later dune and escarpment. The full-demand route reached x3600.48 and continued after reconstruction to x3670.13. The original distance and pitch requirements remain mandatory; the earlier Precision-development run is additional operating evidence. Save/Reopen at the far position preserves it across subsequent scene frames, and actual driving continues from there. This demonstrates a sustained route through the large world; it is not a claim that every route or the entire map is traversable without engineering work.

## Controls

| Action | Control |
| --- | --- |
| Forward / reverse | D / A, or right / left arrows |
| Low-speed positioning | Precision drive button, quarter drive demand |
| Brake and hill hold | S in drive mode; down arrow in either mode |
| Pump / Unweight | Ctrl / Space |
| Brace | Shift |
| Suspension trim | Q / E in drive mode |
| Raise / lower ride height | R / T |
| Bounded suspension Kick | F |
| Release fitted ballast | G, when carried |
| Drive / equipment mode | Tab |
| Boom / stick / bucket | W/S, A/D, Q/E in equipment mode |
| Excavator positioning | Carry pose / Cut pose / Place pose / Deep cut buttons; manual axes cancel |
| Dig, blade work or hook | M |
| Deposit cargo or release hook | N |
| Deploy / stow outriggers | O |
| Recenter blade grade plane | L |
| Passive terrain anchor / powered terrain-or-object winch | Aim mouse + X / C |
| Retract / extend powered winch | V / Z |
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

The Native ground section identifies admitted stations, actual cell examinations and relocations, retained history storage, recovery work and incomplete soil metrics. Work marked limited or deferred has not completed every requested deformation. It does not imply lost matter. Contact readings after construction or reconstruction wait for the next completed physical turn instead of reporting an unmeasured zero as a support failure. Large landscape selection defaults to up to four native workers (bounded by available processors); compact proving and sandbox canvases default to one. This follows matched local workloads, not an owner-machine optimum claim. Native workers can be adjusted in F3 and applied with the explicit rebuild button; save the current World before rebuilding. Loaded or restored settings retain their explicit worker count.

## Owner evaluation

Check cold launch from a folder containing spaces, responsive controls at 1920×1080 Compatibility rendering, terrain traversal, supported excavation, cargo transport and deposition, self-recovery, multiple machines, save/reopen and repeated scene replacement. Try both precise low-speed work and energetic suspension manoeuvres. Record the source shown by the launcher, scenario, machine, controls and exported session log for a defect.

Only the owner can supply physical Windows acceptance. Keep this candidate Draft/HOLD until that evaluation is complete. Do not treat hosted execution or these instructions as acceptance.
