extends RefCounted

# Native authored starts for the SAME Workbench. Particle seeds are external
# authoring commands issued after native installation, never Water cell stamps.
const Setup = preload("res://scripts/workbench_setup.gd")
const SCENES := [
	{"id":"sandbox","label":"Editable liquid sandbox","help":"Paint Water into the basin. Select Hard wall to draw or erase terrain; place a barrel through the usual body controls."},
	{"id":"dam","label":"Retained dam and spillway","help":"The reservoir is held by the native wall at X 170. Select Hard wall and right-drag through the barrier to release it. Reload the environment for a matched start."},
	{"id":"waterwheel","label":"Waterwheel works","help":"A finite reservoir spills through a native chute onto a pinned mechanical wheel. Remove the retaining wall at X 166 to release it."},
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
	return {"setup":setup,"regions":regions,"help":scene.help,
		"camera_origin":Vector2.ZERO,"view_size":Vector2i(480,270),"id":id}

static func _box(edits: Array, x0: int, y0: int, x1: int, y1: int, material: int) -> void:
	edits.append([x0,y0,x1-x0,y1-y0,material])
