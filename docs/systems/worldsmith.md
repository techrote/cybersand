---
title: Worldsmith, building with pieces of a map
status: Current
document-kind: contract
scope: Portable assemblies, their capture, fitting and placement, the transaction across Play, rear layers, lamps and structures, its place in Undo, the shelf, kept versions, and the file others may read
canonical-for: [worldsmith, workbench-assemblies, assembly-exchange]
last-reviewed: 2027-01-02
related-documents: [workbench-direct-art-batches.md, paint-editor-bounded-shapes.md, strata-authoring.md, ../architecture/shared-workbench-authoring-data.md, ../architecture/workbench-interoperability.md, ../operations/worldsmith-evaluation.md]
---

# Worldsmith

**Studio → Worldsmith…** takes a working part of a map, with its layers, lamps, ties and hung
pieces, and puts it into any other map as one action with one Undo. It adds no painter, no
renderer, no physics and no second document. A placed piece is ordinary map content from the
moment it lands, and saves in the map's own format.

## Who owns what

| Part | Owner | The way in | Its answer | Undo |
| --- | --- | --- | --- | --- |
| Play cells and finishes | PAINT, then the native World | `commit_assembly` → `paint_queue` with the cells expected there | The worker's receipt, later | PAINT's stack |
| Rear layers | `workbench_layer_owner.gd` | `assembly_apply`, whole planes at once | At once | One entry in each plane, tied to the piece |
| Lamps, surface tuning | The Strata scene document | `set_scenery` | At once | PAINT's stack, while paused |
| Ties, hung pieces, support zones | The start's `structures` | `adopt_structures` | At once | PAINT's stack, while paused |
| Machines | The physical session | `crew.gd`, a changed cast for the same cells | A new session, later | PAINT's stack, while paused |

`worldsmith/transaction.gd` joins them. Nothing in Worldsmith writes to a World, a layer image or
a runtime table itself.

## What a piece is

`worldsmith/assembly.gd` owns `cybersand-assembly`, version 2, or 3 with machines: one JSON document, up to 4 MiB,
4,096 cells a side and 262,144 cells a layer. Version 1 files read as before. An older build refuses version 3. It uses the native forms: rectangles
`[x, y, w, h, id | finish << 16]`, lamp rows and Structures rows, each checked by the validator
that already owns it. Coordinates count from the piece's top left corner.

Three things are kept apart:

* **What was drawn, and where.** `cells`. Empty is never content.
* **What is meant to be open.** `carve`. Only this clears a destination, and only with **Cut openings** on.
* **What gives way.** The placement policy. It is chosen at the moment of placing and never stored.

`protect` marks cells a piece never writes. `clearance` marks Play that has to be open for it to
work. `sockets` say where another piece joins: a kind, a place and a direction out. A tie that
holds on outside the piece becomes a `support` socket, with the stock it was made for. `left_out`
lists what the capture could not or was told not to take. `provenance` is for people; nothing is
looked up from it.

## Sockets and runs

A socket has a kind, and may name a `family`, a `span` in cells, how much it may `give`, and a
`stock`. Two join when they face each other, stand cell to cell, and agree on all of these. When
they do not, the rail says which one it was.

| Kind | Joins | Counted as joined when |
| --- | --- | --- |
| `edge` | Solid against solid | Cells of both faces touch |
| `pipe` | An opening that goes on | Cells of both faces are open to each other |
| `mount` | A fitting to what is there | Something solid is behind its face |
| `support` | A tie to what holds it | The stock it was made for is there, in a zone fixed to the hull |
| `decor` | Looks only | Never. It says that nothing holds |

Pieces that share a family can be laid as a **Run**: drag a route, and `worldsmith/runs.gd` lays
lengths, corners, branches and ends along it, socket to socket. A corner or branch the family does
not have is refused and named; nothing is invented or overlapped. Same pieces, route and seed: same
run. **Row** repeats one piece evenly, **Pair** adds its mirror image. All three come out as one
ordinary piece made of pieces.

### Reworking a run

A kept run carries its route, its seed and any parts chosen by hand, in its own coordinates, so it
turns and moves with the piece. **Rework** takes it up where it stands: pull a corner or an end,
Shift+click for a branch, swap a part for another that fits, open or close an end, or split the run
in two. What would stay, come and go is drawn and counted before anything changes.

It stays the same piece. Parts that did not change keep their names, and so do their ties and
zones and whatever was set on them. Only new parts get new names. The old route and the new one are
one step in Undo.

### Turned recipes

A run, stroke or mechanism that is turned or mirrored keeps its recipe. The recipe is never rewritten:
it gains a `frame`, how it stands now, and is always built in its own coordinates and then turned. A
stroke reads the ground as it would look from there, so its cells come out as they stand. **Grow for
here** drops the frame and lets it grow for its new position, with down as down again. A piece
with machines may stand upright only, and a mechanism that has a right way up says so.

### Copies linked to the shelf

A copy placed with **Linked** on remembers which shelf piece it is, in which form, and how it was
turned, sized and painted. Changing the shelf piece touches no map. The list then says how many
copies here are older, and **Update** puts the new form in hand in place of the old one. Settings
changed on that copy stay; settings left as they came take the new default. A copy with hand-drawn
changes says that they would go. **Unlink** makes it its own, and **Pin** keeps it as it is when
others are updated.

The shelf keeps every form a piece has had, by what is in it. **Now ▾** lists them, to look at, to
place, or to make the present one again. An update can be taken in parts: shape, finish, what is
behind, lamps, settings. Parts need the older form on this computer and the same size.

**Copies…** lists every linked copy on the map, what each would take and what it would lose. Nothing
that would lose something is ticked. Any number are updated in one step with one Undo, or none of them
if one cannot be. A piece whose shelf entry is gone, or whose form this computer does not have, is
named so and keeps working. Copies with machines are updated one at a time.

## Pieces the map remembers

The optional `assemblies` key of a start lists the pieces it is made of: which cells of each layer,
which ties, hung pieces, zones and lamps, its sockets and settings, and the piece it is part of.
It owns nothing. The cells and ties stay with their owners and may be edited as ever. A piece that
is moved keeps its names, a copy gets new ones and its links point to each other. **Group** and
**Ungroup** change only this list. It changes in the same transaction as the drawing and goes back
with the same Undo.

## Brushes

`worldsmith/brush.gd` and `growth.gd` have twenty-seven. Each reads the ground it is drawn on and makes a piece from a
recipe: the brush, its numbers, a seed and the path. Same recipe, same ground, same cells. No
service is asked for anything.

* Some **bear**: real solids on Play. Any of them can be drawn behind Play instead, and then holds nothing.
* Some **dress**: rear layers only.
* Some **tone**: they change the finish of what is there, and never the stock.
* **Cutaway** opens what is there.
* **Drawn passage** and **Drawn pipe** are open runs along any line. Level or plumb ends are exact
  and carry a socket, so a passage 44 wide meets the Root passage kit and a pipe of 12 a water main.
  A pipe is strapped to the wall behind it with real fixed zones.

A recipe may also hold, and all of it is optional:

* `curves`: a number along the stroke, as two to eight points, each a share of it from 0 to 2. Any
  number the brush can vary has one, and so has its shade. `ramps`, from before, still read exactly as they did.
* `also`: up to four more brushes over the same stroke. Each finds what is already drawn as its
  ground. One that tones keeps to this stroke's own cells.
* `avoid`: places it leaves open.
* `plane`: the layer, for brushes that may stand on Play or only show behind it.
* `paint`: what it was repainted in later, so that it comes back in its own colours.

Roots, passages and pipes that begin or end on one already there lead out of it: a root thickens into
the limb, and a passage opens the wall. **Snap** turns this off.

The line can be bent by handles before or after it is placed. **Six…** shows six more of the same
stroke, by seed or along one number. Two can be kept beside each other and blended. **Recipes ▾** has
twenty-five that came with the program and your own; picking one shows what it has otherwise, and takes what you tick.

A stroke that bears or dresses is remembered with its recipe and can be taken up again. What a hand
has changed in it since stays, and so does what is pinned. Protected cells stay out of every brush.

A stroke that tones or opens owns no cells. `worldsmith/marks.gd` remembers what it changed and what
was there, so it is listed, taken up again, or **taken off**, which gives the old cells back wherever
nobody has changed them since. It belongs to the piece most of it is on, and goes along when that is
moved, turned, copied or kept on the shelf.

## Palettes

A palette names paints and what each becomes: `62:5` is stock 62 in finish 5. It is applied to a
piece in hand, or to a placed one with **Restyle**. Changes of finish only and changes of stock are
counted apart, because another stock burns, breaks and holds differently. A palette that would leave
a tie holding on to something that runs is refused. `data/assemblies/palettes.json` has twelve.
A shelf piece can be looked at, and placed, in any of them.

## Mechanisms

`worldsmith/mechanisms.gd` draws eight working assemblies from a few sizes: a carrier, a drop gate, a
slung deck, a drainage chamber, a weight over a slab, a light bank, a deck of barrels and a berth with a machine in it. Their settings are fields
the owners already have: a tie's strength, a zone's, a load's mass, whether a spare is linked, a
lamp's brightness. Changing one on a placed piece is one step in Undo and draws nothing. From a
group, the settings of the mechanisms inside it can be reached too.

## Machines in a piece

Barrels, crates, crawlers, diggers and the like may be part of a piece. `worldsmith/crew.gd` writes them
into the map's own cast, under numbers the map gives. Any change of the cast is a new machine session
holding the same cells, so it is a stage of its own: the drawing goes in, the cast changes, and only
when the new session stands is it one step of Undo. If either is refused, both are taken back. PAINT's
history is set aside for that moment and given back, and Undo still checks every cell it writes.

It takes about a third of a second and works paused, before the machine has moved. It is refused when
a machine would stand in something, when there is no room in the cast, when the map starts with that
machine as its pilot or a route names it, and while Breakable runs. Aircraft, boats and riders stay
with the panels that look after them, and a map that has any of them takes no machines from a piece.

## Checking and trying

**Check** reads the drawing: bodies that hang together, ties and what they hold, joints, mounts,
room. It marks what it saw as *drawn*, and what only the World can show as *try*. It never says
that something is safe. A repair is an offer: a move is put in hand where it would go, a link is
told first.

**Try** can carry a plan: ties to cut, places to open, areas to watch, and for how long. The
disposable copy does it, watches, and comes back. Its receipt lists what the World did, by step.
Both versions can be measured under the same plan, and what came out otherwise is put in words. Hung
pieces are followed: whether each came down, how far its middle is from where it hung, and whether it
lies still. Ties, loads and lamps are
matched by which piece they belong to, not by place in a list, and when the plan did not reach both versions
alike the comparison says that instead of calling them equal. Plans can be kept by name. A finding on the Check page can be turned into a plan with one
click. `worldsmith/witness.gd` runs only in the copy, and only what was drawn can be taken over.

## Several pieces at once

**Arrange** lines up the chosen pieces by an edge or middle, or spaces them evenly, in one step. Each
keeps its names, ties and lamps. It is refused when two would stand in one another.

## What a layer can hold

A start keeps 32,768 rectangles on Play and on each rear layer. Grain and bark cost many.
`worldsmith/encode.gd` writes a rear stroke as its main colour with the rest laid over it, by rows
or columns, whichever is fewest. The cells are the same. When Play is full, the refusal says so.
Flatten makes room, and Undo does not reach back over it, so it is never done unasked. The Place page says how full
each layer is when a piece would bring it near the end.

## Taking a piece

Capture reads the authored start, composed from the accepted documents. It does not read the
running World, so what has fallen, flowed or broken since is never part of a piece. Flatten stays
its own separate operation.

Everything that touches the selection is named on the **Piece** page: it comes along, it becomes a
support socket, it is left out with a reason, or it blocks. A hung piece cut by the selection, or
one whose tie is not in it, blocks. A tie is given the strength, bending and transfer it had
where it stood, after every preset of that map, so that its next map cannot change what it is
worth. Support zones are cut to the selection. Liquid devices, course steps, surveys, the powder
source and a sky key stay with their map.

## Turning, mirroring, lengthening

| | Move | Mirror | Quarter turn | Repeat |
| --- | --- | --- | --- | --- |
| Cells and finishes, all layers | Yes | Yes | Yes | By module |
| Lamps | Yes | Aim and drift follow | Aim follows | One for each module |
| Ties, zones, hung pieces | Yes | Ends and balance follow | Yes, but no deck or ladder | Whole, never stretched |
| Machines | Yes, in a piece | No, they have a left and a right | No | No |

Nothing is ever scaled. A piece that may grow says so in `fit`: which cells along one axis are a
module, and how often it may stand. `step` takes that many cells from one edge of each further
module, for roots and branches. A module that would cut a tie or a hung piece is refused when it
is drawn. Liquids and powders turn like anything else, and then run out.

## Placing

`worldsmith/placement.gd` works a placement out in full without changing anything and without
using up a name. **Play** and **Rear** each choose: only into open space, keep what is there, or
replace it. Any of these refuses the whole piece: taken cells under the first policy, a protected area of the
map, lost clearance, a support that is missing, of another stock or not fixed to the hull, a hung
piece inside something solid, more than 20 lamps, a hidden or locked layer, or Breakable running.
**Any support** allows a hanging tie another solid, and is off.

Let go and, in this order:

1. The map is compared with what the preview saw. Any edit since refuses.
2. PAINT plans the cells and the save budget, as for a stroke.
3. Rear layers, structures and lamps go in through their owners.
4. Play is written last, with the cells expected there. The native World checks all of them before
   it writes one.

If any owner refuses, the ones before it are put back exactly: content, layer histories and
revisions. If Play is stopped with some cells already written, those are painted back and the piece
is gone. Should even that fail, the map asks for Restore start and will not save, as after any
partial edit.

## Moving

**Move it** takes the selection in hand while it still stands where it was. Esc, another page or
another tool leaves it there, with nothing written and nothing in Undo. Putting it down clears the
old place and fills the new one in the same transaction, so one Undo brings all of it back.

The preview judges the map as it will be once the piece has left, so a piece may move a little way
over its own place. Only the chosen cells leave. What merely shares their box stays. Ties, hung
pieces, lamps and whole support zones keep their names, order and links. A zone that still holds
something else stays, and the part that came along gets a zone of its own.

A move never cuts anything without saying so. It is refused when a tie reaches out of the selection
at either end, when a tie left behind would lose its steel or its support, when a valve is part of
it, when cells of the piece would be lost under what is there, or when the piece itself has been
edited since it was taken in hand. Edits elsewhere do not matter. An ordinary placement is held to
the same rule about ties it would draw over.

## Undo

One Undo takes back a whole piece, one Redo puts it in again with the same names. Lamp edits and
applied Structures edits now take their turn in the same order as painting, while the World is
paused. Undo on a rear layer still belongs to that layer alone, except that a placed piece goes
back whole from there too. A later edit on a rear layer has to be undone on that layer first.
Playing retires this history, as it always has.

## Versions

**Try** keeps two versions of the start, names what differs, and plays either in the ordinary
disposable copy. The copy reports steps, ties holding, pieces hanging and pieces loose. In
Breakable, what is drawn stands until something beside it goes, so do something in the copy.
**Take over** makes the ticked parts of a version the map's, as one Undo. It takes what was drawn.
Nothing that happened in a copy is ever part of it.

Versions belong to one authored document. `document_id` on the Workbench is given when a start is
installed, and lasts through edits, Undo and Redo, saving under any name, Flatten, Restore start,
Breakable on and off, and Test Play. Any other start gets a new one: another map, a new canvas, and
also the same file opened again, since nothing in a file shows that it is the one that was open.
Versions of an earlier document are named as such and can be neither compared, tried nor taken over.
Keeping a new one lets them go. Size and name are never used to decide.

## The shelf

Pieces are in `user://workbench-assemblies`, one `name.assembly.json` each with a picture beside
it. They are written whole or not at all. Pieces that came with the program are in
`res://data/assemblies`. Cast kits and lifted art appear on the same shelf and stay in their own
formats. A placed piece is a copy: changing or removing the one on the shelf reaches into no map. A
file that cannot be used is shown with its reason.

## For other programs

ACAC, ACRMAPS or anything else may read and write these files. Write `looks` as the finish
catalogue used, take IDs from the native catalogue, keep rectangles inside `size`, and give every
tie and hung piece an `id` of its own; placing gives fresh ones. Unknown fields, unknown stock and a
newer version are refused. A file is data: nothing in it is run. No network is used.

## Limits

* Aircraft, boats and riders cannot be part of a piece, and a map with any of them takes no machines from one.
* Machines are not mirrored or turned, and copies that have them are not updated together.
* **Export map** writes no machines.
* The finished picture under the pointer is drawn up to 65,536 cells. Larger pieces show flat colours.
* Surface tuning is map-wide. The map keeps its own.
* Valves, drains, nozzles, course steps and surveys belong to the map and stay with it.
* A branch, corner or end needs a piece of the family that has it. Decks have no corner.
* A solid arch stands across the way in a side view. Draw it behind Play to walk past it.
* A kept run is laid again from the shelf as it is now. If a piece it used has changed there, those parts show as new.
* A stroke that was turned by an older build lost its recipe then, and has none now.
* Recessed air zones drew odd colours over rear layers in Vulkan, so no map here uses them. Why is not known.
* A preview checks what is drawn. It cannot say how a mechanism will behave once it runs.
