extends RefCounted

const Megaflora = preload("res://scripts/megaflora_help.gd")
const Expansion = preload("res://scripts/material_expansion_help.gd")

# Presentation-only help for the appended catalogue. Keep the existing material
# picker and Inspect panel as the owners; unlisted IDs retain their original UI.
# Text follows the native kernels, including finite resources and local limits.
const RECIPES: Dictionary = {
	6: [
		"Touch one end of a Wood beam for a moment, or trap flames under what should burn.",
		"A flame lingers on fuel and lights it by contact. After that the fuel carries the fire.",
		"Flames alone drift up and die in about 4 seconds. Water beside them puts them out.",
	],
	7: [
		"Light one end of a beam and watch the bright front walk along it.",
		"Each cell burns about 7 seconds, passes fire to what it touches, then leaves a little Ash.",
		"8 empty cells or 2 of brick stop it. Water leaves it damp a few cells deep; doused Wood stays as Charred Timber.",
	],
	8: [
		"Rest something burnable on it for a slow release.",
		"Lights every ordinary fuel it touches and heats Molten Glass through about 22 cells.",
		"Does not light Thermite Brick. Water turns its surface to Stone.",
	],
	16: [
		"Trap it in a tray and add Fire, Spark or a live Metal wire.",
		"Lights cell by cell across the surface. Aerogel and Wick Fibre take it up.",
		"Water beneath or beside a burning cell puts that cell out.",
	],
	27: [
		"Fill a trough and light one end: a slow fuse whose length is the delay.",
		"Embers creep about 3 cells a second, give off flames and turn to Dust.",
		"A seam of Water or Brine stops it.",
	],
	28: [
		"Draw a one-cell wire. Paint Spark at one end and Water, Oil or Gunpowder at the other.",
		"The charge fades with distance. At the end it boils Water and sets off volatile loads.",
		"About 30 cells is the useful limit. Other metals carry nothing. Use Synaptech for long signals.",
	],
	34: [
		"Touch Metal, Synaptech, Memory Mesh or fuel with a cell or two.",
		"Charges the first Metal it meets, or lights one fuel cell, and is gone.",
		"Doused fuel refuses it. It lives for a moment only.",
	],
	36: [
		"Pour it into a tray and wait about 15 seconds.",
		"Sets to Glass from its surfaces inwards. Water sets the touching layer at once.",
		"Fire or Lava below keeps a pool liquid. Living growth that reaches it burns.",
	],
	47: ["Use it as a quick fuse or a roof that should not last.", "Catches at the first flame and races.", "Little is left to burn afterwards. Soaks up a douse like Wood."],
	83: ["Use a thick log where a fire should take its time.", "Catches slowly and burns about 8 seconds a cell.", "A brief flame may not light it."],
	90: ["Put it between Wood and something you want to keep.", "Hard to light and creeps when it does. Doused Wood turns into it.", "A long fire still gets through."],
	91: ["Try it as a fuse that may fail.", "Smoulders slowly and can go out by itself.", "Do not depend on it for timing."],
	93: ["Make a curtain or a light door.", "Catches at once, burns about 2 seconds a cell.", "Cardboard that holds back Water is wet and will not burn through."],
	95: ["Use it for a long, tall fire.", "Slow to catch, then burns hard with long flames and no Ash.", "Leaves nothing solid behind."],
	97: ["Use it as living cover near a fire.", "Hard to light; it may only scorch.", "A strong fire does get through."],
	99: ["Build a thin wall that Water should wear through slowly.", "Water softens it to Paste, cell by cell.", "A flat bed only grows a skin; a wall slumps and opens."],
	102: ["Build a 3-cell dam and fill one side with Water.", "Softens quickly and slumps, usually within a second or two of soaking.", "On a floor it seals itself after one layer. Lava bakes its surface to Red Brick."],
	103: ["Line a Lava channel with it, or let Water eat a wall of it.", "Water makes Paste; Fire and Lava make Terracotta.", "The baked skin protects the rest."],
	106: ["Plug a tank that should turn salty as it opens.", "Water dissolves it into Brine and loose Salt.", "Still Brine beside it slows the rest."],
	107: ["Use it as a wall fire should not cross.", "Fire turns it to Dust slowly. Water softens it.", "Its Dust can flash."],
	108: ["Pour a little Water on it.", "Makes Steam and Cement, which then cures.", "The cured skin stops a flat bed after one layer."],
	109: ["Build a bank that a flood should wash out.", "Water loosens it to Sand, more slowly than Adobe.", "Loose Sand can choke a narrow opening."],
	115: ["Hold back Sand or liquid with it and put flames underneath.", "Flames cling and burn it away, wet or dry.", "Lava does not light it. Leave no solid layer between."],
	116: ["Run a flame or fuse along its underside.", "Turns to Lava where Fire or Spark touches it.", "Lava itself does not start it."],
	117: ["Mark a waterline with it.", "Water rusts its surface; Brine is quicker.", "The rust protects what is behind, so it still holds water."],
	124: ["Use it as a window that Water should melt.", "Dissolves fastest of the soft solids. Fire caramelises it.", "A flat bed stops after one layer."],
	127: ["Plug a hole that should open the moment Fire arrives.", "Burns away almost at once, even with Water above it.", "Any flame opens it."],
	132: [
		"Paint low in a closed Wall chamber; add a Spark or Fire inlet.",
		"Warm-colored gas rises and remains available until ignited.",
		"A sealed pocket persists; this material does not simulate gas pressure.",
	],
	133: [
		"Paint high in a chamber and compare with Fuel Gas.",
		"Violet vapour settles, thins over time and ignites beside heat.",
		"Its finite lifetime travels with it; moving does not prevent evaporation.",
	],
	134: [
		"Make a thin shelf of Ash for Living Spores, Mycelium or a Lanternsnail.",
		"Settles as powder; fresh spores favor Mycelium on this substrate.",
		"It supplies no free growth energy. Snail recycling spends finite lifespan.",
	],
	135: [
		"Pour into a small gap; put Cured Resin around the rim for a faster seal.",
		"Flows slowly, then sets into solid amber Cured Resin.",
		"Cures while moving or blocked; heat ignites it before it sets.",
	],
	136: [
		"Paint a plug or let Resin set; use a little around a fresh Resin seam.",
		"Makes a solid amber seal and speeds the cure of neighboring Resin.",
		"Combustible near heat; it does not flow back into liquid Resin.",
	],
	137: [
		"Lay a block under an Oil spill or Flammable Vapour.",
		"Drinks one Oil cell per cell, fills from the far side, then sets as Resin.",
		"Heat makes Ash. It does not store Water or provide thermal insulation.",
	],
	138: [
		"Drop beside Spark, charged Metal or a firing Synaptech path.",
		"Carries a fading charge while it falls and can excite nearby Synaptech.",
		"Charge decays; these grains do not emit Spark or boil Water.",
	],
	139: [
		"Trap a small pile beside Nano Seed, Repair Gel or an exhausted Pulse Cell.",
		"Growth, repair and pulse consumers spend each used Feed cell into Waste.",
		"Settles as powder; use a wide floor so pellets cannot slip diagonally away.",
	],
	140: [
		"Collect beside Mycelium or introduce a few Lanternsnails.",
		"Dark residue settles; finite-life snails can recycle it into Nano Feed.",
		"Nanomatter cannot turn it back into Feed by itself; recycling costs lifespan.",
	],
	141: [
		"Touch a single dab to trapped Nano Feed, with open space above.",
		"Consumes one Feed and starts a branching Branchite structure.",
		"One Feed pays for at most 49 cells; Inhibitor pauses activation.",
	],
	142: [
		"Trap gel beside Nano Feed and at least two neighboring hard surfaces.",
		"Spends one Feed and sets into Branchite with a small growth budget.",
		"Unused gel expires into Waste; Inhibitor prevents setting and heat destroys it.",
	],
	143: [
		"Grow from a fed Nano Seed, or paint a dab with room above.",
		"Branches share finite growth energy; depleted segments can spend more Feed.",
		"Blocked tips rest. Inhibitor pauses growth; heat turns it into Ash.",
	],
	144: [
		"Fill a crack up to 5 cells wide between hard walls and heap Feed on top.",
		"Swallows Feed and builds one row of Scar Tissue from wall to wall.",
		"Wider cracks, no Feed or an Inhibitor: it stays a gel. A lone floor will not do.",
	],
	145: [
		"Use Repair Gel and Feed to stitch a gap, or paint a fixed patch directly.",
		"Forms a stable solid repair product.",
		"Does not grow or repair again by itself; another repair needs new gel and Feed.",
	],
	146: [
		"Draw a thin path and touch one end with Pulse Cell or Spark.",
		"Excitation travels; each cell briefly resists a second pulse. Diagonals connect.",
		"Closed loops can keep circulating. Break the loop or add Inhibitor to stop it.",
	],
	147: [
		"Put beside one end of a Synaptech path; add Feed after the source is spent.",
		"Sends 24 pulses. An exhausted source can spend one Feed for 24 more.",
		"Inhibitor silences it; a closed Synaptech loop may outlast the source's fuel.",
	],
	148: [
		"Put beside a nano tip, gel, signal path or Grey Goo patch.",
		"Stops nearby growth, setting and signals; speeds Grey Goo's expiry.",
		"Vine, kelp, creeper and climber wait with their energy; erase it and they go on.",
	],
	149: [
		"Paint a small patch against Wood inside a Wall tray.",
		"Consumes Plant, Fungus, Seed, Wood/Oak Timber, Resin, Cured Resin or Nano Feed.",
		"Holds on to its food. Three cells eat about 55, then die. Inhibitor stops it; Acid ends it.",
	],
	150: [
		"Dab above a ledge with open air overhead; use brush radius zero for one root.",
		"Builds asymmetric green stems and branches with pale terminal tips.",
		"Growth is finite. Blocked or inhibited tips wait and keep their energy.",
	],
	151: [
		"Dab beside Water, Brine or existing Tide Kelp, leaving open air above.",
		"Builds narrow bending fronds and small lateral leaves into empty cells.",
		"Finite growth; a dry root waits until Water or Brine reaches it. It never consumes Water.",
	],
	152: [
		"Dab on top of a solid or powder ledge.",
		"Runs along the ground, climbs and descends single steps, and raises small leaves.",
		"Waits at a pool or pit until something fills it. Hot surfaces burn it back.",
	],
	153: [
		"Dab beside a trellis with a clear upward lane and a soil landing bed below.",
		"Thin stems bloom; Bloomboing can collect pollen from active growing cells.",
		"Spent flowers supply no pollen. A small cover keeps one donor in reach longer.",
	],
	154: [
		"Dab on a ledge with open space above and room between neighboring roots.",
		"Forms an open branching silhouette with a gentle cyan glow.",
		"Growth is finite; a blocked root sets hard and stays small. Heat, Acid or Toxic Sludge kill it.",
	],
	155: [
		"Dab beside Packed Earth, Sand, Ash, Waste, Wood or Oak Timber.",
		"Spreads a low network; finite buds build stalks, caps and daughter spores.",
		"Without food it starves in about 40 seconds. Other timber types are not fertile substrate.",
	],
	156: [
		"Drop onto Packed Earth, Sand, Ash, Feed, Mycelium, Wood or Oak Timber.",
		"Falls and sprouts; fresh spores follow local conditions, pollen keeps its type.",
		"Finite life; only Wood/Oak Timber are fertile woods. Germinating on Feed spends it.",
	],
	157: [
		"Release a few into grown Vine, Kelp, Creeper, Climber, Coral or Mycelium.",
		"Grazes these flora and Plant/Fungus, leaving Nano Waste behind.",
		"One-cell grazer with a finite lifespan; feeding does not restore life.",
	],
	158: [
		"Put beside an active Bloom Climber; give delivered spores a soil landing bed.",
		"Takes pollen from an active flower and restarts a spent one, or drops a Living Spore.",
		"Spends plant growth energy and its own lifespan; spent flowers supply no pollen.",
	],
	159: [
		"Put beside Ash, Dust or Nano Waste.",
		"Eats one detritus cell and leaves Nano Feed at its previous position.",
		"Each recycle costs extra lifespan; it cannot sustain an endless Feed/Waste loop.",
	],
	160: [
		"Release near Nibblebytes or Mites.",
		"A selective crawler that eats those prey and leaves Nano Waste.",
		"Finite lifespan; ignores pollinators, plants, Water and building materials.",
	],
	161: [
		"Experimental: pour a finite bath around one-cell Quartz Crystal seeds; compare an unseeded bath.",
		"Solution becomes existing Quartz cell-for-cell. Sparse tips advance faster than crowded crystal faces.",
		"Stylised seeded deposition, not a concentration solver. Heat pauses precipitation; unseeded fluid remains fluid.",
	],
	162: [
		"Experimental: draw a narrow rising fibre from a small Oil reservoir; add Fire at a wet tip.",
		"A dark wet front climbs the fibre. Each pore holds one Oil cell and transfers it upward without copying it.",
		"Oil only; no Water uptake, pressure or sideways pumping. Heat spends the fibre and its held fuel.",
	],
	163: [
		"Experimental: paint a few dots in a tray, leaving room to expand; compare a covered or wet pocket.",
		"Finite expansion credit is shared between daughters. Foam ages into Aerogel, which can react with Oil into Resin.",
		"Precharged foaming resin, not a compressible gas. Heat leaves Ash; Water speeds cure without being consumed.",
	],
	164: [
		"Experimental: put a single tip beside an exposed hard ledge and leave a one-cell route around it.",
		"The tip follows a boundary and deposits paid Scar Tissue. Unlatched Memory Mesh gates it until a pulse arrives.",
		"Finite paint/feed budget; cannot grow freely through air or follow its own deposited trail. Inhibitor stops it.",
	],
	165: [
		"Experimental: draw a one-cell wire or ring, then touch it with Pulse Cell, Spark or firing Synaptech.",
		"A cyan excitation travels once and leaves amber memory. A local Inhibitor clears that stored history.",
		"A one-shot latch, not a general computer. A closed loop cannot rearm itself; heat or Acid destroys it.",
	],
	166: [
		"Experimental: draw a conduit from trapped Nano Feed toward a depleted Branchite/plant or Edge Weaver.",
		"Visible nutrient packets follow the vein. Feed becomes Waste; each hop and growth donation spends resource.",
		"A packet loses about one unit in four cells, so 100 cells still deliver. No distant sensing; empty veins rest.",
	],
}


static func for_material(material_id: int) -> String:
	if material_id >= 167 and material_id <= 197: return Megaflora.for_material(material_id)
	if material_id >= 198: return Expansion.for_material(material_id)
	var lines: Array = RECIPES.get(material_id,[])
	if lines.is_empty(): return ""
	return "Try: %s\nWatch: %s\nLimit: %s" % lines
