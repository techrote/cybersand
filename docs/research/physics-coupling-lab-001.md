---
title: Physics Coupling Lab 001 — experiments and synthesis handoff
status: Current
document-kind: research
scope: Isolated native coupling experiments, evidence and limits; no production architecture selection
canonical-for: [physics-coupling-lab-001]
last-reviewed: 2026-12-01
related-documents: [../architecture/rigid-body-and-cellular-coupling.md, ../architecture/data-ownership-and-lifetimes.md, ../reference/status-and-roadmap.md]
---

# PHYSICS-COUPLING-LAB-001

**Research / Draft-HOLD.** Interface evidence for
[RAPIER-RENAISSANCE-SYNTHESIS-001 / #825](https://github.com/techrote/cybersand/pull/825).
Accepted-main intake: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
The laboratory does not select production architecture, change the bridge,
implement vehicles or promote material laws.

The [C++20 experiments](../../native/experiments/physics_coupling_lab/) link actual
native `World`. Rigid trajectories and constitutive laws are experimental proxies.
They do not execute Rapier or establish Godot, browser, Windows or physical acceptance.

## Reproduce

```sh
python3 native/experiments/physics_coupling_lab/run.py --out /tmp/coupling-evidence --repeat 3
python3 native/experiments/physics_coupling_lab/run.py --out /tmp/coupling-sanitized --sanitize --repeat 2
```

Use a fresh output directory. The runner records source digests, compiler flags,
binary hashes, exit status and same-host semantic comparison. Timing is excluded
from semantic comparison. `--lanes contract granular fluids reactive` selects
lanes; `--build` selects a source/compiler/flags-keyed cache. Each benchmark
declares its scope. Setup, world ticks and rigid solving are not implied by
coupling CPU timings.

## Specimens

| Lane | Experiments | Limit |
| --- | --- | --- |
| Granular | Support, displacement, burial, excavation, heavy proxy, cellular–aggregate–debris | Experimental force/integration law |
| Fluids | Water under masks, immersion, buoyancy/drag, flooding, containers | Local vented surface approximation |
| Reactive/living | Temperature, heat/damage, finite growth, attachments/tearing, debris | Experimental constitutive laws |
| Contract | Freshness, point torque/cap loss, fast sweep, unknown extent/capacity | Probe paths do not cover whole shapes |

## Candidate information

| Direction | Information needed by experiments |
| --- | --- |
| Rigid to cellular | Identity/generation, geometry/sample revision, transform/motion, occupied shape |
| Cellular to rigid | Stored class/density/temperature, support, external fluid reference/fraction/current |
| Response | Application point or torque, elapsed time, raw/admitted/discarded response |
| Both | Coverage extent, observation age, work counters, explicit incomplete/refused outcome |
| Transfer | Payload/quantity, exclusive owner/lineage, transform/motion, pending release and residual accounting |

These are experimental requirements, not a replacement production ABI.

## Negative controls

Endpoint-only samples miss thin crossed obstacles. Swept sparse probes still miss
obstacles between paths. A bounded local hard-surface packet supplies conservative
candidates, not contact resolution. Unknown extent and overflow cannot become Empty.

Interior Water occupancy is not immersion after displacement. `World::liquid_mass`
returns zero under masks; the lab uses stored quantity and external surface reads.
Stale support, aliasing, capped response and blocked debris remain explicit outcomes.

## Source and qualification

See [World declarations](../../native/include/cybersand/world.hpp),
[implementation](../../native/src/world.cpp) and the
[current coupling contract](../architecture/rigid-body-and-cellular-coupling.md).
Material Renaissance #813 at `41da04299612101cebc5df9787a697329177d653` supplies
sibling evidence without importing its production changes. Its owner evaluation
does not qualify the new proxies.

Implementation and local qualification are in progress. Final source-bound
receipts and findings will replace this checkpoint.

Documentation mapping: coupling/ownership contracts retain production authority;
this page owns the lab. Index, corpus, questions and roadmap route it. Production
source, ABI/constants, ADRs, controls, pins, runtimes and historical records are unchanged.
