---
title: Material Renaissance owner evaluation
status: Current
document-kind: runbook
scope: Concise physical Windows playtest of the Draft/HOLD material portfolio and ordinary Workbench showcases
canonical-for: [material-renaissance-owner-evaluation, material-renaissance-showcases]
last-reviewed: 2026-11-30
related-documents: [../../systems/material-renaissance.md, exotic-materials.md, ../../systems/material-renaissance-living.md, performance-registration.md, ../materials-lab-authoring.md]
---

# A living material laboratory

**Draft/HOLD — [PR #813](https://github.com/techrote/cybersand/pull/813).**
Allow about 15 minutes for the first tour. Use the evaluator linked from the PR's
current source-qualified run; its manifest identifies the build and any remaining
HOLD reason. Physical owner acceptance is separate from automated qualification.

## Open and move around

Extract the **entire** `CyberSand-Material-Renaissance-Windows.zip` into a writable
folder, then run **Open Workbench.cmd**. Keep the accompanying project, runtime,
source tools and evidence files together. Choose ordinary **Workbench**, then
**Materials Lab… → Current scene**. In **Demonstration scene**, choose one of the
four starts below and press **Load demo…**. Confirm replacing the current canvas,
wait for the Workbench acknowledgement, then close or move the Lab window.
Save a start you want to retain before loading another demonstration.

Use **Play / Pause [P]** and **Step [.]**. **Overview** frames the whole canvas;
**+ / −** or the mouse wheel changes zoom, and middle-drag pans in Free camera.
Living organisms are material cells, so zoom in to examine individual shapes.
Use **Restore start** to repeat a scene. The normal **PAINT** tool exposes four
new palette groups; hover a material for a Try/Watch/Limit recipe. A brush radius
of zero paints one cell. Empty is the eraser. Pause before precise construction.

| Demonstration | First things to observe | A useful experiment |
|---|---|---|
| **Afterhours foundry** | Rising warm Fuel Gas versus settling violet Vapour; slow Resin cure; Aerogel contact; charged falling grains; twelve isolated cooling-glass pockets beside a hot pool | Add a small Fire/Spark inlet to a fuel vessel, then compare fresh Resin with Resin touching an existing cured edge |
| **Pulse garden** | Feed-backed branching, anchored Morph Gel, four fed repair slits and one unfed control, pulsing wires, inhibited paths and finite Goo | Add Inhibitor beside a branch or signal, erase it to resume, then feed the previously unfed repair slit |
| **Lumen conservatory** | Vine canopy, flower trellis, wet kelp, horizontal creeper, open coral and mushroom compost; grazers, pollinator, recycler and predator | Zoom into the covered flower donor and its soil shelf; watch a pollinator carry pollen, deposit a spore and establish a daughter plant |
| **Spillway wilds** | A mixed ruin with wet vegetation, nano scaffolding, service wires, flowers and a decomposer floor | Erase the Oil tank's small Rubber gate above the Aerogel, then repair or obstruct the resulting flow; ignite the separate fuel flask |

All four are ordinary editable starts, without hidden emitters or automatic
replenishment. Reloading the same start repeats its authored geometry and initial
native state. Your painting, timing and selected policies can deliberately change its
subsequent evolution.

## Five experiments worth trying

**Grow a nano bonsai.** Paint a small Feed pile in a tray with a wide floor, put
Nano Seed against it, and leave room overhead. Feed is powder: a narrow pedestal
lets it slip diagonally away. The seed spends one Feed into Waste, then branches
with a finite shared budget. Add Inhibitor beside a tip; erase it later. Add
fresh Feed beside an exhausted segment to pay for another extension.

**Mend a real gap.** Put Repair Gel in a one-cell slit with hard surfaces on
opposite sides, then keep Feed touching it. The gel becomes solid Scar Tissue
and the feed becomes Waste. A lone floor or diagonal anchors do not suffice.
The Pulse garden's last slit is an intentionally unfed comparison.

**Make a signal path.** Draw a thin Synaptech wire and place Pulse Cell at an
end. Diagonal contacts connect too. Pulse Cell emits a finite 24 pulses and can
spend Feed to refill. Closed loops may retain a circulating wave after the source
is spent; erase a connection or add Inhibitor to stop it. The scene includes an
inhibited gate you can erase after a wave starts to experiment with phase.

**Help a new generation land.** Bloomboing collects pollen from an energetic
Bloom Climber, spending plant energy, then drops a real Living Spore. Give the
spore Sand, Packed Earth or another fertile support. The small glass cover in
the conservatory keeps one donor close enough to reach, and the nearby soil
strip supports the daughter. Other timber types are not all fertile: Wood and
Oak Timber are the admitted woods. Mycelium can build short stems and caps and
release its own finite spores on compost.

Pause and zoom into the covered donor before the first Play. Use Step to follow
the early pollen collection, delivery and germination; a late mature view can
hide that sequence.

**Close a small resource loop.** Nibblebyte eats vegetation into Waste;
Lanternsnail recycles Ash/Dust/Waste into Feed; Feed pays for nano growth or
repair. Coilviper eats Nibblebytes and legacy Mites. Critters have finite lives
and never refill or reproduce; recycling also spends extra life. The loop can
stagnate or go extinct. Adding a fresh small dose is an intentional resource
input, not a failure of an automatic ecosystem manager.

## Compare feel without changing defaults

Open **Materials Lab… → Current scene**, select Resin, Morph Gel, Repair Gel or
Grey Goo, and inspect the admitted viscosity control. Compare values **0, 128
and 255** using the same restored start and **Apply draft**. The value gates
sideways movement after vertical/diagonal attempts; a falling column is not a
useful viscosity comparison. Existing generic liquids remain available too.
Water, Lava, Acid and Oil have specialized consumers and do not gain this slider.

The evaluator includes three source-matched files in **Profiles/**: lateral
viscosity **0**, **128** and **255** for those four materials. Use **Load named
profile…** to prepare one, then **Apply draft**. Restore the same authored start
before each comparison; loading a file does not activate it. These files are
exported and reopened against the actual packaged runtime during qualification.

**Revert** restores configuration, not cells or elapsed time. **Restore start**
repeats the authored scene. A named profile is saved separately and loading it
prepares a draft for explicit Apply; it is not a global default. Source/runtime
mismatches are refused. Use the current-source examples under
`materials/catalogue/fixtures/renaissance` for isolated candidate authoring;
the original fixtures are retained historical controls.

## Save, containment and observations

**Save start [Ctrl+S] / Load start** preserve the authored construction, including
all 29 new material IDs. Undo/Redo edits construction history; it does not reverse
every tick of physics. Saving a start does not capture the evolved ages, pulse
phases or ecological population as a full physical checkpoint. The separate
existing native continuation capabilities retain their own supported-family and
source-identity boundaries.

Wall trays, narrow openings and Inhibitor are useful tools for controlled tests.
Grey Goo cannot consume Water or arbitrary construction materials; it spends a
finite shared lifetime. Acid terminates it and Inhibitor stops replication while
accelerating expiry. Aerogel consumes itself and Oil/Vapour to make Resin; it is
not a hidden Water reservoir or an insulating heat solver.

For a problem report, record the ZIP/source identity from its manifest, Windows
version and physical GPU, scene name, material and steps. Include a screenshot
or short clip, whether the scene was playing or paused, the selected Water
policy and any applied profile. Distinguish an expected exhausted population
from an unresponsive application or a broken material interaction.

The desired acceptance decision is whether this portfolio feels useful, readable
and enjoyable in the owner's actual Workbench. Hosted frames and timings support
that evaluation; they do not substitute for physical GPU results or authorize
merging. The PR remains Draft/HOLD until explicit owner acceptance.
