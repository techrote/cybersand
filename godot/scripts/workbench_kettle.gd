extends RefCounted
## Put the Kettle On. One 8192 x 1024 night shift, four drivers, one errand.
## The city's kettle has gone cold. Clear the road, fly to the crown cistern,
## let the rain down, ride it east and boil the water it became.
##
## This file owns everything that can be touched: ground, water, machines and
## the job list. Scenery lives in depth/workbench_kettle_scenery.gd.
const Setup = preload("res://scripts/workbench_setup.gd")
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const EXTENT := Vector2i(8192, 1024)
# Any one of its surveys or jobs still under its first name makes a start this map's.
const NAMES := ["The Cut · Recycling", "Rainworks · The plug", "Kettle · Two lumps", "Quay · Pour", "Clock on", "Into the Cut", "Up or under", "Hand over",
	"Up the Drop", "Crown landing", "Ride the rain", "Land ho", "Down the Stair", "The hob"]
const DEPTHS := {"scripted":0.16, "effects":0.46, "background":0.90}
const PARALLAX := 0.32

# One vocabulary for the whole city. Brass edges are road, verdigris edges are
# water, cyan rings are air. A driver can read the route without a sign.
const ROAD := 119
const QUAY := 54
const IRON := 50
const STEEL := 62
const LEAD := 51
const BASALT := 100
const SLATE := 49
const ASPHALT := 60
const CONCRETE := 58
const BRICK := 57
const RUSTED := 65
const RIBBED := 64
const COPPER := 53
const BRONZE := 52
const GOLD := 118
const AMBER := 79
const CYAN := 77
const LED := 80
const DARK_GLASS := 72
const GLASS := 120
const GRATE := 66
const PIPE := 68
const COPPER_PIPE := 69
const HAZARD := 76
const TEAL := 63
const WALNUT := 84
const PLANKS := 81
const CERAMIC := 70
const EARTH := 56
const MOSS := 97
const TAR := 95
const WATER := 3
const MAGNESIUM := 115
const FIRE := 6
const SODIUM := 25

const STOPS := [
	["Tin Row", Vector2i(420, 470), "Everybody up. The kettle is cold and the night shift is late."],
	["The Cut", Vector2i(1700, 640), "A quarry, a road, and a flammable difference of opinion."],
	["Crane Court", Vector2i(2760, 500), "Change here for anything with wings."],
	["The Rainworks", Vector2i(3680, 300), "All the city's weather, kept in a jar."],
	["The Glass Fen", Vector2i(4760, 560), "The only garden that applauds when it rains."],
	["Cinder Stair", Vector2i(6000, 700), "Mind the lava. It was here first."],
	["The Kettle", Vector2i(7060, 660), "Capacity: one city."],
	["Dawn Quay", Vector2i(7760, 760), "Milk is available. The moon is not."],
]
const CREW := [
	["Scout", "pixeltank_scout", Vector2(230, 546), "A/D drive · S brake"],
	["Wisp", "pxf_wisp", Vector2(2920, 614), "W lift · A/D lean · F boost"],
	["Runner", "pixelboat_rescue", Vector2(3990, 630), "W ahead · S astern"],
	["Stoker", "pixeltank_scout", Vector2(5500, 638), "A/D drive · S brake"],
]

const CISTERN := Rect2i(3480, 126, 400, 160)
const PLUG := [3640, 288, 80, 12]
const BED := 668
const LOW_WATER := 640
const HIGH_WATER := 612
const CANAL := [3500, 5420]
const FLUME := [5440, 6756]



## This map or a saved copy of it. Another start of the same size is not.
static func known(setup: Dictionary) -> bool:
	return Setup.extent_of(setup) == EXTENT and (setup.get(Setup.SURVEYS,[])+setup.get(Setup.ROUTE_EVENTS,[])).any(func(row: Dictionary) -> bool: return str(row.label) in NAMES)


static func furnish(kit: Kit) -> void:
	_tin_row(kit)
	_the_cut(kit)
	_crane_court(kit)
	_rainworks(kit)
	_glass_fen(kit)
	_cinder_stair(kit)
	_kettle(kit)
	_dawn_quay(kit)
	# The world's own edges. Nothing important ever leans on them.
	var p := kit.at("play", 0, 0)
	p.box(0, 0, 8192, 6, IRON)
	p.box(0, 1012, 8192, 12, BASALT)
	p.box(0, 0, 10, 1024, IRON)
	p.box(8182, 0, 10, 1024, IRON)


## A level road: brass lip, wet asphalt, iron beam and hangers beneath.
static func road(p: Kit.Brush, x: int, y: int, w: int, beam := true) -> void:
	p.box(x, y, w, 2, ROAD)
	p.box(x, y + 2, w, 8, ASPHALT)
	if beam:
		p.box(x, y + 10, w, 4, IRON)
		for i: int in range(24, w - 8, 48): p.box(x + i, y + 14, 6, 6, IRON)


## Treads no steeper than one in four: two cells per `tread`, solid below.
static func slope(p: Kit.Brush, x: int, y: int, steps: int, tread: int, direction: int, fill: int, material: int) -> Vector2i:
	for i: int in steps:
		y += 2 * direction
		p.box(x, y, tread, 2, ROAD)
		p.box(x, y + 2, tread, 8, ASPHALT)
		if fill > y + 10: p.box(x, y + 10, tread, fill - y - 10, material)
		x += tread
	return Vector2i(x, y)


static func _tin_row(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	p.box(60, 700, 1000, 320, BASALT)
	road(p, 60, 560, 1000)
	for i: int in 6:
		# The last two piers stand on a beam: the cellar runs on to the tunnel.
		var tall := 126 if i < 4 else 52
		p.box(56 + i * 180, 574, 30, tall, CONCRETE)
		p.box(56 + i * 180, 574, 3, tall, 113)
		p.box(80 + i * 180, 574, 6, tall, IRON)
	p.box(752, 626, 308, 6, IRON)
	p.box(752, 626, 308, 2, ROAD)
	# Cellar hatch. Timber, so it can be cut.
	p.box(640, 560, 72, 14, 0)
	p.box(640, 560, 72, 6, PLANKS)
	p.box(640, 560, 4, 6, HAZARD)
	p.box(708, 560, 4, 6, HAZARD)


static func _the_cut(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	var foot := slope(p, 1060, 560, 80, 8, 1, 1012, BASALT) # 1700, 720
	# Old haulage tunnel. Anyone who drops through the cellar hatch in Tin Row
	# comes this way and rejoins the road below Crane Court.
	var dig := Vector2i(1060, 700)
	for i: int in 80:
		dig.y += 2
		p.box(dig.x, dig.y - 66, 8, 66, 0)
		p.box(dig.x, dig.y, 8, 2, RUSTED)
		if i % 10 == 4: p.box(dig.x, dig.y - 66, 4, 4, AMBER)
		dig.x += 8
	road(p, foot.x, 720, 1960 - foot.x)
	# Hangers, not columns: the low road needs its headroom.
	for x: int in [1712, 1790, 1868, 1946]: p.box(x, 734, 6, 30, IRON)
	# Recycling day. Solid ingots: a hollow crate leaves its lower half
	# standing, because the flame climbs away from it.
	for c: Array in [[1772, 692], [1800, 692], [1828, 692], [1786, 664], [1814, 664]]:
		p.box(c[0], c[1], 28, 28, MAGNESIUM)
	p.box(1748, 720, 24, 2, HAZARD)
	# Low road: the sump climbs back out below the upper road.
	p.box(1700, 880, 60, 132, BASALT)
	var low := slope(p, 1760, 880, 50, 8, -1, 1012, BASALT) # 2160, 780
	road(p, low.x, 780, 720, false)
	p.box(low.x, 790, 720, 222, BASALT)
	# Level the sump, or a tank leaves the tunnel nose first.
	for i: int in 3: p.box(1700 + i * 8, 862 + i * 2, 8, 24, BASALT)
	p.box(1724, 866, 100, 20, BASALT)
	p.box(1700, 866, 124, 2, RUSTED)
	var high := slope(p, 1960, 720, 50, 10, -1, 0, BASALT) # 2460, 620
	for i: int in 5: p.box(2000 + i * 96, 730 - i * 19, 8, 24, IRON)
	assert(high == Vector2i(2460, 620))


static func _crane_court(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	road(p, 2460, 620, 520)
	p.box(2880, 616, 80, 4, HAZARD)
	for x: int in [2500, 2660, 2820]: p.box(x, 634, 12, 60, IRON)
	p.box(2960, 634, 12, 146, IRON)
	# The gantry itself stands behind the road. See the scenery file.
	# Shaft wall and landing ledges down the drop.
	p.box(2880, 780, 100, 232, BASALT)
	p.box(2980, 930, 400, 82, BASALT)


static func _rainworks(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	var c := CISTERN
	# Legs, tank, glass throat.
	p.box(3436, 290, 40, 722, LEAD)
	p.box(3440, 290, 4, 722, STEEL)
	# The east leg stops in an arch: the flood has to get out underneath it.
	p.box(3884, 290, 40, 276, LEAD)
	p.box(3888, 290, 4, 276, STEEL)
	p.box(3876, 566, 56, 8, COPPER)
	p.box(3884, 680, 40, 332, LEAD)
	# Slats across the arch. Rain goes through, a drifting boat does not: under
	# the glass throat it would be lifted into the pipe. All above low water,
	# so nothing lies submerged beneath them.
	for i: int in 5:
		p.box(3890, 580 + i * 14, 28, 3, BRONZE)
		p.box(3890, 580 + i * 14, 28, 1, GOLD)
	p.box(c.position.x - 12, c.position.y - 20, 12, c.size.y + 34, COPPER)
	p.box(c.end.x, c.position.y - 20, 12, c.size.y + 34, COPPER)
	p.box(c.position.x - 12, c.end.y + 2, c.size.x + 24, 12, COPPER)
	p.box(c.position.x, c.position.y, c.size.x, c.size.y + 2, WATER)
	p.box(PLUG[0], PLUG[1], PLUG[2], PLUG[3], AMBER)
	for x: int in [PLUG[0] - 10, PLUG[0] + PLUG[2]]: p.box(x, 300, 10, 286, GLASS)
	road(p, 3376, 118, 92)
	# Canal head.
	p.box(CANAL[0] - 24, 560, 24, 120, QUAY)
	p.box(CANAL[0], BED, CANAL[1] - CANAL[0] + 20, 12, QUAY)
	p.box(CANAL[0], LOW_WATER, CANAL[1] - CANAL[0], BED - LOW_WATER, WATER)


static func _glass_fen(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	# The weir at the far end. High water goes over it and into the flume.
	p.box(CANAL[1], HIGH_WATER, 20, BED + 12 - HIGH_WATER, QUAY)


static func _cinder_stair(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	# Overhead: the rain keeps going without you.
	for i: int in 15:
		var y := HIGH_WATER + 2 + int(i * 18.0 / 14.0) / 2 * 2
		p.box(5440 + i * 94, y, 94, 4, QUAY)
		p.box(5440 + i * 94, y + 4, 94, 2, IRON)
		# Signal cups. Arriving water lights them, one after another.
		if i % 3 == 1: p.box(5470 + i * 94, y - 4, 18, 4, SODIUM)
	road(p, 5440, 652, 160)
	var a := slope(p, 5600, 652, 35, 8, 1, 1012, SLATE) # 5880, 722
	road(p, a.x, a.y, 100)
	var b := slope(p, a.x + 100, a.y, 35, 8, 1, 1012, SLATE) # 6260, 792
	road(p, b.x, b.y, 100)
	var c := slope(p, b.x + 100, b.y, 20, 8, 1, 1012, SLATE) # 6520, 832
	road(p, c.x, c.y, 220)


static func _half(y: float) -> int:
	var profile := [[540, 110], [560, 190], [600, 250], [660, 290], [720, 304], [780, 300], [830, 280], [862, 250]]
	for i: int in profile.size() - 1:
		if y <= profile[i + 1][0]:
			return int(lerpf(profile[i][1], profile[i + 1][1], (y - profile[i][0]) / float(profile[i + 1][0] - profile[i][0])))
	return 250


static func _kettle(kit: Kit) -> void:
	var p := kit.at("play", 7060, 0)
	for y: int in range(540, 862, 4):
		var half := _half(y)
		p.box(-half, y, 14, 4, COPPER)
		p.box(half - 14, y, 14, 4, COPPER)
		if y < 636: continue
		# Straight inside, whatever the belly does. Water under an overhang
		# never quite levels, and then the whole kettle is solved forever.
		var inner := mini(half - 14, 260)
		p.box(-half + 14, y, half - 14 - inner, 4, COPPER)
		p.box(inner, y, half - 14 - inner, 4, COPPER)
		if y >= 640: p.box(-inner, y, inner * 2, 4, WATER)
	p.box(-250, 862, 500, 14, COPPER)
	p.box(-320, 876, 640, 10, IRON)
	# Steam hood and whistle. The hood must be a cone: a flat ceiling holds
	# the steam until it turns back into rain.
	for side: int in [-1, 1]:
		p.poly([Vector2(122 * side, 624), Vector2(108 * side, 624), Vector2(20 * side, 536), Vector2(20 * side, 520), Vector2(28 * side, 520)], BRONZE)
	p.box(-120, 536, 84, 8, COPPER)
	p.box(36, 536, 84, 8, COPPER)
	p.box(-28, 508, 8, 14, BRONZE)
	p.box(20, 508, 8, 14, BRONZE)
	p.box(-36, 502, 16, 6, GOLD)
	p.box(20, 502, 16, 6, GOLD)
	# Two lumps, on a trap just above the water.
	for x: int in [-58, 18]:
		p.box(x - 4, 596, 4, 32, GRATE)
		p.box(x + 40, 596, 4, 32, GRATE)
		p.box(x, 598, 40, 30, SODIUM)
	p.box(-68, 628, 136, 6, GOLD)
	# Inlet, spout and stopper.
	p.box(-300, 612, 44, 20, 0)
	p.box(-300, 632, 44, 6, QUAY)
	p.poly([Vector2(280, 800), Vector2(446, 700), Vector2(446, 716), Vector2(280, 830)], COPPER)
	kettle_lip(p)
	p.box(446, 624, 8, 80, AMBER)


## An open pouring lip, level with the water. Plating must not cross it.
static func kettle_lip(p: Kit.Brush) -> void:
	p.box(246, 604, 200, 36, 0)
	for x: int in range(258, 446, 2):
		var low := int(lerpf(812, 702, maxf(0.0, (x - 268) / 178.0)))
		p.box(x, 640, 2, low - 640, WATER)


static func _dawn_quay(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	road(p, 6740, 896, 1440)
	p.box(6740, 910, 1440, 102, BASALT)
	# The cup.
	for y: int in range(764, 884, 4):
		var t := (y - 764) / 120.0
		var half := int(170 - 60 * t * t)
		p.box(7666 - half, y, 12, 4, CERAMIC)
		p.box(7654 + half, y, 12, 4, CERAMIC)
	p.box(7556, 884, 220, 8, CERAMIC)
	p.box(7496, 892, 340, 6, CERAMIC)


static func crew(data: Dictionary) -> void:
	for row: Array in CREW:
		data.actors.append(Setup.instance(row[1], data.next_id, row[2]))
		data.next_id += 1
	data.selected = 1
	# Room for the loose barrels and a few machines of your own.
	data["sandbox_capacity"] = Setup.SandboxCapacity.defaults()
	data.sandbox_capacity.logical_limit = 16


## Barrels a district leaves lying about, off the driving line.
static func loose(data: Dictionary, district: Script) -> void:
	if not district.has_method("toys"): return
	for spot: Array in district.toys():
		data.actors.append(Setup.instance("reference_barrel", data.next_id, Vector2(spot[0], spot[1])))
		data.next_id += 1


static func jobs(data: Dictionary) -> void:
	data[Setup.SURVEYS] = [
		{"label":"The Cut · Recycling", "hint":"Light it. Magnesium goes quickly. Stand back a little.",
			"region":[1772, 632, 92, 88], "material":MAGNESIUM, "change":-400, "gate":[1764, 690, 8, 26], "ink":FIRE},
		{"label":"Rainworks · The plug", "hint":"Pull the plug. Watch the boat, a long way below.",
			"region":[PLUG[0], 420, PLUG[2], 140], "material":WATER, "change":2000, "gate":PLUG.duplicate(), "ink":0},
		{"label":"Kettle · Two lumps", "hint":"Drop the sugar. It is not really sugar.",
			"region":[7000, 380, 120, 120], "material":22, "change":40, "gate":[6992, 628, 136, 6], "ink":0},
		{"label":"Quay · Pour", "hint":"Pull the stopper from the spout.",
			"region":[7560, 770, 220, 110], "material":WATER, "change":250, "gate":[7506, 624, 8, 80], "ink":0},
	]
	var tasks: Array = data[Setup.SURVEYS]
	data[Setup.ROUTE_EVENTS] = [
		_go("Clock on", 1, 0, "mark", [780, 480, 60, 90], "The kettle is cold. Hold D. Somebody must be first.", "Shift started. The city yawns."),
		_go("Into the Cut", 1, 0, "pause", [1620, 640, 60, 240], "Downhill. Somebody left the recycling out.", "Magnesium. On a Tuesday."),
		_job(tasks[0], "Light the crates. Give them a moment.", "Recycled."),
		_go("Up or under", 1, 0, "mark", [2300, 560, 60, 230], "High road or low road. Both go to the crane.", "Nobody saw which way you went."),
		_go("Hand over", 1, 2, "pilot", [2740, 560, 60, 230], "Wisp is on the pad past the crane.", "Wisp has it. Let go, then hold W."),
		_go("Up the Drop", 2, 0, "mark", [3170, 200, 200, 120], "Lean right with D, lift with W.", "The city looks small and thirsty."),
		_go("Crown landing", 2, 0, "pause", [3384, 40, 96, 78], "Set down beside the crown.", "Highest puddle in town."),
		_job(tasks[1], "Pull the plug. Four hundred cells wide of weather.", "Far below, a boat wakes up."),
		_go("Ride the rain", 3, 0, "mark", [4540, 500, 80, 150], "Take the boat east. The lamps light themselves.", "Garden applauds."),
		_go("Land ho", 3, 4, "pilot", [5300, 500, 120, 124], "Wait at the weir. The rain will lift you over the line.", "Stoker has it. Release W, then hold D."),
		_go("Down the Stair", 4, 0, "mark", [5900, 640, 60, 90], "Follow the pipe overhead. It is your rain.", "Warmer."),
		_go("The hob", 4, 0, "pause", [6560, 750, 80, 90], "Stop by the big copper wall.", "That is not a wall."),
		_job(tasks[2], "One lump or two? Two.", "Kettle's on."),
		_job(tasks[3], "Pour. Slowly, if you know how.", "Good morning."),
	]


static func _go(label: String, actor: int, target: int, action: String, region: Array, brief: String, reply: String) -> Dictionary:
	return {"label":label, "actor":actor, "target":target, "region":region, "action":action, "brief":brief, "reply":reply}


static func _job(task: Dictionary, brief: String, reply: String) -> Dictionary:
	return {"label":task.label.get_slice(" · ", 1), "actor":0, "target":0, "region":task.region.duplicate(),
		"action":"survey", "survey":task.label, "brief":brief, "reply":reply}


## Everything needed for one ordinary start: {setup, document, report}.
# One private recipe per running desktop process. Never cache a World,
# mutable editor document, or session Water. The script owns its lifetime.
static var _recipe := {}

static func make(policy: PackedInt32Array) -> Dictionary:
	var main := OS.get_thread_caller_id() == OS.get_main_thread_id()
	if main and not _recipe.is_empty():
		var start := _recipe.duplicate(true)
		start.setup.liquid_policy = Array(policy)
		return start
	var kit := Kit.new(EXTENT, DEPTHS, PARALLAX)
	var data := Setup.fresh(policy, EXTENT)
	var document := Kit.Layers.default_document(EXTENT)
	furnish(kit)
	var scenery: Script = load("res://scripts/depth/workbench_kettle_scenery.gd")
	scenery.furnish(kit)
	document = scenery.light(document)
	kit.cull_hidden("scripted")
	kit.finish(data, document)
	crew(data)
	for district: Script in scenery.districts(): loose(data, district)
	jobs(data)
	var made := {"setup":data, "document":document, "report":kit.report(), "errors":kit.problems()}
	if main and made.errors.is_empty(): _recipe = made.duplicate(true)
	return made
