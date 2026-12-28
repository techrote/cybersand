---
title: Stockworks and Material District evaluator
status: Current
document-kind: guide
scope: Windows Material District draft, authoring, demonstrations and limits
canonical-for: [material-district-evaluator, assay-hall, studio-parts-and-art]
last-reviewed: 2026-12-28
related-documents: [reaction-quality.md, breakable-worlds.md, ../architecture/shared-workbench-authoring-data.md, ../systems/workbench-direct-art-batches.md]
---

# Stockworks and Material District

## Where do I start?

Extract the whole Windows folder to a writable location. Open **1 Workbench**.
On a fresh profile Maps opens in the lit Vulkan Forward+ Workbench. Search
for **Kiln Annex**, Stockworks, Tide Mill or Assay Hall. **6 Stockworks**
opens the recovery plant directly.
Use **8 World Art Preview** for the standalone collection viewer. Pick a
collection in the left rail, press **F** for Fit and save the visible
viewport under `Profile/Art`. **Save backdrop** fits the full image within
2048 pixels per side. Use **Open folder** to find `backdrop.png` and
choose it as the distant sky. **Save full composition** keeps the full
resolution. See [World Art Preview](../tools/world-art-preview.md).
Edit the source packs in
`player/docs/world-design` and use **Reload** to compare changes.
Use **5 Compatibility** for plain OpenGL. A fallback banner identifies the
picture. Keep the adjacent Profile folder for your saves and decisions.
Use **F2** and confirm to return to the feature launcher, including when
starting directly in a scene. On a graphical desktop, returning from
a directly opened feature also leaves the menu visible. Only a fresh
launcher entry opens Workbench automatically. Choose a new name for a start before saving. **P** runs or pauses. Use
**Test copy** and **Return** for a disposable run. Simulation ends the
current paint history, so try Undo before pressing Play.

### Open the Places maps

Use **Maps** or open the numbered launcher. Each starts paused in Observer.
The coordinates below are canvas cells from the top left, sky included.
Zoom in with the wheel. In Studio, **Rulers** shows the cell coordinates.

| Windows launcher | Try it |
|---|---|
| **9 Caldera Works Classic** | With Reactions on, zoom below the big red girder. Use the **Spark** brush at radius 0 on (1028, 698), just above the switch under the handwheel. Press **P**. The shutter retracts, the reservoir spills into the lava and fresh stone forms at the lip. |
| **10 Last Shelter Classic** | Wait for **Breakable · live**. Use **Click blasts** with radius 7. On row 620 hit x 1938, 2019 and 2101 to cut the three straps under the bunker. Press **P** and watch the wet ward above the suspended camp. |
| **11 R and D Tower Classic** | In **R&D Tower**, use **Click blasts** with radius 20. On row 522 hit the diagonal and four uprights at x 751, 820, 948, 1076 and 1148. Press **P** and watch the upper offices settle onto the labs. |

**Again** resets a breakable map. For a permanent repair choose **Reactions**
when opening the map, or turn Breakable off to restore the editable start.
Save a copy before running. **My starts** reopens your cells and layers.
**GEN Places** carries the [original site recipe](../systems/gen-places.md#which-editable-maps-use-places)
for a deliberate redraw. The local GEN brush is separate.

### Compare Classic, L and XL

The matching L and XL shortcuts open the larger starts. The first numbers
below count functional spaces, including plant assemblies and shafts. The
second numbers count constructed cells in the surveyed footprint, rounded
to thousands. The [counting method](../systems/gen-places.md#how-do-the-l-and-xl-sites-work)
excludes empty sky, natural rock, fluid alone and far scenery. Classic is
an approximate hand survey. Fittings recur across rooms.

| Site | Classic | L | XL |
|---|---:|---:|---:|
| Caldera Works | 34 / 364k | 107 / 1,430k | 210 / 2,771k |
| Last Shelter | 21 / 307k | 63 / 1,183k | 126 / 2,089k |
| R&D Tower | 36 / 1,110k | 108 / 3,082k | 214 / 5,912k |

For an edit open with **Reactions**, pause and choose **GEN Places**.
Search by room name or double-click a bay. The drawing beneath the
rectangles shows Play at opening. Cyan marks water and brine, orange marks
lava and lime marks acid. The selection uses the original footprint.
Inspect the same rectangle on different Strata planes, then copy or
repaint the active plane. Save under a new name. **Generate it afresh**
previews a replacement based on the original site and seed.

For a cut use the map's intended mode. On Breakable sites leave **Back
walls** on. Pause, cut the indicated points with **Click blasts**, run
and use **Again** between experiments. A light panel can still punch
through a deck after it lands.

| Site | L | XL |
|---|---|---|
| Caldera Works | Spark at (1279,833) with radius 0. Follow the contact to the retracting slats and the stone forming under the discharge. | Spark at (1679,1113). On fresh copies erase the 26 × 15 plug at (750,595) to drain the high cistern, or the 34 × 16 plug at (3454,1104) to feed the hot runner. |
| Last Shelter | Radius 4 at (994,321) opens the service skin. For the suspended ward use radius 8 at x 1456, 1695, 1934 on row 666. | Try (291,369) at radius 4. Cut the ward at x 1916, 2186, 2456 on row 748 with radius 8. The eastern header at (3285,1196) has its own containment. |
| R&D Tower | Radius 6 at (508,281) frees the hanging panel. Use radius 18 at x 550, 940, 1330 on row 598 for the transfer. | Try (1588,405) at radius 6, then compare with radius 18 at x 1630, 2090, 2550 on row 606. Watch the service runs and the retained supports in the gaps between the falling labs. |

In **Paint → Parts + art → Build…** try a lab vat with and without its
seal. The other stamps are a brine lock, heat dump and strip relay. The
[envelope kit](../systems/material-appearance-and-rendering.md#building-envelopes-in-material-district-27-december-2026)
lists what survives heat, salt and impact. All four stamps place editable stock.

### Change the skyline or rock behind a room

In **Strata Theatre → Layers → Distant sky** choose Night skyline, Ash basin,
Quarry haze or a PNG. A custom image travels inside the saved map. Switch
back to the saved PNG after trying a preset. Use **×** to forget the saved
image. To see the original material backdrop again, select **Off**, then
enable **Background → Visible**. The Scripted and Effects planes remain
separate and editable. Classic keeps its original material backdrop.

The three authored bitmap files are in `player/godot/data/horizons`. Their
[painting script](../../tools/gen_places/paint_horizons.py) uses Pillow and
accepts a destination folder for your own variants. Use it for distant
scenery. Keep service runs, fittings and rooms in the editable layers.

In R&D Tower XL, hit the pane at (1605,449) twice at radius 10. Its hanger is
above it. On a fresh copy hit the pier at (3825,345) twice at radius 7 to
compare spalling against perforation. Then try the three transfer cuts
together. Watch the cable on row 546 follow separate slabs across the opening.
These surfaces use [the original fixings](breakable-worlds.md#which-part-of-a-surveyed-building-owns-the-rear-drawing).

### Check an attachment before painting

In **Paint → Parts + art → Batch** use **Jobs** to recall a saved take.
Check the origin and layer. A/B/C lists fill in the contact or conflict
beside each available take. Click **Edges…** to inspect the side and
depth, then **Probe in scene**. Pink cells are held back. Yellow pins
miss their mount and violet stock is disconnected from the seated pins.
**Flip mix** tries the opposite fit without moving your host pins.
Try another component, **↻** to revise just one take, or cancel.
**Try in Play** previews the proposal. Only **Adopt** writes it.
The [join controls](../systems/workbench-direct-art-batches.md#how-can-i-spot-and-refit-a-bad-join)
measure geometry. Test strength separately in a disposable copy.

### Return to a layered job

In **1 Workbench → Maps → My starts → Workshop**, choose **Open start**.
This is a later save of Fittings. Work on a copy. The editable original
is `player/godot/data/parts/Workshop.cysstrat`. It includes the geometry,
briefs and receipts for the saved takes. No connection is needed.

* In **Paint → Parts + art**, select one spot at (251,90) and click **Find**.
  It checks Frame on the upper brake. **Batch → Compare** brings back
  the accepted frame, its repair and its parent. Choose C for the old
  frame, leave the other parts Off and try the change under the scene
  lighting. Use **Current** and **Proposed** before **Adopt**. The small
  hand-painted punch at (254,90) stays in place.
* The join underneath the deck uses an Astra bridge and Terra conduit.
  The rear upright at (244,210) is a cropped and turned copy of the
  deck flange. Select **Scripted** to work on that decorative return.
  **Lift** copies the current selection. **Donor…** lets you crop, mirror
  and turn an editable source. **Edges…** checks local clearance and the
  neighbouring material on that layer. It cannot tell you who can walk
  through a gap.
* For a new job, mark openings with **Protect**, select the whole job
  and choose **Batch → Queue · Terra** or **Queue · Astra**. **Pins…**
  sets attachment points and what may vary. **Briefs** saves reusable
  directions. **Review brief** shows the outgoing cells and prompts.
  **Enqueue** starts live requests on a computer with ArtGenQueue.
  Reading or reopening a job sends nothing.
* Use **Jobs** to return from a different selection on the same layer.
  Open the editable count for replies or **Revise one**. Choose any
  compatible finished takes in A, B and C. Pick each part in **Compose**.
  **Try** previews the mix. To revise only one component, **Find** that
  component and use **Review repair**. The local profile holds the inbox,
  saved templates and review decisions. Keep it when moving the evaluator.
  The document keeps adopted parts and their source families independently.

### Work on a real machine part

In **1 Workbench** open **Maps → My starts → Fittings**. Pause on Play
and use **Paint → Parts + art**. The bronze drum and wall condenser use
different mixtures of Terra jobs. The two small marks on them were
painted by hand. The small projecting beacon used an author-defined
three-part brief. The editable original is in
`player/godot/data/parts/Fittings.json`. Save your revision under a new
name to keep the starting version handy.

* **Select** a spot on the left drum, for example (123,166). **Find**
  expands the selection to the recorded machine and checks just the
  mechanism. **Batch → Compare** recovers compatible editable sources.
  **Try in Play** starts with the saved colours. Press **B** to see
  another take on that same drum, including its cyan lighting. Only
  overlapping areas of matching parts can take the alternate materials.
  Switch between **Current** and **Proposed**.
  Close to discard. Only **Adopt** edits the map.
* For new work, select a footprint up to 128 × 128. Protect any opening
  first. Choose **Batch → Queue · Terra**, set a role, mounting edge,
  brief and takes. **Custom** accepts smaller selections and a list of
  your own parts in paint order. The socket count checks geometry.
  A split means some cells have no four-neighbour path to a touching
  socket. This does not establish structural stability.
* For a repair use **Find**, enter the change and select **Review repair**.
  Check the scope and locks before **Enqueue Terra**. Enqueue starts real
  work on the installed Main queue. **Jobs** recalls a submitted ID.
  **Read** checks its replies without spending again. The job count opens
  the requests and receipts. There is no queue or account in this build.
  The Astra option is a separate tier and may incur charges.
* Check the proposed changes, **Adopt**, **Undo**, **Redo**, save and
  reopen. Any brush changes under a placed part stay yours. Select a spot
  on the right bracket and **Find** to work on the housing instead.
  Keep the gap between the mounting arms clear.

### Workshop authoring evidence, 27 December 2026

Windows Godot 4.7 stable 5b4e0cb0f, TITAN RTX, Vulkan Forward+,
native library c51bdf92d3a15862e26cc2d0fb5cef6e56f453bb870fdfcb622a31bacfcea4f9.
These were scripted Workbench interactions during development through
3a9e6b9649. No route or independent play assessment is implied.

The Main queue returned 101 Terra jobs (247,593 input plus output tokens)
and 36 Astra jobs (101,879). Each Astra request had an identical Terra
prompt and guide. For each of hoist and splice, passes 1 and 2 used
`wb-{role}-{pass}-{tier}` with suffixes 01–24 on Terra and 01–08 on
Astra. The first two rounds used per-tier selection plans via Queue.cmd.
The repair used the Workbench controls. Transport completion alone did
not admit a drawing.

The installed brake combines wb-hoist-2-astra-02 and -03 with
wb-hoist-2-terra-03. The deck uses wb-splice-2-astra-07 and
wb-splice-2-terra-07. In wb-brake-polish-{tier}-01 through -04,
Terra 02 failed geometry review. Its single revision wb-frame-retry-terra-a
became editable. Astra 04 changed 462 frame cells. The five manual cells
and the splice stayed put. Undo and redo restored the compared cells
and source records. The upright came from lifting the hand-painted
Play flange and cropping 92 × 8, then mirroring and turning once.

On the aa735b56ea base, the first crop window and first Save as could
open taller than the viewport. The compact repair limits the height of
the wrapping labels. At a 1280 × 720 working viewport both actions stayed
reachable on first open. Private Scripted-layer controls measured minimum
recess depths of 14 and 4 cells, and an asymmetric seat showed a visible
step on reversal. None of those donors is part of the saved example.

The complete registry passed on 10c64999ce, but the separate Windows and
Linux graphical consumer-workshop returns both failed. A direct scene
change bypassed the navigation helper and looked like a first launch.
The desktop navigation owner now remembers the initial scene. With no
user arguments, the unchanged `test_mechanical_consumer_workshop.gd`
passed in Windows Vulkan and a fresh launcher still entered Main.

In the f6fdc9ace7 evaluator, Jobs recovered the right brake while the
viewport stayed on the lower deck. The navigation fix brings a recalled
job into view and keeps the last camera in Previous view. The subsequent
Vulkan check exercised both directions without changing the document.
The menu also reads a submitted revision from external plans without
local submission tags.

For offline verification use `tools/windows/material_district_play.py`
with the extracted Evaluator directory, a new output directory and
`joint_session`. It opens a disposable copy, compares embedded takes,
edits a coated ID 260, undoes and redoes, saves and reopens. The separate
`queue_authoring` fixture includes earlier recorded Terra and synthetic
Astra replies. Neither exercise submits jobs.

### Choose the starting mode

**Maps** shows the intended mode before replacement. Tide Mill opens in
**Breakable**. Assay Hall, Stockworks and Kiln Annex open in **Reactions**
with fixed supports. To take a structural test into the Hall deliberately,
choose **Breakable** in that prompt. When the previous mode differs it
is marked **keep current**. You can still switch after loading.

For a whole new map use **Generate**. Choose **gen007-deepworks**, select
512 × 512 and preview before installing. The portable project includes
17 profiles and their nested data. To work inside an existing map instead,
use **Paint → GEN brush**.

## How do I repair Kiln Annex?

Open **7 Kiln Annex**. Press **P** and watch the upper shelves first.
The lava-facing Fireclay fires into Heat Shield Tile. Heat crosses the
seven-cell shelf in 01 and ignites the oil beyond the partition. The split
in 02 leaves its oil intact. In 03 the wet pad protects the timber.

Press **Restore start**. On narrower screens use **Desk → Restore start**.
In Canvas, **Show tools** only brings back the interface.
Zoom into the centre of 02. Open **Paint**,
search for **303** and draw a one-column rectangle from (479,220) to
(479,221) on Play. The rulers show cell coordinates. Press **P** again.
Both oil bays should now light. The water control still holds.

Follow the lower flames from left to right in each bay. The dry span
in 04 burns through to the oil. In 05 the board carbonises but the flame
can travel over the top. A charred face alone is a poor firebreak here.
The water-fed Drench Pad in 06 keeps the oil. Try emptying its tank first.

### Build these parts in another room

Pause, **Select** empty Play space from 36 × 24 to 128 × 128 and choose
**Parts + art → Build…**. Try 84 × 56. Uncheck an input and **Preview**
to compare. **Adopt** puts editable stock in the selection. Undo before
running, or save a start and use **Test copy**.

| Assembly | What to change |
| --- | --- |
| Firing bay / Kiln repair | Remove Link to isolate the oil or patch the missing column with Kiln Shelf. |
| Quench trough | Leave Water out to test an uncharged pad. A horizontal Drain Cord 306 with air below its end can drain a charged pad after the water is gone. |
| Seam welder | Compare two banks, one without Link. Each heated Stitch Plate 308 converts one grain of Alloy Filings into a steel joint. Without heat the loose grain stays in its seat. |
| Grout sluice | Watch Slip Grout 307 drop into the left joint. The right seat is one cell wider and the water drains to the lower basin. Leave Plugs off to flood both. |

To reclaim ash, put Ash Cement 309 on masonry and rest Ash directly above
it. Wet the binder from the side, then drain. The ash sets into Lime
Mortar. A permanently flooded joint stays wet.

## What can I make in Stockworks?

Start paused. **P** runs the plant. **Restore start** brings back its loaded
hoppers, unbroken interlock and initial beds. These five stations share
one editable 1536 × 896 map. The signs and arrows are scenery. The loads,
probes and screens are Play cells. There is no pilot to steer.

| Station | Try this | What to compare |
| --- | --- | --- |
| Recovery screens | Start the three hoppers together. Replace a little of the sand with the wrong kind of grain. | Salt Screen 272, Cullet Chute 273 and Filings Grate 274 pass different cargo through a one-cell aperture. Sand stays above. |
| Interlock | Follow the upper Brine Probe through the diode to Drop Glass. Remove one diode before a second run. | Brine lights the line and the floor drops as glass chips. Fresh water in the lower bank holds the floor. A missing link also holds it. |
| Sea Cement | Inspect the two seams beneath the same load. | Brine makes a fixed cobble seal. Fresh water gives loose cement and an open drain. |
| Nursery | Zoom in on the tips above the dry row. Remove a section of brick beside Brick Ivy. | Wet Reed Knots climb from a bed. Ivy follows the wall. Ash Mats spread along char. A dry tip waits. |
| Flue house | Follow the arrows up from the three pockets. | A baffle admits smoke, a trap condenses steam and a Soot Bed collects smoke until it releases Coal. |

For heat tests, paint a **Felt Board** face beside **Pitch Pine**. Dampen
one edge with Water, then touch each with Fire. Feed more Fire to a
**Quench Tile** until its cyan charge goes dark. Refill it with Water
before the next flame. A **Tempered Pane** shatters if you quench it hot.
Chilling **Frost Block** with Ice gives Packed Snow instead. Use **Step**
to see the first product before surrounding materials react with it.

### Find, compare and revise a material

Open **Paint** and use the Studio palette. **New · 72** contains 32
building and thermal stocks, eight sorting and filtration materials,
twelve living materials and twenty sensors, gates and actuators. The
**Build**, **Sort**, **Living** and **Signal** filters narrow that list.
Search by ID, name, finish or use. Search for **Brine** to find probes,
joints and growth that respond to it. The short note explains what to
expect. Hover for inputs and limits.

1. Select A and enter **260**. Select B, search for **Glacier glass**,
   then choose **A / B**. These are two finishes on the same Frost Block.
   Compare them under the scene light. Mark a selection to see the
   comparison at its actual size. Without a selection the temporary
   samples span 4, 16 and 64 cells. **Swap** makes B the paint brush.
   Switch off the comparison.
2. Draw a rectangle. **Pick** samples an existing Play cell into the
   active slot. Right-click cancels. **Replace** uses B as the source
   and A as the result. A finished B limits the edit to that look.
   A plain B matches the whole material. Undo restores the previous coat.
3. Save under a new name and reopen. Studio remembers the two slots,
   radius, tool, selection, search and camera. **Pick** reports the coordinates,
   material and finish from the restored world. Touch the block with Ice
   and step. The new Packed Snow loses the coating. The untouched core
   keeps it. A save reconstructs the authored start, including the seed
   of a retained GEN brush. Live heat, sensor pulses, history and mid-fall
   positions are outside that contract.

**Finishes** offers 88 choices, 45 of them added with Stockworks. Try
Diamond tread or Welded plate on Steel Plate, Flemish bond or Canal brick
on Red Brick, Glacier glass on Frost Block and Carmine prism on Drop
Glass. They change the surface only. A coating stays on an authored
face where it can still be identified. Chipped faces reveal substrate.
Small detached parts may settle as grains, with a family tint instead
of a painted rigid face.

### Set the Art request and keep a generated view

On first opening **Art**, an existing selection supplies the initial
request. Edit X, Y, W or H directly. Hiding and revealing Art keeps
those numbers. Choose **Fit** to use the current selection again, or
drag a new **Select** rectangle with Art visible. Neither gesture
changes the bounds of a request already in flight.

When you install an **Architectural** proposal, Overview shows the whole
new map. The seed supplies the name, for example `architecture-161803`.
If the name is taken, the Workbench adds a number. Save under this
name or pick another unused one. The editor refuses to replace another
named start. You can continue saving the same generated document.

To restore a saved work area on Deepworks, use the free camera and
whole pixels. Zoom to 200%, save the named start, load it and install
the verified generation preview. When the save location occupies part
of the canvas, the same centre stays visible at 200%. Close the receipt
to see the original area. Older saves can recover the step when their
stored view width still matches. Fresh and pilot starts retain their
own framing.

### Generate or repair a local batch

On paused Play, **Select** a footprint up to 128 × 128. For a new machine,
allow at least 40 × 28 cells after reserving clearance. Choose **Parts +
art → Batch…**. Set the role, palette, mirror, seed and clear rows.
**Generate 3** uses the local drawing rules. No service or model account
is required. Compare the three editable proposals, choose a source per
part and set unwanted parts to **Off**. **Try in Play** relights the mix.
Toggle Current and Proposed before **Adopt**. Try Undo and reopen a
saved adoption. Select only the part you want to change and use **Repair
checked**. A prior adoption authorizes repair only where its original
cells still match. Protect additional areas before preview. Imported
source IDs, edits, original planes and decisions stay with the batch.
Local designs are identified as generated locally.

For an existing configured endpoint choose **Art provider**. Review
the model under **Art → Model prompt**. **Send brief** shares your brief,
palette, selected cells, a one-cell rim and locks. **Send repair** also
shares source planes. The endpoint may charge. The provider returns
proposals for review. Mix checked parts or keep a source for a smaller
repair before touching Play. A changed destination needs a fresh preview.
The included provider exercise uses an authored loopback HTTP fixture.
It checks the real request and adoption path without running a model.

## How do I compare finishes, build parts and review art?

1. Pause Saltline, click **Paint** and zoom in beside the SALTLINE sign.
   Search the Palette for **Satin**. Pick Aluminium Panel with Satin sheet.
   **A / B** overlays the two brush materials at widths 4, 16 and 64 cells
   under the local light. Switch it off and use Brush. The finish changes
   the face. It keeps the same Aluminium reactions. For an unlit preview
   the overlay says **tint**.
2. Open **Parts + art**. Select a rectangle on Play and choose **Build in
   selection…** for a Vessel, Door frame or Truss. Preview a shell alone
   and then with its lining. The parts fit a selection from 18 × 10 to
   128 × 128 cells. An existing obstruction stays with **Gaps only**.
   Check continuity before filling the vessel.
3. For a pump, first select anything to preserve and click **Protect**.
   Select a destination at least 88 × 56, for example from (621,269)
   to (730,334). Compare saltline-01 and saltline-02 with **Preview**.
   The second has aluminium vanes and a split gauge. Toggle **Proposed**
   to see **Current**. Clear Gauge, preview, switch back to Proposed
   and **Adopt**. Undo and Redo travel with the review record.
   Play stamps can block movement. For scenic dressing use **Patterns**
   and place it on a rear layer. The decorative shelf keeps a flattened
   copy. The original source planes remain in the reviewed asset.
4. **Brief** copies local context for a repair of the checked parts.
   **Import** reads a proposed JSON asset. It requires an explicit choice
   before applying anything. **Reject** records a local decision.
   **Art batches → Direct JSON → Stage** brings bounded drawings into
   the same review. No paid batch or public service is involved.

## How do I revise the Saltline route?

From **Paint → GEN brush**, select **Deck 1 · 17**. Try **Next seed**,
inspect both ends, then **Keep recipe**. Undo, Redo, save and reopen.
Drive Scout with D through the rinse house and across the second span
to the nursery. Hold A to return. A clear static preview still needs
a drive. Watch the wet intake grow beside the dry bed.

For a new Deck, use radius 11 and draw from the exposed roof edge at
(418,168) through (511,156), (644,166), (748,153) to (854,152).
Stopping in air gives a conflict.

## How do I fill a space with GEN brush?

Select **New** and **Bond**. Drag a curved patch into an empty gap.
With **Add** active, lift the pointer and continue the patch elsewhere.
Change the radius for the next stroke. Choose **Protect** to paint a hole
or right-drag to keep a box clear. **Back** removes the last draft action.
Existing work and protected doorways stay in place.

To revise a painted wall, toggle **Fill gaps** to **Replace** on a new
surface patch. Start on the material and finish you want to replace.
Compare **Glass** windows, a banded **Pipe**, a mossy **Bank** or a hollow
**Liner** on the same footprint. Toggle **Proposed** and **Current**.
Use **Only** to brush over just the parts you want. Multiple picks add
together without shifting the window grid. Escape cancels.

**Keep result** leaves ordinary editable cells. Revising a retained region
this way also removes its recipe. **Keep recipe** retains the accepted
subset, seed and locks on the chosen layer. Reopen and select that same
layer to find it. The brush never runs on load. Manual erasures survive
a later revision. Protect details explicitly if you repaint them with the
identical value. Each layer's Undo reverses one acceptance, including
disconnected strokes. Rear layers are visual. Check lining seams on Play.
A pinned Deck on Play always needs both ends and the complete span.

## What does Assay Hall show?

Open the Hall paused. **P** starts the lower tests. Compare the dry,
drenched and cold beams. Look below the tank floors for escaped acid.
Watch a hot deposit hit water and inspect four equal loads at the foot
of the hall. Thin deposits over concrete and brick cool to granite.
Stone stays hot here. A double layer insulates the bottom deposit.

The next row uses the R33C visitor and R41D Grey Goo pockets beside
controls. Compare the wet loam and the dry roots. Let the spark travel
first, then pause and dab Water into the tiny cup below a lamp. The
armed relay pulses. The broken wire beside it cannot arm. For a precise
one-cell dab the first lamps are at (1207,733) and (1395,733), with
the cups one cell lower.

Use **Breakable** on a fresh start for the upper rack. At blast radius
14 mark the left face of the first panel at (43,194) and cut its amber
neck at (46,238). Add 152 to both x coordinates for each next bay.
Compare the moving and landed face, chips and exposed edge. The cast
sample can break through the tray. **Again** resets the experiment.

## How do I break Tide Mill?

Use **3 Tide Mill** or select the map with its **Breakable** default.
Wait for **live**. Choose Click blasts and radius 14. Press **P** if
paused. Start with the drain
at (1024,498) to see the local spill. Release collar 1 at (1024,262)
over the gallery, then west pier 2 at (781,828). Cut the east supports
at (1346,623) and (1556,623). Zoom out to Overview, then use **Again**
and try the gallery close up. Compare Back walls on and off. Rear
facades carry no physical load. Their falls use the clearance measured
at release and can intersect moving wreckage.

## What changed in the room tests?

On 27 December 2026 the Assay Hall at `7a4329755a` ran on Windows x64,
Godot 4.7 stable `5b4e0cb0f`, NVIDIA TITAN RTX, Vulkan Forward+, automatic
workers, with native `79940aaa03cbafa4904a9e010957bf1be933082ed31b3e38e6d23c3598f7cd74`.
Use the `assay_hall` scene in the player helper. At turn 733 the dry beam
had 680 of 816 Wood cells left. Both the wet and cold beams retained 816.
The good, seamed and bare tanks had 0, 2,773 and 2,760 Acid cells below
their floors. Counting the whole chamber would have missed the leak.
All 176 wet Lava cells became Stone. All four pans accounted for 320
cells each. Both exposed masonry pans had set completely. Five intact
lines lit their lamps. None of the five broken lines did.

On the first packaged revision `d340fc7404` the ordinary Maps window
opened Saltline and the Windows UI recorded and undid a 49-cell Water dab.
A separate scripted run of the packaged executable passed the Hall's 160
checks. In the 920a912606 build, run from the Windows ZIP, Maps opened Tide Mill.
A desktop automation pass opened the drain, pressed Play, dropped the tank,
cut both piers and used Again. The dock came back intact but the Desk
disappeared. A new Main now carries the current Desk choice separately
from the one-time Maps request. The direct map shortcuts use the same
Water defaults as Maps. Explicit development launches with
`--workbench` keep their own Water policy.

For a repeatable drive, use the helper in the source checkout with
`python tools/windows/material_district_play.py Evaluator Run service_district --spillway`.
The full two-way drive uses scripted keys. Neither the drive nor desktop
automation establishes independent human play.


## What informed these choices?

The 43 reports in the [material wishlist](https://github.com/techrote/cybersand/blob/56d407aca62a9d1459ff91624c5b1f2a697ebeea/tools/worlds/MATERIAL-WISHLIST.md)
came from real authored scenes. Several pointed to different problems once
we compared surfaces under the same light or changed just one input.

* **Picking a surface (A1, L1, L3, L4).** A flat chip gives a quick search
  result. It cannot show glare across a window or the joints that swallow a
  narrow tray. A permanent second gallery would cover the work. Toggle the
  A/B shelf in the scene to compare a strip, a plate and a panel before
  committing paint. Clear float and Bottle green share a substrate. Neither
  emits light. A new pane still needs a contrasting layer behind it.
* **Racks (B1, B2).** A wet rack breaking does not isolate the bed from its
  plants or the load. We kept Rich and Spent Loam. Compare the wet and dry
  beds in the nursery and cut a stalk to see which tips stay connected.
  Trellis Bud gives the author a bounded plant. These observations do not
  establish why the original rack broke.
* **Containment (B7, B10).** Acid already ran out. Counting total Acid in
  the room hid whether it got out. The receiving tray measures the leak.
  Contact with a harder substrate spends more of the dose. A decorative
  tide stain offers no protection.
* **Damage (A8, A11, B3).** Painting Rust yellow would still give it Rust
  reactions. A shared nonferrous powder keeps the parent colour. The
  detached panel can keep its painted face while the exposed edge shows
  the stock. Physical rubble belongs to Play. Adding a body for every
  broken scenic tile would change how the building stands and falls.
* **Authoring (A4, A6).** The prerequisite already changed first-stroke
  handling. The local tools use its editor and normal Undo. They do not
  increase the layer rectangle allowance or replace whole-map GEN.

## What changed in the 16-bit version?

The Stockworks checkpoint at ce03dcca58 preserves the first 64 additions
at 238 through 301. The eight kiln and repair stocks occupy 302 through
309. The native cell still occupies eight bytes. Assignments stay below
4096 and the upper four ID bits have no flag meaning. No ID moved.
See the [Places adapter format](../architecture/shared-workbench-authoring-data.md#places-adapter-format). PAINT stores the ID in the low 16 bits and an independent finish
in bits 16–23. Versioned Workbench documents and baseline planes preserve
both. Old files are decoded according to their original layout, including
the original Assay Hall plane at (41,150) with Steel Plate 62 and finish
33. Keep old files and save new work under new names. Use a Workbench
level for wide stock. The historical compact CYSD1 demo format cannot
represent those IDs.

The physical quantity ledger keeps two 256-counter arrays when both
the current and the prepared populations fit. A high material in either
population selects 512 counters per array and marks the ledger schema
with `0x8000`. That bit belongs to the ledger version. Material IDs and
finishes keep their separate fields.

On 27 December 2026, the isolated Water IN admission function passed on
`7b8d873ee3` and failed on `e89a7f4cd1` with “prepared-population ledger
encoding not unique in actual capture”. The fixture expected 512 entries
in a compact capture, so it found no match. With the same MSVC 19.38.33145
x64 Release World objects, the fixture at `0d82793f0b` passed for both a
Water-only capture and one also containing Blast Laminate 310. Families
2 and 4 at mass bits 3 through 8 use one worker. Each case requires an
exact round trip, one unique match and refusal of a resealed change to
the prepared Water count. The runtime writer and reader did not change.

On Windows on 27 December, a focused scripted Workbench check on
TITAN RTX with Godot 4.7 stable, Vulkan Forward+, read ID 260 as red
byte 4 and blue byte 1. The separate finish texture read 82. The bare
and coated panels differed in the framebuffer. Ice turned the edge into
105 while the coated centre remained 260. Early trials exposed a lost
high byte in the render adapter and neighbour samples, and a stale 256-row
lighting lookup. Their visible symptoms included uniformly pale rims
and brown water. The corrected comparison used the full shader table.

The same 1600 × 900 Overview comparison with the portable player's blit
setting ran Tide Mill on the 0af347f4 development build before widening
and the cf967a99 runtime with the 5bd3b644d2 checkout plus the
light-history reset in 5cd5612f35. Both used automatic workers, a 2048 ×
1280 view, 90 warm-up turns, a drain cut, 42 turns, a header cut and a
west support cut at turn 85 of the measured interval. Across 420 turns,
both saw 4,133,942 cell visits in 419 distinct sampled snapshots and
ended with 44 breaks and 7 loose pieces. The sum of visits divided by
the sum of reported worker step time went from 0.624 to 0.630 million
visits per second. Median frame intervals were 17.88 and 17.62 ms.
The 95th percentiles were 21.97 and 21.89 ms, with maxima 37.16 and
37.57 ms. This includes mechanical work. It is a matched scene check
on one machine, without a speedup claim or a load-time gate.

The [native transition](../audits/2026-12-27-material-workshop-source-transition.md)
describes register layout, the original table limits and Windows build.
For a local check on an extracted player, use the package helper with the
new scene names **stock**, **stockworks**, **local_batch** and
**gen_authoring**. Each operates on a fresh copy. These checks use scripted
input. The older results below belong to the previous checkpoint.

## What ran in the Windows player?

### Install, export and desktop controls, 28 December 2026

The comparison is `32a3305e1a`. On Main, Windows Godot 4.7 used the
retained native build `ca5de8f832` (DLL SHA-256
`4cfe2de1b0b891aed3a2cf5a3a60b629dd38684bf2794525084ddf7caf562a7d`).
The checks below used scripted inputs in isolated profiles.

- **Install** at `f7045e04f4` covered Tower XL → 2048², seed 161803
  under Vulkan Forward+. The save refusal preserved the previous file's
  hash. Two consecutive saves kept the new map's identity. A further
  Vulkan check reopened the saved recipe, verified the map digest and
  loaded name after paint slot restoration, and saved again. The previous
  upper-left crop reproduced at 100% in this window. Its zoom can depend
  on the available canvas.
- **Preview** at `08ef990907` kept Mirror Marsh's full 2640×616 output
  byte-identical at 2×. The 2048×478 export passed the existing sky
  import guard. The oversized original still failed. Both actions stayed
  on screen at 1600×900 after saving to a long path.
- **Publication** at `9229500571` exercised native OpenGL and ANGLE
  on the TITAN RTX. The previous wide texture fell back to full uploads.
  The corrected blit retained ID 311 and condition 137 on an edge tile,
  erased to four zero bytes and kept the preceding frame exact. The
  one- and two-channel controls retained their exact padding. The
  [source review](../audits/2026-12-28-wide-empty-source-transition.md)
  covers the separate native compatibility decision.
- **Desk** at `a0af15c591` covered first-launch Playbook dismissal,
  Full toolbar, Tools & settings and Water Lab on desktop OpenGL.
  The Water control case passed 245 assertions. The Wave case passed
  804 assertions across 19 captures. The dedicated ANGLE composition
  case used its registered selectors and a retained shader profile.
  These checks do not establish route, timing or hosted acceptance.

### Desktop regression checks, 28 December 2026

On Windows, the extracted `5c5c3ccd82` player returned to the launcher
through **Desk → Feature launcher → Return without saving**. The separate
headless checks used Godot 4.7 and the on-disk reader corrected in
`d56efe3aa2`. Orbital Fabrication, Terraced Arcology,
Monumental Viaduct and Biomechanical Vault passed paused load, save and
reopen checks including their material and finish planes. Validate the
decoded start. The disk-only `paint_version` field is invalid inside a
live setup. Art tests at `6fa5734951` set Draw Focus before painting.
An explicitly enabled Wall destination can fill Empty. A subsequent
agent erase still excludes that Wall.

The retained Linux plugin at `5c5c3ccd82` imported
`std::__cxx11::basic_string::_M_replace_cold` at GLIBCXX_3.4.31.
Changing how Places assembles strings preserved the catalogue bytes.
The Linux build from `ca5de8f832` passed the existing runtime floor and
loaded with Jammy's `libstdc++.so.6.0.30` in Godot 4.7. All 72 Places
checks passed. This addresses the plugin import independently of
Windows Godot's generated backdrop descriptors. The source inventory
allows the three specific descriptors only with their registered inputs.

For the Linux OpenGL [capture set](https://github.com/techrote/cybersand/actions/runs/52192484438)
at `5c5c3ccd82`, candidate and independent absorption reference agreed
byte for byte across 16 frames. The historical comparison differed on
26 material IDs. The reviewed shader SHA-256 is
`05fc00e3352d2879c24481faf194dfffab0330b9078089d912686daf6e3906c1`.
This comparison covers the palette fixture only.

The separate opt-in compact shader at `322dd00fdf` matched all 36 raw
HDR rows in Linux Mesa 25.2.8 llvmpipe. On the Windows TITAN RTX,
ANGLE differed on one synthetic flair-47 fractional blend, by at most
one RGBA8 code. A second run reproduced it and found one more HDR
difference on a suppressed-flair row with identical RGBA8 output.
Forcing that ANGLE shader through native NVIDIA OpenGL
differed on seven HDR rows with identical RGBA8 output. The exact
comparisons remain in force. Neither run exercises the default Vulkan
path. The Windows ANGLE static region probe passed all 12 rows.

### L and XL, 27 December 2026

Scripted Windows Godot 4.7 Vulkan Forward+ on a TITAN RTX used the
release player staged at `8774f21b98`, the production library from
`c5295a8652` (SHA-256
`c14bc7f0cb3f3b80142eec046b6b527e47ef371ae696c21365040fa5f0706ac5`)
and the selected Rapier. With the transfer cut above, a 1600 × 900 window
and a fixed 1280 × 720 view at (1450,0), all 16 centre and 14 west
observations matched the Play records of the prior drawing path. The west
view began at (875,145). At turn 1080, 41 of 51 bodies were asleep. Again
restored both views. This is a sample, not a replay guarantee.

Separate runs of the timed site driver (480 second watchdog per scene)
excluded captures and paused commands. From release through aftermath
the two tower runs had worst frames of 37.6 and 35.6 ms at 57.4 and
57.5 turns/s. Overview peaked at 40.9 ms. The Shelter XL east spill
at (3285,1196), radius 12, in a 1024 × 576 view at (2749,901) went
from 43 intervals over 50 ms with the earlier attached rooms at
`7789a4e7f0` to 12. Worst frame fell from 80.5 to 68.3 ms and throughput
fell from 27.9 to 25.6 turns/s. A separate instrumented run spent
39.9 ms synchronizing bodies on turn 188 alone. Slow frames remain.

In [run 52179278117](https://github.com/techrote/cybersand/actions/runs/52179278117)
the Windows graphical qualification timed out on the authored start.
The reported message came from the installed callback. In a disposable
copy, setting the wait deadline to the return time of that frame reproduced
the failure with the setup applied, no pending request and an idle Workbench.
The previous loop skipped the last frame's observation. The revised
`test_cumulative_mechanical_workbench.gd` checks each result before
deciding whether to wait again, keeping the same 60 second wait budget.
Both this forced boundary and the ordinary script completed 127 checks
on Windows Godot 4.7 Compatibility with the library above, one worker,
`--resolution 1920x1080` and `--rapier-production-owned`. The hosted log
lacked the three predicate values. New timeout diagnostics include them.
The [follow-up qualification](https://github.com/techrote/cybersand/actions/runs/52182647961)
at `e89a7f4cd1` completed all 100 application and 12 graphical rows on
each system. Later changes require separate qualification.

On the same Windows candidate the 1280 × 720 shelf at 150% clipped
Controls and the bottom of the World by nine pixels. The layout at
`8a48f329e2` reserves space for the wrapped instrument rows and canvas.
**GEN Places** shares the Authoring row. **Material options** sits by
Display. The unchanged `test_workbench_workspace_audit.gd` with
`--pilot-by-instance` passed 364 Vulkan and 306 headless checks on the
revised layout. The Tools & settings shelf kept all 16 controls and a
1240 × 202 World in view. The test used a disposable project with the
layout change and the candidate library above, with a 120 second timeout.

See the [body transfer measurements](breakable-worlds.md#what-still-stalls-a-large-transfer)
for the additional coordinator changes, their matched local DLLs and
the remaining cost in Shelter.

### Earlier Windows checkpoints

On 27 December 2026, the verified player at `ffe9ac0077` ran on the
Windows machine and native build above. In the unmodified ZIP, desktop
automation opened Tide Mill from Maps, dropped the full tank before
opening the drain and cut the west pier. At turn 376 the display read
70 broken and 10 loose. Again returned both to zero, kept pilot 1 and
preserved the compact Desk and framing. The Saltline shortcut offered
1,087 changes for Deck seed 18. Keep recipe and Undo took the Play edit
count back to zero. Compatibility separately opened Maps with its
OpenGL banner.

The release player helper added a bootstrap scene to a disposable copy.
With automatic workers, 1440 × 900 and a 600 second watchdog per scene,
the surface review, Tide Mill, Assay Hall and Saltline runs passed 74,
34, 160 and 105 checks respectively. The Saltline run first hand-edited
one cell. The same seed offered 1,086 changes. After Undo, Redo and reopen,
Scout crossed both spans to x = 2,110 and returned to x = 174. The five
scripted mill cuts with an open drain produced 131 breaks and 15 loose
pieces by turn 347. The sequence and the timing of cuts matter.

The subsequent Windows package at 9744a4e264 stopped once after 11
checks on the way to the first pump preview. The report recorded only
the incomplete route. A second pass on unchanged files completed all
four scenes. The preview check now includes the selection and refusal
message to diagnose a recurrence. The cause remains open.

A separate direct-scene launch found that confirming F2 could send the
player straight back to Maps. On the same Windows Vulkan setup,
`python tools/material_render/scenes.py OUT` with the navigation change
on 9744a4e264 passed the Viaduct, Grey Area 51 and Workbench return
sequence. That route uses a 200 second process watchdog.

## Which sources belong to this build?

Windows candidate for [draft 1079](https://github.com/techrote/cybersand/pull/1079),
stacked on [One Workbench](https://github.com/techrote/cybersand/pull/1078).
The portable folder contains the editable Godot project, map sources in
`player/tools/worlds`, a per-file `binding.json` and `native.json` with
the native build identity. The Windows evaluator uses the LLVM-MinGW DLL.
The development checkpoint at 03ac349da2 and the earlier GCC preview
remain separate. For a production runtime the packager checks both
application receipts against the selected Git revision before staging.
The reciprocal generator uses separate executables. From the extracted
`player` directory, `python tools/ci/check_swarm_runtime.py --require-materialized`
checks their actual bytes, build records and Workbench admission pin
against the supplied definition sources. The packager runs this same
check on its archive. A stale helper or unresolved LFS pointer stops
packaging.
See [desktop verification](local-build-and-validation.md#district-windows-preview).
Keep original starts and evaluate on copies.
