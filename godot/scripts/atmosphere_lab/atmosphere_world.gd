extends RefCounted

## Composition owner for independent environmental prototypes; never aircraft forces.
## Units: authored cells, seconds, +y down. Explicit sequential 30 Hz clock.
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
const Clouds = preload("res://scripts/atmosphere_lab/cloud_field.gd")
const Plumes = preload("res://scripts/atmosphere_lab/plume_field.gd")
const VelocityGrid = preload("res://scripts/atmosphere_lab/velocity_grid.gd")
const HZ: int = 30
const MAX_EVENTS_PER_TICK: int = 64
const CLOUD_EXTINCTION_PER_CELL: float = 1.0 / 128.0
var wind = Wind.new()
var clouds = Clouds.new()
var plumes = Plumes.new()
var grid = VelocityGrid.new()
var tick: int = 0
var world_focus := Vector2(1024, 512)
var world_size := Vector2(8192, 1024)
var velocity_mode: String = "cached"
var last_error: String = ""
var quarantined: bool = false
var accepted_events: int = 0
var refused_events: int = 0
var focus_changes: int = 0
var last_update_usec: int = 0
var _events_this_tick: int = 0
var _cache_dirty: bool = false
var _configured: bool = false
var _config: Dictionary = {}

func configure(candidate: Dictionary = {}) -> bool:
	var config: Dictionary = {"version": 1, "world_size": Vector2(8192, 1024),
		"focus": Vector2(1024, 512), "velocity_mode": "cached", "cache_pitch": 64.0,
		"wind": {}, "clouds": {}, "plumes": {}}
	for key: Variant in candidate:
		if not config.has(key): return _refuse("unknown world configuration key: " + str(key))
	config.merge(candidate, true)
	if config.version != 1 or not config.world_size is Vector2 or not _position_valid(config.world_size) \
			or config.world_size.x < 64.0 or config.world_size.y < 64.0:
		return _refuse("finite world dimensions in [64, 1000000] required")
	if not config.focus is Vector2 or not _position_valid(config.focus): return _refuse("invalid world focus")
	if not config.velocity_mode in ["cached", "analytic"]: return _refuse("unknown transport velocity mode")
	if not (config.cache_pitch is float or config.cache_pitch is int) \
			or not is_finite(float(config.cache_pitch)) or float(config.cache_pitch) < 8.0:
		return _refuse("finite cache pitch >= 8 required")
	for key: String in ["wind", "clouds", "plumes"]:
		if not config[key] is Dictionary: return _refuse(key + " configuration must be a dictionary")
	# Build replacement owners before publication. A rejected reconfiguration preserves the live world.
	var next_wind = Wind.new()
	var next_clouds = Clouds.new()
	var next_plumes = Plumes.new()
	var next_grid = VelocityGrid.new()
	if not next_wind.configure(config.wind): return _refuse(next_wind.last_error)
	if not next_clouds.configure(config.clouds): return _refuse(next_clouds.last_error)
	if not next_plumes.configure(config.plumes): return _refuse(next_plumes.last_error)
	if not next_clouds.focus(config.focus, 0): return _refuse(next_clouds.last_error)
	next_plumes.focus(config.focus)
	if config.velocity_mode == "cached":
		var c: Dictionary = next_clouds.configuration()
		var extent: Vector2 = Vector2(c.grid_width, c.grid_height) * float(c.cell_size)
		if not next_grid.configure(extent, float(config.cache_pitch), next_wind.velocity):
			return _refuse(next_grid.last_error)
		if not next_grid.rebuild(config.focus, 0): return _refuse(next_grid.last_error)
	wind = next_wind
	clouds = next_clouds
	plumes = next_plumes
	grid = next_grid
	_config = config.duplicate(true)
	world_focus = config.focus
	world_size = config.world_size
	velocity_mode = config.velocity_mode
	tick = 0
	quarantined = false
	accepted_events = 0
	refused_events = 0
	focus_changes = 0
	last_update_usec = 0
	_events_this_tick = 0
	_cache_dirty = false
	_configured = true
	last_error = ""
	return true

func is_configured() -> bool:
	return _configured

func configuration() -> Dictionary:
	return _config.duplicate(true)

func focus(position: Vector2) -> bool:
	if not _configured or quarantined: return _refuse("world is unconfigured or quarantined")
	if not _position_valid(position): return _refuse("invalid focus position")
	if not clouds.focus(position, tick): return _refuse(clouds.last_error)
	plumes.focus(position)
	if velocity_mode == "cached" and grid.needs_focus(position): _cache_dirty = true
	if position != world_focus: focus_changes += 1
	world_focus = position
	last_error = ""
	return true

func advance() -> bool:
	if not _configured or quarantined: return _refuse("world is unconfigured or quarantined")
	var started: int = Time.get_ticks_usec()
	var next_tick: int = tick + 1
	if not wind.advance(next_tick): return _quarantine(wind.last_error)
	if velocity_mode == "cached" and (_cache_dirty or next_tick % 3 == 0):
		if not grid.rebuild(world_focus, next_tick): return _quarantine(grid.last_error)
		_cache_dirty = false
	var transport: Callable = grid.velocity if velocity_mode == "cached" else wind.velocity
	if next_tick % 3 == 0 and not clouds.advance(transport, next_tick): return _quarantine(clouds.last_error)
	if not plumes.advance(transport, next_tick): return _quarantine(plumes.last_error)
	tick = next_tick
	_events_this_tick = 0
	last_update_usec = Time.get_ticks_usec() - started
	last_error = ""
	return true

func emit(source: Dictionary) -> Dictionary:
	var kind: String = str(source.get("kind", ""))
	var target: String = "unknown"
	var reason: String = ""
	var accepted: bool = false
	_events_this_tick += 1
	if not _configured or quarantined:
		reason = "world is unconfigured or quarantined"
	elif _events_this_tick > MAX_EVENTS_PER_TICK:
		reason = "world source attempt budget (64 per semantic tick)"
	elif kind in Wind.KINDS:
		target = "wind"
		accepted = wind.emit(source, tick)
		reason = wind.last_error
		if accepted: _cache_dirty = true
	elif kind in Clouds.SOURCE_KINDS:
		target = "clouds"
		accepted = clouds.emit(source, tick)
		reason = clouds.last_error
	elif kind in Plumes.KINDS:
		target = "plumes"
		accepted = plumes.emit(source, tick)
		reason = plumes.last_error
	else:
		reason = "unknown atmosphere source kind"
	if accepted: accepted_events += 1
	else: refused_events += 1
	return {"version": 1, "accepted": accepted, "kind": kind, "target": target,
		"tick": tick, "reason": reason}

func air_sample(position: Vector2) -> Dictionary:
	# Constant-size field query: never traverses the particulate pool.
	if not _configured or quarantined or not _position_valid(position):
		return {"valid": false, "reason": "unconfigured/quarantined world or invalid position",
			"tick": tick, "wind": Vector2.ZERO, "velocity": Vector2.ZERO, "density": 0.0}
	var result: Dictionary = wind.sample(position, tick)
	var scalar: Dictionary = clouds.sample(position)
	result.tick = tick
	result.wind_temperature_proxy = result.temperature_proxy
	result.wind_humidity_proxy = result.humidity_proxy
	result.humidity_content = scalar.humidity
	result.humidity_proxy = clampf(float(scalar.humidity), 0.0, 1.0)
	result.temperature = scalar.temperature
	result.temperature_proxy = clampf((float(scalar.temperature) + 20.0) / 60.0, 0.0, 1.0)
	result.cloud_density = scalar.cloud_density
	result.precipitation = scalar.precipitation
	result.extinction = float(scalar.extinction) * CLOUD_EXTINCTION_PER_CELL
	result.active_cloud_window = scalar.active
	return result

func sample(position: Vector2) -> Dictionary:
	var result: Dictionary = air_sample(position)
	if not result.valid: return result
	var particulate: Dictionary = plumes.sample(position)
	result.particulates = particulate
	result.extinction += float(particulate.extinction)
	return result

func transmittance(from: Vector2, to: Vector2) -> float:
	if not _configured or quarantined or not _position_valid(from) or not _position_valid(to): return 0.0
	var optical_depth: float = 0.0
	for i: int in range(32):
		var point: Vector2 = from.lerp(to, (float(i) + 0.5) / 32.0)
		optical_depth += float(clouds.sample(point).extinction) * CLOUD_EXTINCTION_PER_CELL
	optical_depth *= from.distance_to(to) / 32.0
	return clampf(plumes.transmittance(from, to) * exp(-minf(optical_depth, 80.0)), 0.0, 1.0)

func diagnostics() -> Dictionary:
	return {"configured": _configured, "tick": tick, "seconds": float(tick) / HZ,
		"focus": world_focus, "world_size": world_size, "velocity_mode": velocity_mode,
		"quarantined": quarantined, "accepted_events": accepted_events,
		"refused_events": refused_events, "focus_changes": focus_changes,
		"last_update_usec": last_update_usec, "wind": wind.diagnostics(),
		"clouds": clouds.diagnostics(), "plumes": plumes.diagnostics(), "cache": grid.diagnostics()}

func _position_valid(position: Vector2) -> bool:
	return position.is_finite() and absf(position.x) <= 1000000.0 and absf(position.y) <= 1000000.0

func _refuse(reason: String) -> bool:
	last_error = reason
	return false

func _quarantine(reason: String) -> bool:
	quarantined = true
	last_error = reason
	return false
