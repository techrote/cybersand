extends Node

## Back walls. What is drawn behind Play has no cells in the World, so a building could fall
## and leave its rear wall hanging. The engine works out, in blocks of eight cells, which wall
## has lost the structure it was drawn around; this carries the answer to the layers' pictures,
## a little every few turns. Nothing is written to the document, and mending is one call.
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const ORDER := ["scripted","effects","background"] # Nearest first.
const EVERY := 9   # Turns between two looks.
const MOST := 240  # Blocks that may come off a layer at one look.

var _bench: Control
var _world: Object
var _layers: Array = []
var _next := 0
var _pieces: Control


func begin(bench: Control, world: Object, pieces: Control = null) -> bool:
	if not world.has_method("layer_wear_begin") or not is_instance_valid(bench.strata) or not is_instance_valid(bench.strata.presenter): return false
	_bench = bench
	_world = world
	var shown: Dictionary = bench.strata._document.get("presentation",{})
	if not shown.get("enabled",false): return false
	match str(shown.get("back_walls","near")):
		"near": _layers = ["scripted","effects"]
		"scripted": _layers = ["scripted"]
		"all": _layers = ["scripted","effects","background"]
	var keep := PackedInt32Array()
	for area: Array in shown.get("keep_walls",[]): for number: Variant in area: keep.append(int(number))
	var presenter: Control = bench.strata.presenter
	_layers = _layers.filter(func(id: String) -> bool:
		if not presenter._surfaces.has(id) or not presenter._accepted.has(id): return false
		var behind: Array = ORDER.slice(_slot(id)+1).filter(func(far: String) -> bool: return presenter.effective_visible(far) and presenter._accepted.has(far)) \
			.map(func(far: String) -> PackedByteArray: return presenter._surfaces[far].cell_image.get_data())
		return world.layer_wear_begin(_slot(id),presenter.extent,presenter._surfaces[id].cell_image.get_data(),keep,behind))
	var shadow: Texture2D
	if not _layers.is_empty() and is_instance_valid(pieces):
		_pieces = pieces
		shadow = _pieces.begin_rear_shadows(presenter.extent)
	for id: String in _layers: presenter.ready_to_wear(id,shadow)
	return not _layers.is_empty()


func _slot(id: String) -> int: return ORDER.find(id)


func hit(at: Vector2, reach: float) -> void: _world.layer_wear_hit(at,reach)


func turn(now: int) -> void:
	if not is_instance_valid(_bench) or not is_instance_valid(_bench.strata) or not is_instance_valid(_bench.strata.presenter): return
	var presenter: Control = _bench.strata.presenter
	presenter.worn_turn(now)
	if now < _next: return
	_next = now+EVERY
	for id: String in _layers:
		# A layer edited since is a new drawing. It is left alone rather than cut by the old one.
		if presenter.wear_is_stale(id): continue
		var change: Array = _world.layer_wear_step(_slot(id),MOST)
		if not change.is_empty():
			presenter.wear_layer(id,change[0],change[1],change[2],now,change[3] if change.size() > 3 else PackedInt32Array())


func retire() -> void:
	if is_instance_valid(_pieces): _pieces.end_rear_shadows()
	if is_instance_valid(_world): _world.layer_wear_end()
	if is_instance_valid(_bench) and is_instance_valid(_bench.strata) and is_instance_valid(_bench.strata.presenter): _bench.strata.presenter.mend_layers()
	queue_free()
