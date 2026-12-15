extends RefCounted

## Ordinary-host weather owner. No timer, physics callback or aircraft lifetime
## advances this object. Every aircraft samples the same accepted weather time.
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
const Clouds = preload("res://scripts/atmosphere_lab/cloud_field.gd")
const Plumes = preload("res://scripts/atmosphere_lab/plume_field.gd")
const Grid = preload("res://scripts/atmosphere_lab/velocity_grid.gd")
const Bridge = preload("res://scripts/atmosphere_lab/source_bridge.gd")
const StateValues = preload("res://scripts/atmosphere_lab/state_values.gd")
const VERSION: int = 2
const HZ: int = 30
const MAX_SECONDS: float = 71582780.0
const MAX_SOURCES_PER_TICK: int = 64
const TRANSIENT_POLICY: String = "retain_active_region"
const RESTART_POLICY: String = "restart_local_procedural_state"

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
	var prepared: Dictionary = candidate.duplicate(true)
	if not restored.is_empty():
		var problem: String = validate_snapshot(restored)
		if not problem.is_empty(): return _refuse(problem)
		# Early shared-weather v1/v2 snapshots predate opt-in transport. Their
		# absent dictionary meant enabled, so preserve that historical meaning.
		# Fresh configurations without the dictionary now keep analytical flight.
		if not restored.configuration.has("transport") and not prepared.has("transport"):
			prepared["transport"] = Air.TRANSPORT_DEFAULTS.duplicate(true)
	var next_air = Air.new()
	if not next_air.configure(prepared): return _refuse(next_air.last_error)
	var accepted: Dictionary = next_air.configuration()
	# Every new shared snapshot records the effective decision explicitly,
	# distinguishing a new analytical-only state from historical implicit-on.
	accepted["transport"] = Air.transport_config(accepted)
	var options: Dictionary = Air.transport_config(accepted)
	var next_seconds: float = 0.0
	if not restored.is_empty():
		if not StateValues.equivalent(_saved_configuration(restored.configuration),accepted) or Vector2(float(restored.world_size[0]), float(restored.world_size[1])) != extent:
			return _refuse("weather restore configuration or extent does not match prepared world")
		next_seconds = _snapshot_seconds(restored)
		focus = Vector2(float(restored.focus[0]), float(restored.focus[1]))
	var next_tick: int = floori(next_seconds * HZ + 0.0000001)
	var next_clouds = Clouds.new()
	var next_plumes = Plumes.new()
	var next_wind = Wind.new()
	var next_grid = Grid.new()
	if not next_clouds.configure(_cloud_configuration(accepted,extent)): return _refuse(next_clouds.last_error)
	if not next_plumes.configure(_plume_configuration(accepted)): return _refuse(next_plumes.last_error)
	# Only finite admitted disturbances live here. Authored flow remains in Air.
	if not next_wind.configure(_source_configuration(accepted)): return _refuse(next_wind.last_error)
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
	if restored.get("version",1) == 2:
		var region: Dictionary = restored.regional_state
		if not next_clouds.restore_state(region.clouds): return _refuse(next_clouds.last_error)
		if not next_plumes.restore_state(region.plumes): return _refuse(next_plumes.last_error)
		if not next_wind.restore_state(region.source_wind): return _refuse(next_wind.last_error)
		if not next_grid.restore_state(region.cache): return _refuse(next_grid.last_error)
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
	_source_attempts = int(restored.get("regional_state",{}).get("source_attempts",0))
	_accepted_sources = 0
	_refused_sources = 0
	_cache_dirty = bool(restored.get("regional_state",{}).get("cache_dirty",false))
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
	# Ambient world velocity alias for shared HUD/query consumers. The force
	# owner computes aircraft-relative airflow; this is never body velocity.
	result.velocity = result.wind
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
	_source_attempts = mini(_source_attempts+1,MAX_SOURCES_PER_TICK+1)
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
		"transient_policy": TRANSIENT_POLICY,
		"regional_state": {"clouds":clouds.snapshot_state(),"plumes":plumes.snapshot_state(),
			"source_wind":source_wind.snapshot_state(),"cache":grid.snapshot_state(),
			"cache_dirty":_cache_dirty,"source_attempts":_source_attempts,
			"seconds_ieee754":_encode_seconds(seconds)}}


func restore(state: Dictionary) -> bool:
	var problem: String = validate_snapshot(state)
	if not problem.is_empty(): return _refuse(problem)
	return configure(state.configuration, Vector2(float(state.world_size[0]), float(state.world_size[1])),
		Vector2(float(state.focus[0]), float(state.focus[1])), state)


func reconfigure(candidate: Dictionary) -> bool:
	if not configured or quarantined: return _refuse("weather reconfiguration requires an accepted live owner")
	var next_air = Air.new()
	if not next_air.configure(candidate): return _refuse(next_air.last_error)
	var accepted: Dictionary = next_air.configuration()
	accepted["transport"] = Air.transport_config(accepted)
	var state: Dictionary = {"version":1,"configuration":accepted,"seconds":seconds,
		"world_size":[float(world_size.x),float(world_size.y)],
		"focus":[float(focus_position.x),float(focus_position.y)],"transient_policy":RESTART_POLICY}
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
	if not Air._number(state.get("version")) or float(state.version) not in [1.0,2.0]: return "weather snapshot version"
	var keys: Array[String] = ["version", "configuration", "seconds", "world_size", "focus", "transient_policy"]
	if int(state.version) == 2: keys.append("regional_state")
	if state.size() != keys.size(): return "weather snapshot fields"
	for key: String in keys:
		if not state.has(key): return "weather snapshot missing " + key
	if not state.configuration is Dictionary: return "weather snapshot configuration"
	var normalized: Dictionary = Air.default_config()
	normalized.merge(state.configuration, true)
	var configuration_error: String = Air.validate(normalized)
	if not configuration_error.is_empty(): return configuration_error
	if not StateValues.equivalent(state.configuration,normalized): return "weather snapshot configuration is incomplete"
	if not Air._number(state.seconds) or float(state.seconds) < 0.0 or float(state.seconds) > MAX_SECONDS: return "weather snapshot time"
	if not Air._pair(state.world_size, 1000000.0) or float(state.world_size[0]) < 64.0 or float(state.world_size[1]) < 64.0: return "weather snapshot dimensions"
	if not Air._pair(state.focus, 1000000.0): return "weather snapshot focus"
	if int(state.version) == 1:
		return "" if state.transient_policy == RESTART_POLICY else "weather restart policy is unsupported"
	if state.transient_policy != TRANSIENT_POLICY: return "weather transient policy is unsupported"
	return _validate_region(state)


static func _validate_region(state: Dictionary) -> String:
	var region: Variant = state.regional_state
	if not region is Dictionary: return "weather regional state fields"
	if region.size() != 6 + int(region.has("seconds_ieee754")): return "weather regional state fields"
	for key: String in ["clouds","plumes","source_wind","cache","cache_dirty","source_attempts"]:
		if not region.has(key): return "weather regional state missing " + key
	if region.has("seconds_ieee754"):
		var encoded: Variant = region.seconds_ieee754
		if not encoded is String or encoded.length()!=16: return "weather exact clock encoding"
		for character: String in encoded:
			if not character in "0123456789abcdef": return "weather exact clock encoding"
		var exact: float = encoded.hex_decode().decode_double(0)
		if not is_finite(exact) or exact<0.0 or exact>MAX_SECONDS: return "weather exact clock range"
		# Godot 4.7 parses some full-precision decimal strings one float64 ULP
		# away. Accept exactly the scalar or that deterministic representation;
		# no epsilon admits a different clock, and restoration uses the bytes.
		var round_trip: Variant = JSON.parse_string(JSON.stringify(exact,"",true,true))
		if float(state.seconds)!=exact and float(state.seconds)!=float(round_trip):
			return "weather numeric/exact clock mismatch"
	if not region.cache_dirty is bool or not Air._number(region.source_attempts) \
		or float(region.source_attempts) != floorf(float(region.source_attempts)) \
		or float(region.source_attempts) < 0.0 or float(region.source_attempts) > MAX_SOURCES_PER_TICK+1:
		return "weather regional admission/cache flags"
	var extent := Vector2(float(state.world_size[0]),float(state.world_size[1]))
	var problem: String = Clouds.validate_state(region.clouds,_cloud_configuration(state.configuration,extent))
	if not problem.is_empty(): return problem
	problem = Plumes.validate_state(region.plumes,_plume_configuration(state.configuration))
	if not problem.is_empty(): return problem
	problem = Wind.validate_state(region.source_wind,_source_configuration(state.configuration))
	if not problem.is_empty(): return problem
	problem = Grid.validate_state(region.cache,64.0,19,11)
	if not problem.is_empty(): return problem
	var at_tick: int = floori(_snapshot_seconds(state)*HZ+0.0000001)
	if int(region.source_wind.tick) != at_tick: return "weather source clock mismatch"
	if int(region.cache.tick) > at_tick: return "weather cache clock is in the future"
	if Air.transport_config(_saved_configuration(state.configuration)).enabled:
		if int(region.clouds.tick) != at_tick-at_tick%Clouds.TICK_STRIDE or int(region.plumes.tick) != at_tick:
			return "weather transport clock mismatch"
		if not StateValues.equivalent(region.clouds.focus,state.focus) or not StateValues.equivalent(region.plumes.focus,state.focus): return "weather regional focus mismatch"
	return ""


static func _encode_seconds(value: float) -> String:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_double(0,value)
	return bytes.hex_encode()


static func _snapshot_seconds(state: Dictionary) -> float:
	var encoded: String = state.get("regional_state",{}).get("seconds_ieee754","")
	return encoded.hex_decode().decode_double(0) if not encoded.is_empty() else float(state.seconds)


static func _saved_configuration(value: Dictionary) -> Dictionary:
	var accepted: Dictionary = Air.canonical_configuration(value)
	if not accepted.has("transport"):
		accepted["transport"] = Air.TRANSPORT_DEFAULTS.duplicate(true)
	else:
		accepted["transport"] = Air.transport_config(accepted)
	return accepted


static func _cloud_configuration(value: Dictionary, extent: Vector2) -> Dictionary:
	var options: Dictionary = Air.transport_config(value)
	var result: Dictionary = Clouds.default_config()
	result.merge({"seed":absi(int(value.seed))%2147483646,"grid_width":32,"grid_height":16,
		"cell_size":32.0,"reference_y":extent.y,"ambient_humidity":float(options.humidity),
		"background_cloud":float(options.cloud_cover),"cloud_layer_y":extent.y*float(options.cloud_layer_fraction),
		"cloud_layer_depth":maxf(32.0,extent.y*float(options.cloud_depth_fraction)),
		"background_drift_x":float(value.wind[0]),"background_drift_y":float(value.wind[1])},true)
	return result


static func _plume_configuration(value: Dictionary) -> Dictionary:
	var result: Dictionary = Plumes.default_config()
	result.merge({"seed":absi(int(value.seed))%2147483646,"capacity":int(Air.transport_config(value).particle_capacity),
		"max_sources":32,"active_extent":Vector2(2048,1536)},true)
	return result


static func _source_configuration(value: Dictionary) -> Dictionary:
	var result: Dictionary = Wind.default_config()
	result.merge({"seed":absi(int(value.seed))%2147483646,"prevailing":[0.0,0.0],"shear":[0.0,0.0],
		"turbulence":0.0,"primitives":[]},true)
	return result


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
