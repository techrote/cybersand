# CyberSand

CyberSand is a pixel-world sandbox for painting, simulating and exploring artificial worlds. Build a landscape out of materials, add water or machinery, then play inside it and see how it behaves. The Shared Workbench brings editing and simulation together: pause, change the world and resume without opening a separate editor.

[Getting started](docs/operations/getting-started-and-advanced-features.md) Â· [Windows evaluator](https://github.com/techrote/cybersand/actions/runs/49456423887/artifacts/16842196172) Â· [Documentation](docs/README.md)

![Blacksite Nine â€” interconnected industrial districts](docs/images/blacksite-nine/blacksite-nine.png)

*Existing showcase image, not a screenshot of the December 13 source revision.*

<a id="run-cybersand"></a>
<a id="windows-desktop"></a>
<a id="the-workbench"></a>

## Run and create

The [15 December integrated desktop](docs/reference/status-and-roadmap.md) includes owner refinement and optional Wave Hybrid. See [the operator guide](docs/operations/getting-started-and-advanced-features.md) for package identity and feature limits.

1. Extract the outer download and then the complete inner ZIP to a writable directory. Run **Open CyberSand Cumulative Workbench.cmd**.
2. In the Workbench, choose **Paint & save**. Create a blank canvas or load a generated world. Choose a material and paint with Brush or Eraser.
3. Use **Play / Pause [P]** and **Step [.]** to inspect what happens. Pause for shapes and history edits. **Water Labâ€¦** exposes liquid solver, profile and tuning controls.
4. **Save start [Ctrl+S]** saves the authored setup, not a full live simulation or replay. F2 requests a guarded return to the launcher; complete any required confirmation or writeback.

For a source checkout, the Windows entry point is `launch-desktop.cmd`. Use matching Godot, native and Rapier inputs as described in [local build and validation](docs/operations/local-build-and-validation.md). A Git LFS pointer is not a usable runtime. Linux and Web have separate setup and qualification boundaries.

<a id="capabilities"></a>
<a id="worlds-to-explore"></a>
<a id="create-in-the-world-you-inhabit"></a>

## What you can explore

| Area | Where to start |
| --- | --- |
| Paint, shapes and generators | [Workbench guide](docs/operations/getting-started-and-advanced-features.md#create-edit-and-inspect), [authoring contract](docs/architecture/shared-workbench-authoring-data.md) |
| Falling materials, reactions and liquid flow | [Water Lab](docs/operations/workbench-water-lab.md), [Materials Lab](docs/operations/materials-lab-authoring.md) |
| Physical actors, vehicles and machinery | [Mechanics and vehicles](docs/operations/getting-started-and-advanced-features.md#mechanics-vehicles-and-destructible-matter), [Player Playground](docs/systems/player-control-playground.md) |
| Layered scenery and procedural construction | [Strata Theatre](docs/systems/strata-authoring.md), [Generation Workbench](docs/systems/generation-workbench-2.md) |
| Persistent areas | [Experimental three-area RAMCACHE profile](docs/operations/persistent-area-ramcache-evaluation.md) |
| Recording, testing and diagnostics | [Gameplay recording](docs/operations/gameplay-recording.md), [Experiment Tower](docs/operations/experiment-tower.md) |
| Machine-assisted creative work | [Creative workflows](docs/systems/creative-workflow-modes.md), [World Art](docs/tools/world-art-preview.md) |

The launcher includes Blacksite Nine, Neon Reliquary, Deepworks, Player Playground, Thunderbowl, Semantic Depth, PixelTanks, Pixelboats, Materials Lab and other experiments. These are creative specimens and laboratories, not claims that every physical system is complete.

![Neon Reliquary â€” machine cathedral](docs/images/neon-reliquary/overview.png)

![Deepworks â€” material and architectural exhibition](docs/images/deepworks/deepworks-atlas.png)

*Previously published showcase images; see their dated guides for exact scope.*

<a id="development-direction"></a>

## Development status

CyberSand is an **admitted development baseline**, not a universally qualified production release. On 13 December 2026, [#976](https://github.com/techrote/cybersand/pull/976) merged the cumulative foundation. The [current status and roadmap](docs/reference/status-and-roadmap.md) records subsequent independent admissions and their limits.

- Ordinary launcher-opened Workbench uses Wave Flow. Explicit `--workbench` opens the retained PressureFlow bulk/inertia profile. Use Water Lab to inspect the applied law and change it deliberately.
- The current native catalogue has 198 slots, including reserved ID 10. A slot count is not a count of fully supported paint materials or interchangeable physical capabilities.
- PixelTanks and Pixelboats are included as reusable vehicle systems. The owner identified unresolved contact, loaded stability and flotation issues.
- M5 destruction is experimental; choose **Destruction Workshop (Experimental)** in the feature launcher. Repeated physical destruction remains under evaluation. The [owner corrective backlog](https://github.com/techrote/cybersand/issues/983) retains those observations.
- Native STRATA hierarchy and the seven-area expedition are in the integrated source. Use the feature launcher for expeditions. The direct Workbench shortcut and the feature launcher have different entry points.

See the [portfolio register](https://github.com/techrote/cybersand/issues/997) for pending work. No historical evaluator, successful individual test or proposed feature is blanket qualification of main.

<a id="architecture"></a>

## Under the hood

CyberSand uses a C++20 cellular World engine through Godot GDExtension. The native World owns material state; desktop simulation advances under an exclusive pacing owner and native worker pool. Godot owns presentation and input, and Rapier2D physical objects remain under the main-thread mechanical owner. Immutable snapshots and copied values cross ownership boundaries.

Desktop and Web have distinct execution contracts. The GDScript fallback is not physically or computationally equivalent to the native solver. See [architecture](docs/architecture/overview.md), [ownership and lifetimes](docs/architecture/data-ownership-and-lifetimes.md) and [configuration](docs/reference/configuration-reference.md).

<a id="developer-and-research-documentation"></a>

## Develop and investigate

Start from refreshed main and an independently scoped PR. Read [AGENTS.md](AGENTS.md), the [development handover](docs/operations/cybersand-codex-development-handover.md) and [repository workflow](docs/operations/github-development-and-release.md).

Use the [engineering knowledge tools](tools/docs/README.md) to retrieve current contracts, follow source links and verify exact evidence. Historical questions require the explicitly separate historical corpus. Retrieval ranks are not factual confidence, and dated experiments do not grant implementation or merge authority.

The [documentation index](docs/README.md) retains subsystem guides, programme history and experimental evidence. [Final cumulative admission](docs/operations/final-repository-admission-013.md) records the original source/runtime qualification and separate evaluator identity; [validation evidence](docs/reference/validation-evidence.md) retains dated results, including failures. See [product intent](docs/reference/product-intent-and-priorities.md) for the wider creative direction.

<a id="design-principles"></a>

The [post976 Web recovery](docs/operations/web-desktop-post976-001.md) builds the current native simulation and Workbench for compatibility and threaded browsers. Its experimental evaluator includes local preview launchers, authored-file transport and browser persistence adapters. The support register records actual browser results and restrictions; build success does not qualify interactive performance. Desktop and Web retain different execution and compatibility boundaries.

The [15 December local Web/refinement reconciliation](docs/operations/web-cumulative-qualification-004.md#local-refinement-and-web-reconciliation--15-december-2026) preserves those boundaries and original failures. Seven-area expedition remains desktop-only; fresh joined-source browser qualification and hosting approval remain outstanding.

Creation is intended to be part of play: runtime-native editing, physical emergence, reusable components and progressive access to technical controls. The broader integrated self-development game environment is a direction, not a finished general-purpose logic editor.

<a id="material-palette-preview"></a>
[Earlier material palette visual reference](https://github.com/user-attachments/assets/f49ebc85-d2bc-4404-96f2-a4eac07b6deb) (historical; current catalogue definitions are authoritative).

## Licensing

The repository is publicly visible, but no public license has been selected for its original source, assets or documentation. See [licensing status](LICENSE_STATUS.md) and [third-party notices](THIRD_PARTY_NOTICES.md) before distribution.
