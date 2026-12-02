extends Control

## Transparent weather overlay. The ordinary camera supplies both rectangles.
## Sampling/presentation never advances weather and never writes native matter.
const GRID_SIZE := Vector2i(48, 30)
const MAX_DRAW_PUFFS: int = 512
const PUFF_OPTICAL_EXPOSURE: float = 24.0
var vectors_visible: bool = false
var clouds_visible: bool = true
var particles_visible: bool = true
var opacity: float = 1.0
var last_present_usec: int = 0
var last_cloud_build_usec: int = 0
var last_draw_submit_usec: int = 0
var texture_rebuilds: int = 0
var rendered_puffs: int = 0
var culled_puffs: int = 0
var _weather: RefCounted
var _world_rect := Rect2()
var _content_rect := Rect2()
var _texture_rect := Rect2()
var _texture: ImageTexture
var _last_cloud_tick: int = -1
var _last_particle_tick: int = -1
var _particles: Array = []
var _rain: Array = []
var _vectors: Array[Dictionary] = []
var _seconds: float = 0.0
var _active: bool = false
var _transport_active: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents = true

func present(weather: RefCounted, world_rect: Rect2, content_rect: Rect2) -> void:
	var started: int = Time.get_ticks_usec()
	if weather == null or not weather.configured or weather.quarantined \
		or (not weather.transport_enabled and not vectors_visible) \
		or not world_rect.position.is_finite() or not world_rect.size.is_finite() \
		or world_rect.size.x <= 0.0 or world_rect.size.y <= 0.0 \
		or not content_rect.position.is_finite() or not content_rect.size.is_finite() \
		or content_rect.size.x <= 0.0 or content_rect.size.y <= 0.0:
		clear()
		return
	if _weather != weather:
		_last_cloud_tick = -1
		_last_particle_tick = -1
	_weather = weather
	_world_rect = world_rect
	_content_rect = content_rect
	_seconds = float(weather.seconds)
	_active = true
	_transport_active = bool(weather.transport_enabled)
	var cloud_tick: int = int(weather.tick) / 3
	var enclosed: bool = _texture_rect.encloses(world_rect)
	if _transport_active and clouds_visible and (cloud_tick != _last_cloud_tick or not enclosed \
		or _texture_rect.size.distance_to(world_rect.size * 1.3) > 0.1):
		var cloud_started: int = Time.get_ticks_usec()
		_texture_rect = world_rect.grow_individual(world_rect.size.x * 0.15, world_rect.size.y * 0.15,
			world_rect.size.x * 0.15, world_rect.size.y * 0.15)
		var picture := Image.create(GRID_SIZE.x, GRID_SIZE.y, false, Image.FORMAT_RGBA8)
		for y: int in GRID_SIZE.y:
			for x: int in GRID_SIZE.x:
				var point: Vector2 = _texture_rect.position + _texture_rect.size * Vector2((float(x)+0.5)/GRID_SIZE.x, (float(y)+0.5)/GRID_SIZE.y)
				var density: float = weather.clouds.cloud_density(point)
				# Only retained scalar density controls coverage. A small optical
				# threshold separates cloud banks from almost-transparent haze.
				var color := Color("e2edf0").lerp(Color("829bad"), clampf(density * 0.8, 0.0, 0.6))
				color.a = minf(0.58, 1.0 - exp(-maxf(density-0.012,0.0) * 3.8))
				picture.set_pixel(x, y, color)
		if _texture == null: _texture = ImageTexture.create_from_image(picture)
		else: _texture.update(picture)
		_last_cloud_tick = cloud_tick
		texture_rebuilds += 1
		last_cloud_build_usec = Time.get_ticks_usec()-cloud_started
	if _transport_active and int(weather.tick) != _last_particle_tick:
		_particles = weather.plumes.snapshot_particles()
		_rain = weather.clouds.snapshot_precipitation()
		_last_particle_tick = int(weather.tick)
	elif not _transport_active:
		_particles.clear()
		_rain.clear()
		_last_cloud_tick = -1
		_last_particle_tick = -1
	_vectors.clear()
	if vectors_visible:
		for y: int in 6:
			for x: int in 10:
				var point: Vector2 = world_rect.position + world_rect.size * Vector2((float(x)+0.5)/10.0,(float(y)+0.5)/6.0)
				var sample: Dictionary = weather.sample(point)
				if sample.valid: _vectors.append({"position":point,"wind":sample.wind})
	last_present_usec = Time.get_ticks_usec() - started
	queue_redraw()

func clear() -> void:
	_active = false
	_transport_active = false
	_weather = null
	_particles.clear()
	_rain.clear()
	_vectors.clear()
	_last_cloud_tick = -1
	_last_particle_tick = -1
	queue_redraw()

func diagnostics() -> Dictionary:
	return {"active":_active,"transport_active":_transport_active,"rendered_vectors":_vectors.size(),
		"texture_rebuilds":texture_rebuilds,"cloud_texture_samples":GRID_SIZE.x*GRID_SIZE.y,
		"rendered_puffs":rendered_puffs,"culled_puffs":culled_puffs,"last_present_usec":last_present_usec,
		"last_cloud_build_usec":last_cloud_build_usec,"last_draw_submit_usec":last_draw_submit_usec,
		"timing_scope":"CPU elapsed preparation/draw submission; not GPU completion or rendering FPS",
		"native_material_writes":0,"clock_advances":0}

func _screen(point: Vector2) -> Vector2:
	return _content_rect.position + (point - _world_rect.position) / _world_rect.size * _content_rect.size

func _cloud_source_rect() -> Rect2:
	return Rect2((_world_rect.position-_texture_rect.position)/_texture_rect.size*Vector2(GRID_SIZE),
		_world_rect.size/_texture_rect.size*Vector2(GRID_SIZE))

func _clipped_radius(center: Vector2, radius: float) -> float:
	if not _content_rect.has_point(center): return 0.0
	return maxf(0.0,minf(radius,minf(minf(center.x-_content_rect.position.x,_content_rect.end.x-center.x),
		minf(center.y-_content_rect.position.y,_content_rect.end.y-center.y))))

func _draw() -> void:
	var started: int = Time.get_ticks_usec()
	rendered_puffs = 0
	culled_puffs = 0
	if not _active:
		last_draw_submit_usec = 0
		return
	var effective_opacity: float = clampf(opacity, 0.0, 1.0)
	if _transport_active and clouds_visible and _texture != null:
		# Crop retained halo texture to the real content rectangle. The halo
		# avoids resampling during camera movement; it must not tint letterboxes.
		draw_texture_rect_region(_texture,_content_rect,_cloud_source_rect(),Color(1,1,1,effective_opacity))
	var scale: float = minf(_content_rect.size.x / _world_rect.size.x, _content_rect.size.y / _world_rect.size.y)
	if _transport_active and particles_visible:
		for puff: Dictionary in _particles:
			var point: Vector2 = puff.position
			var radius: float = float(puff.radius)
			if not _world_rect.grow(radius).has_point(point) or rendered_puffs >= MAX_DRAW_PUFFS:
				culled_puffs += 1
				continue
			if str(puff.kind) == "clean_exhaust": continue
			var color := Color("99a9af")
			match str(puff.kind):
				"dust": color = Color("ba9d70")
				"ash": color = Color("76717c")
				"exhaust": color = Color("b2d6df")
			var center: Vector2 = _screen(point)
			var draw_radius: float = _clipped_radius(center,radius*scale)
			if draw_radius<0.5:
				culled_puffs+=1
				continue
			# Exposure is presentation only. Retained mass/decay and the donor's
			# extinction samples remain unchanged; clean exhaust stays invisible.
			var optical_alpha: float = minf(0.65,1.0-exp(-maxf(float(puff.opacity),0.0)*PUFF_OPTICAL_EXPOSURE))
			for ring: int in 3:
				color.a = optical_alpha * (0.17 + ring * 0.15) * effective_opacity
				draw_circle(center, maxf(0.5, draw_radius * (1.0 - ring * 0.23)), color)
			rendered_puffs += 1
		for cell: Dictionary in _rain:
			if float(cell.precipitation) < 0.012: continue
			var point: Vector2 = cell.position + Vector2(0, fposmod(_seconds * 70.0,32.0))
			if not _world_rect.has_point(point): continue
			var center: Vector2 = _screen(point)
			var end: Vector2 = (center+Vector2(-3,10)*clampf(scale,0.3,2.0)).clamp(_content_rect.position,_content_rect.end)
			draw_line(center,end,Color(0.55,0.77,0.88,minf(0.45,float(cell.precipitation))*effective_opacity),1.0)
	for vector: Dictionary in _vectors:
		var wind: Vector2 = vector.wind
		if wind.length_squared() < 0.01: continue
		var start: Vector2 = _screen(vector.position)
		var delta: Vector2 = wind.normalized() * clampf(wind.length()*0.4,3.0,28.0)
		var end: Vector2 = start + delta
		var color := Color(0.98,0.75,0.45,0.6) if wind.y < -4.0 else Color(0.58,0.86,0.98,0.5)
		draw_line(start,end,color,1.0,true)
		draw_line(end,end-delta.normalized().rotated(0.55)*4.0,color,1.0,true)
		draw_line(end,end-delta.normalized().rotated(-0.55)*4.0,color,1.0,true)
	last_draw_submit_usec = Time.get_ticks_usec()-started
