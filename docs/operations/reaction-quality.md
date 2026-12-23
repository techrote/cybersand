---
title: Reaction quality pass
status: Current
document-kind: guide
scope: What the 22 December 2026 reaction tuning changed on local branch claude/reaction-quality22, what each backlog entry came to, how to replay the evidence, and what stayed as it was
canonical-for: [reaction-quality-pass, tuned-reaction-rules, reaction-backlog-disposition, reaction-recipes]
last-reviewed: 2026-12-22
related-documents: [full-material-pass.md, reaction-atlas.md, material-mechanism-authoring.md, material-tuning-backlog.md, ../systems/materials-and-rule-kernels.md, ../architecture/wave-flow-v1.md]
---

# Reaction quality pass

## What is this pass, and which build does it describe?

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
