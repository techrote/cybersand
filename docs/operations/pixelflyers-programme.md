---
title: PixelFlyers programme
status: Current
document-kind: guide
scope: AEROGENESIS implementation scope, independent programme roadmap and owner evaluation boundary
canonical-for: [pixelflyers-programme]
last-reviewed: 2026-12-02
related-documents: [../systems/pixelflyers.md, ../reference/status-and-roadmap.md, pubpres-mainline-convergence.md]
---

# PixelFlyers — Aerogenesis programme

**Disposition: Draft/HOLD.** The owner commissioned an integrated aerial mechanical
discipline on 30 November 2026, with a principal engineer and exactly three
concurrent engineering agents. No mainline merge or physical Windows acceptance
is authorized by automated qualification.

## Mission and inheritance

**Current successor:** [Aerogenesis II / issue #842](https://github.com/techrote/cybersand/issues/842)
uses branch `integration/pixelflyers-aerogenesis-002` and
[Draft/HOLD PR #861](https://github.com/techrote/cybersand/pull/861). Its
[integration record](../research/pixelflyers/aerogenesis-002.md) binds the #820,
#828, #833 and #844 donors, accepted-main maintenance, actual combined evidence
and remaining limits. The current [owner guide](pixelflyers-evaluation.md)
describes eleven environments, shared transported weather, topological damage,
coherent continuing fragments and direct expedition launchers. The original
implementation and qualification below remain historical foundation evidence;
they do not automatically qualify the successor.

### Aerogenesis I foundation

The starting main is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. The principal
branch is `integration/pixelflyers-aerogenesis-001`. Preserve the existing Workbench
flyer fleet, its torque/thrust controls, Rapier bridge, immutable body publication,
Water composition and material ownership. New aircraft are an additive catalogue
and use the same Workbench, native World, physical session and presentation path.

The owner previously reported that the `9f2127256a55` PUBPRES evaluator no longer
showed noticeable flyer flicker or hitch chains. A brief spawn slowdown remained.
That is inherited evaluation context, not qualification of this new source.
ObjectShard M4, Pixelboats, PixelTanks, Rapier Renaissance and performance research
remain independently owned Draft/HOLD work. Their interfaces may inform this
mission; unqualified implementation is not imported wholesale.

## Product scope and implementation

PixelFlyers combines flight/exploration, an aeromechanical sandbox, destructible
material aircraft, atmospheric experimentation, environmental logistics and a
shared-runtime Physics Lab. These identities use the same Workbench, native
World, physical session and presentation path.

| Aircraft | Distinguishing implemented mechanism |
|---|---|
| WISP | Lightweight thrust-driven flight and bounded hover assistance |
| ALBATROSS | Distributed wing/tail forces and unpowered glide |
| KESTREL | High-thrust lumped aerodynamics and velocity-dependent drag |
| STRATUS | Distributed atmospheric-research configuration |
| HELIX | Hovering utility thrust and actual sand inventory |
| ATLAS-AIR | Heavier material transport and changing cargo mass/COM/inertia |
| NIMBUS | Actual Water inventory, dispensing and collection |
| PELICAN | Native material floats and actual Water buoyancy/resistance |
| ICARUS | Native structural experiments and opt-in existing material reactions |
| ZEPHYR | Unpowered distributed-surface glider |

All ten share one aircraft architecture. AEROSTAT, articulated landing gear and
tether capability are not represented by cosmetic placeholders.

The force portfolio includes thrust, torque, body drag, optional lumped lift or
distributed surfaces, incidence/stall response, material-region area/centroid
changes, density-relative forces, seeded wind/gust/shear and authored thermals.
Pump/Unweight change effective weight without changing inertial mass; both held
are neutral. Brace, Boost, ballast, trim, Drop Weight, airbrake, flaps, glide and
bounded assistance use physical forces or explicit mass transactions. Abstract
limited energy and unlimited laboratory operation coexist.

Native local cells determine occupancy, connectivity, exact mass/COM/inertia,
rectangle colliders, functional regions and outbox ownership. Geometry caches
change only with revisions. Fragments retain material and inherited motion;
capacity refusal never silently discards a component. Actual payload transfer,
breach leakage and opt-in existing Fire reactions use acknowledged worker/main
boundaries. General impact fracture and a continuous aircraft thermal solver
remain distinct future qualifications.

Seven environments contain actual terrain, structures, reservoirs, material
clouds and apparatus. Eight canvases include **1024 high × 8192 wide** and
**2048 high × 4096 wide**. **2048 high × 8192 wide** remains a stretch workload.
Allocation alone does not establish traversal or target-PC performance.

Workbench painting, placement, pause, stepping and reset remain integrated.
Flight Lab offers versioned configuration, safe force retuning, controlled
material edits, weather, sixteen runtime presets, navigation, force displays
and bounded measured recording. A bounded destination chart remains visible during flight; its authored landmarks and observed aircraft position do not imply a current terrain map. Presets are apparatus, not successful outcomes.

The explicit flight snapshot captures evolved material IDs, local aircraft
state, ledgers, payload, atmosphere, resources and rigid motion after a native
pause acknowledgement. Held controls are omitted. The inherited World file omits
fractional fluid quantity/overfill, airborne parcels, cell velocity, pressure,
temperature, reaction timers and solver history. Water IDs restart at the policy's
initial fill; full World fluid quantity is not conserved across saved-file reopen.
Aircraft inventory persists independently. This is not bit-identical replay.
Ordinary Save start keeps authored-start semantics.

## Engineering lanes

| Owner | Responsibility |
|---|---|
| Principal | Catalogue, Workbench, shared contracts, body integration, camera, canvas, persistence, qualification and Windows delivery |
| Flight agent | Thrust, competing aerodynamic models, atmospheric fields, manoeuvres and force qualification |
| Structures agent | Native material owner, occupancy, mass properties, connectivity, exact collider geometry, damage and fragments |
| Environment agent | Payload ownership, cellular transfer, environments, atmospheric materials and reproducible experiments |

## Continuation domains

These are parallel engineering domains, not a compulsory sequence. Preserve the
already implemented foundation; do not create follow-ups that merely repeat it.
Source ownership is described in [the runtime contract](../systems/pixelflyers.md).

| Mission | Already established | Remaining value and qualification |
|---|---|---|
| AERODYNAMICS-001 | Three shared models, distributed surfaces, stall/glide, material area/centroid coupling, common-start comparisons | Owner-guided tuning, wider authoring envelopes and recovery cases; preserve force/mass oracles in flight_model.gd and flight tests |
| ATMOSPHERE-001 | Sparse seeded density, wind, shear, gusts and thermals; finite actual material clouds | Cellular-temperature-derived fields and conservative local propulsion disturbance where measured value justifies them; atmosphere.gd and payload_owner.gd |
| AEROSTRUCTURES-001 | Native occupancy, exact mass properties, connectivity, cached geometry and fragment ownership | Broader shape admission, measured incremental updates and ObjectShard compatibility; native aircraft structure and material gates |
| FAILURE-001 | Removal, breach/leak, opt-in native conversion, bounded breakup and repair | Progressive thermal state and impact-driven material failure with explicit ownership; no real aircraft vulnerability model |
| LOGISTICS-001 | Actual whole-cell release/collection, Water delivery, supported inventories and physical ballast release | Multiple compartments, independent cargo loading and momentum-compatible transfer if the World supports it; retain ledger gates |
| INTERDOMAIN-001 | Shared terrain, real Rapier contact/CCD, bounded Water coupling and PELICAN floats | Articulated landing gear, conventional water takeoff, flooding/slosh, tethers and ground/boat loading; qualify each independently |
| WORLD-001 | Seven environments, principal dimensions, actual full-host routes and original PUBPRES path | Target-PC tail latency, rapid reversals, mixed populations and measured predictive preparation; no offscreen-physics shortcut |
| PHYSLAB-001 | Sixteen runtime presets, actual force/mass/material/timing fields, bounded logs and displays | Comparative automation and scoped instrument calibration; preserve missing-data and session-boundary semantics |
| AUTHORING-001 | Versioned catalogue, authored material regions, safe retuning and controlled material edits | General graphical aircraft/component authoring and version migration; avoid a premature universal vehicle framework |
| RENAISSANCE-001 | Integrated Workbench workload, source-built Windows evaluator and strict gates | Physical owner evaluation, targeted performance/presentation repair, longer mixed-world operation and production acceptance |

The programme deliberately does not claim CFD, three-dimensional roll/yaw,
resolved flooding/sloshing, a general graphical aircraft editor, articulated
landing gear, a tether/winch or material-backed fuel consumption. Analytic
weather is not a fully coupled gaseous fluid. World-cell deposition does not
claim continuous rigid-plus-cellular momentum conservation.

## Acceptance boundary

Minimum coherent evaluation includes improved thrust flight, optional lift/drag,
mechanically effective wind, real material geometry with observed flight
consequences, actual payload release, Pump/Unweight, selectable worlds, a traversal
environment, live instrumentation, ordinary Workbench access, automated evidence
and a self-contained Windows evaluator. Missing elements remain explicit HOLD
items. Implemented, automatically qualified, physically qualified, experimental
and not implemented are separate claims. The owner evaluates Windows 11,
Ryzen 5 5600X, TITAN RTX at 1920×1080 using the supported compatibility renderer.

## Qualification record

The machine-readable baseline and later results live under
`docs/research/pixelflyers/evidence/`. Exact commands, source commits, runtime
hashes, dimensions, completed semantic steps, elapsed time and failures accompany
performance claims. Render FPS must never substitute for semantic throughput.
Existing presentation tests and ordinary actor controls remain regression gates.


## Source-bound checkpoint ledger

[Programme issue #819](https://github.com/techrote/cybersand/issues/819) and
[Draft PR #820](https://github.com/techrote/cybersand/pull/820) are the external
coordination records. The [owner guide](pixelflyers-evaluation.md) covers launch,
controls, experiments, package integrity and local diagnostic collection.

| Checkpoint | Actual evidence and limits |
|---|---|
| a8f989222c7a | Seventeen extracted-Windows suites and six Compatibility captures; 93 Windows full-host checks. Linux completed with two paused leakage telemetry failures, retained in the evidence directory |
| a405ddf2d9e5 | All eighteen Linux and extracted-Windows application suites pass, including strict first-impulse/thaw, 242 Drop Weight and 93 full-host checks. Linux normal/ASan/UBSan native gates pass. Eight rendered captures and all 12 principal CPU/GPU probes pass, but the overall renderer gate correctly rejects missing-device WASAPI errors |
| acc33e19db29 | Eighteen application suites pass on Linux and extracted Windows; both principal binary planes round-trip with identical cross-platform hashes. The expanded full-host test fails to parse an inferred boolean before execution; explicit typing is the correction. Compound material/weather/control checks pass. Renderer and stock-thrust full-host evidence remain pending |
| 72bdd54d1545 | All nineteen Linux and extracted-Windows application suites pass; 155 full-host checks on each platform, exact principal material-plane reconstruction, tiny-fragment impulse/momentum gates and stock-thrust 846.86-cell/s traversal. Eight rendered Windows captures and twelve GPU material probes pass. Runtime publication separately stops on a v2/v1 evidence-schema mismatch; no runtime commit is published |

The completed `72f2a1b7022e` checkpoint adds 239 full-host checks per platform, actual 4,000-cell/s native terrain contact controls and 6,000-step mixed native World operation. All 19 application suites pass on both platforms, all 10 normal/sanitized native gates pass, and 8 rendered captures / 12 GPU probes pass. Runtime publication succeeds as immediate child `8932b7b60542005feb87409d2ab7dd20f9e33faa`. See [the qualification review](../research/pixelflyers/qualification.md) and its source-bound original receipts for scope and remaining limitations.

The completed `ebe764370d82` PixelFlyers workflow adds 251 full-host checks on each platform and the 1,800-step, ten-aircraft native-owner/Rapier population witness (95,783 flight assertions per platform). Fresh native-completion and cumulative Wave profiles explicitly report missing observations and same-owner intervals. Its verified runtime publication is `d20df7a2c4aa80f91a21aeff5d5f50944b31dfd0`; an unchanged Linux binary remains verified. Broader CI's missing documentation-corpus and generated script-registry declarations are corrected in the following candidate, together with focused Lab input lifecycle and measured assistance presentation.

The a8f989 actual Windows headless SKYLINE route crossed about 7,210 cells in 1,812
physical steps, peaking at 266.13 cells/s, with 31.61 semantic steps per wall second.
It explicitly used reduced 210 thrust. STRATOS climbed about 1,500 cells in 270
steps, peaking at 548.89 cells/s, with 20.43 semantic steps per wall second. Neither
lost submitted-pose observations. These hosted measurements do not establish 60
rendered FPS or target-PC performance. Stock-thrust traversal has separate evidence.

Retained isolated comparisons distinguish thrust-only falling, lumped glide and
distributed glide from common initial conditions. A separate actual Rapier
workload runs 18,000 steps / 300 simulated seconds. Native wing removal changes mass,
COM, inertia, lifting area and trajectory; an in-flight edit preserves surviving
point velocities while retaining removed-material ownership. Fixtures do not
substitute for native World, rendering, persistence or packaging gates.

Strict mass checks measure actual impulse-induced velocity changes after
creation, accepted cargo changes and thaw. Drop Weight checks mass, linear and
angular momentum, kinetic energy, native ownership and refusal paths. Cargo
sample wrap, source-preserving reactions, exact colliders, bounded connectivity,
actual Water quantity and teardown have separate witnesses.

The local executor became unavailable during the mission. Subsequent source was
preserved in exact Git objects and integrated on the same principal branch;
isolated Linux/Windows CI executes actual source-built runtimes. Unavailable
local execution is never represented as a pass.

Final recommendation must distinguish implementation, automatic qualification,
physical qualification, experiments, partial work and absent capabilities.
ACCEPTABLE or ACCEPTABLE WITH LIMITATIONS still leaves owner physical Windows
acceptance and any mainline merge on HOLD.

The `3b3d02f8637cc` checkpoint passes all nineteen application suites on both platforms, 263 full-host checks, all ten native runs and the original eight rendered captures. Its new live-window Lab gate finds one paused replacement chart-publication failure after 108 checks; publication remains blocked. The following correction refreshes the HUD from the newly installed owner immediately, retaining the unchanged gate. See the [retained failure and qualification boundary](../research/pixelflyers/qualification.md#live-lab-checkpoint-3b3d02).
