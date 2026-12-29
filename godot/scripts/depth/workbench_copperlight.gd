extends RefCounted

## Copperlight uses a normal mixed start. The city is drawn with the same
## patterns, placements and document encoding the artist can use at the dock.
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const Skyline = preload("res://scripts/depth/workbench_copperlight_sky.gd")
const Art = preload("res://scripts/depth/workbench_pattern_collection.gd")
const Pattern = preload("res://scripts/depth/workbench_pattern_plan.gd")
const History = preload("res://scripts/workbench_paint_editor_history.gd")
const C = preload("res://scripts/cell_world.gd")
const SIZE := Vector2i(1024,512)
const WEST := Rect2i(61,68,474,280)
const EAST := Rect2i(552,54,472,280)
const SUN := 52107
const AFTER := 52243

var rows := []
var error := ""

func make(seed_value: int = SUN) -> Dictionary:
	var doc := Layers.default_document(SIZE)
	doc.presentation.enabled = true
	doc.presentation.fog_strength = 0.36
	doc.presentation.parallax_strength = 0.5
	var sky := Layers.plane(doc,"background")
	sky.opacity = 0.94
	sky.depth = 0.76
	var wire := Layers.plane(doc,"effects")
	wire.opacity = 0.84
	wire.depth = 0.48
	Skyline.draw(sky.rectangles,wire.rectangles,seed_value)
	var docks := Layers.plane(doc,"scripted")
	docks.opacity = 0.89
	docks.depth = 0.11
	rows = docks.rectangles
	# Leave collision silhouettes, moorings and the flight path unobstructed.
	_pier(13,77,3)
	_pier(872,76,4)
	_fill("cable",85,113,161,8)
	_stamp("beacon",159,118)
	_stamp("beacon",223,118)
	_stamp("wind",200,98)
	_fill("stay",96,134,8,65)
	_stamp("hook",92,199)
	_fill("truss",494,34,193,12)
	for x: int in [522,618,663]:
		_fill("stay",x,0,8,34)
	_fill("stay",541,46,8,77)
	_stamp("hook",537,123)
	_fill("stay",665,46,8,21)
	_stamp("beacon",663,67)
	_fill("loft",558,46,96,16)
	_stamp("crest",594,49)
	_fill("cable",740,97,180,8)
	_stamp("beacon",782,102)
	_stamp("beacon",846,102)
	_stamp("wind",754,82)
	# Scattered packed freight in the dry gallery under the east pier.
	for x: int in [803,857,911,965]:
		_stamp("cargo",x-3,293)
		_stamp("cargo",x-3,350)
	_stamp("signal",97,236)
	_stamp("signal",783,233)
	if not error.is_empty(): return {}
	error = Layers.validate(doc)
	return doc if error.is_empty() else {}

func _pier(x: int,y: int,bays: int) -> void:
	var span := 32*bays
	rows.append([x,y-9,span,63,C.WET_ASPHALT])
	for k: int in 5:
		rows.append([x+5*k,y-k*2-9,span-10*k,2,C.PAINTED_STEEL])
	rows.append([x+13,y-47,2,32,C.COPPER])
	rows.append([x+12,y-48,4,3,C.NEON_AMBER])
	for column: int in bays:
		var sx := x+32*column
		_fill("stay",sx+2,0,8,y-11)
		rows.append([sx+2,y-5,29,3,C.STEEL_PLATE])
	_fill("loft",x,y,span,32)
	_fill("truss",x,y+32,span,12)
	_stamp("crest",x+(span>>1)-12,y+24)
	_stamp("cargo",x+2,y+44)
	_stamp("cargo",x+span-34,y+44)

func _stamp(id: String,x: int,y: int) -> void:
	_emit(Pattern.plan(Art.get_asset(id),"stamp",Vector2i(x,y),Vector2i.ZERO,SIZE))

func _fill(id: String,x: int,y: int,w: int,h: int) -> void:
	_emit(Pattern.plan(Art.get_asset(id),"tile",Vector2i(x,y),Vector2i(x+w-1,y+h-1),SIZE,{"local":true}))

func _emit(plan: Dictionary) -> void:
	if not plan.ok:
		error = plan.error
		return
	var runs := History.stamps(plan.cells,SIZE)
	if not runs.accepted: error = runs.error
	else: rows.append_array(runs.stamps)
