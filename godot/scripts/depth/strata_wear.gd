extends Node

## Workbench rear planes remain pictures. Surveyed rooms follow the Play
## structure through its actual splits. Other canvases keep the existing
## detached-wall fragments. Neither path writes into the saved planes.
const ORDER := ["scripted","effects","background"] # Nearest first.
const EVERY := 9   # Turns between two looks.
const MOST := 240  # Blocks that may come off a layer at one look.

var _bench: Control
var _world: Object
var _layers: Array = []
var _next := 0
var _pieces: Control

# Surveyed starts carry their room interiors with the same bodies the front
# structure uses. Classic and ordinary canvases retain the loose-wall rule.
var _owned: Array[String] = []
var _poster: ImageTexture
var _shape := {}
var _pending_hit := false
var _owner_extent := Vector2i.ZERO
var assignments := 0
var peak_assignment_usec := 0
var owner_bytes := 0
var last_fall := {}


static func room_bounds(bench: Control) -> PackedInt32Array:
	var data := PackedInt32Array()
	var edition := str(bench.applied.get("gen_places",{}).get("places",{}).get("edition",""))
	if edition.is_empty() or not edition.is_valid_filename() or edition.get_file() != edition: return data
	var source := "res://data/places/"+edition+".json"
	if not FileAccess.file_exists(source): return data
	var rooms: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
	if rooms is Array:
		for rec: Variant in rooms:
			if rec is Array and rec.size() == 5:
				for i: int in range(1,5): data.append(int(rec[i]))
	return data


func _attach(presenter: Control, keep: PackedInt32Array) -> void:
	if not _world.has_method("layer_ownership_begin") or not is_instance_valid(_pieces): return
	var rooms := room_bounds(_bench)
	if rooms.is_empty(): return
	for id: String in ["scripted","effects"]:
		if _layers.has(id) and presenter._accepted.has(id): _owned.append(id)
	if _owned.is_empty(): return
	if not _world.layer_ownership_begin(presenter.extent,keep,rooms):
		_owned.clear()
		return
	_owner_extent = presenter.extent / 4
	var empty := Image.create_empty(_owner_extent.x,_owner_extent.y,false,Image.FORMAT_RGBA8)
	_poster = ImageTexture.create_from_image(empty)
	for id: String in _owned: _layers.erase(id)


func owns_sections() -> bool:
	return not _owned.is_empty()


# The source origin is a property of a body lattice, never inferred from
# where the body landed. Decisions use completed geometry only. Changing
# light, pose, speed or temperature cannot move a cable to another wing.
func publish_sections(rows: Array, shards: Array, turn: int) -> void:
	if not is_instance_valid(_bench.strata) or not is_instance_valid(_bench.strata.presenter): return
	var presenter: Control = _bench.strata.presenter
	var now := {}
	for row: Dictionary in rows:
		now[int(row.id)] = [row.generation,row.geometry_revision,row.get("authored_origin"),row.width,row.height]
	if _pending_hit or _shape != now:
		var started := Time.get_ticks_usec()
		# Each role list already belongs to a frozen readback. Borrow it for
		# this one synchronous classification, never duplicate giant payloads.
		var roles := {}
		for shard: Dictionary in shards:
			if shard.has("roles"): roles[int(shard.id)] = shard.roles
		for row: Dictionary in rows:
			if roles.has(int(row.id)): row["roles"] = roles[int(row.id)]
		var change: Dictionary = _world.layer_ownership_map(rows)
		if change.is_empty(): return
		if change.changed:
			if change.cells.size() != _owner_extent.x*_owner_extent.y*4: return
			_poster.update(Image.create_from_data(_owner_extent.x,_owner_extent.y,false,Image.FORMAT_RGBA8,change.cells))
			owner_bytes += change.cells.size()
		for id: String in _owned: presenter.release_sections(id,rows,change,turn)
		_shape = now
		_pending_hit = false
		assignments += 1
		peak_assignment_usec = maxi(peak_assignment_usec,Time.get_ticks_usec()-started)
	# The shader path gets exact interpolated poses from workbench_piece_layer.
	# The simple picture/Compatibility fallback draws at completed poses.
	for row: Dictionary in rows:
		if _pieces._pieces.has(int(row.id)): continue
		for layer: Node2D in _pieces.rear_sections:
			layer.follow(int(row.id),Transform2D(row.rotation,row.position))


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
	_pieces = pieces
	_attach(presenter,keep)
	_layers = _layers.filter(func(id: String) -> bool:
		if not presenter._surfaces.has(id) or not presenter._accepted.has(id): return false
		var behind: Array = ORDER.slice(_slot(id)+1).filter(func(far: String) -> bool: return presenter.effective_visible(far) and presenter._accepted.has(far)) \
			.map(func(far: String) -> PackedByteArray: return presenter._surfaces[far].cell_image.get_data())
		return world.layer_wear_begin(_slot(id),presenter.extent,presenter._surfaces[id].cell_image.get_data(),keep,behind))
	var shadow: Texture2D
	if (owns_sections() or not _layers.is_empty()) and is_instance_valid(pieces):
		shadow = _pieces.begin_rear_shadows(presenter.extent)
	for id: String in _layers: presenter.ready_to_wear(id,shadow)
	for id: String in _owned:
		presenter.ready_to_wear(id,shadow)
		_pieces.rear_sections.append(presenter.attach_sections(id,shadow,_poster))
	return owns_sections() or not _layers.is_empty()


func _slot(id: String) -> int: return ORDER.find(id)


func hit(at: Vector2, reach: float) -> void:
	_world.layer_wear_hit(at,reach)
	_pending_hit = owns_sections()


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
			var pieces: PackedInt32Array = change[2]
			if pieces.size() >= 4:
				last_fall = {"kind":"cosmetic fallout","turn":now,"id":"rear "+id,"x":pieces[0],"y":pieces[1]}
			presenter.wear_layer(id,change[0],change[1],change[2],now,change[3] if change.size() > 3 else PackedInt32Array())


func retire() -> void:
	if is_instance_valid(_pieces):
		_pieces.rear_sections.clear()
		_pieces.end_rear_shadows()
	if is_instance_valid(_world):
		if owns_sections(): _world.layer_ownership_end()
		_world.layer_wear_end()
	if is_instance_valid(_bench) and is_instance_valid(_bench.strata) and is_instance_valid(_bench.strata.presenter): _bench.strata.presenter.mend_layers()
	queue_free()
