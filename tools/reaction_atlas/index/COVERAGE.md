# Reaction Atlas coverage

Every contact rule in `interaction_rules.hpp` and every active kernel or family, with the experiment that shows it. Generated from the measured run.

136 proven, 9 only with Wave Flow switched off, 5 uncovered, 1 uncovered by design, 1 covered by control.

| Behaviour | Source ID | Experiment | Status | Evidence |
| --- | --- | --- | --- | --- |
| lava 8 + water 3 > stone 13 + steam 22 | `int.pair.lava-water.quench.v1` | W01 | proven | stuck halfway: left: water, lava |
| fire 6 + water 3 > smoke 4 + steam 22 | `int.pair.fire-water.extinguish.v1` | W02 | proven | ran until depleted: used up: fire |
| water 3 + salt 23 > brine 24 + brine 24 | `int.pair.water-salt.dissolve.v1` | W03 | proven | stuck halfway: left: water, salt |
| water 3 + sodium 25 > steam 22 + fire 6 | `int.pair.water-sodium.react.v1` | W04 | proven | ran until depleted: used up: sodium |
| brine 24 + sodium 25 > steam 22 + fire 6 | `int.pair.brine-sodium.react.v1` | W05 | proven | ran until depleted: used up: sodium |
| water 3 + toxic-sludge 32 > water 3 + water 3 | `int.pair.water-toxic-sludge.purify.v1` | W06 | proven | ran until depleted: used up: toxic-sludge |
| steam 22 + ice 9 > water 3 + ice 9 | `int.pair.steam-ice.condense.v1` | W07 | proven | ran until depleted: used up: steam |
| water 3 + molten-glass 36 > steam 22 + glass 35 | `int.pair.water-molten-glass.quench.v1` | W08 | proven | stuck halfway: left: water, molten-glass |
| lava 8 + glass 35 > lava 8 + molten-glass 36 | `int.pair.lava-glass.melt.v1` | H01 | proven | ran until depleted: used up: glass |
| acid 12 + metal 28 > smoke 4 + rust 29 | `int.pair.acid-metal.corrosion.v1` | W09 | proven | ran until depleted: used up: metal |
| fire 6 + gunpowder 26 > fire 6 + fire 6 | `int.pair.fire-gunpowder.ignite.v1` | H02 | proven | ran until depleted: used up: fire, gunpowder |
| spark 34 + gunpowder 26 > empty + fire 6 | `int.pair.spark-gunpowder.ignite.v1` | H03 | proven | ran until depleted: used up: gunpowder, spark |
| spark 34 + oil 16 > empty + fire 6 | `int.pair.spark-oil.ignite.v1` | H04 | proven | ran until depleted: used up: oil, spark |
| fire 6 + brine 24 > steam 22 + salt 23 | `int.pair.fire-brine.evaporate.v1` | W10 | proven | ran until depleted: used up: fire |
| acid 12 + marble 98 > foam 37 + salt 23 | `int.pair.acid-marble.effervesce.v1` | W11 | proven | ran until depleted: used up: marble |
| acid 12 + chalk-block 99 > foam 37 + dust 14 | `int.pair.acid-chalk.effervesce.v1` | W12 | proven | ran until depleted: used up: chalk-block |
| water 3 + chalk-block 99 > water 3 + paste 20 | `int.pair.water-chalk.soften.v1` | W13 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| lava 8 + basalt-columns 100 > lava 8 + lava 8 | `int.pair.lava-basalt.remelt.v1` | H05 | proven | still running: changing at tick 1196 |
| lava 8 + obsidian 101 > lava 8 + molten-glass 36 | `int.pair.lava-obsidian.remelt.v1` | H06 | proven | ran until depleted: used up: obsidian |
| water 3 + adobe-brick 102 > water 3 + paste 20 | `int.pair.water-adobe.erode.v1` | W14 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| lava 8 + adobe-brick 102 > lava 8 + red-brick 43 | `int.pair.lava-adobe.fire.v1` | H07 | proven | stuck halfway: left: lava, adobe-brick |
| fire 6 + raw-clay 103 > fire 6 + terracotta-tile 48 | `int.pair.fire-raw-clay.fire.v1` | H08 | proven | ran until depleted: used up: fire |
| lava 8 + raw-clay 103 > lava 8 + terracotta-tile 48 | `int.pair.lava-raw-clay.fire.v1` | H09 | proven | stuck halfway: left: lava, raw-clay |
| water 3 + raw-clay 103 > water 3 + paste 20 | `int.pair.water-raw-clay.slake.v1` | W15 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| fire 6 + packed-snow 105 > steam 22 + water 3 | `int.pair.fire-packed-snow.melt.v1` | H10 | proven | ran until depleted: used up: fire |
| lava 8 + packed-snow 105 > stone 13 + steam 22 | `int.pair.lava-packed-snow.quench.v1` | H11 | proven | ran until depleted: used up: lava |
| steam 22 + packed-snow 105 > water 3 + packed-snow 105 | `int.pair.steam-packed-snow.condense.v1` | W16 | proven | ran until depleted: used up: steam |
| salt 23 + packed-snow 105 > brine 24 + slush 21 | `int.pair.salt-packed-snow.thaw.v1` | W17 | proven | stuck halfway: left: salt, packed-snow |
| molten-glass 36 + packed-snow 105 > glass 35 + steam 22 | `int.pair.molten-glass-packed-snow.quench.v1` | H12 | proven | stuck halfway: left: molten-glass, packed-snow |
| water 3 + rock-salt-block 106 > brine 24 + salt 23 | `int.pair.water-rock-salt.dissolve.v1` | W18 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| water 3 + gypsum-board 107 > water 3 + paste 20 | `int.pair.water-gypsum.soak.v1` | W19 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| fire 6 + gypsum-board 107 > fire 6 + dust 14 | `int.pair.fire-gypsum.calcine.v1` | H13 | proven | ran until depleted: used up: fire |
| water 3 + quicklime-block 108 > steam 22 + cement 30 | `int.pair.water-quicklime.slake.v1` | W20 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| water 3 + rammed-earth 109 > water 3 + sand 2 | `int.pair.water-rammed-earth.erode.v1` | W21 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| fire 6 + sandbag 110 > fire 6 + sand 2 | `int.pair.fire-sandbag.burn.v1` | H14 | proven | ran until depleted: used up: fire, sandbag |
| acid 12 + zinc-sheet 113 > smoke 4 + salt 23 | `int.pair.acid-zinc.dissolve.v1` | W22 | proven | ran until depleted: used up: zinc-sheet |
| fire 6 + magnesium-plate 115 > fire 6 + fire 6 | `int.pair.fire-magnesium.ignite.v1` | H15 | proven | ran until depleted: used up: fire, magnesium-plate |
| spark 34 + magnesium-plate 115 > empty + fire 6 | `int.pair.spark-magnesium.ignite.v1` | H16 | proven | ran until depleted: used up: spark |
| spark 34 + thermite-brick 116 > empty + lava 8 | `int.pair.spark-thermite.ignite.v1` | H17 | proven | ran until depleted: used up: spark |
| fire 6 + thermite-brick 116 > lava 8 + lava 8 | `int.pair.fire-thermite.ignite.v1` | H18 | proven | ran until depleted: used up: fire |
| water 3 + bare-iron 117 > water 3 + rusted-steel 65 | `int.pair.water-bare-iron.rust.v1` | W23 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| brine 24 + bare-iron 117 > brine 24 + rusted-steel 65 | `int.pair.brine-bare-iron.rust.v1` | W24 | proven | stuck halfway: left: brine, bare-iron |
| acid 12 + bare-iron 117 > smoke 4 + rust 29 | `int.pair.acid-bare-iron.corrode.v1` | W25 | proven | ran until depleted: used up: bare-iron |
| lava 8 + glass-block 120 > lava 8 + molten-glass 36 | `int.pair.lava-glass-block.melt.v1` | H19 | proven | ran until depleted: used up: glass-block |
| lava 8 + frosted-glass 121 > lava 8 + molten-glass 36 | `int.pair.lava-frosted-glass.melt.v1` | H20 | proven | ran until depleted: used up: frosted-glass |
| lava 8 + quartz-crystal 122 > lava 8 + molten-glass 36 | `int.pair.lava-quartz.fuse.v1` | H21 | proven | ran until depleted: used up: quartz-crystal |
| lava 8 + uranium-glass 123 > lava 8 + molten-glass 36 | `int.pair.lava-uranium-glass.melt.v1` | H22 | proven | ran until depleted: used up: uranium-glass |
| water 3 + sugar-glass 124 > water 3 + paste 20 | `int.pair.water-sugar-glass.dissolve.v1` | W26 | only with Wave Flow switched off | Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61. |
| fire 6 + sugar-glass 124 > smoke 4 + coal 27 | `int.pair.fire-sugar-glass.caramelise.v1` | H23 | proven | still running: changing at tick 1200 |
| fire 6 + wax-block 125 > fire 6 + oil 16 | `int.pair.fire-wax.melt.v1` | H24 | proven | still running: changing at tick 1200 |
| lava 8 + wax-block 125 > lava 8 + oil 16 | `int.pair.lava-wax.melt.v1` | H25 | proven | ran until depleted: used up: wax-block |
| fire 6 + sulfur-block 126 > smoke 4 + fire 6 | `int.pair.fire-sulfur.burn.v1` | H26 | proven | ran until depleted: used up: fire, sulfur-block |
| lava 8 + sulfur-block 126 > lava 8 + fire 6 | `int.pair.lava-sulfur.ignite.v1` | H27 | proven | ran until depleted: used up: sulfur-block |
| fire 6 + phosphor-panel 127 > fire 6 + fire 6 | `int.pair.fire-phosphor.ignite.v1` | H28 | proven | ran until depleted: used up: fire, phosphor-panel |
| lava 8 + polymer-panel 128 > lava 8 + oil 16 | `int.pair.lava-polymer.melt.v1` | H29 | proven | ran until depleted: used up: polymer-panel |
| fire 6 + polymer-panel 128 > smoke 4 + oil 16 | `int.pair.fire-polymer.melt.v1` | H30 | proven | still running: changing at tick 1196 |
| steam 22 condenses to water 3 by age | `int.kernel.steam.condense.v1` | S01 | proven | ran until depleted: used up: steam |
| fire 6 lives 240 ticks unless fed | `int.kernel.fire.ignite-smoke.v1` | S02 | proven | ran until depleted: used up: fire |
| wood 7 burning | `int.kernel.combustible.burn.v1` | S03 | proven | ran until depleted: used up: fire |
| the twenty burnable solids on lava 8, last pocket is red-brick 43 as control | `int.family.combustible-kernel` | S04 | proven | stuck halfway: left: wood, lava |
| gunpowder 26 trail | `int.kernel.gunpowder.hot-ignite.v1` | S05 | proven | ran until depleted: used up: fire, gunpowder |
| coal 27 embers | `int.kernel.coal.burn.v1` | S06 | proven | still running: changing at tick 2400 |
| oil 16 burning | `oil.burn` | S07 | proven | ran until depleted: used up: fire, oil |
| dust 14 flash | `dust.flash` | S08 | proven | ran until depleted: used up: fire, dust |
| spark 34 charges metal 28, end boils water 3 | `int.kernel.spark.charge-ignite.v1` | S09 | proven | ran until depleted: used up: spark |
| spark 34 charges metal 28, end boils water 3 | `int.kernel.metal.charge.v1` | S09 | proven | ran until depleted: used up: spark |
| spark 34 charges metal 28, end boils water 3 | `int.family.conductive-base-metal` | S09 | proven | ran until depleted: used up: spark |
| cement 30 curing to concrete 31 | `int.kernel.cement.cure.v1` | S10 | proven | ran until depleted: used up: cement |
| molten-glass 36 cooling to glass 35 | `int.kernel.molten-glass.cool.v1` | S11 | proven | ran until depleted: used up: molten-glass |
| lava 8 lights only burnables | `int.kernel.lava.contact.v1` | S12 | proven | runs without using anything up: no starting material lost |
| lava 8 lights only burnables | `int.family.hot-source` | S12 | proven | runs without using anything up: no starting material lost |
| ice 9 freezing and melting | `int.kernel.ice.phase.v1` | S13 | proven | ran until depleted: used up: water |
| ice 9 freezing and melting | `int.family.aqueous-contact` | S13 | proven | ran until depleted: used up: water |
| acid 12 strength is finite | `int.kernel.acid.corrosion.v1` | S14 | proven | still running: changing at tick 2400 |
| cloner 5 copies its first neighbour | `int.kernel.cloner.capture-emit.v1` | S15 | proven | stuck halfway: left: water, cloner |
| cloner 5 copies its first neighbour | `int.family.special-agent` | S15 | proven | stuck halfway: left: water, cloner |
| rocket 17 launches when hot, leaves its payload | `int.kernel.rocket.trigger.v1` | S16 | proven | ran until depleted: used up: fire, rocket |
| foam 37 vanishes by age | `int.kernel.foam.lifecycle.v1` | S17 | proven | ran until depleted: used up: foam |
| fuel-gas 132 rises, needs heat | `exotic.fuel-gas` | S18 | proven | ran until depleted: used up: fuel-gas |
| flammable-vapour 133 sinks and expires | `exotic.flammable-vapour` | S19 | proven | ran until depleted: used up: flammable-vapour |
| resin 135 curing to cured-resin 136 | `exotic.resin` | S20 | proven | ran until depleted: used up: resin |
| aerogel 137 soaks oil 16 | `exotic.aerogel` | S21 | proven | stuck halfway: left: oil, aerogel |
| crystal-solution 161 grows quartz-crystal 122 | `artistic.crystal-solution` | S22 | proven | still running: changing at tick 2400 |
| wick-fibre 162 lifts oil 16 | `artistic.wick-fibre` | S23 | proven | stuck halfway: left: oil, wick-fibre |
| reactive-foam 163 sets to aerogel 137 | `artistic.reactive-foam` | S24 | proven | ran until depleted: used up: reactive-foam |
| plant 11 spends 32 energy | `int.kernel.plant.growth.v1` | L01 | proven | stuck halfway: growth stopped with 10 energy unspent |
| fungus 18 spreads through timber | `int.kernel.fungus.growth.v1` | L02 | proven | stuck halfway: growth stopped with 4 energy unspent |
| fungus 18 spreads through timber | `int.family.biological-growth` | L02 | proven | stuck halfway: growth stopped with 4 energy unspent |
| seed 19 germinates on sand, plant or fungus | `int.kernel.seed.germinate.v1` | L03 | proven | ran until depleted: used up: seed |
| mite 15 eats what is ahead | `int.kernel.mite.environment.v1` | L04 | proven | stuck halfway: left: wood, mite, red-brick |
| branch-vine 150 needs only room | `living.branch-vine` | L05 | proven | ran until depleted: growth energy spent: branch-vine |
| tide-kelp 151 needs water 3 beside it | `living.tide-kelp` | L06 | proven | ran until depleted: growth energy spent: tide-kelp |
| shore-creeper 152 follows a surface | `living.shore-creeper` | L07 | proven | ran until depleted: growth energy spent: shore-creeper |
| bloom-climber 153 needs a side to hold | `living.bloom-climber` | L08 | proven | ran until depleted: growth energy spent: bloom-climber |
| lumen-coral 154 needs only room | `living.lumen-coral` | L09 | proven | ran until depleted: growth energy spent: lumen-coral |
| mycelium 155 needs organic matter | `living.mycelium` | L10 | proven | ran until depleted: growth energy spent: mycelium |
| living-spore 156 becomes what the ground decides | `living.living-spore` | L11 | proven | ran until depleted: used up: living-spore |
| nibblebyte 157 grazes living plants | `living.nibblebyte` | L12 | proven | ran until depleted: used up: nibblebyte |
| bloomboing 158 carries bloom-climber 153 pollen | `living.bloomboing` | L13 | proven | ran until depleted: used up: bloomboing |
| lanternsnail 159 turns waste into nano-feed 139 | `living.lanternsnail` | L14 | proven | ran until depleted: used up: lanternsnail |
| coilviper 160 hunts nibblebyte 157 and mite 15 | `living.coilviper` | L15 | proven | ran until depleted: used up: nibblebyte, coilviper |
| broad-oak 167 | `megaflora.broad-oak` | F01 | proven | completed: grew to 1676 cells; growth stopped with 1351 energy unspent |
| spire-tree 168 | `megaflora.spire-tree` | F02 | proven | completed: grew to 1286 cells; growth stopped with 1225 energy unspent |
| blue-conifer 169 | `megaflora.blue-conifer` | F03 | proven | completed: grew to 1463 cells; growth stopped with 887 energy unspent |
| drywood-tree 170 | `megaflora.drywood-tree` | F04 | proven | completed: grew to 1455 cells; growth stopped with 993 energy unspent |
| mangrove-tree 171 | `megaflora.mangrove-tree` | F05 | proven | completed: grew to 2041 cells; growth stopped with 5136 energy unspent |
| lattice-tree 172 | `megaflora.lattice-tree` | F06 | proven | completed: grew to 1446 cells; growth stopped with 738 energy unspent |
| meadow-grass 173 | `megaflora.meadow-grass` | F07 | proven | completed: grew to 1305 cells; growth stopped with 6892 energy unspent |
| marsh-reed 174 | `megaflora.marsh-reed` | F08 | proven | completed: grew to 540 cells; growth stopped with 8261 energy unspent |
| bramble-shrub 175 | `megaflora.bramble-shrub` | F09 | proven | completed: grew to 1914 cells; growth stopped with 7248 energy unspent |
| climbing-vine 176 | `megaflora.climbing-vine` | F10 | proven | completed: grew to 1794 cells; growth stopped with 7173 energy unspent |
| carpet-moss 177 | `megaflora.carpet-moss` | F11 | proven | completed: grew to 493 cells; growth stopped with 9076 energy unspent |
| giant-kelp 178 | `megaflora.giant-kelp` | F12 | proven | completed: grew to 147 cells; growth stopped with 9422 energy unspent |
| floating-fern 179 | `megaflora.floating-fern` | F13 | proven | completed: grew to 15 cells; growth stopped with 274 energy unspent |
| myco-network 180 | `megaflora.myco-network` | F14 | proven | completed: grew to 203 cells; growth stopped with 6104 energy unspent |
| tower-fungus 181 | `megaflora.tower-fungus` | F15 | proven | completed: grew to 1222 cells; growth stopped with 2732 energy unspent |
| fan-coral 182 | `megaflora.fan-coral` | F16 | proven | completed: grew to 202 cells; growth stopped with 12887 energy unspent |
| prism-flora 183 | `megaflora.prism-flora` | F17 | proven | completed: grew to 2384 cells; growth stopped with 10250 energy unspent |
| weave-flora 184 | `megaflora.weave-flora` | F18 | proven | completed: grew to 2700 cells; growth stopped with 10346 energy unspent |
| lantern-bloom 185 | `megaflora.lantern-bloom` | F19 | proven | completed: grew to 3837 cells; growth stopped with 9192 energy unspent |
| giant-redwood 186 | `megaflora.giant-redwood` | F20 | proven | completed: grew to 1062 cells; growth stopped with 955 energy unspent |
| banyan-tree 187 | `megaflora.banyan-tree` | F21 | proven | completed: grew to 2117 cells; growth stopped with 4315 energy unspent |
| weeping-willow 188 | `megaflora.weeping-willow` | F22 | proven | completed: grew to 1070 cells; growth stopped with 945 energy unspent |
| umbrella-acacia 189 | `megaflora.umbrella-acacia` | F23 | proven | completed: grew to 980 cells; growth stopped with 907 energy unspent |
| fern-bracken 190 | `megaflora.fern-bracken` | F24 | proven | completed: grew to 2453 cells; growth stopped with 7241 energy unspent |
| bamboo-reed 191 | `megaflora.bamboo-reed` | F25 | proven | completed: grew to 2441 cells; growth stopped with 5963 energy unspent |
| water-lily 192 | `megaflora.water-lily` | F26 | proven | completed: grew to 142 cells; used up: water-lily |
| hanging-epiphyte 193 | `megaflora.hanging-epiphyte` | F27 | proven | completed: grew to 2163 cells; used up: packed-earth |
| shelf-fungus 194 | `megaflora.shelf-fungus` | F28 | proven | completed: grew to 175 cells; growth stopped with 800 energy unspent |
| puffball-colony 195 | `megaflora.puffball-colony` | F29 | proven | completed: grew to 1011 cells; growth stopped with 3022 energy unspent |
| spiral-coral 196 | `megaflora.spiral-coral` | F30 | proven | completed: grew to 195 cells; growth stopped with 12446 energy unspent |
| living-lattice 197 | `megaflora.living-lattice` | F31 | proven | completed: grew to 3807 cells; growth stopped with 8740 energy unspent |
| broad-oak 167 interrupted | `megaflora.interrupt` | F32 | proven | stuck halfway: growth stopped with 158 energy unspent |
| source pulse-cell 147 > carrier synaptech 146 > receiver memory-mesh 165; which sources start synaptech 146; which receivers synaptech 146 can drive | `exotic.synaptech` | M01 M02 M03 | proven | completed: memory-mesh reached 6 at tick 56; then no starting material lost |
| source pulse-cell 147 > carrier synaptech 146 > receiver memory-mesh 165; pulse-cell 147 burns 24 units of fuel | `exotic.pulse-cell` | M01 M04 | proven | completed: memory-mesh reached 6 at tick 56; then no starting material lost |
| source pulse-cell 147 > carrier synaptech 146 > receiver memory-mesh 165; memory-mesh 165 latches once; mesh 165 holds the weaver 164 until a pulse arrives | `living.memory-mesh` | M01 M05 M07 | proven | completed: memory-mesh reached 6 at tick 56; then no starting material lost |
| source pulse-cell 147 > carrier synaptech 146 > receiver memory-mesh 165 | `exotic.inhibitor-cell` | M01 | proven | completed: memory-mesh reached 6 at tick 56; then no starting material lost |
| which sources start synaptech 146; conductive-granules 138 close a gap when they fall | `exotic.conductive-granules` | M02 M13 | proven | completed: memory-mesh reached 6 at tick 48; then used up: spark |
| edge-weaver 164 paves a hard edge with scar-tissue 145; mesh 165 holds the weaver 164 until a pulse arrives | `living.edge-weaver` | M06 M07 | proven | completed: scar-tissue reached 90 at tick 236; then energy spent: edge-weaver |
| nano-seed 141 + nano-feed 139 > branchite 143 | `exotic.nano-seed` | M08 | proven | completed: branchite reached 40 at tick 48; then used up: nano-feed, nano-seed |
| nano-seed 141 + nano-feed 139 > branchite 143 | `exotic.branchite` | M08 | proven | completed: branchite reached 40 at tick 48; then used up: nano-feed, nano-seed |
| morph-gel 142 sets only with feed and two hard anchors | `exotic.morph-gel` | M09 | proven | completed: branchite reached 40 at tick 20; then used up: morph-gel |
| repair-gel 144 bridges a crack with scar-tissue 145 | `exotic.repair-gel` | M10 | proven | completed: scar-tissue reached 35 at tick 8; then left: steel-plate, nano-feed, repair-gel |
| feed 139 > nutrient-vein 166 > spent branchite 143 | `living.nutrient-vein` | M11 | proven | completed: branchite reached 60 at tick 128; then growth stopped with 95 energy unspent |
| grey-goo 149 eats feedstock until its energy is gone | `exotic.grey-goo` | M12 | proven | ran until depleted: used up: grey-goo |
| stone 13 | `Stone` | none | uncovered | No contact reaction in source. Bracing and blast-loosened falling are support physics, not a material reaction. |
| paste 20, slush 21, mercury 33 | `YieldingLiquid` | none | uncovered | Flow and weight only; no contact rule names them. brine 24 and toxic-sludge 32 are covered by their pair rows. |
| rust 29 | `Sand` | none | uncovered | Falls like sand; appears only as a product (W09, W25). |
| the plain building solids with no pair rule | `None` | none | uncovered by design | Kernel None and no contact rule: nothing to react. red-brick 43, steel-plate, copper 53 and glass 35 serve as controls. |
| wrought-iron, lead-sheet, bronze and the other metal-looking plates | `Metal family` | none | covered by control | Only metal 28 conducts. S09 shows wrought-iron carrying nothing. |
| opt-in absorption and behaviour profiles | `Profiles` | none | uncovered | Default off in Workbench and refused by ordinary saves, so no save in this atlas can hold them. |
| explosions, flyers, boats and tanks acting on materials | `Actors` | none | uncovered | Out of scope: this atlas studies material on material. |
