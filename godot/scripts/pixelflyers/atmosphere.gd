class_name CyberPixelFlyersAtmosphere
extends RefCounted

# Analytic, sparse 2-D atmosphere in authored game units. +y is downward.
# No native-cell ownership, heat solver or compressible-fluid claim is implied.
# Sampling depends only on accepted configuration, position and semantic time.
const VERSION: int = 1
const MAX_REGIONS: int = 16
const MAX_WIND: float = 320.0
const REGION_KEYS: Array[String] = ["id", "center", "radius", "wind", "updraft", "density_multiplier"]

var last_error: String = ""
var _config: Dictionary = default_config()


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
	_config = value.duplicate(true)
	return true


func configuration() -> Dictionary:
	return _config.duplicate(true)


static func validate(value: Dictionary) -> String:
	var defaults: Dictionary = default_config()
	for key: Variant in value:
		if not key is String or not defaults.has(key):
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
	return ""


func sample(position: Vector2, time_seconds: float) -> Dictionary:
	var start_usec: int = Time.get_ticks_usec()
	if not position.is_finite() or not is_finite(time_seconds) or time_seconds < 0.0:
		return {"valid": false, "reason": "invalid atmosphere sample", "density": 0.0,
			"wind": Vector2.ZERO, "thermal": Vector2.ZERO, "turbulence": Vector2.ZERO,
			"gust": Vector2.ZERO, "regions_sampled": 0, "sample_usec": Time.get_ticks_usec() - start_usec}
	# Clamp altitude before exp so even finite but very distant debug samples
	# cannot overflow; density describes air, never aircraft inertial mass.
	var altitude: float = float(_config.reference_y) - float(position.y)
	var density: float = clampf(float(_config.density) * exp(clampf(-altitude / float(_config.density_scale_height), -80.0, 8.0)),
		float(_config.minimum_density), 4.0)
	var wind: Vector2 = _vector(_config.wind) + _vector(_config.shear) * clampf(altitude / 1024.0, -4.0, 4.0)
	var seed_phase: float = fposmod(float(_config.seed) * 0.6180339887498948, 1.0) * TAU
	var gust_phase: float = fposmod(time_seconds, float(_config.gust_period)) / float(_config.gust_period) * TAU + seed_phase
	var gust := Vector2(sin(gust_phase), 0.23 * sin(gust_phase * 2.0 + 0.7)) * float(_config.gust_amplitude)
	var space_scale: float = float(_config.turbulence_scale)
	var phase: float = fposmod(time_seconds, float(_config.turbulence_period) * 11.0) / float(_config.turbulence_period) * TAU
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
