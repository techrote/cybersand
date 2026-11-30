---
title: RR002 application workload atlas
status: Current
document-kind: reference
scope: Source-bound ordinary, adversarial and prospective mechanical workloads with separately identified measurements
canonical-for: [rr002-workload-atlas]
last-reviewed: 2026-11-30
related-documents: [README.md, workload-atlas.json, source-identities.json, application-protocol.md, backend-requirements.md, mechanical-quality.md]
---

# CyberSand mechanical workload atlas

The unit of qualification is a workload with an authority contract, actual admitted work and a physical purpose. “Body count” alone does not describe CyberSand. One large mutable compound can stress shape housekeeping more than hundreds of freely moving simple bodies; sleeping bodies can still incur readback; a quiet obstacle can affect future cellular activity.

The [machine-readable atlas](workload-atlas.json) lists sixteen axes for every family: bodies, active bodies, colliders, complexity, contacts, constraints, geometry mutation, creation/retirement, sleeping, queries, Water interaction, cellular activity, native load, rendering, stepping and persistence. Unknown measurements remain unknown. Native material contacts are never substituted for Rapier contact-pair density.

## Source populations

The accepted application is frozen at `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Its native/Rapier bytes are retained controls. Supplementary ObjectShard M4 and Pixelboats are addressed by their own commits and runtimes in [source identities](source-identities.json); neither is assumed merged. Performance, telemetry, PUBPRES and Web development have separately qualified scopes.

Native source-input equivalence has been freshly checked against all 123 recorded build inputs for each accepted Linux and Windows manifest. The [retained verification](evidence/accepted-native-input-equivalence.json) establishes identical inputs, not a new build at the application commit. Executed runners separately hash actual runtime bytes.

The initial executor loss removed several unpushed local measurements. [Continuity](execution-continuity.md) distinguishes those transcript-only observations from retained evidence and fresh reruns. They are not mixed into the tables below.

## Everyday and adversarial families

| Family | Purpose and dominant dimensions | Reusable instrument and scope |
| --- | --- | --- |
| Empty world | Fixed native/application work, idle scheduling; zero physical owners | `app-empty-512` uses native completion time. It does not secretly add a body or claim to time an empty Rapier step. |
| Resting structures | Sleep, static contacts, drift and transfer overhead | `app-rest-1-512`, `app-rest-16-512`; isolated sleeping/pile controls in computational apparatus. Barrels are a contact reference, not a complete building. |
| Dense dynamic bodies | Active-contact transition and solver/interface scaling | Computational free-body/pile profiles through 512 bodies. Counts, sleeping and activation are retained; this is an isolated future-load instrument. |
| Complex compounds | Equal occupied union, different decomposition and mutation cost | Structural rectangle/packing, connected perforated and partitioned compound controls. Synthetic partitions and canonical native covers are labelled separately. |
| Mutable terrain | Revision handoff, bounded collider work, collision after an edit | `app-terrain-edit-512` uses ordinary paint, Play, Save and Load. |
| ObjectShard-like structures | Erosion, disconnected components, split admission, moments and lifecycle | Frozen supplementary ObjectShard source, native geometry/lifecycle probes and accepted-Rapier mutation experiments. |
| Physical actors | Real articulated ownership, contacts, controls and reset | `app-actor-runner-512` has six bodies/five joints; mixed workshop contains several authored models. |
| Floating bodies | Force/torque, equilibrium, oscillation, symmetry and cover dependence | Hydro prescribed-pose native adapter plus dynamic accepted-Rapier/diagnostic-native trajectories; accepted-main Water stays separately labelled. |
| Pixelboats | Interactive thrust, drag, buoyancy, trim and changing boundaries | Pinned supplementary implementation and hydro analytical/adapter controls. Owner piloting is not inferred from headless motion. |
| Mechanical assemblies | Joint admission, anchor error, dt, energy and solver settings | Computational 2/8/32-body pin-chain controls, with joint-disabled/freefall controls. |
| Mixed active environments | Competition among native material work, bodies, joints and presentation | `app-water-4-512`, `app-reactive-4-512`, `app-mixed-workshop-1024`, plus native reactive/mask controls. |
| Workbench editing | Paused work, manual steps, authoring versus runtime state, owner replacement | Application lifecycle, terrain and repeated-owner procedures; exact public entry points and receipts. |

Every family can be ordinary or adversarial. A sparse perforated object, a pile that stays awake, local edits during dense contact and a dry body above Wave Water are plausible cases that challenge different assumptions. “Stress” is meaningful only when the actual changed dimension is recorded.

## Fresh hosted application observations

The first hosted campaign used the exact accepted application and binary controls, 180 warm-up and 300 measured steps, two requested native workers, a 60 fps main-loop cap, headless execution and the full observation mode. It ran one process per fixture. These are retained measurements, not statistical capacity estimates or owner-hardware results.

The Linux host reported four logical CPUs and affinity 0–3. Its native and physical clocks agree on 300 completed ticks/steps for each physical fixture. All reported body-response sample ages were zero. The empty fixture has no physical owner and instead observed 300 native ticks in 5.000064 seconds. [Original Linux campaign](evidence/application-hosted-linux-01/campaign.json)

| Linux fixture | Bodies / shapes / joints | Terrain shapes | Native tick median, ms | Inclusive space-step median, ms | Completed physical steps/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| Empty | 0 / 0 / 0 | 0 | 0.006817 | Not stepped | Not applicable |
| Resting 16 | 16 / 16 / 0 | 22 | 2.645218 | 0.0450 | 60.002 |
| Runner | 6 / 6 / 5 | 22 | 1.745785 | 0.0970 | 60.004 |
| Water 4 | 4 / 4 / 0 | 22 | 5.223371 | 0.0695 | 60.001 |
| Mixed workshop | 24 / 24 / 22 | 52 | 9.157979 | 0.1480 | 58.826 |

The Windows campaign exercised the sealed portable package's actual PowerShell launcher. Its host reported Windows Server build 20348, an AMD EPYC 9V45 virtual CPU with two reported cores/four logical processors and Microsoft Hyper-V Video. It was not Windows 11 on the owner's Ryzen 5600X/TITAN RTX. All three bounded headless runs passed their recorded lifecycle/health checks and reported zero sample age. [Runner launch identity](evidence/application-hosted-windows-01/20261130T145516Z-7ca8e0fa/launch.json)

| Windows hosted fixture | Bodies / joints | Native tick median, ms | Inclusive space-step median, ms | Completed physical steps/s |
| --- | ---: | ---: | ---: | ---: |
| [Runner](evidence/application-hosted-windows-01/20261130T145516Z-7ca8e0fa/summary.json) | 6 / 5 | 0.860750 | 0.095 | 60.002 |
| [Water 4](evidence/application-hosted-windows-01/20261130T145540Z-c24855e1/summary.json) | 4 / 0 | 3.227150 | 0.054 | 60.003 |
| [Mixed workshop](evidence/application-hosted-windows-01/20261130T145602Z-f377d322/summary.json) | 24 / 22 | 5.399050 | 0.142 | 60.003 |

These tables do not isolate operating-system performance: hardware and launch environment differ. Native tick and space-step medians also do not add into a whole-frame accounting. The native timer omits mask/feedback/publication work; the space timer includes wrapper entry and engine work but excludes later readback. A 60 Hz cap censors available throughput near 60 and can interact with callback scheduling. The subsequent pacing/worker experiment changes those factors explicitly.

The first hosted observer retained response snapshot IDs but did not yet assert their association with the observed native snapshot in every row. Later apparatus adds that association and exact native Step-serial checks. This refinement is recorded rather than retroactively attributed to the earlier source.

## Representation and admission limits

The later [second hosted campaign](application-findings.md#second-hosted-campaign-and-contradictory-timing) preserves a materially different mixed-workshop timing result: approximately 30 steps/s on Windows and 32 steps/s on Linux, while simpler fixtures remain near 60. The virtual CPU and observer identities differ from the first table. Use the original per-run records, not the first campaign's numbers as a universal baseline. The [reactive entry](application-findings.md#reactive-entry-and-a-retained-process-interruption) adds a completed accepted-runtime active-material observation and an explicitly failed process attempt.

Accepted [sandbox allocation](../../../godot/scripts/workbench_sandbox_capacity.gd) defaults to eight logical actors and 64 bodies/proxies. Authored logical/body/proxy ceilings are independently configurable up to 4,096. These are admission/storage contracts, not measured interactive capacity. A body's current Workbench rectangle-proxy layout is bounded separately; the bridge currently accepts at most eight rectangles per body. A jointed actor spends several bodies and proxies for one logical actor. The sixteen-barrel fixture explicitly increases authored capacity and still records the sixteen actual admitted bodies.

Static terrain uses 64-cell chunks and retains matching rectangle shapes. Main's ordinary update allowance differs from its Workbench allowance: the accepted source specifies 32 chunks/750 microseconds and 128 chunks/4,000 microseconds respectively. These are bounded processing budgets, not guaranteed wall-time completion deadlines; an individual operation and repeated callback opportunities matter. [Terrain bridge](../../../godot/scripts/rapier_physics_bridge.gd), [main transaction](../../../godot/scripts/main.gd)

ObjectShard's supplementary storage, attach and edit budgets are a separate contract. Its structural dossier records their exact values and capacity outcomes. A disconnected native occupancy component does not automatically imply an admitted independent rigid body; deferred splitting can retain one compound body until capacity permits a change.

## Mixed material activity

The reactive application fixture begins with the same Water/body family and adds lava, sodium, gunpowder and enabled fire. It is a deliberate workload contrast, not an equal-work algorithm comparison. Record actual scanned cells, active blocks, tasks, displaced material, coupling contacts and refusals rather than labelling both scenes “four bodies.”

Hydro's source-matched native controls further separate occupancy installation, native tick work, contact history, quantity conservation and full future cell state. Matching Water totals cannot establish identical motion or continuation. A reduced wake cost that changes later cellular evolution needs a new semantic decision or a stronger equivalence proof.

## Stepping and persistence

Ordinary Workbench is the principal application control. Independent/experimental coupling clocks, desktop non-Workbench and accepted Web have different scheduling contracts. A callback frequency is not automatically a simulation dt. The [computational dossier](computational/README.md) maps those differences.

Setup-v2 saves authored starting cells, actors and options. They do not serialize a complete live mechanical/native continuation or its leases. The terrain fixture intentionally saves after motion and reloads to test that distinction. Cross-platform deterministic continuation, warm-start persistence and long-lived material/rigid checkpointing remain separate requirements.

Application fixtures use fixed cells and spawns rather than random fixture generation. Setup-v2 has no authored RNG-seed field; ordinary native cell random choices derive from coordinates, tick and a stream constant in [World::deterministic_random](../../../native/src/world.cpp). Preserve starting tick and exact source instead of inventing a seed. Other experimental runners record their own explicit shuffling or geometry seeds.

## Prospective workload families

The following are parameterised research directions, not measured product capacity or committed features.

| Future workload | Dimension to increase | Likely architectural pressure | Useful next fixture |
| --- | --- | --- | --- |
| Large destructible environment | Occupied span, canonical rectangle count, local edits | Native recomputation, mutation bookkeeping, contact invalidation | Connected sparse/perforated masks with equal edited area and increasing span |
| Hundreds of fragments | Active/sleeping body mix and create/retire rate | Admission, per-body transfer, small-fragment policy | Same retained material divided into increasing fragment counts |
| Machinery and organisms | Bodies, joints, motors and self contacts | Constraint error, timestep/iteration cost, control latency | Equal-duration chain/branch mechanisms with known work input |
| Multi-component ships | Compound geometry, joints, cavities and flooding | Hydro sampling, compartment ownership, changing mass/COM | Hull plus explicit compartment model, separately qualified from a solid-displacement hull |
| Floating structures | Long-period oscillation and asymmetric loading | Equilibrium bias, damping, temporal coupling | Analytical flat-reservoir controls followed by cellular disturbances |
| Interactive vegetation/flexible structures | Many light links or deformation degrees of freedom | Stiffness, high frequency modes, sleeping and representation choice | Rigid-link approximations with measured compliance before a deformable implementation |
| User-authored experiments | Arbitrary geometry, controls and edits | Observability, bounded refusal, reproducibility | Saved fixture/input/parameter manifest with no hidden defaults |
| Persistent mechanical worlds | Owner transitions, long duration, serialization | Resource trends, consistent cuts, stable identity and versioning | Continuous-run and repeated-reset controls, then explicit checkpoint/reload design |

The isolated 512-body and 512-shape controls, and 32-link chains, are useful stress coordinates. They do not justify extrapolating a single number to all future scenes. Shape density, mutation frequency, contacts, native activity and authoring semantics can move the limiting mechanism.
