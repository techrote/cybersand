extends RefCounted
const StateValues = preload("res://scripts/atmosphere_lab/state_values.gd")

## Bounded atmospheric puffs. These environmental proxies never own native
## Smoke/Dust cells. Units: cells, seconds, +y down; sequential 30 Hz ticks.
const VERSION := 1
const TICK_HZ := 30
const DT := 1.0 / TICK_HZ
const MAX_PARTICLES := 2048
const MAX_SOURCES := 64
const MAX_BURST := 128
const MAX_RADIUS := 256.0
const MAX_WIND := 1024.0
const MAX_COORDINATE := 10000000.0
const KINDS: Array[String] = ["smoke", "dust", "ash", "exhaust", "clean_exhaust"]
# diffusion cells^2/s, decay /s, cooling /s, settling cells/s,
# buoyancy cells/s/heat, extinction /cell, default puff lifetime ticks.
const PROFILES: Array = [
	[260.0, 0.11, 0.28, 0.0, 34.0, 0.0225, 720],
	[150.0, 0.24, 0.70, 8.0, 12.0, 0.0150, 360],
	[190.0, 0.08, 0.20, 3.0, 28.0, 0.0300, 900],
	[100.0, 0.45, 0.90, 0.0, 24.0, 0.0080, 240],
	[120.0, 0.70, 1.10, 0.0, 26.0, 0.0000, 120],
]
const SOURCE_KEYS: Array[String] = ["id", "kind", "position", "velocity", "rate",
	"lifetime_ticks", "puff_lifetime_ticks", "radius", "heat", "amount", "burst"]

var last_error := ""
var _config: Dictionary = {}
var _focus := Vector2.ZERO
var _window := Rect2()
var _tick := 0
var _count := 0
var _serial := 0
var _sources: Dictionary = {}
var _source_ids: Array[String] = []
var _position := PackedVector2Array()
var _velocity := PackedVector2Array()
var _wind_scratch := PackedVector2Array()
var _radius := PackedFloat32Array()
var _mass := PackedFloat32Array()
var _heat := PackedFloat32Array()
var _age := PackedInt32Array()
var _ttl := PackedInt32Array()
var _particle_id := PackedInt64Array()
var _kind := PackedByteArray()
var _stats: Dictionary = {}
var _packed_pool_bytes := 0


func _init() -> void:
	configure({})


static func default_config() -> Dictionary:
	return {"version": VERSION, "seed": 1, "capacity": 1024,
		"max_sources": 32, "active_extent": Vector2(2048.0, 1536.0)}


func configure(candidate: Dictionary) -> bool:
	var config := default_config()
	for key: Variant in candidate:
		if not (key is String or key is StringName) or not config.has(str(key)):
			return _refuse("unknown plume configuration field: " + str(key))
		config[str(key)] = candidate[key]
	if not _integer(config.version, VERSION, VERSION) or not _integer(config.seed, 0, 2147483646):
		return _refuse("plume version or seed is outside its integer bounds")
	if not _integer(config.capacity, 1, MAX_PARTICLES) or not _integer(config.max_sources, 1, MAX_SOURCES):
		return _refuse("plume pool or source capacity is outside its bounds")
	var extent: Variant = _as_vector(config.active_extent)
	if not extent is Vector2 or extent.x < 64.0 or extent.y < 64.0 or extent.x > 8192.0 or extent.y > 8192.0:
		return _refuse("plume active extent must be finite and between 64 and 8192 cells per axis")
	config.active_extent = extent
	_config = config.duplicate(true)
	_focus = Vector2.ZERO
	_window = Rect2(-extent * 0.5, extent)
	_tick = 0
	_count = 0
	_serial = 0
	_sources.clear()
	_source_ids.clear()
	var capacity := int(config.capacity)
	_position.resize(capacity)
	_velocity.resize(capacity)
	_wind_scratch.resize(capacity)
	_radius.resize(capacity)
	_mass.resize(capacity)
	_heat.resize(capacity)
	_age.resize(capacity)
	_ttl.resize(capacity)
	_particle_id.resize(capacity)
	_kind.resize(capacity)
	# Measure actual runtime element widths once; custom double-real builds need
	# not share the pinned standard engine's 8-byte Vector2 representation.
	_packed_pool_bytes = _position.to_byte_array().size() * 3 + _mass.to_byte_array().size() * 3 \
		+ _age.to_byte_array().size() * 2 + _particle_id.to_byte_array().size() + _kind.size()
	_stats = {"emitted": 0, "dropped_capacity": 0, "suppressed_outside": 0,
		"retired_age": 0, "retired_outside": 0, "sources_expired": 0,
		"wind_queries": 0, "wind_clamped": 0, "sample_queries": 0,
		"visibility_queries": 0, "refused": 0, "last_step_usec": 0}
	last_error = ""
	return true


func configuration() -> Dictionary:
	return _config.duplicate(true)


func restart_at(position: Vector2, tick: int) -> bool:
	# New local transient population at the common owner's retained epoch.
	# Prior sources/puffs are deliberately discarded, never replayed or caught up.
	if not _valid_position(position) or tick < 0 or tick > 2147483646:
		return _refuse("plume restart requires finite focus and bounded semantic epoch")
	var accepted: Dictionary = _config.duplicate(true)
	if not configure(accepted): return false
	_tick = tick
	focus(position)
	return last_error.is_empty()


func focus(position: Vector2) -> void:
	if not _valid_position(position):
		_refuse("plume focus must be a finite bounded position")
		return
	_focus = position
	_window = Rect2(position - Vector2(_config.active_extent) * 0.5, _config.active_extent)
	_retire_outside()
	last_error = ""


## Register a finite source and/or emit a burst at the current accepted tick.
## Admission is atomic. Persistent overflow is counted and discarded, not queued.
func emit(candidate: Dictionary, tick: int) -> bool:
	if tick != _tick:
		return _refuse("plume source tick must equal the current accepted tick")
	var source: Dictionary = _canonical_source(candidate)
	if source.is_empty():
		return false
	var persistent: bool = float(source.rate) > 0.0
	var burst := int(source.burst)
	if persistent and _sources.has(source.id):
		return _refuse("plume source id is already active: " + str(source.id))
	if persistent and _sources.size() >= int(_config.max_sources):
		return _refuse("plume source capacity reached")
	if burst > int(_config.capacity) - _count:
		_stats.dropped_capacity += burst
		return _refuse("plume burst exceeds available particle capacity")
	if burst > 0 and not _source_in_window(source):
		_stats.suppressed_outside += burst
		return _refuse("plume burst lies outside the active window")
	if persistent:
		source["birth_tick"] = tick
		source["expires_tick"] = tick + int(source.lifetime_ticks)
		source["credit"] = 0.0
		_sources[source.id] = source
		_source_ids.append(source.id)
		_source_ids.sort()
	for index: int in burst:
		_spawn(source)
	last_error = ""
	return true


func stop_source(id: String) -> bool:
	if not _sources.has(id):
		return _refuse("plume source is not active: " + id)
	_sources.erase(id)
	_source_ids.erase(id)
	last_error = ""
	return true


## Callback: (position: Vector2, tick: int) -> Vector2 in cells/second.
## Preflight callbacks before changing state, preventing partial advancement.
## New puffs emit at step end and first move on the following tick.
func advance(wind_velocity: Callable, tick: int) -> bool:
	var started := Time.get_ticks_usec()
	if tick != _tick + 1 or tick > 2147483646:
		return _refuse("plume advance requires exactly the next 30 Hz tick")
	if not wind_velocity.is_valid():
		return _refuse("plume wind callback is invalid")
	for index: int in _count:
		var sampled: Variant = wind_velocity.call(_position[index], tick)
		_stats.wind_queries += 1
		if not sampled is Vector2 or not sampled.is_finite():
			return _refuse("plume wind callback returned a non-finite or non-vector sample")
		if sampled.length_squared() > MAX_WIND * MAX_WIND:
			_stats.wind_clamped += 1
		_wind_scratch[index] = sampled.limit_length(MAX_WIND)
	var index := 0
	while index < _count:
		_age[index] += 1
		if _age[index] >= _ttl[index]:
			_stats.retired_age += 1
			_remove(index)
			continue
		var profile: Array = PROFILES[_kind[index]]
		var buoyant_y := float(profile[3]) - float(profile[4]) * float(_heat[index])
		_position[index] += (_wind_scratch[index] + _velocity[index] + Vector2(0.0, buoyant_y)) * DT
		_velocity[index] *= exp(-1.8 * DT)
		_radius[index] = minf(MAX_RADIUS, sqrt(float(_radius[index]) * float(_radius[index]) + float(profile[0]) * DT))
		_mass[index] *= exp(-float(profile[1]) * DT)
		_heat[index] *= exp(-float(profile[2]) * DT)
		if not _window.grow(_radius[index]).has_point(_position[index]):
			_stats.retired_outside += 1
			_remove(index)
			continue
		index += 1
	_tick = tick
	var expired: Array[String] = []
	for id: String in _source_ids:
		var source: Dictionary = _sources[id]
		if tick >= int(source.expires_tick):
			expired.append(id)
			if tick > int(source.expires_tick):
				continue
		source.credit = float(source.credit) + float(source.rate) * DT
		var due := int(floor(float(source.credit) + 0.000000001))
		source.credit = maxf(0.0, float(source.credit) - due)
		if due == 0:
			continue
		if not _source_in_window(source):
			_stats.suppressed_outside += due
			continue
		var admitted := mini(due, int(_config.capacity) - _count)
		_stats.dropped_capacity += due - admitted
		for emission: int in admitted:
			_spawn(source)
	for id: String in expired:
		_sources.erase(id)
		_source_ids.erase(id)
		_stats.sources_expired += 1
	_stats.last_step_usec = Time.get_ticks_usec() - started
	last_error = ""
	return true


func sample(position: Vector2) -> Dictionary:
	_stats.sample_queries += 1
	var result := {"valid": true, "smoke": 0.0, "dust": 0.0, "ash": 0.0,
		"exhaust": 0.0, "clean_exhaust": 0.0, "heat": 0.0,
		"extinction": 0.0, "contributors": 0}
	if not _valid_position(position):
		result.valid = false
		_refuse("plume sample requires a finite bounded position")
		return result
	for index: int in _count:
		var radius_squared: float = float(_radius[index]) * float(_radius[index])
		var normalized: float = position.distance_squared_to(_position[index]) / radius_squared
		if normalized >= 1.0:
			continue
		var weight: float = (1.0 - normalized) * (1.0 - normalized)
		var density: float = float(_mass[index]) / radius_squared * weight
		result[KINDS[_kind[index]]] += density
		result.heat += density * float(_heat[index])
		result.extinction += density * float(PROFILES[_kind[index]][5])
		result.contributors += 1
	return result


## Exact line integral of finite polynomial kernels, bounded by pool capacity.
## It cannot miss a thin plume between ray samples. This is a visibility proxy,
## not calibrated radiometry, and covers resident puffs only.
func transmittance(start: Vector2, end: Vector2) -> float:
	_stats.visibility_queries += 1
	if not _valid_position(start) or not _valid_position(end):
		_refuse("plume visibility endpoints must be finite bounded positions")
		return 0.0
	var segment := end - start
	var length := segment.length()
	if length <= 0.000001:
		return 1.0
	var direction := segment / length
	var optical_depth := 0.0
	for index: int in _count:
		var extinction: float = float(PROFILES[_kind[index]][5])
		if extinction == 0.0:
			continue
		var relative := _position[index] - start
		var projection := relative.dot(direction)
		var radius: float = float(_radius[index])
		var radius_squared := radius * radius
		# Cross-product distance avoids cancellation on long nearly axial rays.
		var cross_distance := relative.cross(direction)
		var perpendicular_squared := cross_distance * cross_distance
		if perpendicular_squared >= radius_squared:
			continue
		var half_chord := sqrt(radius_squared - perpendicular_squared)
		var lower := maxf(0.0, projection - half_chord)
		var upper := minf(length, projection + half_chord)
		if upper <= lower:
			continue
		var a := 1.0 - perpendicular_squared / radius_squared
		var u0 := (lower - projection) / radius
		var u1 := (upper - projection) / radius
		var integral := maxf(0.0, _kernel_integral(u1, a) - _kernel_integral(u0, a))
		optical_depth += extinction * float(_mass[index]) / radius * integral
		if optical_depth >= 80.0:
			return exp(-80.0)
	return exp(-optical_depth)


func snapshot_particles() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in _count:
		var radius: float = float(_radius[index])
		var center_density := float(_mass[index]) / (radius * radius)
		result.append({"id": int(_particle_id[index]), "kind": KINDS[_kind[index]],
			"position": _position[index], "radius": radius, "density": center_density,
			"heat": float(_heat[index]), "mass": float(_mass[index]),
			"age": float(_age[index]) * DT, "lifetime": float(_ttl[index]) * DT,
			"opacity": clampf(center_density * float(PROFILES[_kind[index]][5]) * radius * 0.7, 0.0, 0.88)})
	return result


func snapshot_sources() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _source_ids:
		result.append(_sources[id].duplicate(true))
	return result


func diagnostics() -> Dictionary:
	var result := _stats.duplicate(true)
	result.merge({"version": VERSION, "tick": _tick, "particle_count": _count,
		"capacity": int(_config.capacity), "source_count": _sources.size(),
		"max_sources": int(_config.max_sources), "active_extent": _config.active_extent,
		"focus": _focus, "active_window": _window,
		# 3 Vector2, 3 float32, 2 int32, 1 int64 identity, 1 byte per slot.
		"packed_pool_bytes": _packed_pool_bytes,
		"memory_scope": "Packed pool only; source Dictionaries and returned snapshots add bounded allocations.",
		"native_material_writes": 0,
		"residency": "Off-window puffs retire; distant source emission is discarded without catch-up.",
		"clock": "Sequential semantic ticks at 30 Hz; no wall-clock input."})
	return result


func _canonical_source(candidate: Dictionary) -> Dictionary:
	for key: Variant in candidate:
		if not (key is String or key is StringName) or str(key) not in SOURCE_KEYS:
			_refuse("unknown plume source field: " + str(key))
			return {}
	if not candidate.get("id") is String or str(candidate.id).is_empty() or str(candidate.id).length() > 64:
		_refuse("plume source requires an id of 1 to 64 characters")
		return {}
	if not candidate.get("kind") is String or str(candidate.kind) not in KINDS:
		_refuse("unsupported plume kind")
		return {}
	var kind := KINDS.find(str(candidate.kind))
	var position: Variant = _as_vector(candidate.get("position"))
	var velocity: Variant = _as_vector(candidate.get("velocity", Vector2.ZERO))
	if not position is Vector2 or not _valid_position(position) or not velocity is Vector2 or velocity.length() > MAX_WIND:
		_refuse("plume source position or velocity is invalid")
		return {}
	var rate: Variant = candidate.get("rate", 0.0)
	var burst: Variant = candidate.get("burst", 0 if _number(rate) and float(rate) > 0.0 else 1)
	var source := {"id": str(candidate.id), "kind": str(candidate.kind),
		"position": position, "velocity": velocity, "rate": rate,
		"lifetime_ticks": candidate.get("lifetime_ticks", 300),
		"puff_lifetime_ticks": candidate.get("puff_lifetime_ticks", PROFILES[kind][6]),
		"radius": candidate.get("radius", 8.0), "heat": candidate.get("heat", 0.0),
		"amount": candidate.get("amount", 1.0), "burst": burst}
	var limits := {"rate": [0.0, 120.0], "radius": [1.0, 64.0],
		"heat": [0.0, 4.0], "amount": [0.001, 64.0]}
	for key: String in limits:
		if not _number(source[key]) or float(source[key]) < float(limits[key][0]) or float(source[key]) > float(limits[key][1]):
			_refuse("plume source value outside range: " + key)
			return {}
		source[key] = float(source[key])
	for key: String in ["lifetime_ticks", "puff_lifetime_ticks"]:
		if not _integer(source[key], 1, 3600):
			_refuse("plume source lifetime must be an integer from 1 to 3600 ticks: " + key)
			return {}
		source[key] = int(source[key])
	if not _integer(source.burst, 0, MAX_BURST) or (float(source.rate) == 0.0 and int(source.burst) == 0):
		_refuse("plume source requires a positive rate or bounded nonzero burst")
		return {}
	source.burst = int(source.burst)
	return source


func _spawn(source: Dictionary) -> void:
	var index := _count
	_serial += 1
	var seed: int = _hash_source(str(source.id), int(_config.seed), _serial)
	var a: float = float(seed % 65536) / 65536.0
	seed = _next_random(seed)
	var b: float = float(seed % 65536) / 65536.0
	# Small deterministic source aperture, never independent random tick forcing.
	var angle := a * TAU
	var offset := Vector2(cos(angle), sin(angle)) * sqrt(b) * float(source.radius) * 0.22
	_position[index] = Vector2(source.position) + offset
	_velocity[index] = source.velocity
	_radius[index] = float(source.radius)
	_mass[index] = float(source.amount) * float(source.radius) * float(source.radius)
	_heat[index] = float(source.heat)
	_age[index] = 0
	_ttl[index] = int(source.puff_lifetime_ticks)
	_particle_id[index] = _serial
	_kind[index] = KINDS.find(str(source.kind))
	_count += 1
	_stats.emitted += 1


func _remove(index: int) -> void:
	_count -= 1
	if index == _count:
		return
	_position[index] = _position[_count]
	_velocity[index] = _velocity[_count]
	_wind_scratch[index] = _wind_scratch[_count]
	_radius[index] = _radius[_count]
	_mass[index] = _mass[_count]
	_heat[index] = _heat[_count]
	_age[index] = _age[_count]
	_ttl[index] = _ttl[_count]
	_particle_id[index] = _particle_id[_count]
	_kind[index] = _kind[_count]


func _retire_outside() -> void:
	var index := 0
	while index < _count:
		if not _window.grow(_radius[index]).has_point(_position[index]):
			_stats.retired_outside += 1
			_remove(index)
		else:
			index += 1


func _source_in_window(source: Dictionary) -> bool:
	return _window.grow(float(source.radius)).has_point(source.position)


func _refuse(reason: String) -> bool:
	last_error = reason
	if _stats.has("refused"):
		_stats.refused += 1
	return false


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return _number(value) and float(value) == floorf(float(value)) and float(value) >= minimum and float(value) <= maximum


static func _valid_position(value: Vector2) -> bool:
	return value.is_finite() and absf(value.x) <= MAX_COORDINATE and absf(value.y) <= MAX_COORDINATE


static func _as_vector(value: Variant) -> Variant:
	if value is Vector2 and value.is_finite():
		return value
	if value is Array and value.size() == 2 and _number(value[0]) and _number(value[1]):
		var result := Vector2(float(value[0]), float(value[1]))
		if result.is_finite():
			return result
	return null


static func _kernel_integral(u: float, a: float) -> float:
	var u2 := u * u
	return a * a * u - (2.0 / 3.0) * a * u * u2 + 0.2 * u * u2 * u2


static func _next_random(seed: int) -> int:
	return ((seed + 1) * 48271) % 2147483647


static func _hash_source(id: String, seed: int, serial: int) -> int:
	var value := _next_random(seed ^ serial)
	for index: int in id.length():
		value = _next_random(value ^ id.unicode_at(index))
	return value


func snapshot_state() -> Dictionary:
	var sources: Array = []
	for id: String in _source_ids:
		var source: Dictionary = _sources[id].duplicate(true)
		source.position = [float(source.position.x),float(source.position.y)]
		source.velocity = [float(source.velocity.x),float(source.velocity.y)]
		sources.append(source)
	var particles: Array = []
	for index: int in _count:
		particles.append([int(_particle_id[index]),int(_kind[index]),
			float(_position[index].x),float(_position[index].y),float(_velocity[index].x),float(_velocity[index].y),
			float(_radius[index]),float(_mass[index]),float(_heat[index]),int(_age[index]),int(_ttl[index])])
	return {"version":1,"configuration":_state_configuration(_config),"tick":_tick,"serial":_serial,
		"focus":[float(_focus.x),float(_focus.y)],"sources":sources,"particles":particles}


static func _state_configuration(value: Dictionary) -> Dictionary:
	var result: Dictionary = value.duplicate(true)
	result.active_extent = [float(value.active_extent.x),float(value.active_extent.y)]
	return result


static func validate_state(state: Variant, accepted_configuration: Dictionary) -> String:
	if not state is Dictionary or state.size() != 7: return "plume state fields"
	for key: String in ["version","configuration","tick","serial","focus","sources","particles"]:
		if not state.has(key): return "plume state missing " + key
	if not _integer(state.version,1,1) or not _integer(state.tick,0,2147483646) \
		or not _integer(state.serial,0,9007199254740991): return "plume state version/tick/serial"
	if not StateValues.equivalent(state.configuration,_state_configuration(accepted_configuration)): return "plume state configuration differs"
	var focus_value: Variant = _as_vector(state.focus)
	if not focus_value is Vector2 or not _valid_position(focus_value): return "plume state focus"
	if not state.sources is Array or state.sources.size() > int(accepted_configuration.max_sources): return "plume state source capacity"
	if not state.particles is Array or state.particles.size() > int(accepted_configuration.capacity): return "plume state particle capacity"
	var identities: Dictionary = {}
	for source: Variant in state.sources:
		var problem: String = _validate_saved_source(source,int(state.tick))
		if not problem.is_empty(): return problem
		if identities.has(source.id): return "plume state duplicate source"
		identities[source.id] = true
	identities.clear()
	for particle: Variant in state.particles:
		if not particle is Array or particle.size() != 11: return "plume particle record fields"
		for value: Variant in particle:
			if not _number(value): return "plume particle finite values required"
		if not _integer(particle[0],1,int(state.serial)) or identities.has(int(particle[0])): return "plume particle identity"
		identities[int(particle[0])] = true
		if not _integer(particle[1],0,KINDS.size()-1): return "plume particle kind"
		if not _valid_position(Vector2(float(particle[2]),float(particle[3]))): return "plume particle position"
		if Vector2(float(particle[4]),float(particle[5])).length() > MAX_WIND + 0.001: return "plume particle velocity"
		if float(particle[6]) < 1.0 or float(particle[6]) > MAX_RADIUS \
			or float(particle[7]) < 0.0 or float(particle[7]) > 262144.0 \
			or float(particle[8]) < 0.0 or float(particle[8]) > 4.0: return "plume particle scalar range"
		if not _integer(particle[10],1,3600) or not _integer(particle[9],0,int(particle[10])-1): return "plume particle lifetime"
	return ""


static func _validate_saved_source(source: Variant, tick: int) -> String:
	if not source is Dictionary or source.size() != SOURCE_KEYS.size()+3: return "plume saved source fields"
	for key: String in SOURCE_KEYS + ["birth_tick","expires_tick","credit"]:
		if not source.has(key): return "plume saved source missing " + key
	if not source.id is String or source.id.is_empty() or source.id.length() > 64: return "plume saved source identity"
	if not source.kind is String or str(source.kind) not in KINDS: return "plume saved source kind"
	var source_position: Variant = _as_vector(source.position)
	var source_velocity: Variant = _as_vector(source.velocity)
	if not source_position is Vector2 or not _valid_position(source_position) \
		or not source_velocity is Vector2 or source_velocity.length() > MAX_WIND: return "plume saved source vectors"
	var limits: Dictionary = {"rate":[0.0,120.0],"radius":[1.0,64.0],"heat":[0.0,4.0],"amount":[0.001,64.0],"credit":[0.0,1.0]}
	for key: String in limits:
		if not _number(source[key]) or float(source[key]) < float(limits[key][0]) \
			or float(source[key]) > float(limits[key][1]): return "plume saved source range: " + key
	if float(source.rate) <= 0.0 or float(source.credit) >= 1.0: return "plume saved source emission credit/rate"
	if not _integer(source.lifetime_ticks,1,3600) or not _integer(source.puff_lifetime_ticks,1,3600) \
		or not _integer(source.burst,0,MAX_BURST) or not _integer(source.birth_tick,0,tick) \
		or not _integer(source.expires_tick,tick+1,2147487246): return "plume saved source clocks"
	if int(source.expires_tick) != int(source.birth_tick)+int(source.lifetime_ticks): return "plume saved source lifetime mismatch"
	return ""


func restore_state(state: Dictionary) -> bool:
	var problem: String = validate_state(state,_config)
	if not problem.is_empty(): return _refuse(problem)
	var next_sources: Dictionary = {}
	var next_ids: Array[String] = []
	for saved: Dictionary in state.sources:
		var source: Dictionary = saved.duplicate(true)
		source.position = _as_vector(saved.position)
		source.velocity = _as_vector(saved.velocity)
		next_sources[source.id] = source
		next_ids.append(str(source.id))
	next_ids.sort()
	for index: int in state.particles.size():
		var saved: Array = state.particles[index]
		_particle_id[index] = int(saved[0])
		_kind[index] = int(saved[1])
		_position[index] = Vector2(float(saved[2]),float(saved[3]))
		_velocity[index] = Vector2(float(saved[4]),float(saved[5]))
		_radius[index] = float(saved[6])
		_mass[index] = float(saved[7])
		_heat[index] = float(saved[8])
		_age[index] = int(saved[9])
		_ttl[index] = int(saved[10])
	_count = state.particles.size()
	_sources = next_sources
	_source_ids = next_ids
	_serial = int(state.serial)
	_tick = int(state.tick)
	_focus = _as_vector(state.focus)
	_window = Rect2(_focus-Vector2(_config.active_extent)*0.5,Vector2(_config.active_extent))
	for key: String in _stats: _stats[key] = 0
	last_error = ""
	return true
