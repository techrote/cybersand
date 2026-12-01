---
title: PixelTanks Windows owner evaluation
status: Approved design
document-kind: guide
scope: PixelTanks Draft/HOLD evaluator and physical owner acceptance
canonical-for: [pixeltanks-owner-evaluation]
last-reviewed: 2026-12-01
related-documents: [pixeltanks-programme.md, ../systems/pixeltanks.md]
---

# PixelTanks Windows owner evaluation

**Disposition: Draft / HOLD. Owner physical evaluation is required.**

The Mechanical Workshop is accessible through the ordinary CyberSand launcher
and Shared Workbench. It uses the native cellular World and Rapier mechanical
bodies in one explicitly stepped session. The ordinary asynchronous Shared
Workbench remains a separate scene; its open world is not transferred.

## Open the evaluator

[Download the qualified evaluator](https://github.com/techrote/cybersand/actions/runs/46561020220/artifacts/15446150531). Extract the Actions download, then extract its complete **CyberSand-PixelTanks-Windows.zip** and double-click **Open PixelTanks.cmd**.
Keep its included files together. The launcher verifies the sealed files, creates
a temporary runnable copy, imports with the bundled pinned Godot and opens the
compatibility renderer. No Python or manual dependency installation is needed.

Application/native source is `0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8`; the launcher-only revision is `1ed1368d6423bff1a1f5d0aeee7d26766a871707`. The candidate manifest preserves both identities, tree and native runtime
digest. The adjacent archive receipt records the ZIP digest. Automated
qualification belongs to that candidate and does not constitute owner acceptance.

Target hardware: Windows 11, Ryzen 5 5600X, TITAN RTX, 1920×1080.
Hosted CI timing does not predict performance on that hardware.

Inner ZIP SHA256: `c921ab35703795b2207592ef1089ded58ffa5c35e0cdde2bbc23e1b1b3bcdcd9`.
Manifest SHA256: `9f564585f886f7deb9dede626d57a4a886029d084371a643b502e1785b55c9de`.
The [integrated audit](../audits/2026-12-01-pixeltanks-genesis.md) records independent extracted execution, retained failures and the exact component provenance.

## First drive

The Workshop starts paused. Select vehicle, architecture, laboratory and canvas,
then **Build selected world**. Press **P** to play/pause; **.** advances one complete
semantic step while paused. Slow mode runs one step per four physics frames.
Sampled suspension applies spring, damping and contact-limited propulsion forces.
The alternatives use suspended physical wheels or twenty-four physical track links.
The linked belt is a laboratory workload. None claims independent left/right yaw.

| Action | Control |
|---|---|
| Drive / reverse | D / A, or Right / Left |
| Brake | S / Down |
| Pump / Unweight | Left Ctrl / Space |
| Add ballast | B |
| Fore/aft trim | Q / E |
| Brace / torque burst | Left Shift / F |
| Drop physical ballast | G |
| Suspension height | R / T |
| Anchor / winch (aim mouse) | X / C |
| Pay out / reel cable | Z / V |
| Outriggers | O |
| Driving / equipment mode | Tab |
| Boom / stick / bucket in equipment mode | W/S / A/D / Q/E |
| Dig or attach crane hook / release | M / N |
| Pause / single step | P / . |
| Cancel experiment and pause | Escape |
| Feature menu | F2 |

Ctrl and Space together select neutral loading. Pump and Unweight change assembly
gravity loading; ballast changes actual mass. Focus loss, pause and reconstruction
clear held actions. Release all keys before resuming.

## Machinery and terrain

SCOUT is lightweight. MAMMOTH has heavier mass and drivetrain. TERRAFORMER carries
a powered blade. EXCAVATOR has physical boom, stick and bucket parts. ATLAS has a
powered lifting apparatus and hook. PROTEUS exposes active-suspension parameters.
CENTIPEDE joins two independently suspended drive sections through a real hinge.
AMPHIBIAN is an experimental land/water profile; use its transition laboratory and
consult the exact candidate results before treating water passage as qualified.
Configuration is versioned, with explicit body and constraint ownership.

For a quick equipment demonstration, select **Excavation**, **Bulldozing** or
**Crane Load** in the experiment picker and press **Run experiment**. The normal
runtime performs the declared controls. Pause to inspect the result, then use
**Tab** and the shown joint controls to continue manually. Crane Load authors an
independent crate before motion; the hook lifts it through a real joint.

The blade redistributes eligible granular cells into nearby available positions.
The bucket transfers bounded native-owned granular parcels, retains them during
transport, and releases into available cells. Hard terrain and water are not
silently deleted. Cargo retains material state and temperature. Material momentum,
support and pressure remain documented approximations, not a calibrated soil model.

**Paint terrain** authors actual Sand, ReinforcedConcrete, Stone, Water, Ice or RawClay. Left mouse
paints; right mouse erases. Authoring intentionally creates/removes cells, unlike
conservative machinery. Turn painting off before driving. Terrain colliders are
updated before the next physical step.

## Multiple machines and cargo

Choose a model and **Add chosen vehicle**, then click clear space above the
terrain. Up to four machines share the same World. Use the numbered fleet picker
to take control; parked machines retain suspension, powered equipment and native
interaction. Aim a recovery winch at another crawler. Rebuilding or resetting
creates a new World; individual fleet removal is not provided.

Choose a cargo crate, heavy crate or girder and **Place object**. Click clear
space to author an independent physical object. The crane can attach eligible
loose objects and dropped weights; another active vehicle's chassis remains
a winch target rather than a standalone crane payload. Sixteen loose objects
are allowed. A girder can be moved physically; a bridge-layer vehicle and
automatic bridge placement are not implemented.

## Evaluation sequence

| Test | Assess |
|---|---|
| A — Mobility | Support, acceleration, reverse, braking, stairs and camera |
| B — Architectures | Sampled versus physical suspension and obstacle limits |
| C — Soft terrain | Slip, displacement, persistent ruts and repeated traversal |
| D — Loading | Ctrl/Space compression, reduced loading and contact transitions |
| E — Mass/suspension | Ballast, trim, ride height and physical payload release |
| F — Recovery | Anchor, winch, overload and removal of attachment support |
| G — Engineering | Blade pushing; bucket collection/transport/release; hook attachment |
| H — Exploration | Traverse at 1024 h × 8192 w; Ascent at 2048 h × 4096 w |
| I — Authoring | Modify native terrain and immediately drive over changes |
| J — Persistence | Save paused, close, reopen and inspect terrain and machinery |
| K — Physics Lab | Parameters, overlays, telemetry, experiments and logs |

Middle-drag pans. The strip map inspects distant regions. Camera position does not
disable offscreen simulation. Large-world construction and automated initial-route runs are distinct from qualification of full-world traversal. The 7,200-tick unassisted drives stop near x=1,480 at the Traverse's first eight-cell hard block and near x=977 at the Ascent's steeper grade transition. Bodies remain finite and supported. Loading, ride height, winching and terrain engineering are available for owner experiments; successful full-route recovery is not yet established.

## Physics Lab

Parameters marked **apply on rebuild** construct a new assembly. **Native workers** selects the existing cellular engine's worker budget (1–8); one remains the default. Changing it rebuilds the world, and continuations retain the chosen budget. Compare actual semantic throughput on your machine; more workers are not guaranteed to be faster. Telemetry
distinguishes measured Rapier transforms/velocities, commanded actuator effort,
and model estimates such as slip and support load. Unavailable solver reaction
impulses are not invented. Render FPS and completed semantic steps per wall-clock
second are shown separately. The plot selector shows chassis/track speed, slip, suspension, applied motor/actuator
effort, winch load or native/Rapier/total timings. Each plot retains at most 600
semantic samples and displays its units and common scale; material history is also bounded. **Export log** writes a per-session JSON report.

## Author a vehicle

**Vehicle definition…** opens the versioned JSON configuration. Edit chassis,
wheel count, suspension, drivetrain and equipment parameters; validate and build
constructs a new paused world. Invalid definitions retain the current world.
Save validated JSON retains a reusable configuration in the profile’s PixelTanks
definitions folder; Open JSON imports it for review. This is configuration
authoring, not a free-form visual component graph editor.

## Saves and lifecycle

**Save continuation** pauses and writes a checksummed staged file. It preserves
native cellular physical state, separate native cargo banks, every fleet vehicle,
selection, configuration, ballast, trim, detached payloads, independent objects,
equipment poses and actuator targets. **Reopen** validates
a fresh candidate before adoption. Damaged files retain the running assembly.

Saves reopen paused. Held controls are never restored. Live anchors, winches and
crane attachments are released on restore. Rapier solver caches are not serialized,
so this is continuation, not bit-identical rigid replay.

User data remains beneath
**%LOCALAPPDATA%\CyberSand-PixelTanks-<source-prefix>**. The launcher prints exact
profile and log locations. Source versions have separate profiles.

The packaged qualification includes separate save/exit and reopen/continue
launches. They use evaluator-smoke.pxt, leaving your ordinary workshop.pxt save
separate. The probe checks exact native bytes, semantic tick, chassis pose and
independent payload ownership before continuing in the new process.

## Diagnostics and acceptance

Use the included **OWNER-ACCEPTANCE.md** to record physical tests A–K and hardware observations.
Retain the ZIP, its JSON receipt and candidate-manifest.json. For failures record
vehicle, canvas, architecture, environment, controls and simulation tick. Export
the session log where possible. Retain the launcher's complete Logs folder, a
screenshot and saved .pxt continuation. Failed launches retain the runnable
directory and print its path.

Qualification distinguishes compilation, native conservation, Rapier mechanics,
graphical execution, large-world crops and independently extracted Windows launch.
Handling quality, visual comfort and target-machine performance remain owner
gates. No automatic mainline merge is authorized.
