---
title: Worldsmith working journal
status: Historical evidence
document-kind: audit
scope: Chronological record of the Worldsmith work on claude/worldsmith-renaissance
canonical-for: [worldsmith-journal]
last-reviewed: 2027-01-01
related-documents: [../systems/worldsmith.md, ../operations/worldsmith-evaluation.md, ../systems/workbench-direct-art-batches.md]
---

# Worldsmith working journal

Branch `claude/worldsmith-renaissance`, from main `1a0cf79f7` (tree `cba1b4f58`). Draft, on hold for the owner. No native source, Rapier, CI policy or gameplay law changed. Windows, Godot 4.7, native `33043257eca2`, TITAN RTX.

## 1. What was there

Each owner had its own history and its own way of saying no. PAINT answers later, from the worker. The rear layers, lamps and structures answer at once. That decided the order: whatever can be taken back at once goes first, and Play goes last. PAINT already kept the chronology, the source fence and the save hold, so a placement is one more kind of PAINT record and not a second history.

## 2. One real piece, first

The suspended inspection carrier of Hush Vault R18 (techrote/acrmaps, ACR-0013): 1,736 Play cells, two rear layers, a lamp, two ties, a hung carrier and four support zones.

- Captured from the owner's saved start, kept, read back with its map gone, placed in Greenglass, which has no structures.
- Undo and redo in order around it: a stroke before, a lamp edit after. Every state compared whole.
- Saved and reopened in the map's own format. In native play its tie held, and when cut the carrier came down as its own body.
- Refused whole, with content, layer revisions and both histories compared: a plan gone stale, Play refusing last, a lamp refusing after the layers had agreed, a stop while staging.
- **Stopped with 4,096 cells already written**: painted back, and the native cells read open again.
- **A barrel standing where the piece would go**: only the native World knows. It said so last, and the layers and lamp went back.

Found on the way: a size bound added up inside a lambda stayed 0, since lambdas copy numbers. The check would have let an unsaveable map through.

## 3. What it costs

| Step | Carrier in Greenglass | 256 × 200 block, 51,200 cells on each of two layers |
| --- | --- | --- |
| A pointer move | 5 ms | 13.5 ms |
| Place, until the receipt | 300 ms | 890 ms |
| Undo or redo | 290 ms | 860 ms |

The first version took 680 ms for the carrier. Copying and checking the whole scene for a change at the end of two lists was most of that.

## 4. By hand

The rail was driven with pointer and keys in a test, and then looked at. On screen: page names were cut short, the ghost of the layers hid the finished picture of Play, and a carrier was offered a place inside a brick deck. All three are fixed, the last as a refusal.

## 5. Two kits, two maps

- **Industry**, 11 pieces from Hush Vault R18, Silt Crown R20 and Catenary Basilica R07. **Woodland**, 19 from Tempest Spires R02 and Sable Orchard R02, which share bark, moss and stone, and two grown here: a curtain of roots and a creeping root.
- The repeating run of the railed deck was found by comparing columns. The first one found was a stretch without a rail, which only a picture showed.
- **Tailrace Yard**, 25 placements, 11 ties, 16 lamps. **Rustleaf Hollow**, 25 placements, 7 lamps. Both were built by `tools/worldsmith`, through the same capture and transaction as the rail. Nothing else writes to them but their host.
- In native play, `test_worldsmith_showcase.gd`: of two carriers, the one on a single tie fell and the one with its spare linked stayed. Of two slabs, the one at 55 broke (62% left standing) and the one raised to 400 stayed whole. With its gate cut, the hopper went from 247 to 1 water samples and the basin from 0 to 226.

## 6. Versions

Each version ran in the real disposable copy, with its own window. The copy reported 11 of 11 ties, and 10 of 10 with one tie taken out. The first idea, a tie far too weak for its load, showed nothing: in Breakable, what is drawn stands until something beside it goes. That is how the product works, and the guide says so.

## 7. Two gaps found in review

**Move was cut and paste.** It cleared the source first and asked where to put it afterwards, so giving up half way left a hole. The source now stands until the one transaction that does both.

`test_worldsmith_move.gd` works out separately what the whole map ought to be, and compares every cell of all four layers, every structure row in order, and every lamp:

- Moved across the yard, mirrored on the way, by 10,3 and by -9,-2 over its own place, and with only some of its cells chosen: as worked out. One Undo and one Redo each.
- Carried about and let go: nothing changed, nothing in Undo.
- Refused with nothing changed: taken ground, a tie reaching out at either end, ties left behind, the piece edited while in hand, a lamp dimmed between the click and the writing, a barrel where it would land, and a stop on the way.
- In native play the moved carrier hung by its tie and came down when that tie was cut.

Two faults of the new code were found this way. The rail checked its own half-finished move, saw the lamp already gone and called the piece changed. And an owner's refusal was overwritten a frame later by "Ready", so nobody could have read it.

**Versions went by size.** Any map of the same size passed for an earlier version of this one. They now belong to a document identity. `test_worldsmith_identity.gd`: kept through a stroke, a tie edit, renaming, saving, Undo and Redo, both versions back from Test Play, Restore start, and Breakable on and off, which makes a new World and a new Main. Refused after the same start was opened again, and after a blank of the same size was given the same name. A version overtaken by an edit was refused. Ties alone were taken over from A with the drawing of B left as it was, as one turn in Undo.

## 8. Neighbours

Run on this branch and green: paint editor, edit ordering, recovery, deferred paint, agent undo, Flatten, GEN, combined authoring, art layers and donors, layer stamps, Strata document and layers, patterns, Studio, Structures panel and authoring, Breakable, lamps, lit start, the lighting panel, Test Play, Playbook, Fieldwork, the scene composer, material studies and every suite that reads the map list. One of those failed first: the map roster expects machines unless a map is listed as starting without them. Both new maps are now on that list, where the check is the stricter one. The lighting panel and Playbook suites stop without their launch arguments. So does the lighting panel on the untouched baseline.

## Not claimed

- These were scripted native actions and pictures, not a person playing. No traversal was tried.
- A preview is checked geometry. It says nothing about how a mechanism will run.
- Only a TITAN RTX was measured. Linux and the web were not run.
- Machines still go in through Kits. To group them with drawing, a retained session would have to keep PAINT's history.

## Renaissance II, 2 January

**Two CI failures of our own.** The hosted regression on `b55abd94d` failed in three cases: the
paint overlay asked a bare bench for the rail, and a command description matched the search for
"fit world". Both fixed in `5239978ca`, whose full run passed.

**What a run is made of.** Every family is one cross section carried along a line, an arc or a
fork, and is exactly that section at each socket. So lengths, bends, branches and ends meet without
a special case, and the test can ask for it: five families, five routes, every joint cell to cell.

**What the tests turned up in the product.**

* A drag is never level. A route 4 cells off grew a second corner, until less than 20 cells across stopped counting as a turn.
* A linked spare kept the old tie's name in a copied piece, so its switch was refused. Names are now changed there too.
* The water main in Verdigris Shaft fell down when its plug was cut. Nothing had ever held it. Strapped lengths and bolted decks now carry real zones fixed to the hull.
* A slab at strength 1 breaks under the weight at rest, whatever blow it may take. At 10 the blow decides: 40 breaks, 2000 holds.
* Solid arches closed the way in the labyrinth. The test walks an eight-cell square from cave to cave, and failed three times before the ways were open.

**What a map can hold.** The labyrinth ran out of the 32,768 rectangles a layer keeps. The limit
stays. The same cells are now written in fewer: 52,187 rear rectangles became 38,507. Its builder
flattens Play between stages, as an author would, because roots on rock cost thousands there too.

**Measured under one plan.** Two versions of a hanging carrier, one with its spare linked. Both cut
the same tie at step 12. In A the load came down at step 12. In B it stayed.

## Renaissance III, 2 January

**Kept runs.** Laying a run again from what it remembers gives the same cells for every family and
route in the test. The first version remembered the route after its corners had been nudged to fit
the lengths, and would have drifted. It now keeps the route that was asked for.

**Turned up by its own tests.**

* Pulling a corner two cells off its line moved the whole run, so nothing stayed. A pull now keeps to the line it is nearly on.
* A copied run or stroke lost its recipe. Capture now takes it along.
* Leaving the Brush page dropped a piece that had just been taken in hand.
* Roots told to follow the ground jumped when the nearest ground changed. They now let go with distance and are smoothed.

**Costs on the finished maps, without a display.** 298 and 129 pieces.

| Step | Verdigris Shaft | Rootlight Labyrinth |
| --- | --- | --- |
| A pointer move with a piece in hand | 0.6 ms | 0.4 ms |
| Judging a place, lamp / large passage | 1.2 / 3.5 ms | 1.5 / 3.6 ms |
| Choosing a long run, before and after | 43 → 18 ms | 133 → 63 ms |
| A root stroke drawn afresh | 42 ms | 42 ms |
| A lamp, from click to receipt | 87 ms | 120 ms |

**Measured again in copies.** The same plan on two versions: in A the load came down when its tie was
cut, 24 cells, and lay still by step 50. In B it hung. The chamber ran dry in both.

**Found by the hosted run.** At `3c3497741` the labyrinth's root strokes were refused: they had been
kept before the brush learned to hug the ground, and lacked that number. Rebuilding the map had hidden
it here. A recipe from before a number was added now means its start value, and every stroke of the
Renaissance II map is read.

## Renaissance IV, 2 January

| Commit | What it holds |
| --- | --- |
| `1419466ea` | A comparison that knows which piece is which, a piece list that follows Undo, spray acknowledged while drawing |
| `3c43a5522` | Recipes that outlive a turn; tones and openings that can be taken up again and taken off |
| `eb99a441b` | A shelf with a memory: forms, parts of an update, pins, many copies at once |
| `0f8f629db` | Machines as part of a piece |
| `6f804e37a` | Curves, strokes that lead out of others, eight more brushes, recipes with layers |
| `40dd3206f` | Hollow trunks and galleries, 22 pieces in two families |
| `190098b0b` | Heartwood Mere |
| `0cc744734` | Machines and marks shown on the map; details in Verdigris Shaft and Rootlight Labyrinth |
| `a20ad27b5` | Tests corrected, see below |

**Three faults that stood at the start.**

* *"Both came out alike" when they had not.* Names of ties differ between two versions, and a plan that missed its tie in one counted as nothing happening. Acts now report whether they were done, and parts are matched by the piece they belong to.
* *The same words, for a second reason.* Found only when the packaged copy was tested with a display. There the next step is worked out while this one is shown, and until it is in no cell can be read or cut. A planned opening was then reported as "nothing there", and watched places read empty, in both versions alike. Ties were not affected. This was so in the earlier evaluators too. The step is now taken in first, and a headless test with a World that is always mid-step fails on the old code.
* *The piece list after Undo.* It was only drawn again when Worldsmith itself had changed something. It now follows the history.
* *Shard 11.* Not the runner. The spray's acknowledgement was read on a 150 ms timer, and only while nothing was being drawn, so Save could be refused for as long as the work went on. It is read each frame. The new test fails on the old code.

**Turned up by the tests.**

* A second rework dropped what a hand had changed before the first.
* A reworked pipe lost its sockets and straps.
* Two of the older brushes would have drawn otherwise once curves came in. Nineteen kept digests now hold the old drawings fixed.
* A machine moved a short way crossed cells its old body still filled. It is lifted out first.
* A test named with a part that does not exist ran another part and passed. Found when the hosted run failed on a case that had "passed" here: machines do not mirror, and the old check asked every mechanism to. Both are corrected.

**Measured under one plan, native.** Verdigris Shaft: the load at 208, 328 came down 24 cells in A and hung in B.
Barrels fell with their deck when its ties were cut, and stayed in B. Heartwood Mere, left alone,
drops nothing. With the plug cut, the cistern goes from 340 to 4 and the mere below from 294 to 619,
counted one cell in sixteen. The carrier in the bole falls about 575 cells. In Vulkan, two versions
of Tailrace Yard ran some 315 steps: 11 of 11 ties and 10 of 10 held, 6 of 6 loads hung in both.

**Costs on Heartwood Mere, without a display.** 152 pieces, one limb with two layers on it.

| Step | ms |
| --- | --- |
| Choosing the limb | 179 |
| Taking it up | 459 |
| Drawing it again with another curve | 281 |
| Putting it down, to the receipt | 747 |
| Saving the map | 409 |

A limb with both layers took 972 ms to draw when first written and 480 after, with the same cells.

**What is which evidence.** The figures, and the hosted tests, are headless with the real native World.
The maps, the mechanisms, the planned tries and every picture also ran in Vulkan on a TITAN RTX. Pages were photographed at
1920 × 1080 after being driven by the same buttons, by script. No person has played it, and no
traversal was tried. Linux is covered by the hosted run only, and the web not at all.

**Left open.**

* Recessed air zones drew magenta over rear layers in Vulkan. The maps do without. Not looked into.
* Aircraft, boats, riders, and maps that hold them, take no machine pieces.
* Exported maps carry no machines.
* Part of an update needs the older form on this computer and the same size.
