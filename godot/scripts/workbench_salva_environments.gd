extends RefCounted

# Native authored starts for the SAME Workbench. Particle seeds are external
# authoring commands issued after native installation, never Water cell stamps.
const Setup = preload("res://scripts/workbench_setup.gd")
const SCENES := [
	{"id":"sandbox","label":"Editable liquid sandbox","help":"Paint Water into the basin. Select Hard wall to draw or erase terrain; place a barrel through the usual body controls."},
	{"id":"dam","label":"Retained dam and spillway","help":"The reservoir is held by the native wall at X 170. Select Hard wall and right-drag through the barrier to release it. Reload the environment for a matched start."},
	{"id":"waterwheel","label":"Waterwheel works","help":"A finite reservoir spills through a native chute onto a pinned mechanical wheel. Remove the retaining wall at X 166 to release it."},
	{"id":"cascade","label":"Cascade and plunge pools","help":"Three gravity-fed terraces feed the lower basin. Edit the ledges or raise a downstream dam."},
	{"id":"channels","label":"Long channel and sluice gates","help":"Release the left reservoir by erasing its gate. Narrow channels demonstrate collider quality and particle-size limits."},
	{"id":"obstacles","label":"Island and floating obstacles","help":"Two high reservoirs pour into a basin with stone islands and free barrels. Use the velocity controls to add fountain jets."},
	{"id":"hybrid","label":"Hybrid Waterworks · experimental","help":"Native FreeMass Water occupies the upper-left reservoir. Transfer 1 / 4 / 8 particles through the fixed outlet above the wheel, then return downstream liquid to native capacity. The native World continues to advance between transfers. Quantity and nominal volume are accounted; momentum is not transferred."},
]

static func description(id: String) -> Dictionary:
	for scene: Dictionary in SCENES:
		if scene.id == id: return scene.duplicate()
	return {}

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	var scene := description(id)
	if scene.is_empty(): return {}
	var setup := Setup.fresh(policy,Vector2i(512,512))
	setup.material = Setup.WATER
	setup.brush = 8
	var terrain: Array = setup.edits
	_box(terrain,16,32,24,256,Setup.WALL)
	_box(terrain,456,32,464,256,Setup.WALL)
	_box(terrain,16,248,464,256,Setup.WALL)
	var regions: Array[Rect2] = []
	match id:
		"sandbox":
			_box(terrain,130,190,210,198,Setup.WALL)
			_box(terrain,300,155,308,248,Setup.STONE)
			regions.append(Rect2(36,194,82,42))
			setup.actors.append(Setup.instance(Setup.BARREL,1,Vector2(370,104)))
			setup.next_id = 2
			setup.selected = 1
		"dam":
			# Reservoir bottom and tall native barrier persist until edited.
			_box(terrain,24,218,180,226,Setup.WALL)
			_box(terrain,170,52,180,226,Setup.WALL)
			_box(terrain,274,214,284,248,Setup.WALL)
			regions.append(Rect2(36,76,120,128))
			setup.actors.append(Setup.instance(Setup.BARREL,1,Vector2(350,172)))
			setup.next_id = 2
			setup.selected = 1
		"waterwheel":
			_box(terrain,24,118,180,126,Setup.WALL)
			_box(terrain,166,34,174,126,Setup.WALL)
			_box(terrain,174,126,202,134,Setup.WALL)
			_box(terrain,202,134,230,142,Setup.WALL)
			_box(terrain,230,142,258,150,Setup.WALL)
			regions.append(Rect2(36,42,116,64))
			setup.actors.append(Setup.instance("salva_waterwheel",1,Vector2(300,190)))
			setup.next_id = 2
			setup.selected = 1
		"cascade":
			_box(terrain,24,88,146,96,Setup.WALL)
			_box(terrain,126,142,274,150,Setup.STONE)
			_box(terrain,254,196,382,204,Setup.WALL)
			_box(terrain,400,216,408,248,Setup.STONE)
			regions.append(Rect2(48,36,64,36))
			regions.append(Rect2(160,102,64,24))
		"channels":
			_box(terrain,24,134,154,142,Setup.WALL)
			_box(terrain,146,32,154,142,Setup.WALL)
			_box(terrain,154,190,304,198,Setup.STONE)
			_box(terrain,300,128,308,190,Setup.WALL)
			_box(terrain,344,184,352,248,Setup.WALL)
			_box(terrain,384,160,392,226,Setup.WALL)
			regions.append(Rect2(40,48,88,64))
		"obstacles":
			_box(terrain,24,102,144,110,Setup.WALL)
			_box(terrain,336,102,456,110,Setup.WALL)
			_box(terrain,190,220,218,248,Setup.STONE)
			_box(terrain,280,208,306,248,Setup.STONE)
			regions.append(Rect2(44,42,72,44))
			regions.append(Rect2(364,42,72,44))
			setup.actors.append(Setup.instance(Setup.BARREL,1,Vector2(156,178)))
			setup.actors.append(Setup.instance(Setup.BARREL,2,Vector2(348,178)))
			setup.next_id = 3
			setup.selected = 1
		"hybrid":
			# This recipe has native Water, not external particle seeds. Transfer
			# commands alone debit it and create the separately owned population.
			_box(terrain,24,90,132,98,Setup.WALL)
			_box(terrain,124,32,132,98,Setup.WALL)
			_box(terrain,36,42,116,90,Setup.WATER)
			_box(terrain,344,208,352,248,Setup.WALL)
			setup.actors.append(Setup.instance("salva_waterwheel",1,Vector2(300,190)))
			setup.next_id = 2
			setup.selected = 1
	var result := {"setup":setup,"regions":regions,"help":scene.help,
		"camera_origin":Vector2.ZERO,"view_size":Vector2i(480,270),"id":id}
	if id == "hybrid":
		result["hybrid"] = {"source":Rect2i(36,42,80,48),"destination":Rect2i(352,208,96,40),
			"pickup":Rect2(260,208,188,36),"inlet":PackedVector2Array([
				Vector2(312,72),Vector2(320,72),Vector2(312,80),Vector2(320,80),
				Vector2(312,88),Vector2(320,88),Vector2(312,96),Vector2(320,96)])}
	return result

static func _box(edits: Array, x0: int, y0: int, x1: int, y1: int, material: int) -> void:
	edits.append([x0,y0,x1-x0,y1-y0,material])
