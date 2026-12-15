# CyberSand

**Cumulative development baseline 010A — Draft/HOLD:** the [current owner route](docs/operations/cumulative-development-baseline-010a.md) retains the complete #976 product, admits attributable mechanical/vehicle checkpoints, restores authentic Water comparisons and delivers one source-matched Windows evaluator. Full M5 completion is not a vehicle prerequisite. Mainline merge remains an owner decision.

**Cumulative feature reconciliation 009 — Draft/HOLD:** continue the [single cumulative source route](docs/operations/cumulative-feature-reconciliation-009.md). This joins selected #974/#970/#971 implementation, restores Water access and admits the recovered opt-in ObjectShard M5 source with three retained mechanical failures. Source integration is not final qualification; PressureFlow redevelopment remains on HOLD.

**An extensible pixel-based world engine and integrated environment for creating, simulating, inhabiting and exploring artificial worlds.**

The **cumulative stability mission 008** continues in [Draft PR #974](https://github.com/techrote/cybersand/pull/974), stacked on #966. Start with the [current stability and delivery route](docs/operations/cumulative-stability008.md) for the exact C1024 failure, supported C2048 correction, independent benchmarks and owner evaluation. Draft/HOLD remains; no merge is authorised.

The **performance purge 007** continues [PR #966](https://github.com/techrote/cybersand/pull/966)
on an experimental branch. Start with the [current owner route](docs/operations/performance-purge-007.md)
for selected Water Lab Candidate 002, retained C2 and accepted-main comparisons,
and source/runtime limits. Its focused owner, pause/Step and public Water
controls passed; broader qualification and physical-owner acceptance remain.
**Merge authorization is withheld; PR #966 remains Draft/HOLD.**
Earlier programme entries below retain their own dated scope.

The **cumulative Workbench admission recovery — Draft/HOLD** continues
[PR #895](https://github.com/techrote/cybersand/pull/895) in
[PR #896](https://github.com/techrote/cybersand/pull/896). The
[ordinary Workbench owner guide](docs/operations/cumulative-mechanical-owner-evaluation.md)
and [recovered admission register](docs/audits/cumulative-production-admission-recovery-002/README.md)
identify the independently extracted Windows evaluator, retained original
failures and current corrective qualification. Physical owner acceptance and
unrestricted production admission remain outstanding.

CyberSand is a paint-and-play creative medium, a simulation laboratory, and an emerging game-authoring environment. It combines native material physics, physically embodied actors, procedural construction, layered visual composition and machine-assisted authoring in a single interactive Workbench.

Originally developed as a C++ cellular-physics extension for Godot, CyberSand is growing into a domain-specific world engine in its own right. Godot supplies the application host, graphics and interface infrastructure; CyberSand supplies the World model, simulation, authoring systems and increasingly its own integrated development environment.

![Blacksite Nine — interconnected industrial districts in one CyberSand World](docs/images/blacksite-nine/blacksite-nine.png)

## Create in the World you inhabit

CyberSand is not designed around a single game genre or a prescribed end-user objective. A World might become a playable level, a living artwork, a hydraulic experiment, a destructible industrial landscape, a mechanical contraption, an artificial-life habitat or the foundation of an entirely new interactive experience.

The project takes inspiration from the immediacy of Minecraft Creative Mode, the in-world authoring of LittleBigPlanet, the accessible compositional tools of GameMaker and Macromedia Flash, and the material-level emergence of falling-sand simulations such as Noita. These are design inspirations, not claims of feature parity or comparative benchmark superiority.

The ambition is to make creation itself part of play: build something, put it into motion, inhabit it, inspect its behaviour and change it without leaving the environment.

## The Workbench

The Shared Workbench is CyberSand's principal creative and technical interface. It brings World editing, simulation controls, inspection, authoring and exploration together rather than requiring a separate conventional engine editor for everyday creation.

The interface is evolving towards an **Integrated Self Development Game Environment (ISDGE)**: a GUI-first environment with a low barrier to entry and progressively deeper access to the underlying systems.

| Depth of interaction | Intended experience |
| --- | --- |
| Play and explore | Enter a World, pilot an actor, observe and interact. |
| Create | Paint materials, place components, generate and arrange environments. |
| Configure | Inspect properties, adjust physical parameters and assign controllers. |
| Compose | Combine reusable parts, behaviours, signals and systems. |
| Extend | Author materials, generators, controllers and future logic modules. |
| Engineer | Inspect contracts, data, diagnostics and lower-level implementation. |

These are complementary design goals, not six separate application modes or a claim that every layer is complete. The aim is quick, direct GUI access to common tasks, with deeper controls and representations available as the creator needs them.

## Capabilities

| System | What CyberSand provides |
| --- | --- |
| **Material physics** | Native cellular simulation, ballistic material motion, intermaterial reactions, liquid and pressure behaviour, configurable Water laws and experimental physical models. [Water Lab](docs/operations/workbench-water-lab.md) |
| **Physical actors** | Articulated Rapier2D rigs, joints, real physical locomotion, actor tools and equipment, keyboard/scripted/external-policy control hooks and interactive actor composition. [Actor programme](docs/operations/physical-actor-programme.md) · [Actor rigs](docs/systems/physical-actor-rigs.md) |
| **World authoring** | Native material painting and editing, selection, authored starts, history and Save/Restore workflows in the ordinary Workbench. [Authoring contract](docs/architecture/shared-workbench-authoring-data.md) |
| **Procedural generation** | Gentek generators, reusable procedural recipes, generation inspection, semantic layers and architectural construction experiments. [Generation Workbench](docs/systems/generation-workbench-2.md) |
| **Collaborative intelligence** | Natural-language-assisted creative workflows, structured proposals and bounded native authoring, alongside experimental actor decision-model and external-policy integrations. More advanced workflows remain under development. [Documentation index](docs/README.md) |
| **Materials Lab** | Material authoring, configurable simulation experiments and supported native compilation through portable desktop tooling. [Materials Lab guide](docs/operations/materials-lab-authoring.md) |
| **Strata Theatre** | Layered native composition, reusable environment elements, atmospheric presentation and optional optical depth profiles. [Strata authoring](docs/systems/strata-authoring.md) · [Optics Lab](docs/systems/strata-optics.md) |
| **Persistent areas / RAMCACHE** | Opt-in retained authored areas, bounded native catch-up, residency management and durable travel/recovery within the admitted World domain. [Persistent-area guide](docs/operations/persistent-area-ramcache-evaluation.md) |
| **Inspection and experimentation** | Material and actor test scenes, native observations, performance recording and engineering diagnostics; richer interactive telemetry is under active development. [Validation evidence](docs/reference/validation-evidence.md) |

Individual systems have different levels of integration and qualification. See the status section and linked subsystem contracts for exact scope. In particular, not every feature is available in every host or compatible with every other feature.

The optional NetGraph remains a separate diagnostics and performance lane; its
availability does not turn observations into an acceptance gate. Follow its
current ownership through the documentation index and programme records.

### Material palette preview

<p align="center">
  <img width="598" alt="CyberSand material palette preview" src="https://github.com/user-attachments/assets/f49ebc85-d2bc-4404-96f2-a4eac07b6deb" />
</p>

*An existing visual reference for CyberSand's material palette; see the Materials Lab and current material definitions for the authoritative catalogue.*

## Worlds to explore

The existing showcases and test environments are both creative specimens and laboratories for the engine.

| Environment | Explore |
| --- | --- |
| **Blacksite Nine** | A continuous industrial complex of nine interconnected districts, from fortified laboratories to flooded underground machinery. [Guide](docs/operations/blacksite-nine-demo.md) |
| **Neon Reliquary and the city below** | A machine cathedral, dense homes, technological sewers and a drowned industrial landscape. [Guide](docs/operations/neon-reliquary-demo.md) |
| **Deepworks** | A layered exhibition of material reactions, architectural specimens and physical experiments across sixteen districts. [Guide](docs/operations/deepworks-exhibition.md) |
| **Player Playground** | Mechanical and material-based locomotion experiments, including stunt vehicles, acrobatics, flight and steerable native materials. Launcher or `--player-playground`; `--player=acrobat` selects that preset. [Guide](docs/systems/player-control-playground.md) |
| **Thunderbowl** | Actor-controller, manoeuvre and experimental policy test environments. [Guide](docs/systems/thunderbowl-control-reference.md) |
| **Semantic Depth** | Procedurally generated places with related Play, rear, atmosphere and far projections. Launcher or `--semantic-depth`. [Guide](docs/operations/semantic-depth-authoring.md) |

![Neon Reliquary — an elaborate machine cathedral rendered in CyberSand](docs/images/neon-reliquary/overview.png)

![Deepworks — layered material and architectural exhibition](docs/images/deepworks/deepworks-atlas.png)

## Design principles

- **Runtime-native creation.** Editing, exploring, testing and playing belong in the same environment.
- **Physical emergence.** Materials and physical objects participate in World behaviour instead of serving only as visual representations.
- **Progressive depth.** Make the easy things immediate, while retaining access to detailed parameters, behaviours and engineering controls.
- **Modular composition.** Develop reusable materials, objects, actors, generators and behaviours that can support many kinds of Worlds.
- **Collaborative intelligence.** Treat machine intelligence as a creative instrument and potential inhabitant, with inspectable proposals, explicit authority and bounded interactions.
- **Open-ended purpose.** Build a flexible world system rather than hardwiring the rules of a particular game.
- **Convincing behaviour.** Balance physical fidelity, aesthetic character, responsiveness and creative usefulness; keep deliberate approximations explicit.
- **Trustworthy development.** Preserve authoritative simulation ownership, reproducible evidence, safe authoring and persistence, and the distinction between automated qualification and human playfeel.

See the [owner authoring intent](docs/decisions/2026-11-14-owner-authoring-intent.md) and [product priorities](docs/reference/product-intent-and-priorities.md) for established decisions. The principles above describe product direction; they do not grant implementation or merge authority.

## Architecture

| Responsibility | Owner |
| --- | --- |
| Authoritative cells, material laws and bounded native work | CyberSand C++20 World engine |
| Native interfaces and immutable observations | GDExtension adapters |
| Interactive authoring, input, presentation and live Rapier objects | Godot main-thread application owners |
| Exclusive asynchronous desktop simulation | Existing worker and native pool; pool workers call no Godot APIs |

The native C++ engine owns material simulation; the desktop application coordinates native World operations, Rapier physical bodies, presentation and interactive authoring. The Godot host remains a substantial engine dependency, rather than a replacement for CyberSand's domain-specific systems.

The [post976 Web recovery](docs/operations/web-desktop-post976-001.md) builds the current native simulation and Workbench for compatibility and threaded browsers. Its experimental evaluator includes local preview launchers, authored-file transport and browser persistence adapters. The support register records actual browser results and restrictions; build success does not qualify interactive performance. Desktop and Web retain different execution and compatibility boundaries.

The [15 December local Web/refinement reconciliation](docs/operations/web-cumulative-qualification-004.md#local-refinement-and-web-reconciliation--15-december-2026) preserves those boundaries and original failures. Seven-area expedition remains desktop-only; fresh joined-source browser qualification and hosting approval remain outstanding.

## Development direction

CyberSand is under active development. The current focus is making its existing systems work together reliably, improving interactive performance and making increasingly sophisticated creation accessible through the Workbench.

**Implemented source and accepted defaults:** RAMCACHE and Strata Theatre are integrated;
RAMCACHE remains opt-in and enhanced Strata profiles remain optional. The accepted
PressureFlow renaissance changes the explicit **`--workbench`** entry to PressureFlow
Water with PF bulk, ballistic pour 8, inertia and 32,768 Ballistic Water slots.
Fast PF gas remains off. Launcher-opened Workbench and other ordinary entry points
retain their existing defaults. **Water Lab** exposes the Water settings and Apply
controls. See [Water Lab](docs/operations/workbench-water-lab.md#pressureflow-renaissance-controls)
and [configuration](docs/reference/configuration-reference.md#pf-renaissance-construction-and-workbench-controls)
for the actual entry-point distinction and supported options.

**This cumulative source is Experimental / Draft / HOLD.** Its presence in this
checkout does not admit all contributing programmes or qualify a new portable
archive. Current ownership and source-bound evidence remain in their canonical
records:

| Programme | Scope and retrieval route |
| --- | --- |
| Cumulative foundation | [#966](https://github.com/techrote/cybersand/pull/966) and its separate corrective successor own cold startup, complete numerical transport and rendering qualification. [Foundation record](docs/audits/cumulative-foundation-performance-closure-002/README.md) |
| Workbench delivery and recovery | [#895 / #896](https://github.com/techrote/cybersand/pull/896) retain the original admission failures and recovered evaluator. [Ordinary owner guide](docs/operations/cumulative-mechanical-owner-evaluation.md) · [Recovery register](docs/audits/cumulative-production-admission-recovery-002/README.md) |
| Persistence, ergonomics and creative workflows | [Workbench production](docs/operations/workbench-production-002-evaluation.md), [Art/Architecture first use](docs/operations/art-architecture-workflow-003-evaluation.md) and [creative ownership](docs/systems/creative-workflow-modes.md) distinguish native acknowledgement, recovery, model and physical acceptance. |
| Material Renaissance and Megaflora | [Material performance closure](docs/operations/material-performance-closure-004/README.md), [198-slot convergence](docs/operations/material-convergence-002/README.md) and [botanical qualification](docs/operations/megaflora/botanical-renaissance-qualification.md) retain ordinary-material, maturity and platform limits. |
| Mechanical and structural composition | [Mechanical consumers](docs/architecture/mechanical-consumers.md), [ObjectShard work](https://github.com/techrote/cybersand/pulls?q=is%3Apr+ObjectShard) and the [cumulative owner route](docs/operations/cumulative-mechanical-owner-evaluation.md) own current caps, custody and qualification. |
| Reciprocal Gentek construction | [Consolidated source/delivery record](docs/operations/swarm456-unified-mainline.md) and [owner acceptance guide](docs/operations/swarm456-owner-acceptance.md). Existing controls remain opt-in; old evaluator results keep their original identity. |
| World Art | [Unified pipeline](docs/tools/art-pipeline-unification.md), [viewer/capture](docs/tools/world-art-preview.md) and [source-specific evaluator](docs/tools/world-art-evaluation.md); art dimensions and native playable World limits differ. |
| Behaviour and complete-game authoring | [Logic Workshop metastudy #801](https://github.com/techrote/cybersand/issues/801) remains research. General logic modules, scenario/interface authoring and a complete ISDGE remain planned directions. |
| Presentation and physical playability | [PUBPRES evaluation](docs/operations/pubpres-playability-evaluation.md), [physical successor](docs/operations/pubpres-playability-final-001.md) and the [PLAY ownership ledger #305](https://github.com/techrote/cybersand/issues/305) retain their source-specific experiments, original negative controls and outstanding physical acceptance. |

The Material Renaissance predecessor's sparse-rest performance failure and later
botanical hosted failures remain in their original records. A later candidate,
different host or owner-hardware success does not erase those outcomes. Follow
the [canonical MicroScenarios programme graph](docs/operations/microscenarios-programme.md)
for dependency order; issue numbers do not define the join order. The accepted
[liquid preparation and receipt contract](docs/architecture/liquid-prepared-setup-and-receipts.md)
keeps whole-cell Water, exact accounting and physical-state custody distinct from
unfinished application, UX and Web work.

The active parallel portfolio candidate reconciles CI/backlog work, opt-in wet
Sand/material primitives and Workbench residuals. Its final qualification depends
on the independently completed foundation and five-feature joins. Neither a
provisional source union nor a lane-local pass is production admission.

See the [live pull requests](https://github.com/techrote/cybersand/pulls), [issues](https://github.com/techrote/cybersand/issues) and [foundational roadmap](docs/reference/status-and-roadmap.md) for current disposition. Draft/HOLD candidates require their own acceptance; a historical evaluator or successful CI run is not a blanket qualification of current main.

## Run CyberSand

### Windows desktop

For a portable evaluator, use the [ordinary Workbench owner guide](docs/operations/cumulative-mechanical-owner-evaluation.md)
and the [current delivery/recovery register](docs/audits/cumulative-production-admission-recovery-002/README.md).
Select an archive by its exact source and qualification status; an older successful
launch or package hash does not qualify this candidate. Extract the complete inner
archive into a writable folder and use that package's named launcher. Artifacts
may expire, and hosted Windows execution does not establish physical display,
controller, TITAN RTX or owner acceptance.

For a source checkout, the repository-contained Windows entry point is:

```bat
launch-desktop.cmd
```

It validates the pinned engine/runtime inputs before opening the Godot project. Read the [local build and validation guide](docs/operations/local-build-and-validation.md) for setup, native compilation, dependency/LFS materialization, Linux and Web routes and validation. Do not mix runtime binaries with unmatched source.

From the feature launcher, choose a showcase or Shared Workbench. **F2** returns
to the launcher and closes the current session. **F5** opens the articulated actor
selector where supported. Existing painting, configuration, history and Save/Reopen
controls remain available; shortcuts vary by host and feature, so follow its guide.
**F11** opens Neon Reliquary, **Shift+F11** opens Blacksite Nine, and
`--deepworks` opens the paused exhibition. Their guides retain camera, reset,
layer, painting and authored-map controls. **Player Playground** uses **1–7**,
**Tab**, **R**, **P** and **F** for preset, cycle, restart, pause and camera control;
physical controller and human-feel acceptance remain separate from headless tests.

Ordinary desktop launch fits an otherwise off-screen window to one usable monitor
once. It leaves ordinary resizing and explicit evaluation geometry under caller
control; pass `--preserve-window-geometry` after the engine's `--` separator when
an evaluation must keep the requested window dimensions. Web, headless, editor
embedded and non-windowed launches retain their existing policies. Pure geometry
controls do not qualify physical DPI or multi-monitor behaviour.

For pinned Linux execution and the separately qualified Web route, use the
[local build guide](docs/operations/local-build-and-validation.md). Desktop has an
asynchronous simulation owner; Web and the GDScript fallback have distinct
execution and material semantics. CYSD1 Save/Restore restores authored levels;
it is not complete deterministic replay capture.

## Developer and research documentation

- [Documentation index](docs/README.md) — subsystem guides, experiments and authority boundaries.
- [AGENTS.md](AGENTS.md) — development, source custody and CI rules.
- [Development handover](docs/operations/cybersand-codex-development-handover.md) — onboarding and checkpoint protocol.
- [Local build and validation](docs/operations/local-build-and-validation.md) — pinned tools, runtimes and platform distinctions.
- [Product intent](docs/reference/product-intent-and-priorities.md) · [Status and roadmap](docs/reference/status-and-roadmap.md) — direction and outstanding decisions.
- [Validation evidence](docs/reference/validation-evidence.md) — dated, source-specific results and limitations.
- [Source checkpoint and recovery](docs/operations/source-checkpoint-and-recovery.md) · [Current and historical validation](docs/operations/current-and-historical-validation.md) — retained M11 integrity and old checkpoint identities, separate from the current source/runtime and admission state.

The repository contains extensive historical research, experiments, qualification evidence and retained negative results. Historical records are not current implementation instructions. Source, current contracts, owner decisions and exact qualification evidence serve different roles.

## Licensing

CyberSand is currently a private development project. No public license has been selected for its original code, assets or documentation. See [licensing status](LICENSE_STATUS.md) and [third-party notices](THIRD_PARTY_NOTICES.md) before any distribution.
