---
title: RAPIER-RENAISSANCE-002 hydromechanical research
status: Current
document-kind: reference
scope: Draft/HOLD application-specific Water and Pixelboats research, with source-pinned diagnostic experiments and no production qualification
canonical-for: [rapier-renaissance-002-hydromechanics]
last-reviewed: 2026-11-30
related-documents: [source-models.md, dynamics-and-quality.md, native-active-environments.md, continuity.md, ../README.md]
---

# Hydromechanics research dossier

**Draft/HOLD. Research remains in progress through the full mission.** The currently strongest findings concern the application-side observation and integration model, before Rapier executes. They do not establish that a different physics backend would improve floating behaviour.

The accepted-main application control is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. The independent, unmerged Pixelboats donor is `59913b22bfd2bd653718c95fc203d3cb18967d03`. Accepted-main material-contact impulses and the donor's opt-in displaced-volume hydromechanics are different models. This dossier keeps their evidence separate.

## Navigation

| Record | Purpose |
| --- | --- |
| [Models, source trace and causal findings](source-models.md) | What each layer computes, verified sampling effects, exact integration and interpretation |
| [Dynamic response and mechanical quality](dynamics-and-quality.md) | Fourteen accepted-Rapier trajectories, cover-dependent equilibrium/stiffness and the bounded flat-plane oracle |
| [General row-field integration](row-field-alternative.md) | Executed bilinear-field integration alternative; preserves observation bias while removing tested cover dependence |
| [Active and reactive native workloads](native-active-environments.md) | 94 native runs, redundant mask work, reactive material activity and a failed continuation-equivalence control |
| [Causal continuation phase](continuation-phase-findings.md) | 52 further native runs isolate idle-history divergence to Wave round phase, with common-suffix and accessor-only controls |
| [Surface, wake and body-property controls](surface-and-wake-controls.md) | Resistance/cavity/capacity observations, budget-dependent wake order, independent source-equation replay and actual backend mass/I/COM readback |
| [Multi-owner wake protocol](multi-owner-wake-protocol.md) | Recorded source-model predictions and prepared eight-body native controls for the shared feedback budget |
| [Computational cross-review](cross-review-computational.md) | Independent raw-record reduction, semantic-clock interpretation and fluid-specific sleeping requirements |
| [Principal synthesis cross-review](cross-review-principal.md) | Integrated-claim review and precise Water-quantity/census qualifications |
| [Frozen performance-mission reconciliation](cross-review-perf-wave.md) | Exact no-op elision versus changed continuation phase, external parity evidence and a source-proved moving-fixture coverage gap |
| [Pixelboats as a research instrument](pixelboats-research-instrument.md) | Source-pinned controller/representation analysis and executed ideal hydrostatic references |
| [Vehicle loading and future ships](vehicles-and-ships.md) | Mass/COM authoring constraints, executed cargo/trim references and staged prospective hydraulic instruments |
| [Accepted Water resting load](accepted-water-resting-load.md) | Independent reduction of a principal application record, legacy load derivation and explicit wake policy |
| [Sample-age and delayed-heave model](temporal-model.md) | Executed mathematical delay/gain controls and a separately declared actual-dynamics protocol |
| [Quality and owner procedures](quality-and-owner-procedures.md) | Defined physical measures, portable mathematical apparatus and concise owner observations |
| [Requirements and opportunities](requirements-and-opportunities.md) | Mandatory contracts, physical-quality expectations, architecture tradeoffs and successor missions |
| [Continuation experiment protocol](continuation-experiment-protocol.md) | Pre-execution common-suffix, phase-intervention, surface/wake and backend-property controls |
| [Continuity record](continuity.md) | Executor loss, unavailable earlier raw files and the boundary of the recovered work |
| [Recovered native adapter metadata](evidence/adapter-recovered-02/adapter-metadata.json) | All 120 donor input checks, native/Godot hashes, exact probe/runner identities and host scope |
| [Recovered native adapter results](evidence/adapter-recovered-02/adapter-results.jsonl) | 55 actual-native fixtures, including controls, mask hashes and material census |
| [Integration model results](evidence/integration-01/integration-results.jsonl) | 240 new mathematical observations with separate reconstruction and quadrature errors |
| [Integration validation](evidence/integration-01/integration-checks.json) | 108 analytical area, moment, reflection and additivity checks |
| [First reconstruction failure](evidence/adapter-recovered-01/adapter-metadata.json) | Refused preparation caused by a malformed research definition hash; no physical observations were produced |

## Principal verified findings

**Actual supplementary native runtime:** a fully submerged 24 × 12 body has reconstructed wet area 288 in the open pool. A one-cell-wide finite wall at x = 141, with a full Water cell separating it from the body's right edge, changes that area to 144 and introduces a +27.456 angular impulse. Moving the same wall one cell farther away restores area 288 and zero angular impulse. These two wall fixtures have identical total Water quantity, identical body occupancy hashes and all immediate perimeter Water cells intact. The native row gauges explain the change. Neither Rapier, body motion, contact resolution nor thread scheduling participates in this observation. [Raw fixtures](evidence/adapter-recovered-02/adapter-results.jsonl)

**Actual supplementary native runtime:** at the same flat partial immersion, exact rectangle partitions of the same 24 × 12 union produce wet areas 144, 157.6667, 159.84 and 144. The common mass is 3.5, inertia 210, COM and native Boolean occupancy mask are identical. The analytic flat-water displaced area is 156. Per-proxy midpoint grids account for this dependence on collider decomposition. This is not evidence that the current fixed Pixelboats hull changes its cover during play; it is a requirement for future geometry replacement and cross-backend comparisons. [Raw fixtures](evidence/adapter-recovered-02/adapter-results.jsonl)

**Executed mathematical model:** denser midpoint integration reduces error relative to the reconstructed Water field, but error relative to an ideal sharp waterline is not monotonic. Across the defined 192 sampling cases, reducing spacing from 1 to 0.5 cells increases maximum absolute angular-impulse error relative to the sharp waterline from approximately 0.048 to 1.953. The denser rule is converging toward a smoothed reconstructed field; the coarser rule had partly cancelled that field's error. Exact integration of the reconstructed field is additive across the tested equivalent covers to floating-point precision. This supplies a useful research alternative without selecting it for production. [Model and summary](evidence/integration-01/integration-summary.json)

**Scope clarification:** the four-strip hollow frame receives lift from its 128 occupied square cells whether its 160-cell interior is initially Water or Empty. The donor explicitly supplies solid-volume buoyancy and no trapped-air/flooding model. Empty cockpit markings or empty ObjectShard cells must not silently become displacement volume. [Source contract](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/docs/systems/pixelboats.md)

**Actual accepted Rapier plus supplementary native diagnostic:** the same four rectangle covers settle at floating heights spanning 0.7570 cells in a frozen Current reservoir. A research intervention replacing only buoyancy with exact flat-plane integration reduces the spread to 0.0000112 cells while preserving the native surface resistance. The source-model force slopes also predict distinct measured heave periods. This establishes a mechanical consequence of the integration bias, not a qualified general-purpose coupling replacement. [Dynamic dossier](dynamics-and-quality.md)

**Unchanged accepted-main native source in a standalone diagnostic:** a stationary mask 28 cells above settled Water keeps four Wave chunks active when cleared/reinstalled every tick, costing approximately 3.08 ms per World tick with one worker on this host. A retained-mask control costs approximately 0.0011 ms after warm-up. Although idle material contents match, a later identical Water insertion yields different cell contents under the two continuing protocols. The work amplification is established; safe retention semantics remain unresolved. [Native dossier](native-active-environments.md)

**Measured causal native variant:** common-suffix controls show the later material difference follows the idle history. Aligning only Wave's round counter removes the cell/flux difference; setting it to 480 recovers the original repeated-mask trajectory. The original difference affects 535 cells but preserves exactly 5,819,100 Water quantity units, with L1 quantity difference 698. This identifies the retained phase responsible in the fixture, while leaving the intended production clock and broader retention semantics open. [Phase findings](continuation-phase-findings.md)

**Actual supplementary native runtime:** reversing eight equivalent column proxies on a fully submerged 128×64 body changes which 64 wake faces are written and changes forward resistance by about 6.566%. A smaller unsaturated control preserves identical flux and resistance under reversal. Equivalent covers also change resistance torque at oblique partial immersion. These are additional force/feedback representation requirements, not an observed live mutable-Pixelboats defect. [Surface and wake findings](surface-and-wake-controls.md)

## Runtime identity and recovery

The recovered adapter run uses Godot `4.7.stable.official.5b4e0cb0f` and diagnostic native SHA-256 `1f970638adc33fcb8cd15d4d288d908d20ef6bb1f1f9b45f2c16b903c3d521dc`. The donor's recorded GCC 14.2/binutils 2.44 toolchain differs from its release pin. Matching all declared source inputs and the library digest does not make that runtime production-qualified. No Rapier library is loaded in this probe; the fixture explicitly checks its absence. Hosted Linux evidence does not represent the owner's Windows/Ryzen/TITAN system.

The host outage destroyed the first temporary worktree and its unpushed measurements. The 55-case recovered run is new execution with new apparatus identities, not a reconstruction of those raw files. Its preceding failed attempt is retained. Source changes and results now live both in persistent Git objects and in the isolated research evidence archive. [Continuity](continuity.md)

## Reproduction

The [adapter runner](../../../../tools/rapier_renaissance_002/hydromechanics/run_adapter.py) requires the exact diagnostic donor native library; it refuses a different digest and verifies every declared native input against the donor commit. It creates a temporary minimal project, copies the two apparatus files into the output directory, records Godot identity, and preserves refused runs.

```sh
python3 tools/rapier_renaissance_002/hydromechanics/run_adapter.py \
  --godot /absolute/path/to/Godot_v4.7-stable_linux.x86_64 \
  --library /absolute/path/to/source-matched-diagnostic-native.so \
  --output /absolute/path/to/new-result-directory
```

The [exact integration model](../../../../tools/rapier_renaissance_002/hydromechanics/integration_model.py) uses Python's standard library and runs without Godot or a native binary:

```sh
python3 tools/rapier_renaissance_002/hydromechanics/integration_model.py \
  --output /absolute/path/to/new-model-directory
```

The accepted-main [native Water harness](../../../../tools/rapier_renaissance_002/hydromechanics/native_water_probe.cpp) and [runner](../../../../tools/rapier_renaissance_002/hydromechanics/run_native.py) have completed 146 hosted runs across the original workloads and the explicitly labelled continuation variants. Their prescribed masks do not include live rigid-body dynamics or adapter overlap ejection. Commands and limitations are in the [native dossier](native-active-environments.md) and [phase findings](continuation-phase-findings.md). Actual accepted-Rapier trajectory commands are in the [dynamic dossier](dynamics-and-quality.md).
