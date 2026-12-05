extends RefCounted
const StateValues = preload("res://scripts/atmosphere_lab/state_values.gd")

## Pointwise authored weather: game cells, semantic 30 Hz ticks, +y down.
## Scalar-stream-function curl turbulence plus bounded authored approximations.
## Owns no native cells, aircraft forces, scene objects, or frame clock.
const VERSION: int = 1
const HZ: float = 30.0
const MAX_AUTHORED: int = 32
const MAX_DYNAMIC: int = 32
const MAX_VELOCITY: float = 320.0
const MAX_TICK: int = 2147483647
const KINDS: Array[String] = ["gust", "thermal", "downdraft", "vortex", "ridge", "valley", "canopy", "sea_breeze", "mountain_wave"]
var last_error: String = ""
var _config: Dictionary = default_config()
var _dynamic: Array[Dictionary] = []
var _authored_runtime: Array[Dictionary] = []
var _dynamic_runtime: Array[Dictionary] = []
var _prevailing := Vector2.ZERO
var _shear := Vector2.ZERO
var _cached_tick: int = -1
var _phase_x := PackedFloat64Array([0.0, 0.0, 0.0])
var _phase_y := PackedFloat64Array([0.0, 0.0, 0.0])
var _frequencies := PackedFloat64Array([0.0, 0.0, 0.0])
var _amplitudes := PackedFloat64Array([0.0, 0.0, 0.0])
var _query_count: int = 0
var _primitive_visits: int = 0
var _emitted: int = 0
var _expired: int = 0
var _refused: int = 0
var _last_advance_tick: int = 0
var _phases := Vector3.ZERO


static func default_config() -> Dictionary:
	return {"version": VERSION, "seed": 1, "prevailing": [12.0, 0.0],
		"shear": [8.0, 0.0], "reference_y": 1024.0, "density": 1.0,
		"density_scale_height": 4096.0, "minimum_density": 0.08,
		"temperature_proxy": 0.6, "humidity_proxy": 0.4, "temperature_lapse": 0.2,
		"turbulence": 6.0, "turbulence_scale": 160.0,
		"turbulence_period_ticks": 360, "primitives": []}


static func make_primitive(kind: String, center: Vector2, radius: Vector2,
		strength: float, id: String = "") -> Dictionary:
	var value: Dictionary = {"id": id, "kind": kind,
		"center": [float(center.x), float(center.y)],
		"radius": [float(radius.x), float(radius.y)], "strength": strength,
		"direction": [1.0, 0.0], "propagation": [0.0, 0.0],
		"start_tick": 0, "lifetime_ticks": 180 if kind == "gust" else 0,
		"temperature_delta": 0.0, "humidity_delta": 0.0}
	match kind:
		"thermal": value.temperature_delta = 0.18
		"downdraft": value.temperature_delta = -0.06
		"sea_breeze":
			value.temperature_delta = -0.05
			value.humidity_delta = 0.12
	return value


func _init() -> void:
	_refresh_phases()


func configure(candidate: Dictionary) -> bool:
	var value: Dictionary = default_config()
	value.merge(candidate, true)
	last_error = _validate_config(value)
	if not last_error.is_empty():
		_refused += 1
		return false
	_config = value.duplicate(true)
	_dynamic.clear()
	_dynamic_runtime.clear()
	_query_count = 0
	_primitive_visits = 0
	_emitted = 0
	_expired = 0
	_refused = 0
	_last_advance_tick = 0
	_refresh_phases()
	return true


func configuration() -> Dictionary:
	return _config.duplicate(true)


func emit(source: Dictionary, tick: int) -> bool:
	if not _valid_tick(tick) or tick < _last_advance_tick:
		return _refuse("wind source tick must be current or future semantic time")
	if _dynamic.size() >= MAX_DYNAMIC: return _refuse("wind dynamic source capacity (32)")
	if not source.get("kind", "") is String or not str(source.get("kind", "")) in KINDS:
		return _refuse("wind source kind")
	var value: Dictionary = make_primitive(str(source.kind), Vector2.ZERO, Vector2(96, 192), 32.0)
	value.merge(source, true)
	value.start_tick = tick
	if not source.has("lifetime_ticks"): value.lifetime_ticks = 180
	if value.id == "": value.id = "dynamic-" + str(_emitted)
	var reason: String = _validate_primitive(value, true)
	if not reason.is_empty(): return _refuse(reason)
	for primitive: Dictionary in _config.primitives:
		if primitive.id == value.id: return _refuse("wind source identity is already authored")
	for primitive: Dictionary in _dynamic:
		if primitive.id == value.id: return _refuse("wind source identity is already active")
	_dynamic.append(value.duplicate(true))
	_dynamic_runtime.append(_compile_primitive(value))
	_emitted += 1
	last_error = ""
	return true


func advance(tick: int) -> bool:
	if not _valid_tick(tick) or tick < _last_advance_tick:
		return _refuse("wind advance must be monotonic semantic time")
	_last_advance_tick = tick
	for index: int in range(_dynamic.size() - 1, -1, -1):
		var primitive: Dictionary = _dynamic[index]
		if tick >= int(primitive.start_tick) + int(primitive.lifetime_ticks):
			_dynamic.remove_at(index)
			_dynamic_runtime.remove_at(index)
			_expired += 1
	last_error = ""
	return true


func velocity(position: Vector2, tick: int) -> Vector2:
	_query_count += 1
	if not _valid_query(position, tick): return Vector2.ZERO
	return _velocity(position, tick)


func sample(position: Vector2, tick: int) -> Dictionary:
	_query_count += 1
	if not _valid_query(position, tick):
		return {"valid": false, "reason": "invalid wind position or semantic tick",
			"velocity": Vector2.ZERO, "wind": Vector2.ZERO, "vertical_flow": 0.0,
			"density": 0.0, "turbulence": 0.0, "turbulence_vector": Vector2.ZERO,
			"temperature_proxy": 0.0, "humidity_proxy": 0.0}
	var turbulent: Vector2 = turbulence_velocity(position, tick)
	var air_velocity: Vector2 = _velocity_with_turbulence(position, tick, turbulent)
	var altitude: float = float(_config.reference_y) - float(position.y)
	var temperature: float = float(_config.temperature_proxy) - float(_config.temperature_lapse) * altitude / 1024.0
	var humidity: float = float(_config.humidity_proxy)
	for primitive: Dictionary in _authored_runtime:
		# Momentum-only primitives cannot affect the scalar receipt.
		if float(primitive.temperature_delta) == 0.0 and float(primitive.humidity_delta) == 0.0: continue
		var weight: float = _source_weight(primitive, position, tick)
		temperature += float(primitive.temperature_delta) * weight
		humidity += float(primitive.humidity_delta) * weight
	for primitive: Dictionary in _dynamic_runtime:
		# Momentum-only primitives cannot affect the scalar receipt.
		if float(primitive.temperature_delta) == 0.0 and float(primitive.humidity_delta) == 0.0: continue
		var weight: float = _source_weight(primitive, position, tick)
		temperature += float(primitive.temperature_delta) * weight
		humidity += float(primitive.humidity_delta) * weight
	var density: float = clampf(float(_config.density) * exp(clampf(-altitude / float(_config.density_scale_height), -80.0, 8.0)),
		float(_config.minimum_density), 4.0)
	return {"valid": true, "reason": "", "velocity": air_velocity, "wind": air_velocity,
		"vertical_flow": -float(air_velocity.y), "density": density,
		"turbulence": clampf(turbulent.length() / 80.0, 0.0, 1.0),
		"turbulence_vector": turbulent, "temperature_proxy": clampf(temperature, 0.0, 1.0),
		"humidity_proxy": clampf(humidity, 0.0, 1.0), "altitude": altitude,
		"velocity_limited": air_velocity.length() >= MAX_VELOCITY - 0.001}


func turbulence_velocity(position: Vector2, tick: int) -> Vector2:
	if not _valid_query(position, tick) or float(_config.turbulence) == 0.0: return Vector2.ZERO
	# psi = A/k sin(k*x+a) sin(k*y+b); velocity = (dpsi/dy,-dpsi/dx).
	# Integer temporal harmonics preserve continuity at the shared clock wrap.
	if tick != _cached_tick:
		var phase: float = float(tick % int(_config.turbulence_period_ticks)) / float(_config.turbulence_period_ticks) * TAU
		for octave: int in 3:
			_phase_x[octave] = phase * float(octave + 1) + float(_phases[octave])
			_phase_y[octave] = -phase * float(octave + 2) + float(_phases[octave]) * 0.73
		_cached_tick = tick
	var result := Vector2.ZERO
	for octave: int in 3:
		var xp: float = fposmod(float(position.x) * _frequencies[octave] + _phase_x[octave], TAU)
		var yp: float = fposmod(float(position.y) * _frequencies[octave] + _phase_y[octave], TAU)
		result += Vector2(sin(xp) * cos(yp), -cos(xp) * sin(yp)) * _amplitudes[octave]
	return result


func diagnostics() -> Dictionary:
	return {"version": VERSION, "authored_sources": _config.primitives.size(),
		"dynamic_sources": _dynamic.size(), "max_authored_sources": MAX_AUTHORED,
		"max_dynamic_sources": MAX_DYNAMIC, "query_count": _query_count,
		"primitive_visits": _primitive_visits, "emitted_sources": _emitted,
		"expired_sources": _expired, "refused_operations": _refused,
		"last_advance_tick": _last_advance_tick, "fixed_hz": HZ,
		"velocity_limit": MAX_VELOCITY, "resident_field_tiles": 0,
		"full_world_updates": 0, "clock": "explicit semantic tick",
		"determinism": "same configuration and retained source history on the same Godot runtime"}


func dynamic_source_count() -> int:
	return _dynamic.size()


func source_descriptors() -> Array[Dictionary]:
	var values: Array[Dictionary] = []
	for primitive: Dictionary in _config.primitives: values.append(primitive.duplicate(true))
	for primitive: Dictionary in _dynamic: values.append(primitive.duplicate(true))
	return values


func _velocity(position: Vector2, tick: int) -> Vector2:
	return _velocity_with_turbulence(position, tick, turbulence_velocity(position, tick))


func _velocity_with_turbulence(position: Vector2, tick: int, turbulent: Vector2) -> Vector2:
	var altitude: float = float(_config.reference_y) - float(position.y)
	var prevailing: Vector2 = _prevailing + _shear * clampf(altitude / 1024.0, -4.0, 4.0)
	var result: Vector2 = prevailing + turbulent
	for primitive: Dictionary in _authored_runtime:
		_primitive_visits += 1
		result += _primitive_velocity(primitive, position, tick, prevailing)
	for primitive: Dictionary in _dynamic_runtime:
		_primitive_visits += 1
		result += _primitive_velocity(primitive, position, tick, prevailing)
	return result.limit_length(MAX_VELOCITY)


func _primitive_velocity(primitive: Dictionary, position: Vector2, tick: int, prevailing: Vector2) -> Vector2:
	var envelope: float = _envelope(primitive, tick)
	if envelope <= 0.0: return Vector2.ZERO
	var age_seconds: float = float(tick - int(primitive.start_tick)) / HZ
	var center: Vector2 = primitive.center + primitive.propagation * age_seconds
	var radius: Vector2 = primitive.radius
	var delta: Vector2 = position - center
	var normalized: Vector2 = delta * primitive.inverse_radius
	var distance_squared: float = normalized.length_squared()
	if primitive.kind != "ridge" and distance_squared >= 1.0: return Vector2.ZERO
	var weight: float = _compact(distance_squared) * envelope
	var strength: float = float(primitive.strength)
	match str(primitive.kind):
		"gust", "sea_breeze": return primitive.direction * strength * weight
		"thermal": return Vector2(0.0, -strength * weight)
		"downdraft": return Vector2(0.0, strength * weight)
		"vortex": return _vortex(delta, radius, strength) * envelope
		"ridge":
			# Compact hill y = foot - .55*height*(1-x^2)^2. Flow follows its
			# slope with altitude attenuation and a bounded lee-side rotor.
			if absf(normalized.x) >= 1.0 or absf(prevailing.x) < 0.001: return Vector2.ZERO
			var profile: float = pow(1.0 - normalized.x * normalized.x, 2.0)
			var surface_y: float = float(center.y) - float(radius.y) * 0.55 * profile
			var above: float = surface_y - float(position.y)
			if above < 0.0 or above >= float(radius.y): return Vector2.ZERO
			var clearance: float = pow(1.0 - above / float(radius.y), 2.0) * smoothstep(0.0, float(radius.y) * 0.05, above)
			var slope: float = 2.2 * float(radius.y) / float(radius.x) * float(normalized.x) * (1.0 - float(normalized.x) * float(normalized.x))
			var deflection: float = float(prevailing.x) * slope * clampf(strength / 32.0, 0.0, 3.0) * clearance
			var lee_center := Vector2(float(center.x) + signf(prevailing.x) * float(radius.x) * 0.6, float(center.y) - float(radius.y) * 0.44528)
			var lee: Vector2 = _vortex(position - lee_center, radius * Vector2(0.42, 0.38), strength * 0.28 * signf(prevailing.x))
			return (Vector2(0.0, deflection) + lee * profile * smoothstep(0.0, float(radius.y) * 0.05, above)) * envelope
		"mountain_wave":
			# Compact authored lift/sink; no solved stratification or terrain phase.
			return Vector2(0.0,-strength * sin(normalized.x * TAU) * weight * signf(prevailing.x))
		"valley":
			# Side-view corridor speed-up, not three-dimensional valley flow.
			return Vector2(signf(prevailing.x) * strength * weight, 0.0)
		"canopy":
			# Bounded canopy drag and coherent wake; no vegetation mutation.
			var drag: Vector2 = -prevailing * clampf(strength / 100.0, 0.0, 0.95) * weight
			var wake: Vector2 = _vortex(delta - Vector2(signf(prevailing.x) * radius.x * 0.35, 0.0), radius * 0.65, strength * 0.18 * signf(prevailing.x))
			return drag + wake * envelope
	return Vector2.ZERO


static func _vortex(delta: Vector2, radius: Vector2, strength: float) -> Vector2:
	var normalized: Vector2 = delta / radius
	var radius_squared: float = normalized.length_squared()
	if radius_squared >= 1.0: return Vector2.ZERO
	# Elliptic stream-function derivative: finite core and C1 edge.
	var core: float = pow(1.0 - radius_squared, 2.0)
	var minimum_radius: float = minf(radius.x, radius.y)
	return Vector2(-normalized.y * minimum_radius / radius.y, normalized.x * minimum_radius / radius.x) * strength * core * 3.5


static func _compact(radius_squared: float) -> float:
	return pow(1.0 - radius_squared, 2.0) if radius_squared < 1.0 else 0.0


static func _envelope(primitive: Dictionary, tick: int) -> float:
	var age: int = tick - int(primitive.start_tick)
	if age < 0: return 0.0
	var lifetime: int = int(primitive.lifetime_ticks)
	if lifetime == 0: return 1.0
	if age >= lifetime: return 0.0
	var fraction: float = float(age) / float(lifetime)
	return smoothstep(0.0, 0.12, fraction) * (1.0 - smoothstep(0.75, 1.0, fraction))


static func _source_weight(primitive: Dictionary, position: Vector2, tick: int) -> float:
	var envelope: float = _envelope(primitive, tick)
	if envelope <= 0.0: return 0.0
	var age_seconds: float = float(tick - int(primitive.start_tick)) / HZ
	var center: Vector2 = primitive.center + primitive.propagation * age_seconds
	return _compact(((position - center) * primitive.inverse_radius).length_squared()) * envelope


func _refresh_phases() -> void:
	_prevailing = _vector(_config.prevailing)
	_shear = _vector(_config.shear)
	_cached_tick = -1
	_authored_runtime.clear()
	for primitive: Dictionary in _config.primitives:
		_authored_runtime.append(_compile_primitive(primitive))
	for octave: int in 3:
		var frequency: float = float(1 << octave)
		_frequencies[octave] = frequency / float(_config.turbulence_scale)
		_amplitudes[octave] = float(_config.turbulence) * (0.5714285714285714 / frequency)
	# Integer phase seeding, never a mutable sampling-time random stream.
	var state: int = (int(_config.seed) & 0x7fffffff) + 1
	for index: int in 3:
		state = (state * 48271) % 2147483647
		_phases[index] = float(state) / 2147483647.0 * TAU


static func _compile_primitive(source: Dictionary) -> Dictionary:
	var value: Dictionary = source.duplicate(true)
	value.center = _vector(source.center)
	value.radius = _vector(source.radius)
	value.inverse_radius = Vector2.ONE / value.radius
	value.propagation = _vector(source.propagation)
	value.direction = _vector(source.direction).normalized()
	return value


func _refuse(reason: String) -> bool:
	_refused += 1
	last_error = reason
	return false


static func _validate_config(value: Dictionary) -> String:
	var defaults: Dictionary = default_config()
	for key: Variant in value:
		if not key is String or not defaults.has(key): return "unknown wind configuration field: " + str(key)
	if not _integer(value.version, VERSION, VERSION): return "wind configuration version"
	if not _integer(value.seed, 0, 2147483646): return "wind configuration seed"
	if not _pair(value.prevailing, MAX_VELOCITY) or not _pair(value.shear, MAX_VELOCITY): return "wind prevailing/shear vector"
	var limits: Dictionary = {"reference_y": [-1000000.0, 1000000.0], "density": [0.0, 4.0],
		"density_scale_height": [1.0, 1000000.0], "minimum_density": [0.0, 4.0],
		"temperature_proxy": [0.0, 1.0], "humidity_proxy": [0.0, 1.0],
		"temperature_lapse": [-1.0, 1.0], "turbulence": [0.0, 160.0], "turbulence_scale": [1.0, 100000.0]}
	for key: String in limits:
		if not _number(value[key]) or float(value[key]) < float(limits[key][0]) or float(value[key]) > float(limits[key][1]):
			return "wind configuration range: " + key
	if float(value.minimum_density) > float(value.density): return "wind minimum density exceeds reference density"
	if not _integer(value.turbulence_period_ticks, 2, 1080000): return "wind turbulence period ticks"
	if not value.primitives is Array or value.primitives.size() > MAX_AUTHORED: return "wind authored source capacity (32)"
	var identities: Dictionary = {}
	for primitive: Variant in value.primitives:
		if not primitive is Dictionary: return "wind primitive must be a dictionary"
		var reason: String = _validate_primitive(primitive, false)
		if not reason.is_empty(): return reason
		if identities.has(primitive.id): return "wind duplicate authored identity"
		identities[primitive.id] = true
	return ""


static func _validate_primitive(value: Dictionary, dynamic: bool) -> String:
	var defaults: Dictionary = make_primitive("gust", Vector2.ZERO, Vector2.ONE, 1.0)
	if value.size() != defaults.size(): return "wind primitive fields"
	for key: Variant in defaults:
		if not value.has(key): return "wind primitive missing field: " + str(key)
	if not value.id is String or value.id.is_empty() or value.id.length() > 64: return "wind primitive identity"
	if not value.kind is String or not value.kind in KINDS: return "wind primitive kind"
	if not _pair(value.center, 1000000.0) or not _pair(value.radius, 100000.0): return "wind primitive geometry"
	if float(value.radius[0]) < 1.0 or float(value.radius[1]) < 1.0: return "wind primitive radii must be positive"
	if not _pair(value.direction, 1.0) or not _pair(value.propagation, MAX_VELOCITY): return "wind primitive direction/propagation"
	if value.kind in ["gust", "sea_breeze"] and _vector(value.direction).length_squared() < 0.000001: return "wind primitive direction must be nonzero"
	if not _number(value.strength) or absf(float(value.strength)) > MAX_VELOCITY: return "wind primitive strength"
	if value.kind != "vortex" and float(value.strength) < 0.0: return "wind primitive strength must be nonnegative"
	if not _integer(value.start_tick, 0, MAX_TICK) or not _integer(value.lifetime_ticks, 0, 1080000): return "wind primitive lifetime"
	if int(value.lifetime_ticks) == 1 or ((dynamic or value.kind == "gust") and int(value.lifetime_ticks) < 2): return "wind transient lifetime must be at least two semantic ticks"
	if int(value.start_tick) + int(value.lifetime_ticks) > MAX_TICK: return "wind primitive end tick exceeds supported semantic time"
	for key: String in ["temperature_delta", "humidity_delta"]:
		if not _number(value[key]) or absf(float(value[key])) > 1.0: return "wind primitive proxy range: " + key
	return ""


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _integer(value: Variant, low: int, high: int) -> bool:
	return _number(value) and float(value) == floorf(float(value)) and float(value) >= float(low) and float(value) <= float(high)


static func _pair(value: Variant, maximum: float) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1]) \
		and absf(float(value[0])) <= maximum and absf(float(value[1])) <= maximum


static func _vector(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))


static func _valid_tick(tick: int) -> bool:
	return tick >= 0 and tick <= MAX_TICK


static func _valid_query(position: Vector2, tick: int) -> bool:
	return position.is_finite() and absf(position.x) <= 1000000000.0 and absf(position.y) <= 1000000000.0 and _valid_tick(tick)


func snapshot_state() -> Dictionary:
	return {"version": 1, "configuration": configuration(), "tick": _last_advance_tick,
		"dynamic": _dynamic.duplicate(true)}


static func validate_state(state: Variant, accepted_configuration: Dictionary) -> String:
	if not state is Dictionary or state.size() != 4: return "wind state fields"
	for key: String in ["version", "configuration", "tick", "dynamic"]:
		if not state.has(key): return "wind state missing " + key
	if not _integer(state.version,1,1) or not _integer(state.tick,0,MAX_TICK): return "wind state version/tick"
	if not StateValues.equivalent(state.configuration,accepted_configuration): return "wind state configuration differs"
	if not state.dynamic is Array or state.dynamic.size() > MAX_DYNAMIC: return "wind state dynamic capacity"
	var identities: Dictionary = {}
	for primitive: Dictionary in accepted_configuration.primitives: identities[primitive.id] = true
	for primitive: Variant in state.dynamic:
		if not primitive is Dictionary: return "wind state primitive type"
		var problem: String = _validate_primitive(primitive,true)
		if not problem.is_empty(): return problem
		if identities.has(primitive.id): return "wind state duplicate source identity"
		identities[primitive.id] = true
		if int(primitive.start_tick) + int(primitive.lifetime_ticks) <= int(state.tick):
			return "wind state source outside live lifetime"
	return ""


func restore_state(state: Dictionary) -> bool:
	var problem: String = validate_state(state,_config)
	if not problem.is_empty(): return _refuse(problem)
	var next_dynamic: Array[Dictionary] = []
	var next_runtime: Array[Dictionary] = []
	for primitive: Dictionary in state.dynamic:
		next_dynamic.append(primitive.duplicate(true))
		next_runtime.append(_compile_primitive(primitive))
	_dynamic = next_dynamic
	_dynamic_runtime = next_runtime
	_last_advance_tick = int(state.tick)
	_cached_tick = -1
	_query_count = 0
	_primitive_visits = 0
	_emitted = 0
	_expired = 0
	_refused = 0
	last_error = ""
	return true
