---
title: PixelTanks GENESIS integrated qualification and disposition
status: Current
document-kind: audit
scope: Exact-source implementation, mechanical evidence, portable evaluator and remaining owner gate
canonical-for: [pixeltanks-genesis-closeout]
last-reviewed: 2026-12-01
related-documents: [../operations/pixeltanks-programme.md, ../systems/pixeltanks.md, ../operations/pixeltanks-evaluation.md]
---

# PIXELTANKS-GENESIS-001

## Exact identity and current disposition

**Draft/HOLD pending owner physical Windows evaluation. No automatic merge.**

Application/native candidate: `0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8`, tree `bb0602b929c822899c419b13124d0cac15f177f6`. Baseline main: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Godot: `4.7.stable.official.5b4e0cb0f`; Rapier: 0.35.2.

[Draft PR #818](https://github.com/techrote/cybersand/pull/818) integrates the programme on `integration/pixeltanks-genesis-001`; [epic #817](https://github.com/techrote/cybersand/issues/817) owns its continuation. Native, Linux and Windows source suites pass in [campaign 46553340580](https://github.com/techrote/cybersand/actions/runs/46553340580).

The original sealed archive passes extraction and file verification but fails the ordinary command launcher before Godot: Windows PowerShell cannot resolve Get-FileHash. [Diagnostic reproduction](https://github.com/techrote/cybersand/actions/runs/46560061656) retains the exact failure. Launcher revision `1ed1368d6423bff1a1f5d0aeee7d26766a871707` uses the same streaming .NET SHA256 method as the inherited verifier. [Revision campaign 46561020220](https://github.com/techrote/cybersand/actions/runs/46561020220) is executing; its outcome must be read before accepting the replacement package.

The revision does not rewrite native build identity. It verifies the original archive, permits only the committed launcher to change, proves every other payload byte is unchanged, and records both Git identities and before/after digests. Subsequent documentation commits do not change those tested component identities.

## Integrated mechanical product

One native Mechanical Workshop offers eight versioned machines, three creation-time mobility tiers, eight canvas sizes, six compact labs, The Traverse, The Ascent and an amphibious course. Four machines and sixteen independent crates/girders can share the actual native World. Parked/offscreen assemblies continue physics; only selection changes transient control ownership.

| Machine | Implemented distinction |
|---|---|
| SCOUT | Lightweight exploration drivetrain and suspension |
| MAMMOTH | Heavy mass, larger support geometry, torque and ballast capacity |
| TERRAFORMER | Adjustable physical blade and conservative granular redistribution |
| EXCAVATOR | Powered physical boom/stick/bucket, native cargo and support feet |
| ATLAS | Powered lift, independent-object hook, winch and outriggers |
| CENTIPEDE | Two suspended chassis sections joined by a real limited hinge |
| AMPHIBIAN | Native Water occupancy buoyancy/drag and receipt-gated water thrust |
| PROTEUS | Longer-travel active-suspension configuration |

Pump/Unweight change assembly gravitational loading without changing inertial mass or global gravity; together they cancel. Ballast/trim change actual mass properties. Brace changes damping, Kick is a bounded drivetrain burst, G releases a physical weight, and ride-height commands change suspension targets. No transform propulsion or jump teleport is used.

The launcher and Shared Workbench expose native painting, fleet/object placement, versioned JSON authoring, camera/map, pause/step/slow motion, sixteen shared runtime experiments, six bounded plot modes and log export. The exclusive mechanical World does not silently adopt an already open asynchronous Workbench World.

## Architecture comparison

The [matched architecture record](2026-11-30-pixeltanks-genesis/track-architecture-comparison.json) retains original fixtures and source3 results. Both final source8 hosts reproduce all nine flat/stair/slope kinematic values. Chassis geometry/mass, inputs and obstacles match; physical wheels and links add real mass, so total assembly masses differ.

Flat trials contain 5,221 actual ticks. Obstacles use 240 settling plus 720 driven ticks.

| Tier | Bodies / joints | Total model mass | Flat forward distance | Fixed-interval stairs / slope | Source8 block cost, Linux / Windows |
|---|---:|---:|---:|---|---:|
| Sampled contact springs / distributed traction | 1 / 0 | 3.00 | 160.91 cells | Both clear | 1.00 / 1.00 |
| Physical suspended wheels | 5 / 4 | 4.12 | 161.57 cells | Neither completes within interval | 1.15 / 1.10 |
| Physical 24-link belt / suspended wheels | 29 / 28 | 5.56 | 79.52 cells | Neither completes within interval | 2.10 / 2.01 |

The physical-wheel slope case is still moving at 29.01 cells/s at the time limit; it is not a stationary-stall proof. Its stair passage and linked obstacle performance are inadequate. Linked braking retains about 0.78 cells/s residual speed. The production selection is supported by current response/cost, while alternatives remain optional laboratory workloads. The belt uses frictional engagement, not toothed sprocket meshing.

Bare-Rapier block rates are not rendered FPS. Gap limits, complete contact time histories, exact stopping distances and full solver reaction loads remain unmeasured. [Mobility contract and final route evidence](../systems/pixeltanks-mobility.md) record the limits.

## Qualification and real material work

Each source platform passes twenty focused application cases, four retained Workbench regressions and import. Selected exact counts:

| Witness | Assertions | Actual coupled ticks where reported |
|---|---:|---:|
| Tracks and mechanical controls | 365 | 29,917 |
| Integrated runtime / principal worlds | 190 | 23,048 |
| Physics Lab schedules | 81 | 16,080 |
| Four-machine endurance | 400 | 18,240 |
| Native terrain binding | 123 | — |
| Terramechanics | 81 | 3,540 |
| Separate native fleet cargo | 74 | 720 |
| Worker equivalence / continuation | 29 | 1,380 |
| Native amphibian passage | 33 | 2,547 Linux / 2,534 Windows |
| Graphical Workshop / rendered presentation | 39 / 17 | Independent ordinary callbacks |

Equipment cases separately pass 126 mechanics, 53 native transfer, 50 loaded-actuator, 71 recovery, 47 outrigger, 14 full-excavation and 19 native-crane assertions per platform. Native release and ASan/UBSan each pass 4,328 terrain assertions; the complete retained core suite passes 192 tests and pure hydro 117 checks.

The excavation cycle collects fifteen actual Sand cells, preserves all fifteen through loaded save/reopen, raises the physical bucket and releases the complete cargo; World plus cargo remains 1,250 Sand cells. ATLAS lifts an independent model-mass-six crate about 16.17 cells, then exercises topology change, release and reacquisition. Support removal produces actual foot-contact loss and finite tipping; it is not an automatic self-righting result.

The long run uses two EXCAVATORs, MAMMOTH and TERRAFORMER. All authoring precedes the fixed material ledger; there is no reseeding or injected cargo.

| Endurance result | Linux | Windows |
|---|---:|---:|
| Actual ticks / checks | 18,240 / 400 | 18,240 / 400 |
| Collected / released grains | 196 / 196 | 200 / 200 |
| Conservative blade/rut relocations | 5,187 | 3,884 |
| Conserved World-plus-cargo Sand | 7,058 | 7,051 |
| Wall time | 83.883 s | 58.569 s |
| Step p50 / p95 / p99 | 4.316 / 4.889 / 5.674 ms | 3.038 / 3.260 / 3.426 ms |

Different platform settling trajectories give different initial inventories; each remains exactly conserved. Fifteen bodies become sixteen after one intentional weight release, with fifteen joints. Midpoint continuation retires all sixteen old bodies and preserves 3,814,692 native bytes and all cargo tuples. Histories stay bounded at 600 mechanical and 240 material observations.

Observed Godot static allocation growth is about 3.17 MB, including the test's 18,000 retained timing samples, thirty-one checkpoint dictionaries and filled runtime histories. It is not an isolated leak measurement and excludes some native/process/GPU memory. Existing exact [terrain evidence](../../evidence/pixeltanks/genesis-terrain-final-0d33fd5.json) and [equipment evidence](../research/pixeltanks-genesis-001/equipment-qualification.md) retain original scope and earlier failures.

## Principal worlds and actual route limits

Both 1024 high × 8192 wide and 2048 high × 4096 wide contain 8,388,608 cells. Each completes 180 settling, 7,200 uninterrupted drive and sixty post-reopen ticks, with a second distant heavy machine supported for its full sixty-tick settling tail.

Traverse's complete continuation payload is 51,249,188 bytes; Ascent's is 50,462,756 bytes. Distant cropping and offscreen physics work. Full route completion is not established: the unassisted crawler plateaus near x=1,480 at the Traverse block beginning x=1,500, and near x=977 at the Ascent's steeper grade change near x=980. Both have essentially no forward progress in their last 600 driven ticks. Assisted recovery there is unqualified.

These cases establish dimensions, coupled operation, complete save/reopen and remote support. The worker witness separately asserts byte-for-byte complete CYPS and cargo equality in Traverse; Ascent is not claimed to have that stronger whole-world equality/ledger assertion. The 2048×8192 stretch canvas is exposed but lacks equivalent sustained qualification.

## Performance with separate render and simulation measurements

Normal eight-second callbacks at 1920×1080 use actual held input and no manual stepping:

| Hosted software renderer | Compact FPS / semantic steps/s | Traverse FPS / semantic steps/s | Ascent FPS / semantic steps/s |
|---|---:|---:|---:|
| Linux llvmpipe | 19.09 / 60.03 | 5.32 / 41.98 | 18.29 / 59.97 |
| Windows ANGLE / Microsoft Basic Render Driver | 31.13 / 60.01 | 19.41 / 59.86 | 30.88 / 59.90 |

These are not TITAN RTX predictions or a 60-FPS acceptance. Linux Traverse frame p50/p95/p99 is 188.45/198.69/202.39 ms; Windows is 49.70/68.13/95.99 ms. Source7 and source8 share application code but run on different hosted cohorts, so inter-campaign timing differences are not assigned to code changes.

The paired one/four-worker Traverse trials preserve matching initial/final live hashes and chassis pose, plus exact 50,455,172-byte CYPS and cargo on reopen. Native median step time changes 13.668→8.539 ms on Linux and 7.992→4.852 ms on Windows. Total mean step times are 15.153→10.214 and 9.028→5.929 ms. One remains the default; only one/four are compared, although inherited 1–8 budgets are exposed and saved.

Windows runtime's actual engine child has a 754,749,440-byte individual working-set high-water value; the highest sampled parent-plus-child sum is 630,153,216 bytes. Sampling explains why the latter can be lower. Several Linux peak-RSS fields are unavailable and are not invented. [Observation methodology](2026-12-01-pixeltanks-observation.md) records these distinctions.

## Continuation, provenance and remaining boundaries

Checksummed continuation retains native cells/cargo, machine definitions and physical poses/velocities, ballast/trim, equipment/feet, detached/loose objects, selection, view, tick and worker budget. Fresh-candidate validation precedes adoption; malformed files retain the running session. Live anchors, winches and hooks intentionally release. Solver caches and transient occupancy reconstruct; this is continuation, not bit-identical rigid replay.

Source7's two worker-reopen failures compared a transient-inclusive live hash across different phases. Source8 retains live worker equality and replaces reopen comparison with complete serialized CYPS/cargo, worker getter and pose checks. Twenty-nine checks pass on each source platform. Earlier failed fixture and wrapper evidence remains retained.

No calibrated soil law, granular density compaction, reciprocal continuous fluid-momentum field, contact-jaw grapple, dedicated trencher/bridge-layer or visual mechanical graph editor is claimed. A loose girder is a physical beam, not a bridge-layer vehicle. Amphibian shore/pitch tuning, full-route engineering, long-term allocation characterization and owner handling/performance remain work.

The [programme roadmap](../operations/pixeltanks-programme.md) gives all nine retained follow-up missions existing inputs, objective, paths, dependencies, qualification and value. The [baseline manifest](../../tools/pixeltanks/baseline.json) records inherited facilities, concurrent programmes and narrow Pixelboats hydro reuse. Three actual concurrent agents own mobility, terrain and equipment while the principal implements integration, Workshop, worlds, persistence and evaluator. All qualifying mechanical execution is hosted and source-bound; local runtime qualification is not claimed.

The owner A–K checklist remains mandatory on Windows 11 / Ryzen 5600X / TITAN RTX. No automatic mainline merge is authorized.
