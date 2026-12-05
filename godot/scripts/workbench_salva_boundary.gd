extends RefCounted

# Salva core (2026-12-05): the coarse liquid boundary. Salva particles sample
# every collider shape within their kernel, and exact terrain (one rectangle
# per merged pixel run) made brush-stroke canvases cost 5-9x a blocky copy.
# This installs a second, Salva-only terrain on its own collision layer from
# the native block packet (hard cells plus packed powders such as Sand), and
# the particle fluids then mask the exact terrain out. Actors keep colliding
# with the exact terrain; nothing here touches native cells.
#
# Packet: [chunk_count, offset_0 .. offset_count, x, y, w, h, ...] as the hard
# surface chunk packet. Only chunks whose rectangles changed are rebuilt.
# Salva pairs a fluid and a boundary when (fluid.mask & body.mask) or
# (body.layer & fluid.layer) is non-zero (measured 2026-12-05). Exact terrain
# is layer 1 / mask 1, so a fluid at layer 6 / mask 4 sees only these blocks
# (layer 2 / mask 4), bodies that join layer 2, and other fluids (4 & 6).
# Rapier keeps actors (mask 1) and these blocks apart.
const LAYER := 2
const FLUID_LAYER := 6
const FLUID_MASK := 4
const CHUNK := 64
const FRICTION := 0.6
var _space := RID()
var _bodies: Array[RID] = []
var _shape_keys: Array = [] # Per chunk: Array[Vector2i] in body shape order.
var _shape_pool: Dictionary = {} # Immutable dimensions -> {rid, refs}.
var _installed: Array = [] # Per chunk: PackedInt32Array.
var _pending := PackedInt32Array()
var _installed_packet := PackedInt32Array()
var _dirty := PackedInt32Array()
var _cursor := 0
var _remaining := 0
var shape_count := 0
var live_bodies := 0
var chunks_rebuilt := 0
var shapes_created := 0
var shape_reuses := 0
var shapes_freed := 0
var last_queue_usec := 0
var last_process_usec := 0
var installed_once := false
var columns := 32
var rows := 0 # Host sets expected finite extent; zero is for isolated fixtures.
# Newly solid coverage, rather than changed rectangle identities.
var added: Array[Rect2] = []

func bind(space: RID) -> void:
	if space == _space: return
	clear()
	_space = space

func is_bound() -> bool:
	return _space.is_valid()

func pending_chunks() -> int:
	return _remaining

func ready() -> bool:
	return installed_once and _remaining == 0

func _origin(chunk: int) -> Vector2i:
	return Vector2i(chunk % columns, floori(float(chunk) / float(columns))) * CHUNK

# Validate the entire packet before changing any pending or installed state.
# Recompute the dirty roster against ACTUAL installed geometry on supersession.
func queue(packet: PackedInt32Array) -> bool:
	if not _space.is_valid() or packet.size() < 3 or columns <= 0: return false
	var count := packet[0]
	if count <= 0 or packet.size() < count + 2 or packet[1] != count + 2 or packet[count + 1] != packet.size(): return false
	if rows > 0 and count != rows * columns: return false
	if packet == _pending or (_remaining == 0 and packet == _installed_packet): return true
	if not _installed.is_empty() and count != _installed.size(): return false
	var started := Time.get_ticks_usec()
	for chunk: int in range(count):
		var first: int = packet[chunk + 1]
		var last: int = packet[chunk + 2]
		if first < count + 2 or last < first or last > packet.size() or (last - first) % 4 != 0: return false
		var origin := _origin(chunk)
		for offset: int in range(first,last,4):
			var x: int = packet[offset] - origin.x
			var y: int = packet[offset + 1] - origin.y
			var w: int = packet[offset + 2]
			var h: int = packet[offset + 3]
			if x < 0 or y < 0 or w <= 0 or h <= 0 or x + w > CHUNK or y + h > CHUNK: return false
	while _installed.size() < count:
		_bodies.append(RID())
		_shape_keys.append([])
		_installed.append(PackedInt32Array())
	var dirty := PackedInt32Array()
	for chunk: int in range(count):
		if packet.slice(packet[chunk + 1],packet[chunk + 2]) != _installed[chunk]:
			dirty.append(chunk)
	_pending = packet
	_dirty = dirty
	_remaining = dirty.size()
	_cursor = 0
	last_queue_usec = Time.get_ticks_usec() - started
	if _remaining == 0: _commit_packet()
	return true

func _commit_packet() -> void:
	_installed_packet = _pending
	_pending = PackedInt32Array()
	_dirty = PackedInt32Array()
	_cursor = 0
	installed_once = true

# Only changed chunks consume the chunk budget. A single chunk is indivisible;
# the time budget is checked between actual rebuilds, including cold install.
func process(maximum_chunks: int = 64, maximum_usec: int = 2000) -> int:
	if _remaining <= 0 or _pending.is_empty() or maximum_chunks <= 0: return 0
	var started := Time.get_ticks_usec()
	var rebuilt := 0
	while _remaining > 0 and rebuilt < maximum_chunks:
		var chunk: int = _dirty[_cursor]
		var rectangles := _pending.slice(_pending[chunk + 1], _pending[chunk + 2])
		_replace(chunk,rectangles)
		rebuilt += 1
		_cursor += 1
		_remaining -= 1
		if maximum_usec > 0 and Time.get_ticks_usec() - started >= maximum_usec: break
	if _remaining == 0: _commit_packet()
	chunks_rebuilt += rebuilt
	last_process_usec = Time.get_ticks_usec() - started
	return rebuilt

func _create_body() -> RID:
	var body := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_FRICTION, FRICTION)
	PhysicsServer2D.body_set_collision_layer(body, LAYER)
	PhysicsServer2D.body_set_collision_mask(body, FLUID_MASK)
	PhysicsServer2D.body_set_space(body, _space)
	live_bodies += 1
	return body

func _acquire_shape(key: Vector2i) -> RID:
	if _shape_pool.has(key):
		var existing: Dictionary = _shape_pool[key]
		existing["refs"] = int(existing["refs"]) + 1
		shape_reuses += 1
		return existing["rid"]
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape, Vector2(key) * 0.5)
	_shape_pool[key] = {"rid":shape,"refs":1}
	shapes_created += 1
	return shape

func _release_shape(key: Vector2i) -> void:
	var entry: Dictionary = _shape_pool[key]
	entry["refs"] = int(entry["refs"]) - 1
	if int(entry["refs"]) == 0:
		PhysicsServer2D.free_rid(entry["rid"])
		_shape_pool.erase(key)
		shapes_freed += 1

# Exact positive coverage delta inside one tile. A repartition of unchanged
# occupancy must not move fluid. Merge identical uncovered row runs downward.
func _record_additions(chunk: int, before: PackedInt32Array, after: PackedInt32Array) -> void:
	if after.is_empty(): return
	if before.is_empty():
		for offset: int in range(0,after.size(),4):
			added.append(Rect2(after[offset],after[offset+1],after[offset+2],after[offset+3]))
		return
	var origin := _origin(chunk)
	var covered := PackedByteArray()
	covered.resize(CHUNK * CHUNK)
	var previous := {}
	for offset: int in range(0,before.size(),4):
		var old := Rect2i(before[offset],before[offset+1],before[offset+2],before[offset+3])
		previous[old] = true
		for y: int in range(old.position.y-origin.y,old.end.y-origin.y):
			for x: int in range(old.position.x-origin.x,old.end.x-origin.x):
				covered[y*CHUNK+x] = 1
	for offset: int in range(0,after.size(),4):
		var rectangle := Rect2i(after[offset],after[offset+1],after[offset+2],after[offset+3])
		if previous.has(rectangle): continue
		var open := {}
		for y: int in range(rectangle.position.y,rectangle.end.y):
			var next := {}
			var x: int = rectangle.position.x
			while x < rectangle.end.x:
				if covered[(y-origin.y)*CHUNK+x-origin.x] != 0:
					x += 1
					continue
				var start: int = x
				while x < rectangle.end.x and covered[(y-origin.y)*CHUNK+x-origin.x] == 0: x += 1
				var key := Vector2i(start,x-start)
				var run: Rect2i = open.get(key,Rect2i(start,y,x-start,0))
				run.size.y += 1
				next[key] = run
			for key: Vector2i in open:
				if not next.has(key): added.append(Rect2(open[key]))
			open = next
		for key: Vector2i in open: added.append(Rect2(open[key]))

func _replace(chunk: int, rectangles: PackedInt32Array) -> void:
	var body: RID = _bodies[chunk]
	if installed_once: _record_additions(chunk,_installed[chunk],rectangles)
	if not body.is_valid() and not rectangles.is_empty():
		body = _create_body()
		_bodies[chunk] = body
	if body.is_valid(): PhysicsServer2D.body_clear_shapes(body)
	var old: Array = _shape_keys[chunk]
	shape_count -= old.size()
	var next: Array[Vector2i] = []
	for offset: int in range(0, rectangles.size(), 4):
		var key := Vector2i(rectangles[offset+2],rectangles[offset+3])
		var shape := _acquire_shape(key)
		PhysicsServer2D.body_add_shape(body,shape,
			Transform2D(0.0,Vector2(rectangles[offset],rectangles[offset+1])+Vector2(key)*0.5))
		next.append(key)
	# Attach the new set before releasing old references so dimensions reused
	# within the edited tile need no new shape allocation.
	for key: Vector2i in old: _release_shape(key)
	if body.is_valid() and next.is_empty():
		PhysicsServer2D.free_rid(body)
		_bodies[chunk] = RID()
		live_bodies -= 1
	_shape_keys[chunk] = next
	_installed[chunk] = rectangles
	shape_count += next.size()

func blocks(point: Vector2, radius: float) -> bool:
	if not ready(): return true
	if _installed.is_empty(): return false
	var low := Vector2i(((point - Vector2.ONE * radius) / CHUNK).floor())
	var high := Vector2i(((point + Vector2.ONE * radius) / CHUNK).floor())
	for cy: int in range(low.y, high.y + 1):
		for cx: int in range(low.x, high.x + 1):
			if cx < 0 or cy < 0 or cx >= columns: continue
			var chunk := cy * columns + cx
			if chunk >= _installed.size(): continue
			var rectangles: PackedInt32Array = _installed[chunk]
			for offset: int in range(0, rectangles.size(), 4):
				var nearest := point.clamp(Vector2(rectangles[offset], rectangles[offset + 1]),
					Vector2(rectangles[offset] + rectangles[offset + 2], rectangles[offset + 3]))
				if nearest.distance_squared_to(point) < radius * radius: return true
	return false

func clear() -> void:
	# Detach every body before freeing shared shape resources.
	for body: RID in _bodies:
		if body.is_valid(): PhysicsServer2D.free_rid(body)
	for entry: Dictionary in _shape_pool.values():
		PhysicsServer2D.free_rid(entry["rid"])
		shapes_freed += 1
	_shape_pool.clear()
	_bodies.clear()
	_shape_keys.clear()
	_installed.clear()
	_pending = PackedInt32Array()
	_installed_packet = PackedInt32Array()
	_dirty = PackedInt32Array()
	_cursor = 0
	_remaining = 0
	shape_count = 0
	live_bodies = 0
	installed_once = false
	added.clear()
	_space = RID()

func telemetry() -> Dictionary:
	return {"bound":_space.is_valid(),"ready":ready(),"pending_chunks":_remaining,
		"shapes":shape_count,"shape_resources":_shape_pool.size(),"bodies":live_bodies,
		"shapes_created":shapes_created,"shape_reuses":shape_reuses,"shapes_freed":shapes_freed,
		"chunks_rebuilt":chunks_rebuilt,"last_queue_usec":last_queue_usec,"last_process_usec":last_process_usec}
