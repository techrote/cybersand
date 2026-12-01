extends RefCounted

# Owner-facing recipes for the new cellular families. The existing picker and
# Materials Lab remain the UI owners. Old material help is unchanged.
const RECIPES: Dictionary = {
	167: [
		"Dab Broad Oak above a deep Packed Earth bed, leaving plenty of space overhead.",
		"Roots feed a thick trunk, broad branches, smaller twigs and clustered leaves.",
		"Crowding and spent soil stop growth. Cutting support kills the attached upper tissue.",
	],
	168: [
		"Plant Spire Tree in a tall open bay with a generous soil bed.",
		"A long clear trunk rises toward sparse, high branches and narrow leaf clusters.",
		"Its height costs real resources; a tiny seed on a bare shelf cannot fund a giant tree.",
	],
	169: [
		"Space Blue Conifer seeds across a soil bank and run the scene.",
		"Tiered sideways branches carry dense blue-green foliage around an upright trunk.",
		"Branches compete for space and finite root supply. Fire and corrosives destroy tissue.",
	],
	170: [
		"Plant Drywood Tree on a thin soil bed; compare it with Broad Oak.",
		"Twisted stems, angled limbs and sparse ochre foliage make an open dry silhouette.",
		"The dry appearance is a growth form, not a separate climate or humidity model.",
	],
	171: [
		"Dab Mangrove Tree on a soil bank beside Water, with room for spreading roots.",
		"Several stems, broad roots and green branches form a tangled shoreline stand.",
		"Water guides nearby roots but is not food; solid obstacles still block woody growth.",
	],
	172: [
		"Plant Lattice Tree in soil and leave open space on both sides.",
		"Repeated angled limbs form an airy geometric crown with pale cyan foliage.",
		"Each cell costs resource; crossing limbs do not create an unlimited growth source.",
	],
	173: [
		"Paint a few Meadow Grass seeds along the top of a Packed Earth bank.",
		"Shallow runners spread the patch and send up blades of varied height.",
		"Thin or exhausted soil limits coverage. Cut a patch and feed surviving tissue to recover.",
	],
	174: [
		"Plant Marsh Reed at a shallow Water margin over soil.",
		"Wet runners establish upright culms, small side leaves and amber seed heads.",
		"Submerged growth needs somewhere nearby to move Water; a fully sealed pool can block it.",
	],
	175: [
		"Space Bramble Shrub seeds closely on soil to build a thicket.",
		"Several stems branch into a broad green mass with occasional colored accents.",
		"Crowded neighbors share available space; branches cannot grow through one another.",
	],
	176: [
		"Dab Climbing Vine beside a wall, tree or trellis, with soil at its foot.",
		"Attached stems climb surfaces, cross short gaps and grow hanging tails.",
		"Unsupported spans stay short. Sever a supporting cell to kill its dependent continuation.",
	],
	177: [
		"Put Carpet Moss at the edge of soil or a rough solid ledge.",
		"Low runners and small leaves build a continuous cover along reachable surfaces.",
		"It follows local contact and finite resources; it cannot coat a remote disconnected wall.",
	],
	178: [
		"Plant Giant Kelp on soil below a small, finite Water reservoir with narrow outlets.",
		"Wet tips raise tall stipes and side fronds; growth can bridge short dry gaps.",
		"Fronds need wet contact. Water needs a nearby Empty cell; a sealed, fully filled pool blocks growth.",
	],
	179: [
		"Dab Floating Fern directly above a Water surface.",
		"A low surface mat spreads sideways, with small raised fans and short hanging roots.",
		"Sideways spread needs Water beneath it. The growing tissue stays in place; it does not drift with currents.",
	],
	180: [
		"Dab Myco Network along a soil shelf beside Wood, Driftwood or Charred Timber.",
		"A low network harvests dead matter and soil; exposed sites can raise Tower Fungus fruits.",
		"Fruiting spends the network's supply. Soil and dead matter are consumed, not replenished.",
	],
	181: [
		"Plant Tower Fungus above soil, leaving broad open space around the eventual cap.",
		"A thick pale stalk rises into a wide pink cap with real hanging gills.",
		"A long stalk needs enough food left for its cap. Add Feed beside connected tissue to continue.",
	],
	182: [
		"Plant Fan Coral on a bank, or beside Water with local open space.",
		"Coral-colored antlers diverge from an upright spine, with pale small tips.",
		"Its branching is stylized and resource-limited; underwater growth still preserves Water.",
	],
	183: [
		"Dab Prism Flora above soil, then add a little Nano Feed beside depleted tissue.",
		"Blue facets rise, turn inward and meet around an upright crystalline spine.",
		"Occupied joins stop new cells; crystal-like appearance does not grant unlimited mineral supply.",
	],
	184: [
		"Plant Weave Flora with a clear upward bay and small finite Feed deposits nearby.",
		"Two diagonal strands repeatedly turn and branch into a geometric woven lattice.",
		"A visual crossing does not restore a severed support path. New strands still need resource.",
	],
	185: [
		"Dab Lantern Bloom on soil with space for side arms and hanging growth.",
		"A dark upright stem carries short shoulders and closed golden pendant lobes.",
		"The pendants are real finite tissue; cutting their shoulder removes their living support.",
	],
}


static func for_material(material_id: int) -> String:
	var lines: Array = RECIPES.get(material_id, [])
	if lines.is_empty():
		return ""
	return "Try: %s\nWatch: %s\nLimit: %s" % lines
