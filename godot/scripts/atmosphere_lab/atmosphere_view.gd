extends Control

## Optional bounded diagnostics and scalar/particle presentation, with no native writes.
signal probe_changed(position: Vector2)
signal inject_requested(position: Vector2)
signal pan_requested(position: Vector2)
const Specimens = preload("res://scripts/atmosphere_lab/specimens.gd")
var world: RefCounted
var specimen_id: String = "forest_fire"
var focus_position := Vector2(1024, 600)
var probe_position := Vector2(1024, 500)
var zoom: float = 1.0
var mode: int = 0
var vectors: bool = false
var lattice: bool = false
var sources_visible: bool = true
var _puffs: Array[Dictionary] = []
var _cells: Array[Dictionary] = []
var _cloud_texture: ImageTexture
var _dragging: bool = false
var _last_cloud_tick: int = -1
var _last_cloud_focus := Vector2.INF
var _last_cloud_size := Vector2.ZERO
var _last_cloud_zoom: float = -1.0

func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(640, 420)

func world_scale() -> float:
	return maxf(size.x / 1280.0 * zoom, 0.05)

func to_screen(point: Vector2) -> Vector2:
	return (point - focus_position) * world_scale() + size * 0.5

func to_world(point: Vector2) -> Vector2:
	return (point - size * 0.5) / world_scale() + focus_position

func sync(force: bool = false) -> void:
	if world == null or not world.is_configured(): return
	focus_position = world.world_focus
	_puffs = world.plumes.snapshot_particles()
	if force or world.tick / 3 != _last_cloud_tick / 3 or focus_position != _last_cloud_focus \
			or size != _last_cloud_size or zoom != _last_cloud_zoom:
		_cells = world.clouds.snapshot_cells()
		# Sample the entire visible rectangle, including cheap distant procedural weather.
		# Retained simulation tiles are a separate diagnostic, never the cloud draw boundary.
		var image := Image.create(64, 40, false, Image.FORMAT_RGBA8)
		for y: int in 40:
			for x: int in 64:
				var p: Vector2 = to_world(Vector2((float(x) + 0.5) / 64.0, (float(y) + 0.5) / 40.0) * size)
				var density: float = float(world.clouds.sample(p).cloud_density)
				var color := Color("d8e9ef")
				if specimen_id in ["storm_cell", "ash_cloud"]: color = Color("9fa5bb")
				if specimen_id == "alien_field": color = Color("c4e6ad")
				color.a = minf(0.92, 1.0 - exp(-density * 1.5))
				image.set_pixel(x, y, color)
		if _cloud_texture == null: _cloud_texture = ImageTexture.create_from_image(image)
		else: _cloud_texture.update(image)
		_last_cloud_tick = world.tick
		_last_cloud_focus = focus_position
		_last_cloud_size = size
		_last_cloud_zoom = zoom
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = event.pressed
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var position: Vector2 = to_world(event.position)
			if event.shift_pressed: inject_requested.emit(position)
			else:
				probe_position = position
				probe_changed.emit(position)
			queue_redraw()
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom * (1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12), 0.5, 2.5)
			sync(true)
			accept_event()
	if event is InputEventMouseMotion and _dragging:
		pan_requested.emit(focus_position - event.relative / world_scale())

func _draw() -> void:
	var top := Color("102b3d")
	var bottom := Color("3c6675")
	if specimen_id in ["storm_cell", "ash_cloud"]:
		top = Color("1d2031"); bottom = Color("5c5967")
	if specimen_id == "alien_field":
		top = Color("182239"); bottom = Color("365c60")
	for y: int in range(0, ceili(size.y), 8):
		draw_rect(Rect2(0, y, size.x, 8), top.lerp(bottom, float(y) / maxf(size.y, 1.0)))
	if world == null or not world.is_configured(): return
	for altitude: int in range(120, 1100, 200):
		var sy: float = to_screen(Vector2(focus_position.x, altitude)).y
		draw_line(Vector2(0, sy), Vector2(size.x, sy), Color(0.7, 0.85, 0.9, 0.07))
		_text(Vector2(12, sy - 6), str(1024 - altitude) + " cells", 10, Color(0.7, 0.85, 0.9, 0.4))
	_landscape(true)
	if _cloud_texture != null and mode != 2: draw_texture_rect(_cloud_texture, Rect2(Vector2.ZERO, size), false)
	if mode != 0: _diagnostic_field()
	for cell: Dictionary in _cells:
		var rain: float = float(cell.precipitation)
		if rain > 0.008:
			var p: Vector2 = to_screen(cell.position)
			draw_line(p, p + Vector2(-3, 12) * world_scale(), Color(0.67, 0.81, 0.94, minf(0.5, rain)))
	for puff: Dictionary in _puffs: _draw_puff(puff)
	_landscape(false)
	if specimen_id == "forest_fire": _forest()
	if lattice: _draw_lattice()
	if vectors: _draw_vectors()
	if sources_visible: _draw_sources()
	var probe: Vector2 = to_screen(probe_position)
	draw_circle(probe, 8.0, Color(0.9, 1.0, 0.96, 0.85), false, 1.0, true)
	draw_line(probe - Vector2(13, 0), probe + Vector2(13, 0), Color("b6efda"), 1.0, true)
	draw_line(probe - Vector2(0, 13), probe + Vector2(0, 13), Color("b6efda"), 1.0, true)
	_arrow(probe, world.wind.velocity(probe_position, world.tick), Color("d9f8e8"), 0.7)
	_text(probe + Vector2(14, -14), "AIR PROBE", 10, Color("b6efda"))
	var scale_length: float = 128.0 * world_scale()
	draw_line(Vector2(18, size.y - 28), Vector2(18 + scale_length, size.y - 28), Color("c0d7dc"), 2.0)
	_text(Vector2(18, size.y - 36), "128 cells", 10, Color("c0d7dc"))
	_text(Vector2(maxf(18, size.x - 300), size.y - 16), "SCHEMATIC TERRAIN  /  ENVIRONMENT FIELDS", 10, Color("9db7be"))
	if mode != 0:
		_text(Vector2(18, 28), ["", "VERTICAL FLOW  /  WARM = RISING", "CLOUD OPTICAL DENSITY  /  BLUE TO AMBER = MORE  /  PUFFS IN VIOLET", "HEAT PROXIES  /  AUTHORED + TRANSPORTED"][mode], 11, Color("e1e8eb"))

func _landscape(distant: bool) -> void:
	var points := PackedVector2Array()
	points.append(Vector2(-16, size.y + 1024))
	for sx: int in range(-16, ceili(size.x) + 32, 16):
		var x: float = to_world(Vector2(sx, 0)).x
		var y: float = Specimens.terrain_height(specimen_id, x)
		if distant: y -= 50.0 + 24.0 * sin(x * 0.005)
		points.append(Vector2(sx, minf(to_screen(Vector2(x, y)).y, size.y + 512)))
	points.append(Vector2(size.x + 32, size.y + 1024))
	draw_colored_polygon(points, Color("29434b") if distant else Color("142c32"))

func _forest() -> void:
	for i: int in 35:
		var x: float = 560.0 + i * 29.0
		var ground: float = Specimens.terrain_height(specimen_id, x)
		var p: Vector2 = to_screen(Vector2(x, ground))
		var h: float = (25.0 + 13.0 * sin(float(i) * 2.1)) * world_scale()
		draw_line(p, p - Vector2(0, h), Color("0d2529"), 2.0)
		draw_colored_polygon(PackedVector2Array([p - Vector2(0, h + 10), p + Vector2(-11, -5) * world_scale(), p + Vector2(11, -5) * world_scale()]), Color("183b3b"))
	for i: int in 5:
		var p: Vector2 = to_screen(Vector2(820 + i * 65, 840))
		draw_circle(p, 9.0 * world_scale(), Color(0.96, 0.46, 0.2, 0.24))
		draw_circle(p, 3.5 * world_scale(), Color("f6b270"))

func _draw_puff(puff: Dictionary) -> void:
	var p: Vector2 = to_screen(puff.position)
	var radius: float = float(puff.radius) * world_scale()
	var color := Color("87939a")
	match str(puff.kind):
		"dust": color = Color("bda276")
		"ash": color = Color("776f77")
		"exhaust": color = Color("93c5c8")
		"clean_exhaust":
			if mode == 3: draw_circle(p, radius * 0.65, Color(1.0, 0.65, 0.32, minf(0.5, float(puff.heat) * 0.2)), false, 1.0, true)
			return
	if mode == 2: color = Color("b3a1d5")
	if mode == 3: color = Color("a8c6d1").lerp(Color("f6ab6f"), clampf(float(puff.heat) / 3.0, 0.0, 1.0))
	for ring: int in 3:
		color.a = float(puff.opacity) * (0.12 + float(ring) * 0.14)
		draw_circle(p, radius * (1.0 - float(ring) * 0.24), color)

func _diagnostic_field() -> void:
	for sy: int in range(0, ceili(size.y), 48):
		for sx: int in range(0, ceili(size.x), 48):
			var point: Vector2 = to_world(Vector2(sx + 24, sy + 24))
			var sample: Dictionary = world.air_sample(point)
			if not sample.valid: continue
			var value: float = float(sample.vertical_flow) / 95.0
			var color := Color("edaa77") if value >= 0.0 else Color("77b7e8")
			if mode == 2:
				var density: float = float(sample.extinction) * 128.0
				value = 1.0 - exp(-density * 2.0)
				color = Color("718fe4").lerp(Color("efd29d"), clampf(density / 1.5, 0.0, 1.0))
			elif mode == 3:
				value = (float(sample.wind_temperature_proxy) - 0.45) * 3.0 + (float(sample.temperature_proxy) - 0.45) * 0.75
				color = Color("f2a16f") if value >= 0.0 else Color("76c4e2")
			color.a = clampf(absf(value), 0.0, 0.6)
			draw_rect(Rect2(sx, sy, 48, 48), color)

func _draw_vectors() -> void:
	for sy: int in range(36, ceili(size.y), 62):
		for sx: int in range(36, ceili(size.x), 68):
			var point: Vector2 = to_world(Vector2(sx, sy))
			if point.y > Specimens.terrain_height(specimen_id, point.x): continue
			var velocity: Vector2 = world.wind.velocity(point, world.tick)
			_arrow(Vector2(sx, sy), velocity, Color(0.96, 0.73, 0.5, 0.65) if velocity.y < -8.0 else Color(0.62, 0.83, 0.91, 0.5), 0.32)

func _arrow(origin: Vector2, velocity: Vector2, color: Color, factor: float) -> void:
	if velocity.length_squared() < 0.001: return
	var delta: Vector2 = velocity.normalized() * clampf(velocity.length() * factor, 3.0, 35.0)
	var tip: Vector2 = origin + delta
	draw_line(origin, tip, color, 1.1, true)
	draw_line(tip, tip - delta.normalized().rotated(0.55) * 5.0, color, 1.1, true)
	draw_line(tip, tip - delta.normalized().rotated(-0.55) * 5.0, color, 1.1, true)

func _draw_lattice() -> void:
	var rect: Rect2 = world.clouds.diagnostics().active_rect
	var pitch: float = float(world.clouds.configuration().cell_size)
	var a: Vector2 = to_screen(rect.position)
	var b: Vector2 = to_screen(rect.end)
	var nx: int = roundi(rect.size.x / pitch)
	var ny: int = roundi(rect.size.y / pitch)
	for x: int in range(nx + 1):
		var sx: float = to_screen(rect.position + Vector2(float(x) * pitch, 0)).x
		draw_line(Vector2(sx, a.y), Vector2(sx, b.y), Color(0.5, 0.9, 0.8, 0.15))
	for y: int in range(ny + 1):
		var sy: float = to_screen(rect.position + Vector2(0, float(y) * pitch)).y
		draw_line(Vector2(a.x, sy), Vector2(b.x, sy), Color(0.5, 0.9, 0.8, 0.15))
	draw_rect(Rect2(a, b - a), Color(0.6, 1.0, 0.83, 0.7), false, 1.5)
	var supported: Rect2 = world.clouds.diagnostics().query_rect
	draw_rect(Rect2(to_screen(supported.position), supported.size * world_scale()), Color(0.95, 0.78, 0.44, 0.6), false, 1.0)
	_text(a + Vector2(8, 18), "RETAINED CELLS / INNER QUERY SUPPORT", 10, Color("a2d9c5"))

func _draw_sources() -> void:
	for source: Dictionary in world.wind.source_descriptors():
		var center: Vector2 = Vector2(float(source.center[0]), float(source.center[1]))
		var propagation: Vector2 = Vector2(float(source.propagation[0]), float(source.propagation[1]))
		center += propagation * (float(world.tick - int(source.start_tick)) / 30.0)
		var p: Vector2 = to_screen(center)
		draw_circle(p, 5.0, Color("dab889"), false, 1.0, true)
		_text(p + Vector2(9, 4), str(source.kind).to_upper(), 10, Color(0.9, 0.8, 0.64, 0.8))
	for source: Dictionary in world.plumes.snapshot_sources():
		var p: Vector2 = to_screen(source.position)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color("e7b18d"), false, 1.0)
	if specimen_id == "vapour_trails":
		var p: Vector2 = to_screen(Specimens.trail_position(world.tick))
		draw_colored_polygon(PackedVector2Array([p + Vector2(12, 0), p + Vector2(-9, -4), p + Vector2(-5, 0), p + Vector2(-9, 4)]), Color("d4f4ef"))
		_text(p + Vector2(-36, -14), "NEUTRAL SOURCE", 10, Color("b3dad7"))

func _text(position: Vector2, value: String, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, position, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
