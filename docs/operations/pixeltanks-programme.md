---
title: PixelTanks programme
status: Approved design
document-kind: programme
scope: PIXELTANKS-GENESIS-001 and evidence-backed continuation
canonical-for: [pixeltanks-programme]
last-reviewed: 2026-11-30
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

## Initial implementation and acceptance

- Reusable configuration and explicit body/joint ownership.
- Meaningful tracked propulsion, braking and spring-damper suspension; comparable sampled and physical-wheel candidates.
- Vehicle-only Pump/Unweight, actual ballast/trim, Brace/Kick, suspension adjustment.
- Native conservative material displacement and cargo transfer; persistent terrain changes.
- Powered bulldozer and articulated excavation witness; bounded recovery constraints.
- Differentiated light, heavy and environmental machines.
- Workbench-accessible native workshop, painting, canvas/environment selection, camera, pause/step/reset and persistence.
- Real physics instrumentation and reproducible experiments; measured semantic throughput.
- Linux/Windows source qualification, extracted portable evaluator, exact source identity and honest limitations.

## Engineering lanes

Principal: integration, workshop, worlds/camera/persistence, programme, hosted qualification and evaluator.
A: tracks, suspension, drivetrain and mass controls.
B: authoritative cellular transfer, material response, cargo, conservation and local collider integration.
C: powered equipment, constraints, recovery and apparatus.

Exactly three concurrent subagents were launched. Initial local clone encountered full workspace storage and the executor subsequently became unavailable before implementation writes. Connector source development and GitHub-hosted qualification are the recovery route; this is not a test result.

## Architecture decisions

Reuse the existing Rapier bridge and native World; preserve native material authority and main-thread physics ownership. Begin with an exclusive native PixelTanks Workshop reachable from the feature launcher and Shared Workbench. It uses the existing engine and collider extraction, with explicit between-tick material commands. Ordinary Workbench, Pixelboats, Material Renaissance, ObjectShard and Rapier research remain independently owned.

No global gravity change, inertial-mass substitution for Pump, transform-driven propulsion, terrain deletion masquerading as excavation, invented contact measurements, or renderer FPS presented as semantic throughput.

## Continuation programme

| Mission | Concrete scope and admission |
|---|---|
| TERRAMECHANICS-001 | Measured granular sinkage, rutting, traction and conservation beyond the bounded first coupling |
| MANOEUVRES-001 | Further active suspension, mass-property and recovery qualification after first controls |
| ARTICULATION-001 | Richer powered joints, articulated chassis and equipment composition after first actuator witness |
| ENGINEERING-001 | Expand genuine native digging/pushing/lifting and qualify unsupported apparatus |
| WORLD-001 | Qualify both principal canvases, long traversal, local collision changes and authored environment persistence |
| PHYSLAB-001 | Physical links, matched architecture trials, sustained compound loads and instrumentation gaps |
| AMPHIBIOUS-001 | Reconcile qualified Pixelboats facilities and measure land/water transitions |
| AUTHORING-001 | Component editing and safe reconstruction using versioned definitions |
| RENAISSANCE-001 | Product polish, measured optimisation, lifecycle closure and owner qualification |

These are roadmap boundaries, not empty completion claims. GENESIS may consume their work; closeout must remove completed scope and retain exact code paths, evidence, dependencies and remaining gates.

## Required disposition

Return GENESIS ACCEPTABLE, GENESIS ACCEPTABLE WITH LIMITATIONS, or HOLD based on actual integrated source and execution. Owner physical acceptance remains separate. No placeholder or unexecuted interface counts as implemented/qualified.

