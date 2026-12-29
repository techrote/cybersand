"""Authoring notes: (what makes it work, what breaks it, what to reuse it for). Keyed by experiment.
Pair rows take their first two parts from the native rule and the measured run; only the reuse line is written here.
ROLES names only the parts that the named material really needs."""
REUSE = {
'W01': 'Instant shut-off: a lava stream seals itself in stone and throws steam upward.', 'W02': 'Sprinklers and fire breaks; each fire cell costs one water cell.',
'W03': 'Turning drinking water into freeze-proof brine; stock for W05 and W24.', 'W04': 'Water-triggered ignition: a leak that lights a fire.', 'W05': 'Same trigger where the water is already brine.',
'W06': 'Cleaning a spill; water is not used up.', 'W07': 'Condenser: ice turns steam back to water and survives.', 'W08': 'Quenching: sets a molten pour into glass on contact.',
'W09': 'Acid cutter for metal parts; leaves loose rust.', 'W10': 'Salt works: fire dries brine to salt.', 'W11': 'Dissolving door; two ranks of marble cost more acid than one.', 'W12': 'Fastest acid door in the set; leaves dust that burns (S08).',
'W13': 'Do not rely on it in default Workbench. Use acid (W12) to remove chalk.', 'W14': 'Do not expect rain to melt adobe. Lava bakes it instead (H07).', 'W15': 'Clay stays dry under water here. Bake it (H09).', 'W16': 'Snow roof as a condenser.',
'W17': 'Salting a snow plug to release brine.', 'W18': 'Safe to store rock salt under water in default Workbench.', 'W19': 'Water does not weaken gypsum here; fire does (H13).', 'W20': 'Quicklime does not slake here; use cement (S10) for setting pours.',
'W21': 'Rammed earth is a waterproof bank here.', 'W22': 'Acid gate that leaves salt.', 'W23': 'Plain water never rusts iron here; brine does (W24).', 'W24': 'Tide marks and ageing on hulls: a one-cell rust skin, then it stops.', 'W25': 'Acid demolition of iron.', 'W26': 'Sugar glass survives rain here; fire breaks it (H23).',
'H01': 'Glass plug that a lava pour opens.', 'H02': 'Fuses.', 'H03': 'Spark-lit fuse, one cell is enough.', 'H04': 'Spark-lit oil.', 'H05': 'Slow lava creep through basalt; a long timer.', 'H06': 'Medium-speed lava door, about ten times slower than plain glass.',
'H07': 'Lava hardens an adobe channel into red-brick and then stops: a self-lining lava duct.', 'H08': 'Kiln with a short fire.', 'H09': 'Self-lining lava channel in clay, faster than adobe.', 'H10': 'Snow as fuel-free fire stop that makes water.', 'H11': 'Snow stops lava as stone.', 'H12': 'Chilling a pour with snow.',
'H13': 'Slow fire barrier that sheds burnable dust.', 'H14': 'Sandbag wall that spills when burned: fire to falling sand.', 'H15': 'Fire-opened shutter; it burns away completely and lets a load through.', 'H16': 'Spark-opened shutter; only the touched layer goes, so make it thin.',
'H17': 'Spark lights only the touched rank of thermite; add fire for the rest.', 'H18': 'Fire to lava converter. Light it from below so the lava falls clear.', 'H19': 'Glass block floor that lava falls through.', 'H20': 'Same as H19.', 'H21': 'Heat-resistant window: longest-lasting glass against lava.', 'H22': 'Same as H19.',
'H23': 'Fire turns sugar glass into coal that keeps glowing.', 'H24': 'Fire to oil: feeds the fire below it.', 'H25': 'Lava to oil: a melting plug that then burns.', 'H26': 'Sulfur fuse block, slower than gunpowder.', 'H27': 'Lava-lit fire source.', 'H28': 'Burn-away door or sign; keep the flame level with the whole door.', 'H29': 'Slow drip of oil from a plastic plug.', 'H30': 'Slow burner that drips oil.'}
N = {
'S01': ('Steam cells turn to water at about tick 184 whatever is near.', 'Lava under it re-boils the water, so the cycle runs longer.', 'Rain delay: boil, travel, fall.'),
'S02': ('Fire lives 240 ticks and looks at one random neighbour about every 120.', 'Nothing to burn: gone by 248. Water ends it at once.', 'A flame must touch its target for its whole life; hold it under a ledge.'),
'S03': ('Wood lights when a flame samples it, glows for up to 240 ticks, then turns to ash or air.', 'Burning wood does not light the next wood cell, so a beam lit at one end stops. Lava keeps wood glowing and never uses it up.', 'Thin slats with air between them burn best. For a fuse use gunpowder.'),
'S04': ('All twenty burnable solids glow on lava.', 'Lava resets the burn clock, so most of them last forever; red-brick does nothing.', 'Permanent embers. Do not use a wood plug as a lava timer.'),
'S05': ('Every lit cell lights its neighbours at once.', 'A 12-cell gap stops it. Gaps of 1 to 3 depend on where the trail sits.', 'Fuses and delays: length sets time. Use gaps of 12 or more as a sure break.'),
'S06': ('Coal lights from fire and burns down slowly.', 'Water kills the flame. A lava bed keeps coal glowing without using it.', 'Long heat source.'),
'S07': ('Oil burns from the surface and floats on water.', 'Smoke does nothing; one spark is enough to start all of it.', 'Burning slicks, spark traps.'),
'S08': ('Dust flashes much like gunpowder.', 'Smoke does nothing. Short gaps are not reliable breaks.', 'Flash-over after H13 or W12 made dust.'),
'S09': ('Spark charges metal; a charged end touching water makes steam.', 'Only about four cells carry enough charge. Sixteen cells or wrought-iron deliver nothing.', 'Very short links. For distance use synaptech 146.'),
'S10': ('Cement needs air or water at its surface; four deep sets fully.', 'Sealed cement never sets. Deep pours cure inward slowly.', 'Slow-setting plugs and bridges; pour thin.'),
'S11': ('A lone molten-glass drop sets to glass at tick 720.', 'A pool, or drops beside lava, keep each other hot forever.', 'Heat that lasts: pools store it, drops lose it.'),
'S12': ('Lava lights burnables it touches and trades itself for ice.', 'Wood under lava glows but is never used up; brick ignores it.', 'Ice as a finite lava stop.'),
'S13': ('Ice slowly turns touching water to ice.', 'Brine never freezes. Fire melts ice.', 'Roads over water (see X4); salt keeps a channel open.'),
'S14': ('Each acid cell dissolves about ten brick cells, then is gone.', 'Wall is immune. A thin plate can end up unharmed on its far side.', 'Budgeted cutter: count acid cells to set the depth.'),
'S15': ('A cloner fixes on the first material that touches it and fills empty cells around it.', 'Later materials are ignored. If metal touches first it copies metal.', 'Endless spring. Keep wires two cells away.'),
'S16': ('Heat launches it in one of eight directions; it leaves what touched it before launch.', 'Smoke does not launch it. With no payload it writes sand.', 'Drawing lines of any material (see X8).'),
'S17': ('Foam disappears at tick 120.', 'Nothing keeps it. Acid on marble makes more.', 'Short timer or temporary plug.'),
'S18': ('Gas rises and burns on touching a flame or hot glass.', 'Lava on the floor never meets gas on the ceiling.', 'Ceiling traps; put the heat above.'),
'S19': ('Vapour sinks and burns on touching heat.', 'Without heat it is gone by about 1336.', 'Floor traps; put the heat below.'),
'S20': ('Resin sets by itself at about 260.', 'Fire first burns it instead. Cured resin beside it speeds setting.', 'Pour-in-place plugs.'),
'S21': ('Aerogel takes up oil and forms cured-resin.', 'Only the first layer: the crust seals the rest.', 'Oil barrier that hardens on contact.'),
'S22': ('One touching quartz cell turns the solution to crystal, branch by branch.', 'Glass is not a seed. Thin solution on lava is lost first.', 'Growing floors and bridges (see X2, X6).'),
'S23': ('Fibre lifts oil from a cup to the tip.', 'An empty cup or a cut in the fibre stops it.', 'Hidden fuel line to a lamp.'),
'S24': ('Foam grows into free space for about 96 ticks, then is aerogel.', 'No room, no growth. On lava it is gone in 4 ticks.', 'Instant gap filler.'),
'L01': ('Plant spreads into empty cells until its budget is spent or space runs out.', 'No room: it waits and keeps its budget. Flames eat it.', 'Small ground cover.'),
'L02': ('Fungus spreads like plant and prefers timber.', 'Boxed in, it waits. Plant and fungus block each other.', 'Decay on beams.'),
'L03': ('A seed turns into plant on sand, plant or fungus.', 'Brick and packed-earth do nothing. Fire burns it first.', 'Falling seeds as a sand detector.'),
'L04': ('Mites eat the wood in front of them and leave brick-like waste.', 'Brick stops them; water kills them.', 'Slow wood cutter, few cells.'),
'L05': ('A vine needs only an empty cell above. A fed vein refills it.', 'Blocked, it spends its budget on failed tries and is dead after about 400 ticks: foam that leaves at 120 frees it, smoke that leaves near 1900 is too late.', 'Climbing greenery. Never seal one in for a late reveal; use megaflora.'),
'L06': ('Kelp needs water or brine beside it and air above.', 'Dry or fully under water it never starts, and its budget runs out while it waits.', 'Water-arrival indicator, living curtain (see X3).'),
'L07': ('Creeper follows a surface and climbs steps.', 'Mid-air it dies; a pool stops it.', 'Edges and ledges.'),
'L08': ('Climber needs a solid cell at its side or foot.', 'Mid-air it dies.', 'Trellises; food for L13.'),
'L09': ('Coral needs only room; a low roof makes it spread sideways.', 'Boxed in it dies; toxic-sludge turns touched cells to nano-waste.', 'Decor that shows pollution.'),
'L10': ('Mycelium needs earth, wood, sand, ash or nano-waste beside it.', 'Brick: never starts. It stops where the earth stops.', 'Threads that map hidden soil.'),
'L11': ('A spore becomes vine, kelp, coral or mycelium by what it lands on.', 'On brick it dies at about 396.', 'One seed, many outcomes.'),
'L12': ('Nibblebytes eat living plants and leave nano-waste.', 'Wood is not food. Without plants they die of age near 1132. Water and brine do not stop them.', 'First link from plants to the feed loop.'),
'L13': ('A bloomboing takes 8 energy units from a flower and drops them later as a living-spore.', 'It adds no energy: on sand the flower wall ended at 298 cells with bloomboings and 400 without. No flowers: it dies of age.', 'Carrying spores to new ground, not feeding a flower wall.'),
'L14': ('Snails turn nano-waste or ash into nano-feed.', 'Sand is not food. Eight waste cells give eight feed at most.', 'Second link: waste to feed. Two snails made 48 feed cells, then died; each cell costs them life.'),
'L15': ('Vipers hunt nibblebytes and mites.', 'Snails are ignored.', 'Protecting a lawn; ending a grazing stage early.'),
'M01': ('Pulse, carrier and mesh must touch in line.', 'Any cut, a copper cell, or one inhibitor stops it there.', 'Basic wiring.'),
'M02': ('Spark, charged metal or charged granules start the carrier.', 'Fire and uncharged metal do not.', 'Pick the trigger: lightning, wire or loose granules.'),
'M03': ('The carrier drives memory-mesh, directly or through granules.', 'It never lights gunpowder, charges metal or wakes a nano-seed.', 'Signals move signals. To move matter, end in mesh plus weaver (M07).'),
'M04': ('24 fuel units give about 1,200 ticks of pulses.', 'Without feed it goes dark near 1264. One feed cell adds one full refill.', 'Clock with a known battery life.'),
'M05': ('One pulse latches a whole connected mesh and it stays latched.', 'A 2-cell gap stops it; an inhibitor erases it.', 'Memory, signs, one-way switches.'),
'M06': ('A weaver lays about 96 scar cells along a hard edge.', 'Air, sand or an inhibitor hold it, energy kept. One sand cell in the floor stops it.', 'Paving, sealing a one-wide drain (K2).'),
'M07': ('Unlatched mesh holds the weaver; any pulse frees it.', 'No pulse: it waits with full energy.', 'Signal to building work.'),
'M08': ('Seed touching feed becomes branchite.', 'One empty cell between them is enough to stop it. Extra feed on the way grows it further.', 'Structures that appear when feed lands.'),
'M09': ('Gel with feed between two hard sides sets to branchite.', 'Unfed, it dries up near 1068.', 'Crack filler that keeps growing.'),
'M10': ('Gel with feed between two facing hard sides becomes scar-tissue at once.', 'A 3-wide crack has no facing sides for the middle cells.', 'Healing one-cell leaks.'),
'M11': ('Vein moves feed energy to a spent branchite tip.', 'Cut or inhibited, the energy stays in the vein. A 108-cell vein delivers too little.', 'Keep supply lines under about 40 cells.'),
'M12': ('Goo turns wood into goo, halving its energy each time, then into nano-waste.', 'Brick, glass and inhibitors stop it; acid ends it.', 'One-shot wood remover that leaves snail food.'),
'M13': ('A 4-cell gap filled with granules carries the pulse.', 'Sand, too few grains, or a 16-cell gap fail: charge halves at every granule.', 'Falling-weight switch. The pile then rings by itself (X7).')}
ROLES = {
'M01': 'source pulse-cell 147 | carrier synaptech 146 | receiver memory-mesh 165', 'M02': 'source spark 34, or charged metal 28, or charged granules 138 | carrier synaptech 146 | receiver memory-mesh 165',
'M03': 'source pulse-cell 147 | carrier synaptech 146 | receiver memory-mesh 165', 'M04': 'source pulse-cell 147 | fuel 24 internal units, refilled by nano-feed 139 | inhibitor optional', 'M05': 'source spark 34 | carrier and receiver are both memory-mesh 165',
'M06': 'actuator edge-weaver 164 | fuel 96 internal units | needs a hard edge | output scar-tissue 145 | no signal needed', 'M07': 'source pulse-cell 147 or spark 34 | gate memory-mesh 165 | actuator edge-weaver 164 | output scar-tissue 145',
'M08': 'feedstock nano-seed 141 | consumable nano-feed 139 | output branchite 143 | no signal needed', 'M09': 'feedstock morph-gel 142 | consumable nano-feed 139 | two hard anchors | output branchite 143', 'M10': 'feedstock repair-gel 144 | consumable nano-feed 139 | two facing hard anchors | output scar-tissue 145',
'M11': 'consumable nano-feed 139 | carrier nutrient-vein 166 | receiver branchite 143, or a living plant (L05)', 'M12': 'actuator grey-goo 149 | fuel 96 internal units | feedstock timber, plant or nano-feed 139 | output nano-waste 140', 'M13': 'source pulse-cell 147 | carrier synaptech 146 plus conductive-granules 138 | receiver memory-mesh 165'}
F_NOTE = {'F32': ('Growth is limited by soil, room, inhibitors and damage, one pocket each.', 'Six earth cells give a small tree; a roof flattens it; one inhibitor cell holds it asleep with its energy kept; lava reaching it burns it; late acid only wounds it.', 'Shaping a tree without scripts.')}
N.update(F_NOTE)
FLORA = ('A root touching a solid wakes it; soil beside the root pays for full size.', 'On glass it stops at what its own 224 units buy. With nothing to hold it stays asleep and keeps its energy for the whole run.', 'Place it early and let the anchor arrive later (X2).')
FLORA_AQ = ('It needs its aquatic setting as well as soil; see the pocket layout.', 'On glass or without soil it starves; loose in water it does not start.', 'Underwater set pieces, planted in soil.')
K = {
'K1': ('Each product lands in the next stage: flame climbs, water falls, lava falls.', 'Gap of 16 in the fuse; sand instead of sodium; an empty tank: each ends the chain at that link.', 'Turning a flood back into fire. Heap gunpowder on the sodium: with loose flames alone the chain finished at only 2 of 6 grid positions, with the heap at all of them.'),
'K2': ('The signal and the fuse start together. The weaver plugs the drain by about tick 60 and the first water needs far longer to cross the basin.', 'Cut carrier or one sand cell: drain stays open and the basin never spills. Shallow tank: sealed but never full.', 'Races between a signal and a flood; two-wide feed, one-wide drain. Pack gunpowder against the gate: flames that had to rise 75 cells died on the way at 4 of 6 positions.'),
'K3': ('Fire held level with the door opens it, grazers make waste, snails make feed, feed wakes seeds.', 'Wall door, wrong animal, or no snails: it ends at that link.', 'Slow living machines. Animals age while they wait and die near tick 1100, so trigger it early.'),
'K4': ('Lava boils the kettle, steam climbs through the port and falls as water on the far side.', 'Glazed port, sand bed or dry kettle end it at that stage.', 'Carrying water over a wall. Plan for the 184-tick steam life.')}
X = {
'X1': ('Three taps on one carrier; the folds are the delay.', 'Two copper cells before the last tap: N never lights.', 'Timed lights and doors. Signals run about three times faster up than down, so fold length must allow for direction.'),
'X2': ('Dormant megaflora keep their energy, and new crystal counts as ground.', 'Brine cannot crystallise, so no root ever wakes.', 'A scene that wakes in order as something solid spreads.'),
'X3': ('Kelp starts when water touches its foot, and its one-cell stem is watertight up to the roof.', 'Without kelp the water spills into the sodium.', 'Walls that build themselves only when needed; leave a roof within about 20 cells; at 34 it failed at half the positions tried.'),
'X4': ('Ice is a hard edge, so the waiting weaver can pave across the moat as it freezes. Its scar-tissue is the ground the dormant giant-redwood needed.', 'Brine never freezes: the weaver waits at the shore with its energy kept and the tree stays asleep.', 'Slow chains with no wiring: each stage simply waits for the ground to arrive. Keep the liquid a few cells below the deck so ripples do not freeze the weaver in, and the crossing short: a 24-cell moat worked at 9 of 10 positions, a 50-cell one failed at 2 of 6, because a bump in the ice can turn the weaver back on itself.'),
'X5': ('Goo eats the wood shutter from inside the tank and falls away with the brine.', 'A steel-plate shutter is not food: the goo spends itself and becomes nano-waste.', 'Rust as a record of where liquid was.'),
'X6': ('A single seed is enough because every new crystal cell is also a seed.', 'Glass does nothing.', 'Filling any shape with a visible front.'),
'X7': ('Granules hold charge longer than the carrier needs to rest, so pile and carrier keep re-lighting each other.', 'Sand in the gap carries nothing.', 'Alarm that outlives its battery. Use a 2-cell gap and a pile that covers both carrier ends; a small pile fell silent at half the positions. Add an inhibitor if it must stop.'),
'X8': ('Each rocket stores what touched it and drops it every second cell; molten-glass gives them time to load first.', 'With wall beside them they have no payload and write sand.', 'Hanging lines and scaffolds of any solid.')}
N.update(K); N.update(X)
def note(e):
    if e.key in N: return N[e.key]
    if e.family == 'flora': return FLORA_AQ if any(k in e.title for k in ('kelp', 'coral', 'lily', 'floating')) else FLORA
    return None
