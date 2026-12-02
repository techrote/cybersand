extends RefCounted

const Megaflora = preload("res://scripts/megaflora_help.gd")

# Presentation-only help for the appended catalogue. Keep the existing material
# picker and Inspect panel as the owners; unlisted IDs retain their original UI.
# Text follows the native kernels, including finite resources and local limits.
const RECIPES: Dictionary = {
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
		"Place a thin block against Oil or Flammable Vapour.",
		"Each reacting cell consumes itself and one Oil/Vapour cell to form Resin.",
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
		"Fill a one-cell gap with hard walls left/right or above/below, and add Feed.",
		"Spends one Feed to become solid Scar Tissue and leaves Nano Waste.",
		"A lone floor or diagonal anchors will not repair. Inhibitor prevents setting.",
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
		"Living flora lose growth budget while inhibited; mature structures remain.",
	],
	149: [
		"Paint a small patch against Wood inside a Wall tray.",
		"Consumes Plant, Fungus, Seed, Wood/Oak Timber, Resin, Cured Resin or Nano Feed.",
		"Shares finite life; cannot eat Water. Inhibitor stops spread; Acid ends it.",
	],
	150: [
		"Dab above a ledge with open air overhead; use brush radius zero for one root.",
		"Builds asymmetric green stems and branches with pale terminal tips.",
		"Growth is finite. Crowding or Inhibitor spends the remaining local budget.",
	],
	151: [
		"Dab beside Water, Brine or existing Tide Kelp, leaving open air above.",
		"Builds narrow bending fronds and small lateral leaves into empty cells.",
		"Finite growth; an isolated dry root stops. It never consumes Water.",
	],
	152: [
		"Dab on top of a solid or powder ledge.",
		"Grows an attached horizontal runner with small upright leaves.",
		"Finite growth; walls and missing support stop the tip instead of being erased.",
	],
	153: [
		"Dab beside a trellis with a clear upward lane and a soil landing bed below.",
		"Thin stems bloom; Bloomboing can collect pollen from active growing cells.",
		"Spent flowers supply no pollen. A small cover keeps one donor in reach longer.",
	],
	154: [
		"Dab on a ledge with open space above and room between neighboring roots.",
		"Forms an open branching silhouette with a gentle cyan glow.",
		"Growth is finite; Inhibitor drains attempts. Heat, Acid or Toxic Sludge kill it.",
	],
	155: [
		"Dab beside Packed Earth, Sand, Ash, Waste, Wood or Oak Timber.",
		"Spreads a low network; finite buds build stalks, caps and daughter spores.",
		"Each fruit spends growth energy. Other timber types are not fertile substrate.",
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
		"Collects finite pollen, then drops a real Living Spore.",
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
		"Finite local transport with dissipation; no distant sensing or global routing. Empty veins rest until contact changes.",
	],
}


static func for_material(material_id: int) -> String:
	if material_id >= 167 and material_id <= 197: return Megaflora.for_material(material_id)
	var lines: Array = RECIPES.get(material_id,[])
	if lines.is_empty(): return ""
	return "Try: %s\nWatch: %s\nLimit: %s" % lines
