extends RefCounted
const StateValues = preload("res://scripts/atmosphere_lab/state_values.gd")

## Bounded scalar transport through a supplied wind field, not a pressure solver.
## Authored cells, +y down; 30 Hz integer semantic ticks, updated each third tick.
const VERSION: int = 1
const TICK_STRIDE: int = 3
const STEP_SECONDS: float = 0.1
const MAX_CELLS: int = 2048
const MAX_COORDINATE: float = 1000000.0
const MAX_DENSITY: float = 4.0
const MAX_WIND: float = 2048.0
const FOCUS_HALO_CELLS: float = 2.0
const EDGE_BLEND_CELLS: float = 2.0
const SOURCE_KINDS: Array[String] = ["humidity", "vapour", "cloud", "mist", "spray", "rain"]

var last_error: String = ""
var _config: Dictionary = {}
var _width: int = 32
var _height: int = 20
var _pitch: float = 32.0
var _origin := Vector2i.ZERO
var _focus_position := Vector2.ZERO
var _focused: bool = false
var _tick: int = 0
var _humidity := PackedFloat32Array()
var _cloud := PackedFloat32Array()
var _rain := PackedFloat32Array()
var _heat := PackedFloat32Array()
var _next_humidity := PackedFloat32Array()
var _next_cloud := PackedFloat32Array()
var _next_rain := PackedFloat32Array()
var _next_heat := PackedFloat32Array()
var _has_rain: bool = false
var _steps: int = 0
var _activated_cells: int = 0
var _evicted_cells: int = 0
var _accepted_sources: int = 0
var _outside_sources: int = 0
var _clipped_values: int = 0
var _condensed: float = 0.0
var _evaporated: float = 0.0
var _rained: float = 0.0
var _discarded_cloud: float = 0.0
var _background_phase: float = 0.0
var _background_tick: int = -1
var _background_shift_x: float = 0.0
var _background_shift_y: float = 0.0


func _init() -> void:
	configure({})


static func default_config() -> Dictionary:
	return {"version": VERSION, "seed": 1, "grid_width": 32, "grid_height": 20,
		"cell_size": 32.0, "ambient_humidity": 0.25, "ambient_temperature": 20.0,
		"reference_y": 1024.0, "lapse_per_cell": 0.024, "background_cloud": 0.0,
		"cloud_layer_y": 320.0, "cloud_layer_depth": 240.0,
		"background_drift_x": 20.0, "background_drift_y": 0.0,
		"condensation_rate": 1.4, "evaporation_rate": 0.8,
		"humidity_relaxation": 0.04, "cloud_decay": 0.015, "heat_decay": 0.08,
		"rain_threshold": 0.8, "rain_rate": 0.35, "rain_fall_speed": 70.0,
		"rain_decay": 0.08, "diffusion": 0.4, "latent_heat": 2.0}


func configuration() -> Dictionary:
	return _config.duplicate(true)


func configure(candidate: Dictionary) -> bool:
	var config: Dictionary = default_config()
	for key: Variant in candidate:
		if (not key is String and not key is StringName) or not config.has(key):
			return _refuse("unknown cloud configuration key: " + str(key))
	config.merge(candidate, true)
	var ranges: Dictionary = {"version": [1.0, 1.0], "seed": [0.0, 2147483647.0],
		"grid_width": [8.0, 64.0], "grid_height": [8.0, 32.0], "cell_size": [8.0, 128.0],
		"ambient_humidity": [0.0, 4.0], "ambient_temperature": [-80.0, 80.0],
		"reference_y": [-MAX_COORDINATE, MAX_COORDINATE], "lapse_per_cell": [0.0, 0.1],
		"background_cloud": [0.0, 3.0], "cloud_layer_y": [-MAX_COORDINATE, MAX_COORDINATE],
		"cloud_layer_depth": [16.0, 10000.0], "background_drift_x": [-MAX_WIND, MAX_WIND],
		"background_drift_y": [-MAX_WIND, MAX_WIND], "condensation_rate": [0.0, 10.0],
		"evaporation_rate": [0.0, 10.0], "humidity_relaxation": [0.0, 4.0],
		"cloud_decay": [0.0, 4.0], "heat_decay": [0.0, 4.0], "rain_threshold": [0.0, 4.0],
		"rain_rate": [0.0, 4.0], "rain_fall_speed": [0.0, 500.0], "rain_decay": [0.0, 4.0],
		"diffusion": [0.0, 2.5], "latent_heat": [0.0, 20.0]}
	for key: String in ranges:
		if not _number(config[key]) or float(config[key]) < float(ranges[key][0]) \
				or float(config[key]) > float(ranges[key][1]):
			return _refuse("cloud configuration range: " + key)
	for key: String in ["version", "seed", "grid_width", "grid_height"]:
		if float(config[key]) != floorf(float(config[key])):
			return _refuse("cloud configuration integer required: " + key)
	if int(config.grid_width) * int(config.grid_height) > MAX_CELLS:
		return _refuse("cloud scalar capacity exceeded")
	_config = config.duplicate(true)
	_background_phase = fposmod(float(_config.seed) * 0.61803398875, 1.0) * TAU
	_background_tick = -1
	_width = int(config.grid_width)
	_height = int(config.grid_height)
	_pitch = float(config.cell_size)
	var count: int = _width * _height
	_humidity.resize(count)
	_cloud.resize(count)
	_rain.resize(count)
	_heat.resize(count)
	_next_humidity.resize(count)
	_next_cloud.resize(count)
	_next_rain.resize(count)
	_next_heat.resize(count)
	_humidity.fill(0.0)
	_cloud.fill(0.0)
	_rain.fill(0.0)
	_heat.fill(0.0)
	_focused = false
	_origin = Vector2i.ZERO
	_focus_position = Vector2.ZERO
	_has_rain = false
	_tick = 0
	_steps = 0
	_activated_cells = 0
	_evicted_cells = 0
	_accepted_sources = 0
	_outside_sources = 0
	_clipped_values = 0
	_condensed = 0.0
	_evaporated = 0.0
	_rained = 0.0
	_discarded_cloud = 0.0
	last_error = ""
	return true


func restart_at(position: Vector2, tick: int) -> bool:
	# Explicitly discard local transient scalars and regenerate procedural weather
	# at an owner's retained semantic epoch. This is not cloud-state continuation.
	if not _position(position) or tick < 0 or tick > 2147483646:
		return _refuse("cloud restart requires finite focus and bounded semantic epoch")
	var accepted: Dictionary = _config.duplicate(true)
	if not configure(accepted): return false
	_tick = tick - tick % TICK_STRIDE
	return focus(position, tick)


func focus(position: Vector2, tick: int) -> bool:
	if not _position(position) or tick < _tick or tick > _tick + TICK_STRIDE:
		return _refuse("cloud focus needs a finite position and current semantic tick")
	var origin := Vector2i(floori(position.x / _pitch) - _width / 2,
		floori(position.y / _pitch) - _height / 2)
	if _focused and origin == _origin:
		_focus_position = position
		last_error = ""
		return true
	var old_origin: Vector2i = _origin
	var retained_rain: bool = false
	for y: int in _height:
		for x: int in _width:
			var index: int = y * _width + x
			var global_cell: Vector2i = origin + Vector2i(x, y)
			var old_cell: Vector2i = global_cell - old_origin
			var value: Vector4
			if _focused and old_cell.x >= 0 and old_cell.y >= 0 \
					and old_cell.x < _width and old_cell.y < _height:
				var old_index: int = old_cell.y * _width + old_cell.x
				value = Vector4(_humidity[old_index], _cloud[old_index], _rain[old_index], _heat[old_index])
			else:
				value = _background(_cell_center(global_cell), _tick)
				_activated_cells += 1
			_write_next(index, value)
			retained_rain = retained_rain or value.z > 0.0
	if _focused:
		for y: int in _height:
			for x: int in _width:
				var new_cell: Vector2i = old_origin + Vector2i(x, y) - origin
				if new_cell.x < 0 or new_cell.y < 0 or new_cell.x >= _width or new_cell.y >= _height:
					_evicted_cells += 1
					_discarded_cloud += _cloud[y * _width + x]
	_swap_buffers()
	_origin = origin
	_focus_position = position
	_focused = true
	_has_rain = retained_rain
	last_error = ""
	return true


func emit(source: Dictionary, tick: int) -> bool:
	if not _focused or tick < _tick or tick >= _tick + TICK_STRIDE:
		return _refuse("cloud emission requires an active window and current semantic tick")
	for key: Variant in source:
		if key not in ["kind", "position", "radius", "amount", "heat"]:
			return _refuse("unknown cloud source key: " + str(key))
	if not source.get("kind") is String or source.kind not in SOURCE_KINDS \
			or not source.get("position") is Vector2 or not _position(source.position):
		return _refuse("cloud source kind or position")
	if not _number(source.get("radius")) or float(source.radius) <= 0.0 or float(source.radius) > 256.0 \
			or not _number(source.get("amount")) or float(source.amount) < 0.0 or float(source.amount) > 4.0 \
			or not _number(source.get("heat", 0.0)) or absf(float(source.get("heat", 0.0))) > 80.0:
		return _refuse("cloud source radius, amount or heat range")
	var position: Vector2 = source.position
	# A one-cell minimum footprint prevents near-total emission loss when a
	# narrow moving source crosses the corner between four scalar samples.
	var radius: float = maxf(float(source.radius), _pitch)
	var minimum := Vector2i(floori((position.x - radius) / _pitch), floori((position.y - radius) / _pitch)) - _origin
	var maximum := Vector2i(floori((position.x + radius) / _pitch), floori((position.y + radius) / _pitch)) - _origin
	if maximum.x < 0 or maximum.y < 0 or minimum.x >= _width or minimum.y >= _height:
		_outside_sources += 1
		return _refuse("cloud source outside active window; no distant state retained")
	var touched: int = 0
	for y: int in range(maxi(0, minimum.y), mini(_height - 1, maximum.y) + 1):
		for x: int in range(maxi(0, minimum.x), mini(_width - 1, maximum.x) + 1):
			var distance_squared: float = _cell_center(_origin + Vector2i(x, y)).distance_squared_to(position) / (radius * radius)
			if distance_squared >= 1.0:
				continue
			var weight: float = (1.0 - distance_squared) * (1.0 - distance_squared)
			var amount: float = float(source.amount) * weight
			var index: int = y * _width + x
			match String(source.kind):
				"humidity", "vapour":
					_humidity[index] = _bounded(_humidity[index] + amount, 0.0, MAX_DENSITY)
				"cloud", "mist":
					_cloud[index] = _bounded(_cloud[index] + amount, 0.0, MAX_DENSITY)
				"rain":
					_rain[index] = _bounded(_rain[index] + amount, 0.0, MAX_DENSITY)
					_has_rain = _has_rain or amount > 0.0
				"spray":
					_cloud[index] = _bounded(_cloud[index] + amount * 0.6, 0.0, MAX_DENSITY)
					_rain[index] = _bounded(_rain[index] + amount * 0.4, 0.0, MAX_DENSITY)
					_has_rain = _has_rain or amount > 0.0
			_heat[index] = _bounded(_heat[index] + float(source.get("heat", 0.0)) * weight, -80.0, 80.0)
			touched += 1
	if touched == 0:
		_outside_sources += 1
		return _refuse("cloud source has no active cell support")
	_accepted_sources += 1
	last_error = ""
	return true


func advance(wind_velocity: Callable, tick: int) -> bool:
	if not _focused or not wind_velocity.is_valid() or tick != _tick + TICK_STRIDE:
		return _refuse("cloud advance requires a valid wind and exactly the next stride-3 tick")
	# Write only private scratch while validating velocities. A late refusal
	# leaves every observable scalar intact; the next valid call overwrites all
	# scratch before the second pass can publish any value.
	for y: int in _height:
		for x: int in _width:
			var index: int = y * _width + x
			var position: Vector2 = _cell_center(_origin + Vector2i(x, y))
			var wind: Variant = wind_velocity.call(position, tick)
			if not wind is Vector2 or not wind.is_finite() or wind.length() > MAX_WIND:
				return _refuse("cloud wind callback returned invalid or out-of-budget velocity")
			var backtrace: Vector2 = position - Vector2(wind) * STEP_SECONDS
			var value: Vector4 = _sample_state(backtrace)
			if _has_rain and float(_config.rain_fall_speed) > 0.0:
				value.z = _sample_state(backtrace - Vector2(0.0, float(_config.rain_fall_speed) * STEP_SECONDS)).z
			_write_next(index, value)
	var mixing: float = float(_config.diffusion) * STEP_SECONDS
	var condensation: float = 1.0 - exp(-float(_config.condensation_rate) * STEP_SECONDS)
	var evaporation: float = 1.0 - exp(-float(_config.evaporation_rate) * STEP_SECONDS)
	var humidity_retention: float = exp(-float(_config.humidity_relaxation) * STEP_SECONDS)
	var cloud_retention: float = exp(-float(_config.cloud_decay) * STEP_SECONDS)
	var rain_retention: float = exp(-float(_config.rain_decay) * STEP_SECONDS)
	var heat_retention: float = exp(-float(_config.heat_decay) * STEP_SECONDS)
	for y: int in _height:
		for x: int in _width:
			var index: int = y * _width + x
			var global_cell: Vector2i = _origin + Vector2i(x, y)
			var position: Vector2 = _cell_center(global_cell)
			var value: Vector4 = Vector4(_next_humidity[index], _next_cloud[index], _next_rain[index], _next_heat[index])
			if mixing > 0.0:
				var neighbours: Vector4 = (_next_at(x - 1, y, tick) + _next_at(x + 1, y, tick)
					+ _next_at(x, y - 1, tick) + _next_at(x, y + 1, tick)) * 0.25
				value = value.lerp(neighbours, mixing)
			var ambient: Vector4 = _background(position, tick)
			value.x = lerpf(ambient.x, value.x, humidity_retention)
			value.y *= cloud_retention
			value.z *= rain_retention
			value.w *= heat_retention
			var saturation: float = saturation_at(position, value.w)
			var exchange: float = 0.0
			if value.x > saturation:
				exchange = (value.x - saturation) * condensation
				_condensed += exchange
			else:
				exchange = -minf(value.y, (saturation - value.x) * evaporation)
				_evaporated -= exchange
			value.x -= exchange
			value.y += exchange
			value.w += exchange * float(_config.latent_heat)
			var rainfall: float = maxf(value.y - float(_config.rain_threshold), 0.0) * float(_config.rain_rate) * STEP_SECONDS
			value.y -= rainfall
			value.z += rainfall
			_rained += rainfall
			_has_rain = _has_rain or value.z > 0.0
			_humidity[index] = _bounded(value.x, 0.0, MAX_DENSITY)
			_cloud[index] = _bounded(value.y, 0.0, MAX_DENSITY)
			_rain[index] = _bounded(value.z, 0.0, MAX_DENSITY)
			_heat[index] = _bounded(value.w, -80.0, 80.0)
	_tick = tick
	_steps += 1
	last_error = ""
	return true


func sample(position: Vector2) -> Dictionary:
	if not _position(position):
		return {"valid": false, "active": false, "active_weight": 0.0, "humidity": 0.0,
			"cloud_density": 0.0, "precipitation": 0.0, "temperature": 0.0, "extinction": 0.0}
	var background: Vector4 = _background(position, _tick)
	var weight: float = _active_weight(position)
	var value: Vector4 = background.lerp(_sample_state(position), weight) if weight > 0.0 else background
	return {"valid": true, "active": weight > 0.0, "active_weight": weight,
		"humidity": value.x, "cloud_density": value.y, "precipitation": value.z,
		"temperature": temperature_at(position, value.w), "pressure_proxy": pressure_at(position),
		"extinction": clampf(value.y * 0.85 + value.z * 0.25, 0.0, 4.0)}


func snapshot_cells() -> Array[Dictionary]:
	var cells: Array[Dictionary] = []
	if not _focused:
		return cells
	for y: int in _height:
		for x: int in _width:
			var position: Vector2 = _cell_center(_origin + Vector2i(x, y))
			var cell: Dictionary = sample(position)
			cell.position = position
			cell.size = _pitch
			cells.append(cell)
	return cells


func cloud_density(position: Vector2) -> float:
	# Rendering needs only condensate; avoid pressure/temperature dictionaries
	# for every texel while retaining exactly the same spatial blend.
	if not _position(position): return 0.0
	var background: Vector4 = _background(position, _tick)
	var weight: float = _active_weight(position)
	return background.lerp(_sample_state(position),weight).y if weight > 0.0 else background.y


func snapshot_precipitation() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _focused or not _has_rain: return result
	for y: int in _height:
		for x: int in _width:
			if _rain[y*_width+x] < 0.012: continue
			var position: Vector2 = _cell_center(_origin+Vector2i(x,y))
			var amount: float = float(_sample_state(position).z)*_active_weight(position)
			if amount >= 0.012: result.append({"position":position,"precipitation":amount})
	return result


func diagnostics() -> Dictionary:
	var humidity: float = 0.0
	var cloud: float = 0.0
	var rain: float = 0.0
	for index: int in _width * _height:
		humidity += _humidity[index]
		cloud += _cloud[index]
		rain += _rain[index]
	return {"tick": _tick, "steps": _steps, "active_cells": _width * _height if _focused else 0,
		"cell_capacity": _width * _height, "maximum_cells": MAX_CELLS,
		"active_rect": Rect2(Vector2(_origin) * _pitch, Vector2(_width, _height) * _pitch),
		"query_rect": _query_rect(), "focus": _focus_position,
		"interpolation_halo_cells": FOCUS_HALO_CELLS, "edge_blend_cells": EDGE_BLEND_CELLS,
		"scalar_buffer_bytes": _width * _height * 32, "velocity_buffer_bytes": 0,
		"activated_cells": _activated_cells, "evicted_cells": _evicted_cells,
		"accepted_sources": _accepted_sources, "outside_sources": _outside_sources,
		"clipped_values": _clipped_values, "humidity_sum": humidity, "cloud_sum": cloud,
		"rain_sum": rain, "condensed": _condensed, "evaporated": _evaporated,
		"rain_converted": _rained, "discarded_cloud": _discarded_cloud,
		"persistent_dynamic_cells": 0, "native_material_writes": 0}


func state_digest() -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(_humidity.to_byte_array())
	context.update(_cloud.to_byte_array())
	context.update(_rain.to_byte_array())
	context.update(_heat.to_byte_array())
	context.update((str(_origin) + ":" + str(_focus_position) + ":" + str(_focused) + ":" + str(_tick)).to_utf8_buffer())
	return context.finish().hex_encode()


func temperature_at(position: Vector2, anomaly: float = 0.0) -> float:
	return clampf(float(_config.ambient_temperature)
		- (float(_config.reference_y) - position.y) * float(_config.lapse_per_cell) + anomaly, -80.0, 80.0)


func pressure_at(position: Vector2) -> float:
	return exp(clampf(-(float(_config.reference_y) - position.y) / 4096.0, -3.0, 1.0))


func saturation_at(position: Vector2, anomaly: float = 0.0) -> float:
	# Dimensionless tunable proxy, not physical water mass or a mixing ratio.
	return clampf((0.28 + 0.018 * temperature_at(position, anomaly)) / pressure_at(position), 0.06, 2.5)


func _background(position: Vector2, tick: int) -> Vector4:
	if float(_config.background_cloud) == 0.0:
		return Vector4(float(_config.ambient_humidity), 0.0, 0.0, 0.0)
	# Reuse the exact scalar operations for all same-tick texels/transport
	# cells. These cached values contain no mutable weather or focus history.
	if tick != _background_tick:
		var time: float = float(tick) / 30.0
		_background_shift_x = float(_config.background_drift_x) * time
		_background_shift_y = float(_config.background_drift_y) * time
		_background_tick = tick
	var x: float = (position.x - _background_shift_x) / 170.0
	var y: float = (position.y - _background_shift_y) / 140.0
	var coherent: float = clampf(0.52 + 0.28 * sin(x + _background_phase) + 0.20 * cos(x * 0.47 + y + _background_phase * 2.0), 0.0, 1.0)
	var layer: float = absf(position.y - float(_config.cloud_layer_y)) / float(_config.cloud_layer_depth)
	var envelope: float = maxf(1.0 - layer * layer, 0.0)
	var cloud: float = float(_config.background_cloud) * coherent * envelope * envelope
	return Vector4(clampf(float(_config.ambient_humidity) + cloud * 0.12, 0.0, MAX_DENSITY), cloud, 0.0, 0.0)


func _active_weight(position: Vector2) -> float:
	if not _focused:
		return 0.0
	# The envelope follows the continuous focus, never the snapped grid origin.
	# Two cells of retained halo keep every nonzero interpolation footprint
	# inside the overlap while a row/column enters or leaves the coarse grid.
	var query: Rect2 = _query_rect()
	var local: Vector2 = position - query.position
	var edge: float = minf(minf(local.x, query.size.x - local.x), minf(local.y, query.size.y - local.y))
	return smoothstep(0.0, _pitch * EDGE_BLEND_CELLS, edge) if edge > 0.0 else 0.0


func _query_rect() -> Rect2:
	var extent := Vector2(_width, _height) * _pitch - Vector2.ONE * (_pitch * FOCUS_HALO_CELLS * 2.0)
	return Rect2(_focus_position - extent * 0.5, extent)


func _sample_state(position: Vector2) -> Vector4:
	if not _focused:
		return _background(position, _tick)
	var grid: Vector2 = position / _pitch - Vector2(0.5, 0.5)
	var cell := Vector2i(floori(grid.x), floori(grid.y))
	var fraction: Vector2 = grid - Vector2(cell)
	if fraction == Vector2.ZERO:
		return _at(cell)
	var a: Vector4 = _at(cell).lerp(_at(cell + Vector2i.RIGHT), fraction.x)
	var b: Vector4 = _at(cell + Vector2i.DOWN).lerp(_at(cell + Vector2i.ONE), fraction.x)
	return a.lerp(b, fraction.y)


func _at(cell: Vector2i) -> Vector4:
	var local: Vector2i = cell - _origin
	if local.x < 0 or local.y < 0 or local.x >= _width or local.y >= _height:
		return _background(_cell_center(cell), _tick)
	var index: int = local.y * _width + local.x
	return Vector4(_humidity[index], _cloud[index], _rain[index], _heat[index])


func _next_at(x: int, y: int, tick: int) -> Vector4:
	if x < 0 or y < 0 or x >= _width or y >= _height:
		return _background(_cell_center(_origin + Vector2i(x, y)), tick)
	var index: int = y * _width + x
	return Vector4(_next_humidity[index], _next_cloud[index], _next_rain[index], _next_heat[index])


func _write_next(index: int, value: Vector4) -> void:
	_next_humidity[index] = value.x
	_next_cloud[index] = value.y
	_next_rain[index] = value.z
	_next_heat[index] = value.w


func _swap_buffers() -> void:
	var humidity: PackedFloat32Array = _humidity
	var cloud: PackedFloat32Array = _cloud
	var rain: PackedFloat32Array = _rain
	var heat: PackedFloat32Array = _heat
	_humidity = _next_humidity
	_cloud = _next_cloud
	_rain = _next_rain
	_heat = _next_heat
	_next_humidity = humidity
	_next_cloud = cloud
	_next_rain = rain
	_next_heat = heat


func _cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * _pitch


func _bounded(value: float, minimum: float, maximum: float) -> float:
	if value < minimum or value > maximum:
		_clipped_values += 1
	return clampf(value, minimum, maximum)


static func _position(value: Vector2) -> bool:
	return value.is_finite() and absf(value.x) <= MAX_COORDINATE and absf(value.y) <= MAX_COORDINATE


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


func _refuse(reason: String) -> bool:
	last_error = reason
	return false


func snapshot_state() -> Dictionary:
	# JSON-safe bounded local state. Remote evicted history remains absent.
	return {"version": 1, "configuration": configuration(), "tick": _tick,
		"focused": _focused, "origin": [int(_origin.x), int(_origin.y)],
		"focus": [float(_focus_position.x), float(_focus_position.y)],
		"humidity": Array(_humidity), "cloud": Array(_cloud),
		"rain": Array(_rain), "heat": Array(_heat)}


static func validate_state(state: Variant, accepted_configuration: Dictionary) -> String:
	if not state is Dictionary: return "cloud state must be a dictionary"
	var keys: Array[String] = ["version", "configuration", "tick", "focused", "origin", "focus", "humidity", "cloud", "rain", "heat"]
	if state.size() != keys.size(): return "cloud state fields"
	for key: String in keys:
		if not state.has(key): return "cloud state missing " + key
	if not _number(state.version) or float(state.version) != 1.0: return "cloud state version"
	if not StateValues.equivalent(state.configuration,accepted_configuration): return "cloud state configuration differs"
	if not _number(state.tick) or float(state.tick) != floorf(float(state.tick)) \
		or float(state.tick) < 0.0 or float(state.tick) > 2147483646.0 or int(state.tick) % TICK_STRIDE != 0:
		return "cloud state semantic tick"
	if not state.focused is bool: return "cloud state focus flag"
	for name: String in ["origin", "focus"]:
		if not state[name] is Array or state[name].size() != 2: return "cloud state coordinate pair"
		for item: Variant in state[name]:
			if not _number(item) or absf(float(item)) > MAX_COORDINATE: return "cloud state coordinate range"
	for item: Variant in state.origin:
		if float(item) != floorf(float(item)): return "cloud state origin must be integer"
	var width: int = int(accepted_configuration.grid_width)
	var height: int = int(accepted_configuration.grid_height)
	if state.focused:
		var expected := Vector2i(floori(float(state.focus[0]) / float(accepted_configuration.cell_size)) - width / 2,
			floori(float(state.focus[1]) / float(accepted_configuration.cell_size)) - height / 2)
		if Vector2i(int(state.origin[0]), int(state.origin[1])) != expected: return "cloud state origin/focus mismatch"
	for name: String in ["humidity", "cloud", "rain", "heat"]:
		if not state[name] is Array or state[name].size() != width * height: return "cloud state scalar capacity"
		var minimum: float = -80.0 if name == "heat" else 0.0
		var maximum: float = 80.0 if name == "heat" else MAX_DENSITY
		for item: Variant in state[name]:
			if not _number(item) or float(item) < minimum or float(item) > maximum: return "cloud state scalar range"
	return ""


func restore_state(state: Dictionary) -> bool:
	var problem: String = validate_state(state, _config)
	if not problem.is_empty(): return _refuse(problem)
	# All validation precedes publication. Scratch buffers are overwritten by
	# subsequent laws; no opaque solver or borrowed mutable array is retained.
	var humidity := PackedFloat32Array(state.humidity)
	var cloud := PackedFloat32Array(state.cloud)
	var rain := PackedFloat32Array(state.rain)
	var heat := PackedFloat32Array(state.heat)
	_humidity = humidity
	_cloud = cloud
	_rain = rain
	_heat = heat
	_tick = int(state.tick)
	_focused = bool(state.focused)
	_origin = Vector2i(int(state.origin[0]), int(state.origin[1]))
	_focus_position = Vector2(float(state.focus[0]), float(state.focus[1]))
	_has_rain = false
	for amount: float in _rain: _has_rain = _has_rain or amount > 0.0
	_steps = 0
	_activated_cells = 0
	_evicted_cells = 0
	_accepted_sources = 0
	_outside_sources = 0
	_clipped_values = 0
	_condensed = 0.0
	_evaporated = 0.0
	_rained = 0.0
	_discarded_cloud = 0.0
	last_error = ""
	return true
