---
title: Reaction Atlas guide
status: Current
document-kind: guide
scope: Opening, running, resetting, measuring and extending the labelled Workbench grids that compare material interactions
canonical-for: [reaction-atlas-use, reaction-atlas-baseline, reaction-atlas-coverage]
last-reviewed: 2026-12-22
related-documents: [material-mechanism-authoring.md, material-tuning-backlog.md, material-liveness-investigation.md, ../systems/materials-and-rule-kernels.md]
---

# Reaction Atlas guide

## What is the Reaction Atlas?

The Reaction Atlas is a set of eight Workbench saves with 592 isolated, numbered
pockets. Each experiment puts a working case, a matched control and useful
variants side by side. It studies the behaviour already in the build at source
`e5b4795ceb178714fa6cc25f18474eb4e433c878` and changes no native rule. It is
separate from Wideworld and is not an art showcase.

| Grid | Save label | Pockets | Subject |
| --- | --- | --- | --- |
| 1A | `Atlas-1A-Contact-Wet` | 104 | Contact rules with water, brine or acid (W01 to W26) |
| 1B | `Atlas-1B-Contact-Hot` | 120 | Contact rules with fire, lava, spark or molten-glass (H01 to H30) |
| 1C | `Atlas-1C-Heat-Time-State` | 120 | Ageing, burning, freezing, setting and copying (S01 to S24) |
| 2A | `Atlas-2A-Small-Life` | 66 | Small plants, spores and animals (L01 to L15) |
| 2B | `Atlas-2B-Megaflora` | 98 | The 31 large plants: fed, unfed and unanchored (F01 to F32) |
| 3 | `Atlas-3-Smart-Matter` | 60 | Signals, builders and feed (M01 to M13) |
| 4 | `Atlas-4-Mechanisms` | 16 | Four long chains, each with three broken versions (K1 to K4) |
| 5 | `Atlas-5-Showcases` | 8 | Eight set pieces built from the findings (X1 to X8) |

The generated [index](../../tools/reaction_atlas/index/INDEX.md), its
[table form](../../tools/reaction_atlas/index/INDEX.csv) and the
[coverage table](../../tools/reaction_atlas/index/COVERAGE.md) list exact
materials, IDs, quantities, ticks, counts and verdicts.

## How do I open, run and reset an atlas grid?

1. Run the `Open Atlas-….cmd` file for one grid. It opens the ordinary Shared
   Workbench, paused at tick 0, with a small pocket guide that can be folded.
2. Grids 1 to 3: press P. Every pocket runs at once, so neighbours can be compared.
3. Grids 4 and 5: choose a pocket in the guide and press **Paint + run**. This
   paints the trigger into the amber gate and starts time. You can also paint
   the trigger yourself and press P. Nothing else starts the chain.
4. To reset, press **Load start**. **Restore start** also returns to tick 0, but
   keeps a trigger you painted while paused, which makes it a quick replay button.

Trigger K3 within about 1,000 ticks. Its animals age while they wait.

## What do the pocket verdicts mean?

| Verdict | Meaning |
| --- | --- |
| never started | No cell changed, or only the heat source or signal source ran out |
| stuck halfway | It ran and stopped with starting material left |
| ran until depleted | A starting material or an energy store was used up |
| completed | It reached the goal or the last stage written for that pocket |
| still running | Cells were still changing in the last part of the run |
| runs without using anything up | It is active, but no starting material was lost |

Verdicts come from native cell counts and stored state at accepted ticks, never
from rendered colours.

## Which behaviours are not reproduced in default Workbench?

Nine contact rules whose active side is water 3 never fire in default Workbench:
W13, W14, W15, W18, W19, W20, W21, W23 and W26. Default Water uses Wave Flow,
which does not start contact rules. They do work after choosing
**FreeMass · original** in Water Lab and pressing Apply. In that mode the 1A save
showed every one of their products by tick 61.

The coverage table also marks what no pocket covers: stone 13 bracing, the plain
flow of paste 20, slush 21 and mercury 33, opt-in absorption and behaviour
profiles, and actors acting on materials.

## How do I compare a tuning change with the atlas baseline?

Set `REACTION_ATLAS_PLAYER` to a private copy of a Workbench player built from
the changed source, then run from `tools/reaction_atlas`:

```text
python atlas.py check OUT
python atlas.py check OUT States Smart
```

The command reruns the same planes headless and compares counts, first and last
change ticks, verdicts, stages and stored energy with `baseline/`. It lists every
pocket that differs. An unchanged player matches exactly with 2 or 5 worker threads.
Use `measure` and copy its JSON files into `baseline/` only when the new behaviour
has been accepted.

## How was the atlas checked in the real Workbench?

`verify.py` opens each save as its launcher does, presses the real
**Paint + run** button, pauses at chosen ticks and reads native cells. It then
runs the headless lab to the same ticks and compares every cell. `verify.py
ATLAS OUT ui` checks window sizes from 1280x720 to 1920x1080, wheel and click
isolation, save and reopen, and the Water law switch. Run windowed checks on a
private desktop if someone is using the computer.

Result on 22 December 2026, Windows, 1600x900:

- All 24 chain stages and all 31 showcase stages were seen in the real Workbench
  after pressing **Paint + run** on each pocket.
- About 21 million cell comparisons were made at tick 0 and up to nine later ticks.
  About 500 differed. Every one was a cell that was water in one run and empty in the
  other, at a moment when Water was moving. The cause was not found. Grids 2A, 2B
  and 3 matched exactly.
- **Load start** restored every save exactly.
- Saving under another name and reopening kept every cell and every survey row.
- The guide never covered its pocket, did not zoom the World under the mouse wheel
  and did not let a click paint through it.

## How do I add a pocket to the atlas?

Add an `Exp` with its `Pocket` entries to the matching `grid_*.py`, add its three
note lines to `notes.py`, then run `measure`, `shift` and `build.py`. Keep a
four-cell shell around each pocket: rockets travel two cells per tick. Run
`shift` before trusting a pocket whose outcome depends on a few flames or a single
moving cell.
