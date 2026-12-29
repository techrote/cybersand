---
title: Reaction quality pass
status: Current
document-kind: guide
scope: District material changes and controls, plus retained 22 December 2026 reaction tuning and backlog evidence
canonical-for: [reaction-quality-pass, tuned-reaction-rules, reaction-backlog-disposition, reaction-recipes]
last-reviewed: 2026-12-27
related-documents: [full-material-pass.md, reaction-atlas.md, material-mechanism-authoring.md, material-tuning-backlog.md, ../systems/materials-and-rule-kernels.md, ../architecture/wave-flow-v1.md]
---

# Reaction quality pass

## District materials

**Draft, 27 December 2026.** Open **Maps → Assay Hall** in the matching Windows
preview. Use P to run the lower bays. Compare Dry, Drenched and the cold
control, then follow the intact lining and the deliberately vulnerable seam.
The upper bays share a light and a receiving tray layout. In Test, turn on
Breakable and cut an amber pin. Use Again to reset the authored start.
The [editable source](../../tools/worlds/assay.py) keeps the graded
comparisons separate from the two district maps.

- On a dry beam, seven empty neighbours used to consume most Fire samples.
  A loose flame now lingers and looks for one dry unlit contact every eight
  ticks. Fuel-specific chance, burn duration and spread still matter. Flash
  powders keep their slower sample. Wet wood keeps the damp budget, and
  Water or Brine can leave a charred surface. A fire behind brick should die
  without crossing it.
- Acid was already finite. The former uniform cost let the same dose remove
  as much reinforced concrete as packed earth. The [shared rule](../../native/include/cybersand/material_lifecycle.hpp)
  now varies contact chance and cost on both settled and detached stock.
  Chemical Glass and Glazed Lining resist it. Ordinary window glass wears.
  Explicit pair reactions still take precedence.
- A shallow exposed Lava film cools where it rests. Concrete cools it to
  Granite Block. A refractory bed or cover of fresh Lava keeps it hot.
  Sand can let it sink before the crust forms. This is a local contact rule.
- On Rich or Spent Loam, put fresh Water beside a Trellis Bud. The root
  supplies a chain up to twelve cells above it. An obstruction stops the tip.
  Drying or cutting off the lower stalk leaves the upper segment dormant.
  A newly wetted root can revive only the connected chain. Brick and Brine
  cannot substitute for the planting bed and fresh Water.
- Spark a Metal run leading to a dry Latch Relay from the left. Wait for
  amber, then dab Water or Brine beside the relay. The short bright pulse
  lights a Signal Lamp. A spent relay stays dark under water until it dries
  and receives a new pulse. An Inhibitor Cell clears the arm. A broken feed
  or an already submerged receiver cannot arm. Keep the test pool clear
  of live Metal, which can boil it away.
- A colour-only change would leave copper subject to Rust rules. A different
  powder per finish would spend an ID on paint. Instead, nonferrous stock
  shares a dense Alloy Filings powder. Iron and steel stay in the Rust family,
  windows become Cullet, timber makes Ash and masonry makes Stone. The
  [crumble table](../../native/include/cybersand/material_mechanical_compat.hpp)
  records the parent on these five products as they move and settle.
  Loose grains carry substrate colour without a painted skin. Soft earthen
  stock still makes Dust and keeps its absorption register.

### Repeating the comparisons

The [standalone pockets](../../tools/reaction_atlas/district.cpp) run unchanged
against both `c0ed236f13f2a3c8a82919b768d1503ab98529d8` and the
[reviewed source](../audits/2026-12-27-material-district-source-transition.md)
`d45fac6f61da1d3a2acc720bb920fcbb5503ddd3`. Copy the pocket source to the
prerequisite checkout when comparing. In an x64 VS 2022 developer prompt with
a writable build directory run

```bat
cl /std:c++20 /bigobj /utf-8 /EHsc /MT /O2 /DNDEBUG /Inative\include /Fo:build\ /Fe:build\district.exe tools\reaction_atlas\district.cpp native\src\world.cpp native\src\material_rules.cpp native\src\render_snapshot.cpp native\src\settled_world_discovery.cpp native\src\scheduler_geometry.cpp /link /STACK:16777216
build\district.exe
```

Windows x64, MSVC 19.44, default World settings, isolated 72×52 pockets.
The same probe linked against the [evaluator's GCC objects](../../tools/windows/material_district_native.json)
returned every candidate value below. These are native measurements. Actor
collisions, camera and lit surfaces require a separate play check.

| Pocket | Prerequisite | District |
| --- | --- | --- |
| Wood lit at tick 96, then cells lost at 696 across 24 shifted beams | 2/24, 27/720 | 23/24, 689/720 |
| Cardboard | 2/24, 60/720 | 23/24, 690/720 |
| Oak Log | 1/24, 5/720 | 22/24, 299/720 |
| Moss Wall | 1/24, 2/720 | 16/24, 175/720 |
| Acid, 16 cells at 180 ticks, stock lost in packed earth / brick / concrete / reinforced / steel | 176 / 176 / 176 / 176 / 176 | 176 / 96 / 60 / 24 / 24 |
| Same dose on Chemical Glass / Glazed Lining | 176 / 0 | 0 / 0 |
| Lava liquid after 900 ticks on concrete / Firebrick | 56 / 56 | 0 / 56 with 56 Granite Block on concrete |
| R33C, climber cells after 600 ticks, seven positions | 352–568 | 478–570 |
| R41D, wood lost from a 72-cell door after 600 ticks | 27–33 | 66–72 |

R33C and R41D reuse the Atlas shapes, with independent walls and origins.
All seven no-visitor controls reached 400 cells. All seven no-goo doors
remained intact. At local origin (50,61), visitors reached 355 then 478.
The older packed Atlas result of 317 below is a different layout. At (8,8)
the new visitation rule regressed from 568 to 537. Faster pollen delivery
helped the low cases more than a larger gift. For Grey Goo, sending only
half the remaining resource into the bite stranded most of it behind the
advancing edge. Three quarters still removed only 50–54 cells in exploratory
runs. Seven eighths leaves five full openings by cell count and two partial
results of 66 and 67. No new energy is granted. This does not establish
traversal or closure for all doors. Side-fed Repair Gel remains open.

On this Windows source the
[material tests](../../native/tests/test_material_expansion.cpp) passed
726 assertions, including the leaked liquid reaching the lower tray, a
sealed control, dry restart, inhibition, crumbled stock and an obstructed
bud. The coordinator passed 633,952 checks. The GCC evaluator objects passed
39,059 prepared-world checks at 1, 2, 4 and 6 workers. The first local MSVC
build of that fixture hit a touched-chunk refusal on both revisions. An
instrumented MSVC rebuild passed. The cause remains unconfirmed. No capacity
or failed-world guard was relaxed.

## 22 December control

### What is this pass, and which build does it describe?

It tunes how materials react, judged as a player and an author would judge them.
It lives on the local branch `claude/reaction-quality22`, based on Hold21
`e5b4795ceb178714fa6cc25f18474eb4e433c878` plus the Reaction Atlas tools. The
Hold21 player and the Atlas stay unchanged as controls. Nothing here is merged,
published or a promoted default. The committed Windows and Linux libraries are not
replaced, so a checkout needs a native build before it shows these rules.

## What changed in how materials react?

| Area | Rule now | Before |
| --- | --- | --- |
| Lighting | A cell burns once. Contact never restarts it | Each touch reset the burn, so fuel on Lava glowed for ever |
| Spread | Burning fuel offers fire to what it touches | Only loose flames could pass fire on |
| Fuel character | Catch chance, burn time, flame and ash per fuel, in `fuel_profile` | All fuels behaved alike |
| Flames | A flame lingers on things that feed it | It drifted off, often before its next chance to act |
| Dousing | Water or Brine leaves a few cells of damp; wood that had burned a while stays as Charred Timber | Only the touching cells went out, then relit |
| Water on solids | Nine soft or rusting solids start their own Water rule when Water moves in bulk | Default Workbench Water never started them |
| Molten Glass | Sets from its surfaces inwards; Lava heats through about 22 cells of melt | A touching pool stayed liquid for ever |
| Metal | A Spark's charge crosses about 30 cells, boils Water and always sets off a touching volatile load | About four cells, Water only |
| Waiting plants | Vine, kelp, creeper and climber sleep with their energy until released | They spent it while blocked and died |
| Shore Creeper | Can step down one cell | Any small mound stranded it |
| Bloomboing | Restarts a spent flower | Only took energy away |
| Repair Gel | Closes cracks up to five cells wide | One cell |
| Nutrient Vein | Loses about one unit in four cells | One unit per cell, so 96 cells was the end |
| Grey Goo | Holds on to its food; creates no energy | Ran off its food |
| Aerogel | Fills in depth, one Oil cell per cell, then sets | Sealed after one layer |

Loose Fire samples solid fuel every 40 ticks instead of 120. Dust, Seed and
Gunpowder keep the old sample. ObjectShard wood uses the same lighting, spread and
dousing, but leaves neither Ash nor Charred Timber.

## What happened to each of the twelve backlog entries?

Numbers are Hold21, then this build, at up to three positions unless stated.

| Rank | Entry | Disposition | Evidence |
| --- | --- | --- | --- |
| 1 | Water starts no contact rules | Fixed and verified | All nine change one layer on a flat bed, as FreeMass does. Eight open a 3-cell dam in 36 to 168 ticks. Bare Iron rusts and holds |
| 2 | Wood hardly burns | Fixed and verified | End-lit 256-cell beam: 4 to 7 cells lost, then all 256, out by tick 1,632 |
| 3 | Lava keeps fuel glowing | Fixed and verified | 224 Wood cells on Lava: 2 or 3 lost and still glowing at 2,400, then all gone by tick 600 |
| 4 | Metal carries four cells | Fixed and verified | One 3-cell Spark: no steam at any length, then steam at 24 cells every time and at 32 most times, never at 48 |
| 5 | Small plants die waiting | Fixed for four plants; Lumen Coral and Mycelium keep a cost on purpose | A vine freed at tick 800: 1 cell, then 97 |
| 6 | Self-sealing crusts | Aerogel fixed; the others kept on purpose | 336 Oil cells: 56 taken up, then 336 |
| 7 | Magnesium burns only under a flame | Fixed and verified | End-lit plate: about a quarter lost, then 224 to 256 of 256 |
| 8 | A glass pool never cools | Fixed and verified | 672 cells: none set, then all by tick 936. Over Lava none set |
| 9 | Bloomboing gives no benefit | Improved, still open on hard floors | On Sand, unvisited flowers reach 400 cells. Visited ones reached 299 to 385, and now beat 400 at 8 of 9 positions. On brick it is a coin toss |
| 10 | A long vein starves its end | Fixed and verified | 107 cells feeding Branchite: 25 cells, then 70 to 81 |
| 11 | Repair Gel needs facing sides | Fixed up to five cells | Five 3-wide cracks with Feed on top: 0 sealed, then 5. Seven wide, unfed and inhibited stay open |
| 12 | Grey Goo fades quickly | Improved | Three cells on Wood: 22 to 24 eaten, then 54 to 68 |

Weaknesses the backlog had missed: dousing did not hold, a creeper could not step
down, burning cells were drawn backwards, and the material picker said nothing
about everyday reactive materials. All four are fixed.

## Which reactions were deliberately left alone?

- **Rust, baked clay and Stone skins.** Rust marks a waterline and still holds
  water. Baked clay lines a Lava channel. An exposed wall is where these give way.
- **Lava lights neither Thermite Brick nor Magnesium Plate.** Chains rely on it.
- **Synaptech stays a signal.** It charges no Metal and lights no Gunpowder. Metal
  is power and fades; Synaptech is information and does not.
- **Wrought Iron carries nothing.** Dormant Megaflora and all their rules are
  unchanged.
- **Clocks.** Foam 120 ticks, Steam 184, Resin about 260 and single Molten Glass
  drops 720 keep their times.
- **Wet fuel will not burn through.** Cardboard holding back Water stays wet. Use
  Phosphor Panel or Magnesium Plate for a plug that fire must open.

## How far does a fire go, and what stops it?

A gap of 8 cells, or 2 cells of brick, held at all six positions. A gap of 4 was
crossed at three of six, gaps of 1 and 2 at all six. Water poured on a burning
beam put it out within about 45 ticks and it stayed out. Cork, Moss Wall and
Charred Timber creep and may stop alone, so they make poor fuses and good
firebreaks.

## How far does a Spark carry along Metal, and what can it start?

A Spark's charge loses about two units per Metal cell and one per step of time.
Wires of 4 to 24 cells boiled Water at every position, 32 cells at most of them and
48 cells at none. At the far end the charge also sets off Gunpowder, Dust, Oil, Fuel
Gas and Flammable Vapour, and it can start Memory Mesh. A two-cell cut or Wrought
Iron stops it. For longer lines use Synaptech, which carries a signal but no power.

## Where are the ready-made reaction recipes?

In Workbench, pause, open **Creative** in the paint tools and choose a **Reaction
recipe**, or search the actions for "Reaction recipes". Eight arrangements go
through the ordinary Paste, so preview, admission and Undo are the same as for any
copy. The status line names the trigger to paint. `tools/reaction_atlas/recipes.py`
generates them from the drawings that were tested, so do not edit
`workbench_reaction_recipes.gd` by hand.

## How do I replay the evidence?

Set `REACTION_ATLAS_PLAYER` to a private player copy and run from
`tools/reaction_atlas`:

```text
python quality.py run OUT Fire,React --shifts 3
python quality_ledger.py BEFORE AFTER LEDGER.md
python ledger.py ATLAS_OUT
python verify_quality.py EVALUATOR WORK
```

`quality.py` measures 46 fire pockets and 107 others. `ledger.py` lists where a build
changes an Atlas verdict after `atlas.py check`. `verify_quality.py` plays the saves
in the real Workbench and compares native cells. The
[full ledger](../../tools/reaction_atlas/quality/LEDGER.md) has every pocket.

The headless lab now audits the matter ledger at each reading. Workbench does the
same and stops the World if it does not close. An earlier version of the Water rule
passed every headless run and stopped the real Workbench at tick 7.

## Which choices should the owner know about?

- **Water now dissolves soft walls in default Workbench.** Saves with adobe, chalk,
  raw clay, gypsum, rammed earth, rock salt, quicklime or sugar glass touching Water
  will change. The built-in earthworks and salt lake were authored for this. The
  alternative was to leave them inert. To reverse it, make `kWaterReactiveSolid`
  empty in `world.cpp`.
- **Fires finish the job.** Wooden structures in old saves now burn down unless
  something stops the fire. The alternative was a weaker spread that often fizzled.
  To soften it, lower `catches` in `fuel_profile`.
- **A few cells of Water put out a lot of fire.** Five small drops stopped a
  64-cell beam. That favours the player with a bucket. To weaken it, lower `kDouse`.
- **Old fuel payload bytes are ignored as damp.** Damp uses a byte that had no
  meaning before; values above 24 count as dry and are kept.

## What remains open?

- Bloomboings on a hard floor do not reliably help flowers. In R33C at canvas shift
  (50, 61) the wall ends at 317 cells against 400 unvisited. A larger gift (64, 88)
  and a smaller sip (2 instead of 8) changed nothing. Next test: log which climbers
  stop growing there, and what is touching their tips.
- A thick plank door outlives three cells of Grey Goo: R41D loses about 31 of 72.
  Goo falls away from food above it. Next test: R41D with the goo painted on top.
- Repair Gel fed from side niches seldom seals a 3-wide crack: R40C, 1 or 2 of 5.
  Feed it from above.
- Explosions, vehicles and actors were not combined with these reactions. Web and
  Linux players were not built or run.
