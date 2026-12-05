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
# Packed mode (2026-12-05): godot-rapier 0.35.2 turns every collision shape
# into its own Salva boundary, and Salva pays a parallel launch per boundary.
# Packed mode gives each 64x64 chunk ONE concave-polygon (segment) shape: the
# outline of its solid blocks. Block columns are block_size cells wide; rows
# are single cells (run trims keep tops cell-accurate).
var packed := false
var block_size := 4
# Convex mode: trace each chunk's solid cells into simplified outlines
# (BitMap.opaque_to_polygons, epsilon convex_epsilon cells) and split them
# into convex pieces (Geometry2D.decompose_polygon_in_convex). Pieces are
# solid like rectangles, but a diagonal stroke needs one or two instead of a
# staircase, so Salva sees far fewer boundaries.
var convex := false
var convex_epsilon := 1.5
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
	if convex and not rectangles.is_empty():
		for piece: PackedVector2Array in _convex_pieces(chunk, rectangles):
			var shape := PhysicsServer2D.convex_polygon_shape_create()
			PhysicsServer2D.shape_set_data(shape, piece)
			PhysicsServer2D.body_add_shape(body, shape, Transform2D.IDENTITY)
			next.append(shape)
		_shapes[chunk] = next
		_installed[chunk] = rectangles
		shape_count += next.size()
		return
	if packed:
		var segments := _outline(chunk, rectangles)
		if not segments.is_empty():
			var outline := PhysicsServer2D.concave_polygon_shape_create()
			PhysicsServer2D.shape_set_data(outline, segments)
			PhysicsServer2D.body_add_shape(body, outline, Transform2D.IDENTITY)
			next.append(outline)
		_shapes[chunk] = next
		_installed[chunk] = rectangles
		shape_count += next.size()
		return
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

func _convex_pieces(chunk: int, rectangles: PackedInt32Array) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = []
	var x0 := (chunk % columns) * CHUNK
	var y0 := (chunk / columns) * CHUNK
	var bitmap := BitMap.new()
	bitmap.create(Vector2i(CHUNK, CHUNK))
	for offset: int in range(0, rectangles.size(), 4):
		bitmap.set_bit_rect(Rect2i(rectangles[offset] - x0, rectangles[offset + 1] - y0, rectangles[offset + 2], rectangles[offset + 3]), true)
	var origin := Vector2(x0, y0)
	for outline: PackedVector2Array in bitmap.opaque_to_polygons(Rect2i(0, 0, CHUNK, CHUNK), convex_epsilon):
		if outline.size() < 3: continue
		for piece: PackedVector2Array in Geometry2D.decompose_polygon_in_convex(outline):
			if piece.size() < 3: continue
			var placed := PackedVector2Array()
			for point: Vector2 in piece: placed.append(point + origin)
			pieces.append(placed)
	return pieces

# Outline segments (pairs of points) of the union of a chunk's rectangles, on
# a grid of block_size-wide columns and one-cell rows; collinear unit edges
# merge into runs. Edges on the chunk border are kept (harmless: inside solid).
func _outline(chunk: int, rectangles: PackedInt32Array) -> PackedVector2Array:
	var segments := PackedVector2Array()
	if rectangles.is_empty(): return segments
	var cols := CHUNK / block_size
	var x0 := (chunk % columns) * CHUNK
	var y0 := (chunk / columns) * CHUNK
	var grid := PackedByteArray()
	grid.resize(cols * CHUNK)
	for offset: int in range(0, rectangles.size(), 4):
		var bx0 := (rectangles[offset] - x0) / block_size
		var bx1 := (rectangles[offset] + rectangles[offset + 2] - x0 + block_size - 1) / block_size
		var ry0 := rectangles[offset + 1] - y0
		var ry1 := ry0 + rectangles[offset + 3]
		for y: int in range(maxi(ry0, 0), mini(ry1, CHUNK)):
			for x: int in range(maxi(bx0, 0), mini(bx1, cols)): grid[y * cols + x] = 1
	# Horizontal edges between row y-1 and y.
	for y: int in range(CHUNK + 1):
		var start := -1
		var start_kind := 0
		for x: int in range(cols + 1):
			var above := y > 0 and x < cols and grid[(y - 1) * cols + x] != 0
			var below := y < CHUNK and x < cols and grid[y * cols + x] != 0
			# Oriented: solid on the right of travel (screen, y down). A top
			# edge (solid below) runs left to right; a bottom edge reverses.
			var kind := 0 if above == below else (1 if below else 2)
			if kind != 0 and start < 0:
				start = x
				start_kind = kind
			elif start >= 0 and kind != start_kind:
				var a := Vector2(x0 + start * block_size, y0 + y)
				var b := Vector2(x0 + x * block_size, y0 + y)
				segments.append(a if start_kind == 1 else b)
				segments.append(b if start_kind == 1 else a)
				start = x if kind != 0 else -1
				start_kind = kind
	# Vertical edges between column x-1 and x.
	for x: int in range(cols + 1):
		var start := -1
		var start_kind := 0
		for y: int in range(CHUNK + 1):
			var left := x > 0 and y < CHUNK and grid[y * cols + x - 1] != 0
			var right := x < cols and y < CHUNK and grid[y * cols + x] != 0
			# Solid to the right (+x) runs upward; solid to the left, downward.
			var kind := 0 if left == right else (1 if right else 2)
			if kind != 0 and start < 0:
				start = y
				start_kind = kind
			elif start >= 0 and kind != start_kind:
				var a := Vector2(x0 + x * block_size, y0 + start)
				var b := Vector2(x0 + x * block_size, y0 + y)
				segments.append(b if start_kind == 1 else a)
				segments.append(a if start_kind == 1 else b)
				start = y if kind != 0 else -1
				start_kind = kind
	return segments

# True when a disc of the given radius at point overlaps an installed block.
func blocks(point: Vector2, radius: float) -> bool:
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
