extends RefCounted

# Ordinary authored starts for interactive Water comparisons. These contain
# only existing terrain stamps and real Workbench actors: no fixture runner,
# decorative Water, automatic solver selection or private simulation owner.
const Setup = preload("res://scripts/workbench_setup.gd")
const Renaissance = preload("res://scripts/workbench_water_renaissance_scenes.gd")
const Original = preload("res://scripts/workbench_water_original_fixture.gd")
const Character = preload("res://scripts/workbench_water_character_scenes.gd")
const HYBRID_ID := "wave-hybrid-eval"
const HYBRID_FIXTURE := "res://fixtures/water_fidelity/setup-wave-hybrid-eval.json"
const AUTHORED := [
	{"id":"interference","label":"Two crests · 512²","help":"Watch the raised patches spread and meet. Paint Water or erase a patch to make new disturbances."},
	{"id":"impacts","label":"Repeated impacts · 512²","help":"Four real barrels hit the pool at different times. Select a barrel and press R to drop it again into the evolving Water."},
	{"id":"sparse","label":"Sparse basins · 1024²","help":"Separated pools expose wake/sleep and sparse cost. Paint Water into one basin and inspect native solved chunks and tasks."},
	{"id":"cascade","label":"Cascades and reservoirs · 2048×1024","help":"A larger active canvas with reservoirs, spillways and real falling barrels. Pan, zoom, paint channels or switch solver, then reload for a matched start."},
	{"id":"lip-006","label":"Compact waterfall lip · 512²","help":"Small open shelf and plunge pool. A compact counterpart to the large gorge for repeatable comparisons."},
	{"id":"gorge-006","label":"Waterfall gorge · 2048×1024","help":"Three falling curtains descend terraces into a plunge pool. Compare lip drainage, overshoot and pool reflection."},
	{"id":"reservoir-006","label":"Hydroelectric reservoir · 2048×1024","help":"Unequal head and two outlet heights; compare finite reservoir drawdown and settling downstream."},
	{"id":"spillway-006","label":"Industrial spillway · 1024²","help":"Narrow opening, staggered baffles and a long discharge channel. Watch jets, pooling and obstruction."},
	{"id":"floodplain-006","label":"Dam-break floodplain · 2048×1024","help":"Tall released column over a stepped floodplain with Sand banks and low obstacles."},
	{"id":"coast-006","label":"Coastal wave basin · 2048×1024","help":"Raised crests, long open pool and a stepped beach; compare propagation and reflection."},
	{"id":"river-006","label":"Meandering river valley · 2048×1024","help":"Alternating ledges direct flow around stone islands and a vegetated downstream basin."},
	{"id":"cavern-006","label":"Cavern drainage · 1024²","help":"Partly roofed pockets, low passages and a flooded cavern. Gas policy matters; compare only like gas settings."},
	{"id":"oil-006","label":"Floating Oil laboratory · 1024²","help":"Oil slick above Water with incoming raised crests, a divider and a Sand bank. Material semantics differ between laws."},
	{"id":"mountain-006","label":"Stepped mountain stream · 2048×1024","help":"A long descending stone staircase and small plunge pools expose shallow spread, sheet breakup and momentum."},
	{"id":"canal-006","label":"Interconnected canals · 2048×1024","help":"Four unequal water levels communicate through narrow bottom openings; compare redistribution and quiet-pool cost."},
	{"id":"claude-922-original","label":"Claude #922 owner canvas · 1280×1024","help":"The exact 1,530 original Water and wall stamps. Stage a complete Water profile, then Load / reset scene and confirm native settings. The current cumulative runtime remains in use."},
	{"id":HYBRID_ID,"label":"Wave Hybrid showcase · 1024²","help":"Exact authored reservoir, plughole, wave tank and receiving pools. Stage any Water profile, then Load / reset scene for a matched start."},
]
# Appended, so every earlier scene keeps its place in the picker.
const SCENES := AUTHORED + Character.SCENES

static func description(id: String) -> Dictionary:
	for scene: Dictionary in SCENES:
		if scene.id == id: return scene
	return {}

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	if description(id).is_empty(): return {}
	if id == HYBRID_ID:
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(HYBRID_FIXTURE)) != OK: return {}
		if not Setup.validate(parser.data).is_empty(): return {}
		var authored: Dictionary = parser.data
		if int(authored.extent[0]) != 1024 or int(authored.extent[1]) != 1024 or not authored.actors.is_empty() or not authored.source.is_empty(): return {}
		var showcase := Setup.fresh(policy,Vector2i(1024,1024))
		showcase.material = Setup.WATER
		for stamp: Array in authored.edits:
			showcase.edits.append(Array(PackedInt32Array(stamp)))
		return showcase
	if Renaissance.STARTS.has(id): return Renaissance.create(id,policy)
	if Character.STARTS.has(id): return Character.create(id,policy)
	if id == Original.ID:
		var start := Original.read_start()
		if start.is_empty(): return {}
		var original := Setup.fresh(policy,start.extent)
		original.material = Setup.WATER
		original.edits = start.edits
		return original
	var size := Vector2i(512,512)
	if id == "sparse": size = Vector2i(1024,1024)
	elif id == "cascade": size = Vector2i(2048,1024)
	var data := Setup.fresh(policy,size)
	data.material = Setup.WATER
	var e: Array = data.edits
	match id:
		"interference":
			_box(e,20,304,492,412,Setup.WATER)
			_box(e,100,280,140,304,Setup.WATER)
			_box(e,372,280,412,304,Setup.WATER)
			_basin(e,16,232,496,420,6)
		"impacts":
			_box(e,20,336,492,436,Setup.WATER)
			_basin(e,14,260,498,444,6)
			for spot: Array in [[108,288],[208,208],[308,128],[408,48]]:
				data.actors.append(Setup.instance(Setup.BARREL,data.actors.size()+1,Vector2(spot[0],spot[1])))
			data.next_id = 5
			data.selected = 1
		"sparse":
			for origin: Vector2i in [Vector2i(24,80),Vector2i(720,144),Vector2i(280,480),Vector2i(720,784)]:
				_box(e,origin.x+6,origin.y+52,origin.x+210,origin.y+110,Setup.WATER)
				_box(e,origin.x+24,origin.y+28,origin.x+56,origin.y+52,Setup.WATER)
				_basin(e,origin.x,origin.y,origin.x+216,origin.y+116,6)
		"cascade":
			# Upper reservoirs have finite Water and open spillways. Lower
			# terraces catch and redirect it before the broad shared basin.
			_box(e,24,80,372,288,Setup.WATER)
			_box(e,24,288,430,296,Setup.WALL)
			_box(e,18,24,24,296,Setup.WALL)
			_box(e,890,60,1150,244,Setup.WATER)
			_box(e,850,244,1160,252,Setup.WALL)
			_box(e,1148,32,1160,252,Setup.WALL)
			_box(e,1620,112,2024,304,Setup.WATER)
			_box(e,1608,304,2030,312,Setup.WALL)
			_box(e,2024,56,2030,312,Setup.WALL)
			_box(e,340,484,812,492,Setup.WALL)
			_box(e,720,440,732,492,Setup.WALL)
			_box(e,1120,536,1640,544,Setup.WALL)
			_box(e,1120,500,1132,544,Setup.WALL)
			_box(e,150,720,650,728,Setup.WALL)
			_box(e,1430,752,1910,760,Setup.WALL)
			_box(e,20,892,2028,998,Setup.WATER)
			_box(e,580,840,760,892,Setup.WATER)
			_box(e,1330,860,1510,892,Setup.WATER)
			_basin(e,12,780,2036,1008,8)
			for spot: Array in [[180,40],[520,240],[1000,32],[1500,320],[1830,52],[960,740]]:
				data.actors.append(Setup.instance(Setup.BARREL,data.actors.size()+1,Vector2(spot[0],spot[1])))
			data.next_id = 7
			data.selected = 1
	return data

static func _box(edits: Array, x0: int, y0: int, x1: int, y1: int, material: int) -> void:
	edits.append([x0,y0,x1-x0,y1-y0,material])

static func _basin(edits: Array, x0: int, y0: int, x1: int, y1: int, thickness: int) -> void:
	_box(edits,x0,y0,x0+thickness,y1,Setup.WALL)
	_box(edits,x1-thickness,y0,x1,y1,Setup.WALL)
	_box(edits,x0,y1-thickness,x1,y1,Setup.WALL)
