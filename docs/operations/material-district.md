---
title: Material District evaluator
status: Current
document-kind: guide
scope: Windows Material District draft, authoring, demonstrations and limits
canonical-for: [material-district-evaluator, assay-hall, studio-parts-and-art]
last-reviewed: 2026-12-27
related-documents: [reaction-quality.md, breakable-worlds.md, ../architecture/shared-workbench-authoring-data.md, ../systems/workbench-direct-art-batches.md]
---

# Material District

## Where do I start?

Extract the whole Windows folder to a writable location. Open **1 Workbench**.
On a fresh profile Maps opens in the lit Vulkan Forward+ Workbench. Search
for Saltline, Tide Mill or Assay Hall. The three shortcuts open them directly.
Use **5 Compatibility** for plain OpenGL. A fallback banner identifies the
picture. Keep the adjacent Profile folder for your saves and decisions.
Use **F2** and confirm to return to the feature launcher, including when
starting directly in a scene. Choose a new name for a start before saving. **P** runs or pauses. Use
**Test copy** and **Return** for a disposable run. Simulation ends the
current paint history, so try Undo before pressing Play.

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

Compare **Glass** windows, a banded **Pipe**, a mossy **Bank** or a hollow
**Liner** on the same footprint. Toggle **Proposed** and **Current**.
Escape cancels. **Keep result** leaves ordinary editable cells. When
revising a retained region this also removes its recipe. **Keep recipe**
retains the Play strokes, seed and locks. Manual erasures survive a later
revision. Protect details explicitly if you repaint them with the identical
value. Scenery planes accept results only. Undo reverses one acceptance,
including disconnected strokes. Check lining seams in Test Play.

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

Use **3 Tide Mill** or select the map and enable **Breakable**.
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

## What ran in the Windows player?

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
the compiler input hashes. The separate GCC build is for evaluation.
The repository's older production binaries lack the 238-slot catalogue.
Keep your original starts and evaluate on copies.
