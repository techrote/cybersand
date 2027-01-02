---
title: Worldsmith evaluation
status: Current
document-kind: guide
scope: Windows evaluation of Worldsmith, its kits, brushes and mechanisms and the four maps built from them, on claude/worldsmith-renaissance
canonical-for: [worldsmith-evaluation]
last-reviewed: 2027-01-02
related-documents: [../systems/worldsmith.md, depth-evaluation.md, deckwalker.md]
---

# Worldsmith evaluation

## What to open

Extract the folder to a writable place on Windows x64 with Vulkan. **Profile** keeps your pieces, maps and settings. **Views** has pictures. The first start compiles shaders and is slow once.

| Launcher | What it is for |
| --- | --- |
| 01 Rootlight Labyrinth | Caves joined by living roots, drawn with runs and brushes |
| 02 Verdigris Shaft | A vertical works of runs and mechanisms: water, twin carriers, a gate |
| 03 Tailrace Yard | The first industrial yard, built from cut pieces |
| 04 Rustleaf Hollow | The first wood |
| 05 Workbench | Any other map, or an empty one |

## Ten minutes with the new tools

1. Open **01 Rootlight Labyrinth**. On **Select**, pick the **Piece** tool and click a passage. The first click takes the run, the next the length under the pointer.
2. **Brush**: choose Hanging roots and drag under a ceiling. Change the numbers, try other seeds with **Show four**, then **Enter**. Select the stroke later and **Take up again**.
3. In the same page, turn on **Expert**. Add a layer, such as Moss, and pull the end of a ramp. **Bend line** gives handles.
4. **Shelf**, Root passage, **Run**: drag a route, and drag on from its end for a corner. Red says what is in the way.
5. Open **02 Verdigris Shaft**. Pick **Falling main** in the list and press **Rework**. Pull a corner. Red goes, green comes, the rest stays. **Esc** leaves it.
6. Pick **Gallery 2**, **Restyle**, **Palette**, Bone and hazard, **Enter**. **Ctrl+Z**.
7. Pick a carrier under the top girder. Its settings are below the list. The two differ only in **Spare linked**.
8. **Check**, What I see. Click a line that says *hangs on 1 tie*, then **Try it**. Or by hand: **Try**: keep A, link the spare of the left carrier, keep B, add **Cut main tie**, and press **Both**.
9. Turn **Breakable** on, press **P**, and cut the striped plug under the header tank at the top right.

## Five minutes with the first ones

1. Open **03 Tailrace Yard**. It is paused, which is how you build. **Shelf** has the pieces.
2. Double-click **Inspection carrier** and move over the map. Green fits. Red says why not. **Click** places it, **Ctrl+Z** takes all of it back.
3. In hand: **R** turns, **M** mirrors, arrows nudge, **End** drops it onto what is below, **Esc** lets go. On **Railed deck**, **]** makes it longer.
4. **Select**: drag a box round anything, or use **Touch** on something solid. **Look inside** shows what it is made of. Give it a name and **Keep on shelf**. It is there on every map.
5. **Move it**, or **G**, takes the selection in hand. It stays where it is until you put it down, and **Esc** leaves it there. One Undo puts it back.
6. Turn **Breakable** on, press **P**, and cut a carrier's tie. The left carrier hangs by one tie and falls. The right one has its spare linked and stays. Switch Breakable off to build again.

## Worth trying

* The two drop bays at the top right look alike. Cut both ties. One slab was made to take it.
* Break the striped gate under the first hopper. The basin below catches the water.
* **Try**: keep version A, change something, keep version B, and play each.
* In Rustleaf Hollow, hang **Root curtain** from a bough with **Rear: keep what is there**, and lengthen it.
* **Repaint** a piece in hand with material A of the palette.

## What to look at

Does placing feel direct? Is it clear why something will not go in? Is anything missing from a piece you took? Are the two maps places, or parts lists?

## Known

* Machines are placed from **Kits**, not with a piece.
* Playing clears Undo, as before. Build paused.
* Kept versions go with the map that is open. Opening any map, the same one too, starts afresh.
* A piece with large rear layers takes up to about a second to land.
* A start holds 32,768 rectangles a layer. Very detailed maps reach it, and the refusal says so.
