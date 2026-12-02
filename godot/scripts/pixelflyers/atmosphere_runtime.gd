extends RefCounted

## Ordinary-host weather owner. No timer, physics callback or aircraft lifetime
## advances this object. Every aircraft samples the same accepted weather time.
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
const Clouds = preload("res://scripts/atmosphere_lab/cloud_field.gd")
const Plumes = preload("res://scripts/atmosphere_lab/plume_field.gd")
const Grid = preload("res://scripts/atmosphere_lab/velocity_grid.gd")
const Bridge = preload("res://scripts/atmosphere_lab/source_bridge.gd")
const VERSION: int = 1
const HZ: int = 30
const MAX_SECONDS: float = 71582780.0
const MAX_SOURCES_PER_TICK: int = 64
const TRANSIENT_POLICY: String = "restart_local_procedural_state"

var air = Air.new()
var clouds = Clouds.new()
var plumes = Plumes.new()
var grid = Grid.new()
var source_wind = Wind.new()
var seconds: float = 0.0
var tick: int = 0
var focus_position := Vector2.ZERO
var world_size := Vector2(8192, 1024)
var configured: bool = false
var quarantined: bool = false
var transport_enabled: bool = true
var last_error: String = ""
var last_update_usec: int = 0
var last_source_receipt: Dictionary = {}
var _configuration: Dictionary = {}
var _source_attempts: int = 0
var _accepted_sources: int = 0
var _refused_sources: int = 0
var _host_steps: int = 0
var _cache_dirty: bool = false


func configure(candidate: Dictionary, extent: Vector2 = Vector2(8192, 1024),
		focus: Vector2 = Vector2.ZERO, restored: Dictionary = {}) -> bool:
	if not _position(extent) or extent.x < 64.0 or extent.y < 64.0 or not _position(focus):
		return _refuse("weather requires bounded world extent and finite focus")
	var next_air = Air.new()
	if not next_air.configure(candidate): return _refuse(next_air.last_error)
	var accepted: Dictionary = next_air.configuration()
	var options: Dictionary = Air.transport_config(accepted)
	var next_seconds: float = 0.0
	if not restored.is_empty():
		var problem: String = validate_snapshot(restored)
		if not problem.is_empty(): return _refuse(problem)
		if restored.configuration != accepted or Vector2(float(restored.world_size[0]), float(restored.world_size[1])) != extent:
			return _refuse("weather restore configuration or extent does not match prepared world")
		next_seconds = float(restored.seconds)
		focus = Vector2(float(restored.focus[0]), float(restored.focus[1]))
	var next_tick: int = floori(next_seconds * HZ + 0.0000001)
	var next_clouds = Clouds.new()
	var next_plumes = Plumes.new()
	var next_wind = Wind.new()
	var next_grid = Grid.new()
	var seed: int = absi(int(accepted.seed)) % 2147483646
	var wind: Vector2 = Vector2(float(accepted.wind[0]), float(accepted.wind[1]))
	if not next_clouds.configure({"seed": seed, "grid_width": 32, "grid_height": 16,
		"cell_size": 32.0, "reference_y": extent.y,
		"ambient_humidity": float(options.humidity), "background_cloud": float(options.cloud_cover),
		"cloud_layer_y": extent.y * float(options.cloud_layer_fraction),
		"cloud_layer_depth": maxf(32.0, extent.y * float(options.cloud_depth_fraction)),
		"background_drift_x": wind.x, "background_drift_y": wind.y}): return _refuse(next_clouds.last_error)
	if not next_plumes.configure({"seed": seed, "capacity": int(options.particle_capacity),
		"max_sources": 32, "active_extent": Vector2(2048, 1536)}): return _refuse(next_plumes.last_error)
	# Only finite admitted disturbances live here. Authored flow remains in Air.
	if not next_wind.configure({"seed": seed, "prevailing": [0.0, 0.0], "shear": [0.0, 0.0],
		"turbulence": 0.0, "primitives": []}): return _refuse(next_wind.last_error)
	if not next_wind.advance(next_tick): return _refuse(next_wind.last_error)
	if not next_clouds.restart_at(focus, next_tick): return _refuse(next_clouds.last_error)
	if not next_plumes.restart_at(focus, next_tick): return _refuse(next_plumes.last_error)
	# Capture replacement fields, preserving accepted state on preparation failure.
	var velocity: Callable = func(point: Vector2, at_tick: int) -> Vector2:
		var base: Vector2 = next_air.velocity(point, float(at_tick) / HZ)
		if next_wind.dynamic_source_count() > 0: base += next_wind.velocity(point, at_tick)
		return base.limit_length(Air.MAX_WIND)
	if not next_grid.configure(Vector2(1024, 512), 64.0, velocity): return _refuse(next_grid.last_error)
	if not next_grid.rebuild(focus, next_tick): return _refuse(next_grid.last_error)
	air = next_air
	clouds = next_clouds
	plumes = next_plumes
	source_wind = next_wind
	grid = next_grid
	_configuration = accepted
	seconds = next_seconds
	tick = next_tick
	focus_position = focus
	world_size = extent
	transport_enabled = bool(options.enabled)
	configured = true
	quarantined = false
	_host_steps = 0
	_source_attempts = 0
	_accepted_sources = 0
	_refused_sources = 0
	_cache_dirty = false
	last_update_usec = 0
	last_source_receipt = {}
	last_error = ""
	return true


func advance(delta: float, focus: Vector2, events: Array = []) -> Dictionary:
	if not configured or quarantined: return _failed_step("weather is unconfigured or quarantined")
	if not is_finite(delta) or delta < 0.0 or delta > 0.05 or not _position(focus):
		return _failed_step("weather advance requires bounded semantic delta (0..0.05) and finite focus")
	if seconds + delta > MAX_SECONDS: return _failed_step("weather semantic lifetime exhausted")
	var batch: Dictionary = Bridge.translate_batch(events)
	if not batch.valid: return _failed_step(str(batch.reason))
	# Pause is a strict no-op, including focus retirement and source admission.
	if delta == 0.0:
		return {"accepted": true, "advanced": false, "seconds": seconds, "tick": tick,
			"transport_steps": 0, "source_count": 0, "reason": ""}
	var started: int = Time.get_ticks_usec()
	if transport_enabled:
		if not clouds.focus(focus, tick): return _quarantine(clouds.last_error)
		plumes.focus(focus)
		if not plumes.last_error.is_empty(): return _quarantine(plumes.last_error)
		_cache_dirty = _cache_dirty or grid.needs_focus(focus)
	focus_position = focus
	if not events.is_empty(): last_source_receipt = Bridge.submit_batch(self, events)
	var next_seconds: float = seconds + delta
	var next_tick: int = floori(next_seconds * HZ + 0.0000001)
	var transport_steps: int = 0
	while tick < next_tick:
		var following: int = tick + 1
		if not source_wind.advance(following): return _quarantine(source_wind.last_error)
		if transport_enabled:
			if _cache_dirty or following % Clouds.TICK_STRIDE == 0:
				if not grid.rebuild(focus_position, following): return _quarantine(grid.last_error)
				_cache_dirty = false
			if following % Clouds.TICK_STRIDE == 0:
				if not clouds.advance(grid.velocity, following): return _quarantine(clouds.last_error)
			if not plumes.advance(grid.velocity, following): return _quarantine(plumes.last_error)
			transport_steps += 1
		tick = following
		_source_attempts = 0
	seconds = next_seconds
	_host_steps += 1
	last_update_usec = Time.get_ticks_usec() - started
	last_error = ""
	return {"accepted": true, "advanced": true, "seconds": seconds, "tick": tick,
		"transport_steps": transport_steps, "source_receipt": last_source_receipt.duplicate(true),
		"update_usec": last_update_usec, "reason": ""}


func sample(position: Vector2) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	if not configured or quarantined or not _position(position):
		return {"valid": false, "reason": "unconfigured/quarantined weather or invalid query",
			"wind": Vector2.ZERO, "density": 0.0, "weather_seconds": seconds, "weather_tick": tick}
	var result: Dictionary = air.sample(position, seconds)
	if not bool(result.get("valid", false)): return result
	var source_count: int = source_wind.dynamic_source_count()
	if source_count > 0:
		var at_tick: int = floori(seconds * HZ)
		var fraction: float = seconds * HZ - at_tick
		var disturbance: Vector2 = source_wind.velocity(position, at_tick)
		if fraction > 0.0: disturbance = disturbance.lerp(source_wind.velocity(position, at_tick + 1), fraction)
		result.wind = (Vector2(result.wind) + disturbance).limit_length(Air.MAX_WIND)
		result.source_wind = disturbance
	result.vertical_flow = -Vector2(result.wind).y
	result.weather_seconds = seconds
	result.weather_tick = tick
	result.shared_weather = true
	result.active_source_count = source_count
	if transport_enabled:
		var scalar: Dictionary = clouds.sample(position)
		result.humidity_content = scalar.humidity
		result.cloud_density = scalar.cloud_density
		result.precipitation = scalar.precipitation
		result.temperature_proxy_degrees = scalar.temperature
		result.extinction = float(scalar.extinction) / 128.0
		result.active_cloud_window = scalar.active
	result.sample_usec = Time.get_ticks_usec() - started
	return result


func emit(source: Dictionary) -> Dictionary:
	var kind: String = str(source.get("kind", ""))
	var target: String = "unknown"
	var reason: String = ""
	var accepted: bool = false
	_source_attempts += 1
	if not configured or quarantined: reason = "weather is unconfigured or quarantined"
	elif _source_attempts > MAX_SOURCES_PER_TICK: reason = "weather source budget (64 per 30 Hz semantic tick)"
	elif kind in Wind.KINDS:
		target = "wind"
		accepted = source_wind.emit(source, tick)
		reason = source_wind.last_error
		if accepted: _cache_dirty = true
	elif kind in Clouds.SOURCE_KINDS:
		target = "clouds"
		if transport_enabled:
			accepted = clouds.emit(source, tick)
			reason = clouds.last_error
		else: reason = "environmental transport disabled"
	elif kind in Plumes.KINDS:
		target = "plumes"
		if transport_enabled:
			accepted = plumes.emit(source, tick)
			reason = plumes.last_error
		else: reason = "environmental transport disabled"
	else: reason = "unknown weather source kind"
	if accepted: _accepted_sources += 1
	else: _refused_sources += 1
	return {"version": VERSION, "accepted": accepted, "target": target, "kind": kind,
		"tick": tick, "seconds": seconds, "reason": reason, "native_material_writes": 0}


func submit_event(event: Dictionary) -> Dictionary:
	last_source_receipt = Bridge.submit(self, event)
	return last_source_receipt.duplicate(true)


func configuration() -> Dictionary:
	return _configuration.duplicate(true)


func snapshot() -> Dictionary:
	return {"version": VERSION, "configuration": configuration(), "seconds": seconds,
		"world_size": [float(world_size.x), float(world_size.y)],
		"focus": [float(focus_position.x), float(focus_position.y)],
		"transient_policy": TRANSIENT_POLICY}


func restore(state: Dictionary) -> bool:
	var problem: String = validate_snapshot(state)
	if not problem.is_empty(): return _refuse(problem)
	return configure(state.configuration, Vector2(float(state.world_size[0]), float(state.world_size[1])),
		Vector2(float(state.focus[0]), float(state.focus[1])), state)


func reconfigure(candidate: Dictionary) -> bool:
	if not configured or quarantined: return _refuse("weather reconfiguration requires an accepted live owner")
	var next_air = Air.new()
	if not next_air.configure(candidate): return _refuse(next_air.last_error)
	var state: Dictionary = snapshot()
	state.configuration = next_air.configuration()
	return configure(state.configuration, world_size, focus_position, state)


func diagnostics() -> Dictionary:
	return {"configured": configured, "quarantined": quarantined, "reason": last_error,
		"seconds": seconds, "tick": tick, "host_steps": _host_steps,
		"world_size": world_size, "focus": focus_position, "transport_enabled": transport_enabled,
		"accepted_sources": _accepted_sources, "refused_sources": _refused_sources,
		"last_update_usec": last_update_usec, "clouds": clouds.diagnostics(), "plumes": plumes.diagnostics(),
		"cache": grid.diagnostics(), "source_wind": source_wind.diagnostics(),
		"native_material_writes": 0, "transient_policy": TRANSIENT_POLICY,
		"clock": "ordinary host completed semantic step; aircraft creation does not advance or reset weather"}


func presentation_snapshot() -> Dictionary:
	return {"seconds": seconds, "tick": tick, "enabled": configured and not quarantined and transport_enabled,
		"focus": focus_position, "world_size": world_size,
		"particles": plumes.snapshot_particles() if transport_enabled else [],
		"cells": clouds.snapshot_cells() if transport_enabled else [], "options": Air.transport_config(_configuration)}


static func validate_snapshot(state: Variant) -> String:
	if not state is Dictionary: return "weather snapshot must be a dictionary"
	var keys: Array[String] = ["version", "configuration", "seconds", "world_size", "focus", "transient_policy"]
	if state.size() != keys.size(): return "weather snapshot fields"
	for key: String in keys:
		if not state.has(key): return "weather snapshot missing " + key
	if not Air._number(state.version) or float(state.version) != VERSION: return "weather snapshot version"
	if not state.configuration is Dictionary: return "weather snapshot configuration"
	var normalized: Dictionary = Air.default_config()
	normalized.merge(state.configuration, true)
	var configuration_error: String = Air.validate(normalized)
	if not configuration_error.is_empty(): return configuration_error
	if not Air._number(state.seconds) or float(state.seconds) < 0.0 or float(state.seconds) > MAX_SECONDS: return "weather snapshot time"
	if not Air._pair(state.world_size, 1000000.0) or float(state.world_size[0]) < 64.0 or float(state.world_size[1]) < 64.0: return "weather snapshot dimensions"
	if not Air._pair(state.focus, 1000000.0): return "weather snapshot focus"
	if state.transient_policy != TRANSIENT_POLICY: return "weather transient policy is unsupported"
	return ""


static func _position(value: Vector2) -> bool:
	return value.is_finite() and absf(value.x) <= 1000000.0 and absf(value.y) <= 1000000.0


func _refuse(reason: String) -> bool:
	last_error = reason
	return false


func _failed_step(reason: String) -> Dictionary:
	last_error = reason
	return {"accepted": false, "advanced": false, "reason": reason, "seconds": seconds, "tick": tick}


func _quarantine(reason: String) -> Dictionary:
	quarantined = true
	# Earlier components may have advanced: no completed tick or rollback claim.
	return _failed_step(reason)
