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
var _shapes: Array = [] # Per chunk: Array[RID] in body shape order.
var _installed: Array = [] # Per chunk: PackedInt32Array.
var _pending := PackedInt32Array()
var _installed_packet := PackedInt32Array()
var _cursor := 0
var _remaining := 0
var shape_count := 0
var chunks_rebuilt := 0
var last_process_usec := 0
var installed_once := false
var columns := 32
# Rectangles that became solid since the host last took them: covered
# particles must be lifted out before the next step (a particle starting inside
# a boundary is blasted through the floor by the solver).
var added: Array[Rect2] = []

func bind(space: RID) -> void:
	if space == _space: return
	clear()
	_space = space

func is_bound() -> bool:
	return _space.is_valid()

func pending_chunks() -> int:
	return _remaining

# True once a complete packet is installed and none is pending.
func ready() -> bool:
	return installed_once and _remaining == 0

func queue(packet: PackedInt32Array) -> bool:
	if not _space.is_valid() or packet.size() < 3: return false
	var count := packet[0]
	if count <= 0 or packet.size() < count + 2 or packet[1] != count + 2 or packet[count + 1] != packet.size():
		return false
	if packet == _pending or (_remaining == 0 and packet == _installed_packet): return true
	if not _installed.is_empty() and count != _installed.size(): return false
	for chunk: int in range(count):
		var first: int = packet[chunk + 1]
		var last: int = packet[chunk + 2]
		if first < count + 2 or last < first or last > packet.size() or (last - first) % 4 != 0: return false
		for offset: int in range(first,last,4):
			if packet[offset + 2] <= 0 or packet[offset + 3] <= 0: return false
	_pending = packet
	_remaining = count
	_cursor %= count
	return true

# Rebuilds at most maximum_chunks changed chunks, within maximum_usec.
func process(maximum_chunks: int = 64, maximum_usec: int = 2000) -> int:
	if _remaining <= 0 or _pending.is_empty(): return 0
	var started := Time.get_ticks_usec()
	var count := _pending[0]
	while _bodies.size() < count:
		var body := PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_STATIC)
		PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_FRICTION, FRICTION)
		PhysicsServer2D.body_set_collision_layer(body, LAYER)
		PhysicsServer2D.body_set_collision_mask(body, FLUID_MASK)
		PhysicsServer2D.body_set_space(body, _space)
		_bodies.append(body)
		_shapes.append([])
		_installed.append(PackedInt32Array())
	var rebuilt := 0
	while _remaining > 0 and rebuilt < maximum_chunks:
		var chunk := _cursor
		var rectangles := _pending.slice(_pending[chunk + 1], _pending[chunk + 2])
		if rectangles != _installed[chunk]:
			_replace(chunk, rectangles)
			rebuilt += 1
		_cursor = (chunk + 1) % count
		_remaining -= 1
		if maximum_usec > 0 and Time.get_ticks_usec() - started >= maximum_usec: break
	if _remaining == 0:
		_installed_packet = _pending
		_pending = PackedInt32Array()
		installed_once = true
	chunks_rebuilt += rebuilt
	last_process_usec = Time.get_ticks_usec() - started
	return rebuilt

func _replace(chunk: int, rectangles: PackedInt32Array) -> void:
	var body: RID = _bodies[chunk]
	if installed_once:
		var previous := {}
		var old: PackedInt32Array = _installed[chunk]
		for offset: int in range(0, old.size(), 4):
			previous[Rect2i(old[offset], old[offset + 1], old[offset + 2], old[offset + 3])] = true
		for offset: int in range(0, rectangles.size(), 4):
			var rectangle := Rect2i(rectangles[offset], rectangles[offset + 1], rectangles[offset + 2], rectangles[offset + 3])
			if not previous.has(rectangle) and added.size() < 4096: added.append(Rect2(rectangle))
	PhysicsServer2D.body_clear_shapes(body)
	for shape: RID in _shapes[chunk]: PhysicsServer2D.free_rid(shape)
	shape_count -= (_shapes[chunk] as Array).size()
	var next: Array[RID] = []
	for offset: int in range(0, rectangles.size(), 4):
		var size := Vector2(rectangles[offset + 2], rectangles[offset + 3])
		var shape := PhysicsServer2D.rectangle_shape_create()
		PhysicsServer2D.shape_set_data(shape, size * 0.5)
		PhysicsServer2D.body_add_shape(body, shape,
			Transform2D(0.0, Vector2(rectangles[offset], rectangles[offset + 1]) + size * 0.5))
		next.append(shape)
	_shapes[chunk] = next
	_installed[chunk] = rectangles
	shape_count += next.size()

# True when a disc of the given radius at point overlaps an installed block.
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
					Vector2(rectangles[offset] + rectangles[offset + 2], rectangles[offset + 1] + rectangles[offset + 3]))
				if nearest.distance_squared_to(point) < radius * radius: return true
	return false

func clear() -> void:
	for chunk: int in _bodies.size():
		for shape: RID in _shapes[chunk]: PhysicsServer2D.free_rid(shape)
		PhysicsServer2D.free_rid(_bodies[chunk])
	_bodies.clear()
	_shapes.clear()
	_installed.clear()
	_pending = PackedInt32Array()
	_installed_packet = PackedInt32Array()
	_cursor = 0
	_remaining = 0
	shape_count = 0
	installed_once = false
	added.clear()
	_space = RID()

func telemetry() -> Dictionary:
	return {"bound": _space.is_valid(), "ready": ready(), "pending_chunks": _remaining,
		"shapes": shape_count, "chunks_rebuilt": chunks_rebuilt, "last_process_usec": last_process_usec}
