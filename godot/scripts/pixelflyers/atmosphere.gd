class_name CyberPixelFlyersAtmosphere
extends RefCounted

# Analytic, sparse 2-D atmosphere in authored game units. +y is downward.
# No native-cell ownership, heat solver or compressible-fluid claim is implied.
# Sampling depends only on accepted configuration, position and semantic time.
const WindLab = preload("res://scripts/atmosphere_lab/wind_field.gd")
const VERSION: int = 1
const MAX_REGIONS: int = 16
const MAX_WIND: float = 320.0
const REGION_KEYS: Array[String] = ["id", "center", "radius", "wind", "updraft", "density_multiplier"]
const TRANSPORT_DEFAULTS: Dictionary = {"enabled": true, "cloud_cover": 0.22,
	"humidity": 0.30, "cloud_layer_fraction": 0.30, "cloud_depth_fraction": 0.22,
	"particle_capacity": 512}

var last_error: String = ""
var _config: Dictionary = default_config()
# Present only for the opt-in authored Wind Lab backend; old saves remain v1.
var _lab_field: Variant = null
var _legacy_time: float = -1.0
var _legacy_seed_phase: float = 0.0
var _legacy_phase: float = 0.0
var _legacy_gust := Vector2.ZERO


static func default_config() -> Dictionary:
	return {"version": VERSION, "seed": 1, "density": 1.0, "reference_y": 1024.0,
		"density_scale_height": 4096.0, "minimum_density": 0.08,
		"wind": [0.0, 0.0], "shear": [0.0, 0.0], "gust_amplitude": 0.0,
		"gust_period": 7.0, "turbulence": 0.0, "turbulence_scale": 128.0,
		"turbulence_period": 4.0, "regions": []}


static func preset(id: String, world_size: Vector2 = Vector2(8192, 1024)) -> Dictionary:
	var value: Dictionary = default_config()
	value.reference_y = world_size.y
	match id:
		"clear":
			pass
		"expedition", "thermal_frontier", "canyon", "archipelago", "storm_front", "stratos", "alpine_soaring","canyon_descent","thermal_archipelago","storm_corridor","industrial_airlift","mountain_wave":
			value = _expedition_preset(id, world_size)
		"lab_clear", "lab_headwind", "lab_tailwind", "lab_crosswind", "lab_gust_damage":
			# Presence of this key opts in; existing fields remain editable by the Lab sliders.
			value["lab_primitives"] = []
			match id:
				"lab_headwind": value.wind = [-20.0, 0.0]
				"lab_tailwind": value.wind = [20.0, 0.0]
				"lab_crosswind": value.wind = [0.0, 20.0]
				"lab_gust_damage":
					value.wind = [-12.0, 0.0]
					value.shear = [5.0, 0.0]
					value.turbulence = 9.0
					var gust: Dictionary = WindLab.make_primitive("gust", world_size * Vector2(0.12, 0.35), Vector2(240, 150), 45.0, "flight_gust")
					gust.direction = [-1.0, 0.0]
					gust.propagation = [36.0, 0.0]
					gust.lifetime_ticks = 300
					value.lab_primitives = [gust,
						WindLab.make_primitive("thermal", world_size * Vector2(0.35, 0.45), Vector2(130, 230), 48.0, "flight_thermal"),
						WindLab.make_primitive("downdraft", world_size * Vector2(0.65, 0.45), Vector2(130, 230), 35.0, "flight_downdraft")]
		"crosswind":
			value.wind = [28.0, 0.0]
			value.shear = [10.0, 0.0]
		"gusts":
			value.wind = [18.0, 0.0]
			value.gust_amplitude = 20.0
			value.turbulence = 5.0
		"thermals":
			value.wind = [8.0, 0.0]
			value.regions = [{"id": "thermal", "center": [world_size.x * 0.50, world_size.y * 0.55],
				"radius": [maxf(80.0, world_size.x * 0.08), world_size.y * 0.40],
				"wind": [0.0, 0.0], "updraft": 75.0, "density_multiplier": 0.96}]
		"storm":
			value.wind = [30.0, 5.0]
			value.gust_amplitude = 22.0
			value.turbulence = 28.0
			value.shear = [-25.0, 0.0]
			value.density = 1.12
		"shear":
			value.wind = [-10.0, 0.0]
			value.shear = [75.0, 0.0]
			value.turbulence = 9.0
		_:
			return {}
	return value


func configure(candidate: Dictionary) -> bool:
	var value: Dictionary = default_config()
	value.merge(candidate, true)
	last_error = validate(value)
	if not last_error.is_empty():
		return false
	value = canonical_configuration(value)
	var candidate_field: Variant = null
	if value.has("lab_primitives"):
		candidate_field = WindLab.new()
		if not candidate_field.configure(_lab_config(value)):
			last_error = candidate_field.last_error
			return false
	_config = value.duplicate(true)
	_lab_field = candidate_field
	_legacy_time = -1.0
	return true


func configuration() -> Dictionary:
	return _config.duplicate(true)


static func canonical_configuration(value: Dictionary) -> Dictionary:
	# These authored primitive arrays are always compiled to Vector2 before
	# they affect a sample. Store that same physical precision so JSON parsing
	# cannot leave a different unused float64 spelling of a float32 position.
	# Scalar coefficients and the legacy field remain untouched.
	var result: Dictionary = value.duplicate(true)
	for primitive: Dictionary in result.get("lab_primitives", []):
		for key: String in ["center", "radius", "direction", "propagation"]:
			var point: Vector2 = _vector(primitive[key])
			primitive[key] = [float(point.x), float(point.y)]
	return result


static func validate(value: Dictionary) -> String:
	var defaults: Dictionary = default_config()
	for key: Variant in value:
		if (not key is String and not key is StringName) or (not defaults.has(key) and key not in ["lab_primitives", "transport"]):
			return "unknown atmosphere field: " + str(key)
	for key: Variant in defaults:
		if not value.has(key):
			return "missing atmosphere field: " + str(key)
	if not _number(value.version) or float(value.version) != VERSION:
		return "atmosphere version"
	if not _number(value.seed) or float(value.seed) != floorf(float(value.seed)) or absf(float(value.seed)) > 2147483647.0:
		return "atmosphere seed"
	var limits: Dictionary = {"density": [0.0, 4.0], "reference_y": [-100000.0, 100000.0],
		"density_scale_height": [1.0, 1000000.0], "minimum_density": [0.0, 4.0],
		"gust_amplitude": [0.0, 160.0], "gust_period": [0.2, 3600.0],
		"turbulence": [0.0, 160.0], "turbulence_scale": [1.0, 100000.0],
		"turbulence_period": [0.1, 3600.0]}
	for key: String in limits:
		if not _number(value[key]) or float(value[key]) < float(limits[key][0]) or float(value[key]) > float(limits[key][1]):
			return "atmosphere range: " + key
	if float(value.minimum_density) > float(value.density):
		return "minimum density exceeds reference density"
	if not _pair(value.wind, MAX_WIND) or not _pair(value.shear, MAX_WIND):
		return "atmosphere wind/shear"
	if not value.regions is Array or value.regions.size() > MAX_REGIONS:
		return "atmosphere region capacity"
	var ids: Dictionary = {}
	for region: Variant in value.regions:
		if not region is Dictionary or region.size() != REGION_KEYS.size():
			return "atmosphere region fields"
		for key: String in REGION_KEYS:
			if not region.has(key):
				return "missing atmosphere region field: " + key
		if not region.id is String or region.id.is_empty() or region.id.length() > 64 or ids.has(region.id):
			return "atmosphere region identity"
		ids[region.id] = true
		if not _pair(region.center, 100000.0) or not _pair(region.radius, 100000.0) \
			or float(region.radius[0]) < 1.0 or float(region.radius[1]) < 1.0 or not _pair(region.wind, MAX_WIND):
			return "atmosphere region geometry"
		if not _number(region.updraft) or absf(float(region.updraft)) > MAX_WIND:
			return "atmosphere region updraft"
		if not _number(region.density_multiplier) or float(region.density_multiplier) < 0.1 or float(region.density_multiplier) > 4.0:
			return "atmosphere region density"
	if value.has("lab_primitives"):
		# Do not double-apply the old gust and region terms, or silently drop them.
		if float(value.gust_amplitude) != 0.0 or not value.regions.is_empty():
			return "lab wind cannot combine legacy gust/region terms"
		var field = WindLab.new()
		if not field.configure(_lab_config(value)):
			return str(field.last_error)
	if value.has("transport"):
		var transport_error: String = validate_transport(value.transport)
		if not transport_error.is_empty(): return transport_error
	return ""


static func transport_config(value: Dictionary) -> Dictionary:
	var result: Dictionary = TRANSPORT_DEFAULTS.duplicate(true)
	# Existing v1 aerodynamic configurations did not request a transported
	# environment. Keep their light analytical baseline; new expedition presets
	# author this dictionary explicitly, and explicit enabled saves retain it.
	if not value.has("transport"): result.enabled = false
	elif value.transport is Dictionary: result.merge(value.transport, true)
	return result


static func validate_transport(candidate: Variant) -> String:
	if not candidate is Dictionary: return "atmosphere transport must be a dictionary"
	for key: Variant in candidate:
		if (not key is String and not key is StringName) or not TRANSPORT_DEFAULTS.has(key): return "unknown atmosphere transport field: " + str(key)
	var value: Dictionary = TRANSPORT_DEFAULTS.duplicate(true)
	value.merge(candidate, true)
	if not value.enabled is bool: return "atmosphere transport enabled must be boolean"
	for key: String in ["cloud_cover", "humidity", "cloud_layer_fraction", "cloud_depth_fraction"]:
		if not _number(value[key]): return "nonfinite atmosphere transport field: " + key
	if float(value.cloud_cover) < 0.0 or float(value.cloud_cover) > 3.0: return "atmosphere cloud cover range"
	if float(value.humidity) < 0.0 or float(value.humidity) > 2.0: return "atmosphere humidity range"
	if float(value.cloud_layer_fraction) < 0.0 or float(value.cloud_layer_fraction) > 1.0: return "atmosphere cloud layer range"
	if float(value.cloud_depth_fraction) < 0.02 or float(value.cloud_depth_fraction) > 1.0: return "atmosphere cloud depth range"
	if not _number(value.particle_capacity) or float(value.particle_capacity) != floorf(float(value.particle_capacity)) \
		or int(value.particle_capacity) < 1 or int(value.particle_capacity) > 2048: return "atmosphere particle capacity"
	return ""


static func _expedition_preset(id: String, world_size: Vector2) -> Dictionary:
	var value: Dictionary = default_config()
	value.reference_y = world_size.y
	value.lab_primitives = []
	value.transport = TRANSPORT_DEFAULTS.duplicate(true)
	value.wind = [14.0, 0.0]
	value.shear = [9.0, 0.0]
	value.turbulence = 3.5
	value.turbulence_scale = 220.0
	value.turbulence_period = 13.0
	var primitives: Array = value.lab_primitives
	match id:
		"expedition":
			for index: int in 5:
				var center := Vector2(world_size.x * (0.18 + 0.15 * index), world_size.y * 0.63)
				primitives.append(WindLab.make_primitive("thermal", center, Vector2(150, world_size.y * 0.40), 34.0 + index * 4.0, "expedition-thermal-" + str(index)))
			primitives.append(WindLab.make_primitive("ridge", world_size * Vector2(0.53, 0.73), Vector2(420, 220), 28.0, "expedition-ridge"))
		"thermal_frontier":
			value.wind = [11.0, 0.0]
			value.turbulence = 2.0
			value.transport.cloud_cover = 0.35
			for index: int in 7:
				var center := Vector2(world_size.x * (0.10 + 0.13 * index), world_size.y * (0.56 + 0.04 * sin(float(index))))
				primitives.append(WindLab.make_primitive("thermal", center, Vector2(155, world_size.y * 0.45), 42.0 + 3.0 * index, "frontier-thermal-" + str(index)))
			primitives.append(WindLab.make_primitive("downdraft", world_size * Vector2(0.57, 0.48), Vector2(170, world_size.y * 0.40), 24.0, "frontier-sink"))
		"canyon":
			value.wind = [22.0, 0.0]
			value.turbulence = 6.0
			value.transport.cloud_cover = 0.16
			for index: int in 4:
				primitives.append(WindLab.make_primitive("valley", world_size * Vector2(0.20 + index * 0.20, 0.63), Vector2(420, 160), 22.0, "canyon-corridor-" + str(index)))
				primitives.append(WindLab.make_primitive("ridge", world_size * Vector2(0.15 + index * 0.22, 0.56), Vector2(190, 160), 24.0, "canyon-ridge-" + str(index)))
		"archipelago":
			value.wind = [18.0, 0.0]
			value.transport.cloud_cover = 0.40
			value.transport.humidity = 0.55
			for index: int in 4:
				primitives.append(WindLab.make_primitive("sea_breeze", world_size * Vector2(0.17 + index * 0.22, 0.76), Vector2(410, 190), 22.0, "island-breeze-" + str(index)))
		"storm_front":
			value.wind = [32.0, 0.0]
			value.shear = [-28.0, 3.0]
			value.turbulence = 18.0
			value.transport.cloud_cover = 1.10
			value.transport.humidity = 0.90
			value.transport.cloud_depth_fraction = 0.48
			for index: int in 4:
				var gust: Dictionary = WindLab.make_primitive("gust", world_size * Vector2(0.10 + index * 0.23, 0.42), Vector2(440, world_size.y * 0.45), 50.0, "storm-gust-" + str(index))
				gust.propagation = [34.0, 0.0]
				gust.lifetime_ticks = 3600
				gust.start_tick = index * 300
				primitives.append(gust)
			primitives.append(WindLab.make_primitive("downdraft", world_size * Vector2(0.61, 0.48), Vector2(200, world_size.y * 0.40), 42.0, "storm-sink"))
		"alpine_soaring":
			value.wind = [35.0,0.0]
			value.shear = [12.0,0.0]
			for ridge: Array in [[0.25,0.09],[0.51,0.11],[0.79,0.09]]:
				primitives.append(WindLab.make_primitive("ridge",world_size*Vector2(ridge[0],0.92),world_size*Vector2(ridge[1],0.60),38.0,"alpine-ridge-"+str(primitives.size())))
		"canyon_descent":
			value.wind = [18.0,0.0]
			value.turbulence = 5.0
			for index: int in 5:
				primitives.append(WindLab.make_primitive("valley",world_size*Vector2(0.12+0.18*index,0.32+0.12*index),world_size*Vector2(0.11,0.15),24.0,"descent-flow-"+str(index)))
		"thermal_archipelago":
			value.wind = [15.0,0.0]
			value.transport.humidity = 0.65
			value.transport.cloud_cover = 0.55
			for x: float in [0.095,0.335,0.59,0.875]:
				primitives.append(WindLab.make_primitive("thermal",world_size*Vector2(x,0.55),world_size*Vector2(0.045,0.39),48.0,"island-lift-"+str(primitives.size())))
			for x: float in [0.21,0.465,0.725]:
				primitives.append(WindLab.make_primitive("sea_breeze",world_size*Vector2(x,0.78),world_size*Vector2(0.07,0.20),26.0,"sea-flow-"+str(primitives.size())))
		"storm_corridor":
			value.wind = [28.0,0.0]
			value.shear = [-38.0,4.0]
			value.turbulence = 24.0
			value.transport.cloud_cover = 1.3
			value.transport.humidity = 0.90
			for index: int in 3:
				var gust: Dictionary = WindLab.make_primitive("gust",world_size*Vector2(0.16+index*0.27,0.43),world_size*Vector2(0.075,0.35),60.0,"corridor-front-"+str(index))
				gust.propagation = [20.0,0.0]
				gust.lifetime_ticks = 3600
				primitives.append(gust)
			for x: float in [0.33,0.62,0.79]:
				primitives.append(WindLab.make_primitive("downdraft",world_size*Vector2(x,0.44),world_size*Vector2(0.045,0.32),45.0,"corridor-sink-"+str(primitives.size())))
		"industrial_airlift":
			value.wind = [-10.0,0.0]
			value.turbulence = 4.0
			for x: float in [0.44,0.57,0.71]:
				primitives.append(WindLab.make_primitive("canopy",world_size*Vector2(x,0.66),world_size*Vector2(0.038,0.18),35.0,"tower-wake-"+str(primitives.size())))
		"mountain_wave":
			value.wind = [36.0,0.0]
			value.shear = [20.0,0.0]
			value.transport.cloud_cover = 0.70
			for x: float in [0.39,0.75]:
				primitives.append(WindLab.make_primitive("mountain_wave",world_size*Vector2(x,0.30),world_size*Vector2(0.20,0.27),62.0,"mountain-wave-"+str(primitives.size())))
		"stratos":
			value.wind = [6.0, 0.0]
			value.shear = [30.0, 0.0]
			value.transport.cloud_cover = 0.65
			value.transport.cloud_layer_fraction = 0.43
			value.transport.cloud_depth_fraction = 0.18
			for index: int in 4:
				primitives.append(WindLab.make_primitive("thermal", world_size * Vector2(0.24 + 0.17 * sin(float(index)), 0.80 - index * 0.21), Vector2(230, world_size.y * 0.25), 55.0, "stratos-lift-" + str(index)))
	return value


static func _lab_config(value: Dictionary) -> Dictionary:
	return {"seed": value.seed, "prevailing": value.wind, "shear": value.shear,
		"reference_y": value.reference_y, "density": value.density,
		"density_scale_height": value.density_scale_height, "minimum_density": value.minimum_density,
		"turbulence": value.turbulence, "turbulence_scale": value.turbulence_scale,
		"turbulence_period_ticks": roundi(float(value.turbulence_period) * WindLab.HZ),
		"primitives": value.lab_primitives}


func _sample_lab(position: Vector2, seconds: float, start_usec: int) -> Dictionary:
	# The caller's shared semantic weather seconds are authoritative. The donor uses 30 Hz.
	# Interpolate adjacent samples; never advance a second simulation clock.
	var clock: float = seconds * WindLab.HZ
	if not is_finite(clock) or clock > float(WindLab.MAX_TICK):
		return {"valid": false, "reason": "lab wind semantic time outside admitted range",
			"wind": Vector2.ZERO, "density": 0.0, "field_samples": 0}
	var tick: int = floori(clock)
	var weight: float = clock - float(tick)
	var left: Dictionary = _lab_field.sample(position, tick)
	if not bool(left.valid):
		return left
	var right: Dictionary = left
	var count: int = 1
	if weight > 0.0:
		right = _lab_field.sample(position, tick + 1)
		count = 2
		if not bool(right.valid):
			return right
	var wind: Vector2 = Vector2(left.wind).lerp(Vector2(right.wind), weight)
	var turbulence: Vector2 = Vector2(left.turbulence_vector).lerp(Vector2(right.turbulence_vector), weight)
	# Do not invent a per-source decomposition that the donor query does not return.
	return {"valid": true, "reason": "", "backend": "wind_lab", "wind": wind,
		"density": lerpf(float(left.density), float(right.density), weight),
		"altitude": float(left.altitude), "vertical_flow": -wind.y, "turbulence": turbulence,
		"temperature_proxy": lerpf(float(left.temperature_proxy), float(right.temperature_proxy), weight),
		"humidity_proxy": lerpf(float(left.humidity_proxy), float(right.humidity_proxy), weight),
		"wind_limited": wind.length() >= MAX_WIND - 0.001,
		"field_tick": tick, "field_samples": count, "field_fraction": weight,
		"sample_usec": Time.get_ticks_usec() - start_usec}


func velocity(position: Vector2, time_seconds: float) -> Vector2:
	# Transport-only query avoids building density/telemetry dictionaries for
	# every cache vertex. Mechanical air samples retain the full value contract.
	if not position.is_finite() or not is_finite(time_seconds) or time_seconds < 0.0:
		return Vector2.ZERO
	if _lab_field == null: return Vector2(sample(position, time_seconds).wind)
	var clock: float = time_seconds * WindLab.HZ
	if not is_finite(clock) or clock > float(WindLab.MAX_TICK): return Vector2.ZERO
	var tick: int = floori(clock)
	var fraction: float = clock - tick
	var result: Vector2 = _lab_field.velocity(position, tick)
	if fraction > 0.0: result = result.lerp(_lab_field.velocity(position, tick + 1), fraction)
	return result


func sample(position: Vector2, time_seconds: float) -> Dictionary:
	var start_usec: int = Time.get_ticks_usec()
	if not position.is_finite() or not is_finite(time_seconds) or time_seconds < 0.0:
		return {"valid": false, "reason": "invalid atmosphere sample", "density": 0.0,
			"wind": Vector2.ZERO, "thermal": Vector2.ZERO, "turbulence": Vector2.ZERO,
			"gust": Vector2.ZERO, "regions_sampled": 0, "sample_usec": Time.get_ticks_usec() - start_usec}
	if _lab_field != null:
		return _sample_lab(position, time_seconds, start_usec)
	# Clamp altitude before exp so even finite but very distant debug samples
	# cannot overflow; density describes air, never aircraft inertial mass.
	var altitude: float = float(_config.reference_y) - float(position.y)
	var density: float = clampf(float(_config.density) * exp(clampf(-altitude / float(_config.density_scale_height), -80.0, 8.0)),
		float(_config.minimum_density), 4.0)
	var wind: Vector2 = _vector(_config.wind) + _vector(_config.shear) * clampf(altitude / 1024.0, -4.0, 4.0)
	# COM and surface queries at the same completed host time share only
	# position-independent terms. A retune invalidates even at equal time;
	# backward/debug samples simply recompute. No spatial approximation.
	if time_seconds != _legacy_time:
		_legacy_seed_phase = fposmod(float(_config.seed) * 0.6180339887498948, 1.0) * TAU
		var gust_phase: float = fposmod(time_seconds, float(_config.gust_period)) / float(_config.gust_period) * TAU + _legacy_seed_phase
		_legacy_gust = Vector2(sin(gust_phase), 0.23 * sin(gust_phase * 2.0 + 0.7)) * float(_config.gust_amplitude)
		_legacy_phase = fposmod(time_seconds, float(_config.turbulence_period) * 11.0) / float(_config.turbulence_period) * TAU
		_legacy_time = time_seconds
	var seed_phase: float = _legacy_seed_phase
	var gust: Vector2 = _legacy_gust
	var space_scale: float = float(_config.turbulence_scale)
	var phase: float = _legacy_phase
	# Two bounded, deterministic waves. The integer frequency relationship
	# keeps the wrapped time phase continuous; no RNG or tick-local impulses.
	var x_phase: float = fposmod(float(position.x) / space_scale, TAU)
	var y_phase: float = fposmod(float(position.y) / space_scale, TAU)
	var turbulence := Vector2(sin(x_phase + y_phase + phase + seed_phase),
		cos(x_phase * 2.0 - y_phase + phase * 2.0 + seed_phase)) * float(_config.turbulence) * 0.7071067811865476
	var thermal := Vector2.ZERO
	var local_wind := Vector2.ZERO
	var active_regions: int = 0
	for region: Dictionary in _config.regions:
		var radial: Vector2 = (position - _vector(region.center)) / _vector(region.radius)
		var radius_squared: float = float(radial.x) * float(radial.x) + float(radial.y) * float(radial.y)
		if radius_squared >= 1.0:
			continue
		# C1 edge: field and first spatial derivative vanish at the ellipse.
		var weight: float = pow(1.0 - radius_squared, 2.0)
		local_wind += _vector(region.wind) * weight
		thermal.y -= float(region.updraft) * weight
		density *= lerpf(1.0, float(region.density_multiplier), weight)
		active_regions += 1
	wind = (wind + gust + turbulence + thermal + local_wind).limit_length(MAX_WIND)
	return {"valid": true, "reason": "", "density": clampf(density, 0.0, 4.0),
		"wind": wind, "thermal": thermal, "turbulence": turbulence, "gust": gust,
		"regional_wind": local_wind, "altitude": altitude, "regions_sampled": _config.regions.size(),
		"active_regions": active_regions, "wind_limited": (wind.length() >= MAX_WIND - 0.001),
		"sample_usec": Time.get_ticks_usec() - start_usec}


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func _pair(value: Variant, maximum: float) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1]) \
		and absf(float(value[0])) <= maximum and absf(float(value[1])) <= maximum


static func _vector(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))
