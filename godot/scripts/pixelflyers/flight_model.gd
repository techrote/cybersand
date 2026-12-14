class_name CyberPixelFlyersFlightModel
extends RefCounted

# Planar, bounded flight forces in authored mass * cell / second^2.
# The owner applies returned forces to the real Rapier body; this helper never
# owns a body, changes transforms, writes velocity or accesses native cells.
# Surface offsets in the result are WORLD vectors relative to BODY ORIGIN.
# total_torque is about the actual COM; control_torque excludes offset torque.
const VERSION: int = 1
const MAX_SURFACES: int = 16
const MODELS: Array[String] = ["thrust", "lumped", "surfaces"]
const ASSISTANCE: Array[String] = ["manual", "attitude", "velocity", "hover", "altitude", "glide"]
const GLIDE_ASSIST_REFERENCE_SPEED: float = 80.0
const OPTIONAL_PROFILE_KEYS: Array[String] = ["assistance_scale", "manual_aero_control_speed", "separate_drag_centers"]
const CONTINUATION_KEYS: Array[String] = ["version", "thrust_level", "boost_remaining", "boost_cooldown", "assist_mode", "assist_angle", "assist_altitude"]
const CONTROL_KEYS: Array[String] = ["thrust", "torque", "pump", "unweight", "brace", "boost", "airbrake", "flaps", "glide", "trim", "assistance", "target_velocity", "target_altitude", "powered"]
const SURFACE_KEYS: Array[String] = ["id", "offset", "area", "incidence", "lift_slope", "camber", "drag_coefficient", "induced_drag", "stall_angle"]
const LIMITS: Dictionary = {
	"gravity": [0.0, 500.0], "max_thrust": [0.0, 1000000.0], "reverse_ratio": [0.0, 1.0],
	"torque": [0.0, 1000000.0], "max_acceleration": [1.0, 2400.0], "max_angular_acceleration": [0.1, 160.0],
	"thrust_response_seconds": [0.001, 5.0], "angular_damping": [0.0, 20.0],
	"body_drag_area": [0.0, 4096.0], "body_drag_coefficient": [0.0, 8.0],
	"aero_scale": [0.0, 0.1], "wing_area": [0.0, 4096.0], "lift_slope": [0.0, 12.0],
	"camber": [-2.0, 2.0], "drag_coefficient": [0.0, 8.0], "induced_drag": [0.0, 4.0],
	"stall_angle": [0.05, 1.2], "stall_transition": [0.01, 1.2], "post_stall_drag": [0.0, 8.0],
	"pump_multiplier": [1.0, 4.0], "unweight_multiplier": [0.0, 1.0],
	"brace_damping": [0.0, 40.0], "boost_multiplier": [1.0, 5.0], "boost_duration": [0.02, 4.0],
	"boost_cooldown": [0.02, 30.0], "airbrake_drag": [0.0, 8.0], "flap_lift": [-1.0, 2.0],
	"flap_drag": [0.0, 4.0], "trim_angle": [0.0, 0.35],
	"assist_strength": [0.0, 100.0], "assist_damping": [0.0, 40.0],
	"assistance_scale": [0.0, 1.0], "manual_aero_control_speed": [0.0, 2400.0], "separate_drag_centers": [0.0, 1.0],
	"assist_velocity_response": [0.05, 5.0], "assist_altitude_response": [0.1, 10.0],
	"assist_turn_rate": [0.0, 6.0]}

var last_error: String = ""
var _profile: Dictionary = {}
var _thrust_level: float = 0.0
var _boost_remaining: float = 0.0
var _boost_cooldown: float = 0.0
var _boost_held: bool = false
var _assist_mode: String = "manual"
var _assist_angle: float = 0.0
var _assist_altitude: float = 0.0


static func default_profile(model: String = "thrust") -> Dictionary:
	return {"version": VERSION, "model": model, "gravity": 156.0,
		"thrust_axis": [0.0, -1.0] if model == "thrust" else [1.0, 0.0],
		"thrust_offset": [0.0, 0.0], "max_thrust": 640.0, "reverse_ratio": 0.25,
		"torque": 600.0, "max_acceleration": 900.0, "max_angular_acceleration": 60.0,
		"thrust_response_seconds": 0.07, "angular_damping": 0.3,
		"body_drag_area": 8.0, "body_drag_coefficient": 0.20, "aero_scale": 0.002,
		"wing_area": 32.0, "wing_offset": [0.0, 0.0], "lumped_at_center_of_mass": true, "lift_slope": 4.5, "camber": 0.18,
		"drag_coefficient": 0.035, "induced_drag": 0.08,
		"stall_angle": 0.29, "stall_transition": 0.22, "post_stall_drag": 1.6,
		"pump_multiplier": 2.0, "unweight_multiplier": 0.2, "brace_damping": 5.0,
		"boost_multiplier": 2.0, "boost_duration": 0.35, "boost_cooldown": 1.3,
		"airbrake_drag": 1.2, "flap_lift": 0.35, "flap_drag": 0.12, "trim_angle": 0.12,
		"assistance": "manual", "assistance_scale": 1.0, "manual_aero_control_speed": 0.0, "separate_drag_centers": 0.0, "assist_strength": 14.0, "assist_damping": 7.0,
		"assist_velocity_response": 0.6, "assist_altitude_response": 1.5, "assist_turn_rate": 1.5,
		"surfaces": [
			{"id": "main_wing", "offset": [0.0, 0.0], "area": 28.0, "incidence": 0.03,
				"lift_slope": 4.5, "camber": 0.18, "drag_coefficient": 0.035, "induced_drag": 0.08, "stall_angle": 0.29},
			{"id": "tail", "offset": [-8.0, 0.0], "area": 5.0, "incidence": 0.08,
				"lift_slope": 3.2, "camber": 0.0, "drag_coefficient": 0.025, "induced_drag": 0.06, "stall_angle": 0.34}]}


func configure(candidate: Dictionary) -> bool:
	var value: Dictionary = default_profile(str(candidate.get("model", "thrust")))
	value.merge(candidate, true)
	last_error = validate(value)
	if not last_error.is_empty():
		return false
	_profile = value.duplicate(true)
	reset()
	return true


func configuration() -> Dictionary:
	return _profile.duplicate(true)


func reset() -> void:
	_thrust_level = 0.0
	_boost_remaining = 0.0
	_boost_cooldown = 0.0
	_boost_held = false
	_assist_mode = "manual"
	_assist_angle = 0.0
	_assist_altitude = 0.0


func cancel() -> void:
	# Pause/focus/menu/destruction calls this; no held control survives cancel.
	reset()


func continuation_state() -> Dictionary:
	# Physical actuator response and controller targets, never held input or a
	# solver handle. The application decides which reconstruction may retain it.
	return {"version": 1, "thrust_level": _thrust_level,
		"boost_remaining": _boost_remaining, "boost_cooldown": _boost_cooldown,
		"assist_mode": _assist_mode, "assist_angle": _assist_angle, "assist_altitude": _assist_altitude}


static func validate_continuation(value: Variant, profile: Dictionary) -> String:
	if not value is Dictionary or value.size() != CONTINUATION_KEYS.size():
		return "actuator continuation fields"
	for key: Variant in value:
		if key not in CONTINUATION_KEYS:
			return "unknown actuator continuation field"
	if not _number(value.get("version")) or float(value.version) != 1.0:
		return "actuator continuation version"
	if not validate(profile).is_empty():
		return "actuator continuation requires a valid flight profile"
	var limits: Dictionary = {"thrust_level": [-float(profile.reverse_ratio), 1.0],
		"boost_remaining": [0.0, float(profile.boost_duration)],
		"boost_cooldown": [0.0, float(profile.boost_cooldown) + float(profile.boost_duration)],
		"assist_angle": [-PI, PI], "assist_altitude": [-1000000000.0, 1000000000.0]}
	for key: String in limits:
		if not _number(value.get(key)) or float(value[key]) < float(limits[key][0]) or float(value[key]) > float(limits[key][1]):
			return "actuator continuation range: " + key
	if float(value.boost_cooldown) < float(value.boost_remaining):
		return "actuator cooldown precedes active boost"
	if not value.get("assist_mode") is String or value.assist_mode not in ASSISTANCE:
		return "actuator continuation assistance mode"
	return ""


func restore_continuation(value: Dictionary) -> bool:
	last_error = validate_continuation(value, _profile)
	if not last_error.is_empty():
		return false
	_thrust_level = float(value.thrust_level)
	_boost_remaining = float(value.boost_remaining)
	_boost_cooldown = float(value.boost_cooldown)
	_assist_mode = str(value.assist_mode)
	_assist_angle = float(value.assist_angle)
	_assist_altitude = float(value.assist_altitude)
	_boost_held = false
	return true


func _prepare_geometry(motion: Dictionary, material: Dictionary, surface_data: Array, regions: Dictionary) -> Array:
	var result: Array = []
	var angle: float = wrapf(float(motion.angle), -PI, PI)
	for surface: Dictionary in surface_data:
		var row: Dictionary = _surface_geometry(surface, motion, material, regions)
		row.offset = Vector2(row.center).rotated(angle)
		row.drag_offset = row.offset if row.drag_center==row.center else Vector2(row.drag_center).rotated(angle)
		result.append(row)
	return result


func sampling_points(motion: Dictionary, material: Dictionary = {}) -> Array:
	if not _validate_inputs(motion, {}, 1.0 / 60.0, material).is_empty():
		return []
	var surface_data: Array = _surfaces()
	var geometry: Array = _prepare_geometry(motion,material,surface_data,_material_surfaces(material))
	var result: Array = []
	for index: int in surface_data.size():
		var row: Dictionary = geometry[index]
		var point: Dictionary = {"id":str(surface_data[index].id),"position":Vector2(motion.position)+Vector2(row.offset),"offset":row.offset}
		if row.drag_offset != row.offset:
			point.drag_position = Vector2(motion.position)+Vector2(row.drag_offset)
			point.drag_offset = row.drag_offset
		result.append(point)
	return result


static func validate(value: Dictionary) -> String:
	var defaults: Dictionary = default_profile()
	for key: Variant in value:
		if not key is String or not defaults.has(key):
			return "unknown flight field: " + str(key)
	for key: Variant in defaults:
		if not value.has(key) and key not in OPTIONAL_PROFILE_KEYS:
			return "missing flight field: " + str(key)
	if not _number(value.version) or float(value.version) != VERSION or value.model not in MODELS:
		return "flight version/model"
	for key: String in LIMITS:
		var number: Variant = value.get(key, defaults[key])
		if not _number(number) or float(number) < float(LIMITS[key][0]) or float(number) > float(LIMITS[key][1]):
			return "flight range: " + key
	for key: String in ["thrust_axis", "thrust_offset", "wing_offset"]:
		if not _pair(value[key], 256.0):
			return "flight vector: " + key
	if _vector(value.thrust_axis).length() < 0.01:
		return "flight thrust axis is zero"
	if float(value.get("separate_drag_centers",0.0)) not in [0.0,1.0]:
		return "separate drag centers must be 0 or 1"
	if not value.lumped_at_center_of_mass is bool:
		return "lumped force-center policy"
	if value.assistance not in ASSISTANCE:
		return "flight assistance"
	if not value.surfaces is Array or value.surfaces.size() > MAX_SURFACES or (value.model == "surfaces" and value.surfaces.is_empty()):
		return "flight surface capacity"
	var ids: Dictionary = {}
	for surface: Variant in value.surfaces:
		if not surface is Dictionary or surface.size() != SURFACE_KEYS.size():
			return "surface fields"
		for key: String in SURFACE_KEYS:
			if not surface.has(key):
				return "missing surface field: " + key
		if not surface.id is String or surface.id.is_empty() or surface.id.length() > 64 or ids.has(surface.id):
			return "surface identity"
		ids[surface.id] = true
		if not _pair(surface.offset, 256.0) or not _number(surface.area) or float(surface.area) <= 0.0 or float(surface.area) > 4096.0:
			return "surface geometry"
		if not _number(surface.incidence) or absf(float(surface.incidence)) > 0.7:
			return "surface incidence"
		for key: String in ["lift_slope", "camber", "drag_coefficient", "induced_drag", "stall_angle"]:
			if not _number(surface[key]) or float(surface[key]) < float(LIMITS[key][0]) or float(surface[key]) > float(LIMITS[key][1]):
				return "surface range: " + key
	return ""


func advance(motion: Dictionary, controls: Dictionary, atmosphere: Dictionary,
		dt: float, material: Dictionary = {}) -> Dictionary:
	var start_usec: int = Time.get_ticks_usec()
	var invalid: String = _validate_inputs(motion,controls,dt,material)
	if not invalid.is_empty():
		reset()
		return _empty(invalid,start_usec)
	var surface_data: Array = _surfaces()
	var regions: Dictionary = _material_surfaces(material)
	var geometry: Array = _prepare_geometry(motion,material,surface_data,regions)
	invalid = _validate_atmosphere(atmosphere,surface_data,geometry)
	if not invalid.is_empty():
		reset()
		return _empty(invalid,start_usec)
	return _advance_validated(motion,controls,atmosphere,dt,material,start_usec,surface_data,regions,geometry)


func advance_sampled(motion: Dictionary, controls: Dictionary, sampler: Callable,
		dt: float, material: Dictionary = {}) -> Dictionary:
	# Ordinary rig supplies a synchronous main-thread value sampler. No
	# prepared geometry survives this call, crosses a generation boundary,
	# or bypasses validation. Every force and sample uses the same offsets.
	var start_usec: int = Time.get_ticks_usec()
	var invalid: String = _validate_inputs(motion,controls,dt,material)
	if not invalid.is_empty() or not sampler.is_valid():
		reset()
		return {"atmosphere":{},"forces":_empty(invalid if not invalid.is_empty() else "invalid sampler",start_usec)}
	var surface_data: Array = _surfaces()
	var regions: Dictionary = _material_surfaces(material)
	var geometry: Array = _prepare_geometry(motion,material,surface_data,regions)
	var preparation_usec: int = Time.get_ticks_usec()-start_usec
	var center: Vector2 = Vector2(motion.position)+Vector2(motion.get("center_of_mass",Vector2.ZERO)).rotated(float(motion.angle))
	var atmosphere: Variant = sampler.call(center)
	if not atmosphere is Dictionary:
		reset()
		return {"atmosphere":{},"forces":_empty("invalid central sampler receipt",start_usec)}
	var surface_samples: Array = []
	for index: int in surface_data.size():
		var row: Dictionary = geometry[index]
		var sample: Variant = sampler.call(Vector2(motion.position)+Vector2(row.offset))
		if not sample is Dictionary:
			reset()
			return {"atmosphere":atmosphere,"forces":_empty("invalid surface sampler receipt",start_usec)}
		sample["id"] = str(surface_data[index].id)
		if row.drag_offset != row.offset:
			sample["drag_sample"] = sampler.call(Vector2(motion.position)+Vector2(row.drag_offset))
		surface_samples.append(sample)
	if not surface_samples.is_empty(): atmosphere["surface_samples"] = surface_samples
	var sampling_usec: int = Time.get_ticks_usec()-start_usec-preparation_usec
	# Preserve aerodynamic_usec as preparation/validation/force cost, not
	# the time spent inside the external atmospheric sampler.
	start_usec = Time.get_ticks_usec()-preparation_usec
	invalid = _validate_atmosphere(atmosphere,surface_data,geometry)
	if not invalid.is_empty():
		reset()
		return {"atmosphere":atmosphere,"forces":_empty(invalid,start_usec)}
	return {"atmosphere":atmosphere,"forces":_advance_validated(motion,controls,atmosphere,dt,material,start_usec,surface_data,regions,geometry),
		"sampling_wall_usec":sampling_usec}


func _advance_validated(motion: Dictionary, controls: Dictionary, atmosphere: Dictionary,
		dt: float, material: Dictionary, start_usec: int, surface_data: Array,
		material_surfaces: Dictionary, prepared: Array) -> Dictionary:
	var velocity: Vector2 = motion.velocity
	var angle: float = wrapf(float(motion.angle), -PI, PI)
	var angular_velocity: float = float(motion.angular_velocity)
	var mass: float = float(motion.mass)
	var inertia: float = float(motion.inertia)
	var com: Vector2 = Vector2(motion.get("center_of_mass", Vector2.ZERO)).rotated(angle)
	var density: float = float(atmosphere.density)
	var wind: Vector2 = atmosphere.wind
	var relative: Vector2 = velocity - wind
	# Clamp only the *sample* magnitude before quadratic math, not body velocity.
	# Physical overspeed remains observable; explicit force caps handle it.
	var sampled_relative: Vector2 = _limited(relative, 10000.0)
	var force_entries: Array = []
	var surface_receipts: Array = []
	var net_force := Vector2.ZERO
	var offset_torque: float = 0.0
	var lift_force := Vector2.ZERO
	var drag_force := Vector2.ZERO
	var propulsion_fraction: float = float(material.get("propulsion_fraction", material.get("propulsion_availability", 1.0)))
	var powered: bool = bool(controls.get("powered", true)) and not bool(controls.get("glide", false)) and propulsion_fraction > 0.0
	var demand: float = float(controls.get("thrust", 0.0)) if powered else 0.0
	if demand < 0.0:
		demand *= float(_profile.reverse_ratio)
	var response: float = 1.0 - exp(-dt / float(_profile.thrust_response_seconds))
	_thrust_level = lerpf(_thrust_level, demand, response)
	if not powered:
		_thrust_level = 0.0
	_boost_remaining = maxf(0.0, _boost_remaining - dt)
	_boost_cooldown = maxf(0.0, _boost_cooldown - dt)
	var boost_held: bool = bool(controls.get("boost", false))
	if boost_held and not _boost_held and _boost_cooldown <= 0.0 and powered:
		_boost_remaining = float(_profile.boost_duration)
		_boost_cooldown = float(_profile.boost_cooldown) + _boost_remaining
	_boost_held = boost_held
	var boost_factor: float = float(_profile.boost_multiplier) if _boost_remaining > 0.0 and powered else 1.0
	var thrust: Vector2 = _vector(_profile.thrust_axis).normalized().rotated(angle) \
		* float(_profile.max_thrust) * _thrust_level * boost_factor * propulsion_fraction
	var thrust_offset: Vector2 = _vector(_profile.thrust_offset).rotated(angle)
	force_entries.append({"force": thrust, "offset": thrust_offset, "kind": "thrust", "id": "propulsion"})
	var gravity_multiplier: float = 1.0
	var pump: bool = bool(controls.get("pump", false))
	var unweight: bool = bool(controls.get("unweight", false))
	if pump and not unweight:
		gravity_multiplier = float(_profile.pump_multiplier)
	elif unweight and not pump:
		gravity_multiplier = float(_profile.unweight_multiplier)
	# Both held => neutral effective gravity (ordinary multiplier 1), not zero g.
	# Base gravity remains owned by Rapier; only the difference is an added force.
	var weight: Vector2 = Vector2.DOWN * mass * float(_profile.gravity) * gravity_multiplier
	var gravity_adjustment: Vector2 = Vector2.DOWN * mass * float(_profile.gravity) * (gravity_multiplier - 1.0)
	force_entries.append({"force": gravity_adjustment, "offset": com, "kind": "gravity_modifier", "id": "effective_weight"})
	var airbrake: float = 1.0 if bool(controls.get("airbrake", false)) else 0.0
	var flaps: float = 1.0 if bool(controls.get("flaps", false)) else 0.0
	var trim: float = float(controls.get("trim", 0.0))
	var surface_air: Dictionary = {}
	for sample: Dictionary in atmosphere.get("surface_samples", []):
		surface_air[str(sample.id)] = sample
	var total_area: float = maxf(0.01, float(_profile.body_drag_area))
	for surface: Dictionary in surface_data:
		total_area += float(surface.area)
	for index: int in surface_data.size():
		var surface: Dictionary = surface_data[index]
		var id: String = str(surface.id)
		var geometry: Dictionary = prepared[index]
		var fraction: float = float(geometry.fraction)
		var retained_fraction: float = float(geometry.retained_fraction)
		var local_offset: Vector2 = geometry.center
		var material_center: Vector2 = geometry.material_center
		var offset: Vector2 = geometry.offset
		var lever: Vector2 = offset - com
		var rotational_velocity := Vector2(-lever.y, lever.x) * angular_velocity
		var local_wind: Vector2 = surface_air[id].wind if surface_air.has(id) else wind
		var local_density: float = float(surface_air[id].density) if surface_air.has(id) else density
		var local_relative: Vector2 = _limited(_limited(velocity - local_wind, 10000.0) + rotational_velocity, 10000.0)
		var speed: float = _length(local_relative)
		var area: float = float(surface.area) * fraction
		var regional: Dictionary = material_surfaces.get(id, {})
		var surface_authority: float = float(regional.get("control_authority", 1.0))
		if not bool(regional.get("root_connected", true)) or not bool(regional.get("linkage_connected", true)):
			surface_authority = 0.0
		var drag_area: float = float(surface.area) * float(regional.get("attached_fraction", fraction))
		var drag_multiplier: float = float(regional.get("drag_multiplier", 1.0))
		var incidence: float = float(surface.incidence) + trim * float(_profile.trim_angle) * surface_authority
		var alpha: float = wrapf(local_relative.angle() - angle - incidence, -PI, PI) if speed > 0.000001 else 0.0
		var coefficients: Dictionary = aerodynamic_coefficients(alpha, surface, flaps * surface_authority, airbrake * surface_authority)
		var dynamic_pressure: float = 0.5 * local_density * speed * speed * float(_profile.aero_scale)
		var direction: Vector2 = local_relative / speed if speed > 0.000001 else Vector2.ZERO
		var lift: Vector2 = Vector2(direction.y, -direction.x) * dynamic_pressure * area * float(coefficients.lift)
		var drag_offset: Vector2 = geometry.drag_offset
		var drag_relative: Vector2 = local_relative
		var drag_speed: float = speed
		var drag_direction: Vector2 = direction
		var drag_pressure: float = dynamic_pressure
		var drag_coefficients: Dictionary = coefficients
		var drag_wind: Vector2 = local_wind
		var drag_density: float = local_density
		if drag_offset != offset:
			var drag_air: Dictionary = surface_air[id].drag_sample if surface_air.has(id) else {}
			drag_wind = drag_air.get("wind",wind)
			drag_density = float(drag_air.get("density",density))
			var arm: Vector2 = drag_offset-com
			var drag_rotation := Vector2(-arm.y,arm.x)*angular_velocity
			drag_relative = _limited(_limited(velocity-drag_wind,10000.0)+drag_rotation,10000.0)
			drag_speed = _length(drag_relative)
			drag_direction = drag_relative/drag_speed if drag_speed>0.000001 else Vector2.ZERO
			var drag_alpha: float = wrapf(drag_relative.angle()-angle-incidence,-PI,PI) if drag_speed>0.000001 else 0.0
			drag_coefficients = aerodynamic_coefficients(drag_alpha,surface,flaps*surface_authority,airbrake*surface_authority)
			drag_pressure = 0.5*drag_density*drag_speed*drag_speed*float(_profile.aero_scale)
		# This option relocates the combined existing surface drag proxy. It
		# does not assert an independent solved three-dimensional induced drag.
		var induced_coefficient: float = float(surface.induced_drag) * float(drag_coefficients.lift) * float(drag_coefficients.lift)
		# Attached unsupported skin retains parasite/separated-flow drag, while
		# lift-associated drag belongs only to supported lifting area.
		var effective_drag_coefficient: float = float(drag_coefficients.drag)
		if drag_area > area and drag_area > 0.0:
			effective_drag_coefficient -= induced_coefficient * (1.0 - area / drag_area)
		var raw_drag: float = drag_pressure * drag_area * effective_drag_coefficient * drag_multiplier
		# An off-centre drag impulse changes translation and rotation. Its
		# effective point mass therefore includes the actual angular response;
		# using only linear mass can reverse flow and inject kinetic energy.
		# Authored-area shares bound the combined isolated-drag impulse budget.
		var drag_lever: float = (drag_offset-com).cross(drag_direction)
		var drag_point_mass: float = mass / (1.0 + mass * drag_lever * drag_lever / inertia)
		var drag_limit: float = 0.8 * drag_point_mass * drag_speed / dt * float(surface.area) / total_area
		var drag: Vector2 = -drag_direction * minf(raw_drag, drag_limit)
		lift_force += lift
		drag_force += drag
		force_entries.append({"force": lift, "offset": offset, "kind": "lift", "id": id})
		force_entries.append({"force": drag, "offset": drag_offset, "kind": "drag", "id": id})
		surface_receipts.append({"id": id, "area": area, "area_fraction": fraction, "retained_area_fraction": retained_fraction, "center": local_offset, "material_center": material_center,
			"drag_area": drag_area, "drag_multiplier": drag_multiplier, "drag_effective_mass": drag_point_mass,
			"control_authority": surface_authority,
			"alpha": alpha, "stalled": bool(coefficients.stalled), "stall_blend": coefficients.stall_blend,
			"lift_coefficient": coefficients.lift, "drag_coefficient": effective_drag_coefficient,
			"airspeed": speed, "lift": lift, "drag": drag, "offset": offset,
			"point_velocity": velocity + rotational_velocity, "relative_velocity": local_relative,
			"wind": local_wind, "density": local_density, "spatial_air_sample": surface_air.has(id)})
		if drag_offset != offset:
			surface_receipts[-1].merge({"drag_offset":drag_offset,"drag_relative_velocity":drag_relative,"drag_wind":drag_wind,"drag_density":drag_density})
	var airspeed: float = _length(sampled_relative)
	var body_drag_coefficient: float = float(_profile.body_drag_coefficient) + airbrake * float(_profile.airbrake_drag)
	var body_drag_magnitude: float = 0.5 * density * airspeed * airspeed * float(_profile.aero_scale) \
		* float(_profile.body_drag_area) * body_drag_coefficient * float(material.get("body_drag_multiplier", 1.0))
	var body_drag_limit: float = 0.8 * mass * airspeed / dt * float(_profile.body_drag_area) / total_area
	var body_drag: Vector2 = -sampled_relative / airspeed * minf(body_drag_magnitude, body_drag_limit) if airspeed > 0.000001 else Vector2.ZERO
	drag_force += body_drag
	force_entries.append({"force": body_drag, "offset": com, "kind": "body_drag", "id": "fuselage"})
	var steering: float = float(controls.get("torque", 0.0))
	var control_authority: float = float(material.get("control_authority", 1.0))
	# Zero retains the original direct actuator. A positive reference speed
	# opts into bounded dynamic-pressure authority; passive damping and explicit
	# assistance retain their separate contracts. This is a planar proxy, not
	# a solved control-surface hinge or propwash model.
	var reference_speed: float = float(_profile.manual_aero_control_speed)
	var manual_control_scale: float = 1.0
	if reference_speed > 0.0:
		manual_control_scale = clampf(density * pow(airspeed / maxf(reference_speed, 0.001), 2.0), 0.0, 1.0)
	var commanded_torque: float = steering * float(_profile.torque) * control_authority * manual_control_scale
	var damping: float = float(_profile.angular_damping) + (float(_profile.brace_damping) if bool(controls.get("brace", false)) else 0.0)
	var damping_torque: float = -angular_velocity * inertia * minf(damping, 0.8 / dt)
	var assist: Dictionary = _assistance(motion, controls, weight, dt, powered, airspeed, density)
	# Damage limits active rotation, not passive angular damping or base gravity.
	assist.torque = float(assist.torque) * control_authority
	# Manual propulsion and optional game assistance share one available engine
	# envelope, including material degradation. Assistance cannot bypass a
	# damaged propulsion region or double the available thrust budget.
	var propulsion_budget: float = float(_profile.max_thrust) * boost_factor * propulsion_fraction
	var propulsion_scale: float = minf(1.0, propulsion_budget / maxf(0.000001, _length(thrust + Vector2(assist.force))))
	thrust *= propulsion_scale
	force_entries[0].force = thrust
	assist.force = Vector2(assist.force) * propulsion_scale
	force_entries.append({"force": assist.force, "offset": com, "kind": "assistance", "id": "assistance"})
	var requested_control_torque: float = commanded_torque + damping_torque + float(assist.torque)
	for entry: Dictionary in force_entries:
		net_force += Vector2(entry.force)
		offset_torque += (Vector2(entry.offset) - com).cross(Vector2(entry.force))
	# Effective weight is exact and excluded from propulsion/aero saturation.
	net_force -= gravity_adjustment
	var force_limit: float = mass * float(_profile.max_acceleration)
	var torque_limit: float = inertia * float(_profile.max_angular_acceleration)
	# One scale preserves every force's line of action and lift/drag ratio.
	# Base gravity is outside this flight-force cap and remains backend-owned.
	var scale: float = minf(1.0, force_limit / maxf(0.000001, _length(net_force)))
	scale = minf(scale, torque_limit / maxf(0.000001, absf(offset_torque)))
	net_force = net_force * scale + gravity_adjustment
	offset_torque *= scale
	lift_force *= scale
	drag_force *= scale
	thrust *= scale
	for entry: Dictionary in force_entries:
		if entry.kind != "gravity_modifier":
			entry.force = Vector2(entry.force) * scale
	for surface: Dictionary in surface_receipts:
		surface.lift = Vector2(surface.lift) * scale
		surface.drag = Vector2(surface.drag) * scale
	var total_torque: float = clampf(offset_torque + requested_control_torque, -torque_limit, torque_limit)
	var control_torque: float = total_torque - offset_torque
	return {"valid": true, "reason": "", "model": _profile.model, "forces": force_entries,
		"total_force": net_force, "total_torque": total_torque, "control_torque": control_torque,
		"aerodynamic_torque": _aerodynamic_torque(force_entries, com), "offset_torque": offset_torque,
		"steering_torque": commanded_torque, "manual_control_scale": manual_control_scale, "control_authority": control_authority, "damping_torque": damping_torque, "stabilisation_torque": assist.torque,
		"torque_limited": not is_equal_approx(control_torque, requested_control_torque), "force_scale": scale,
		"propulsion_force_scale": propulsion_scale,
		"lift": lift_force, "drag": drag_force, "thrust": thrust, "effective_weight": weight,
		"gravity_modifier": gravity_adjustment, "gravity_multiplier": gravity_multiplier,
		"relative_velocity": relative, "airspeed": _length(relative), "density": density, "wind": wind,
		"surfaces": surface_receipts, "throttle": _thrust_level, "powered": powered,
		"boost_active": _boost_remaining > 0.0 and powered, "boost_remaining": _boost_remaining,
		"boost_cooldown": _boost_cooldown, "assistance": _assist_mode, "assistance_force": Vector2(assist.force) * scale,
		"assistance_scale": float(_profile.assistance_scale),
		"assistance_control_scale": float(assist.control_scale) * control_authority,
		"center_of_mass_world_offset": com, "mass": mass, "inertia": inertia,
		"airbrake": airbrake > 0.0, "flaps": flaps > 0.0, "trim": trim,
		"aerodynamic_usec": Time.get_ticks_usec() - start_usec}


func aerodynamic_coefficients(alpha: float, surface: Dictionary, flaps: float = 0.0, airbrake: float = 0.0) -> Dictionary:
	# Linear attached-flow witness, smoothly blended into a bounded flat-plate
	# approximation. Symmetric side-view wing; no roll/yaw/bank or 3-D vortices.
	var stall_angle: float = float(surface.stall_angle)
	var attached: float = clampf(float(surface.lift_slope) * alpha + float(surface.camber) + flaps * float(_profile.flap_lift), -1.8, 1.8)
	var blend: float = smoothstep(stall_angle, stall_angle + float(_profile.stall_transition), absf(alpha))
	var separated: float = sin(2.0 * alpha) * 1.1
	var lift: float = lerpf(attached, separated, blend)
	var drag: float = float(surface.drag_coefficient) + float(surface.induced_drag) * lift * lift \
		+ blend * float(_profile.post_stall_drag) * pow(sin(alpha), 2.0) \
		+ flaps * float(_profile.flap_drag) + airbrake * float(_profile.airbrake_drag)
	return {"lift": lift, "drag": maxf(0.0, drag), "stalled": absf(alpha) > stall_angle, "stall_blend": blend}


func _assistance(motion: Dictionary, controls: Dictionary, weight: Vector2, dt: float, powered: bool,
		airspeed: float, density: float) -> Dictionary:
	var mode: String = str(controls.get("assistance", _profile.assistance))
	var angle: float = float(motion.angle)
	var position: Vector2 = motion.position
	if mode != _assist_mode:
		_assist_angle = wrapf(angle, -PI, PI)
		_assist_altitude = -position.y
	_assist_mode = mode
	if mode == "manual" or (not powered and mode != "glide"):
		return {"force": Vector2.ZERO, "torque": 0.0, "control_scale": 0.0}
	_assist_angle = wrapf(_assist_angle + float(controls.get("torque", 0.0)) * float(_profile.assist_turn_rate) * dt, -PI, PI)
	var angular_error: float = wrapf(_assist_angle - angle, -PI, PI)
	var torque: float = float(motion.inertia) * (angular_error * float(_profile.assist_strength)
		- float(motion.angular_velocity) * float(_profile.assist_damping))
	# Optional gliding stabilisation uses the existing bounded game actuator,
	# scaled by relative dynamic pressure and native control authority. It has
	# no translational force and does not require or invent engine thrust.
	var control_scale: float = (clampf(density * airspeed * airspeed / (GLIDE_ASSIST_REFERENCE_SPEED * GLIDE_ASSIST_REFERENCE_SPEED), 0.0, 1.0) if mode == "glide" else 1.0) * float(_profile.assistance_scale)
	torque *= control_scale
	var force := Vector2.ZERO
	if mode in ["velocity", "hover", "altitude"]:
		var target: Vector2 = Vector2(controls.get("target_velocity", Vector2.ZERO)) if mode == "velocity" else Vector2.ZERO
		if mode == "altitude":
			# An explicit altitude command changes the retained controller target.
			# Releasing input is not a command to return to the mode-entry height.
			_assist_altitude = float(controls.get("target_altitude", _assist_altitude))
			target.y = clampf((-_assist_altitude - position.y) / float(_profile.assist_altitude_response), -80.0, 80.0)
			target.x = _limited(Vector2(motion.velocity), 10000.0).x
		force = (target - _limited(Vector2(motion.velocity), 10000.0)) * float(motion.mass) / float(_profile.assist_velocity_response) - weight
		# Assistance is an explicitly measured game force. It shares the final
		# envelope with manual propulsion, and never writes velocity/position.
		force = _limited(force, float(_profile.max_thrust)) * float(_profile.assistance_scale)
	return {"force": force, "torque": torque, "control_scale": control_scale}


func _validate_inputs(motion: Dictionary, controls: Dictionary, dt: float, material: Dictionary) -> String:
	if _profile.is_empty():
		return "unconfigured flight model"
	if not is_finite(dt) or dt < 1.0 / 600.0 or dt > 1.0 / 20.0:
		return "flight step outside 1/600..1/20 seconds"
	for key: String in ["position", "velocity"]:
		if not motion.get(key) is Vector2 or not Vector2(motion[key]).is_finite():
			return "invalid motion " + key
	for key: String in ["angle", "angular_velocity", "mass", "inertia"]:
		if not _number(motion.get(key)):
			return "invalid motion " + key
	if float(motion.mass) <= 0.0 or float(motion.mass) > 100000.0 or float(motion.inertia) <= 0.0 or float(motion.inertia) > 100000000.0:
		return "invalid dynamic mass properties"
	if absf(float(motion.angle)) > 1000000.0:
		return "angle outside finite sampling envelope"
	if absf(float(motion.angular_velocity)) > 1000000.0:
		return "angular velocity outside finite sampling envelope"
	if motion.has("center_of_mass") and (not motion.center_of_mass is Vector2 or not motion.center_of_mass.is_finite() or motion.center_of_mass.length() > 512.0):
		return "invalid center of mass"
	for key: Variant in controls:
		if key not in CONTROL_KEYS:
			return "unknown flight control: " + str(key)
	for key: String in ["thrust", "torque", "trim"]:
		if controls.has(key) and (not _number(controls[key]) or absf(float(controls[key])) > 1.0):
			return "invalid control " + key
	for key: String in ["pump", "unweight", "brace", "boost", "airbrake", "flaps", "glide", "powered"]:
		if controls.has(key) and not controls[key] is bool:
			return "invalid held control " + key
	if controls.has("assistance") and controls.assistance not in ASSISTANCE:
		return "invalid assistance mode"
	if controls.has("target_velocity") and (not controls.target_velocity is Vector2 or not controls.target_velocity.is_finite() or controls.target_velocity.length() > 2000.0):
		return "invalid target velocity"
	if controls.has("target_altitude") and (not _number(controls.target_altitude) or absf(float(controls.target_altitude)) > 100000.0):
		return "invalid target altitude"
	var fraction: Variant = material.get("propulsion_fraction", material.get("propulsion_availability", 1.0))
	if not _number(fraction) or float(fraction) < 0.0 or float(fraction) > 1.0:
		return "invalid material propulsion fraction"
	var authority: Variant = material.get("control_authority", 1.0)
	if not _number(authority) or float(authority) < 0.0 or float(authority) > 1.0:
		return "invalid material control authority"
	var body_drag_multiplier: Variant = material.get("body_drag_multiplier", 1.0)
	if not _number(body_drag_multiplier) or float(body_drag_multiplier) < 1.0 or float(body_drag_multiplier) > 4.0:
		return "invalid material body drag multiplier"
	var surfaces: Variant = material.get("aerodynamic_surfaces", [])
	if not surfaces is Array or surfaces.size() > MAX_SURFACES:
		return "material aerodynamic surface capacity"
	var ids: Dictionary = {}
	for surface: Variant in surfaces:
		if not surface is Dictionary or not surface.get("id") is String or ids.has(surface.id):
			return "material aerodynamic identity"
		ids[surface.id] = true
		if not _number(surface.get("area_fraction")) or float(surface.area_fraction) < 0.0 or float(surface.area_fraction) > 1.0 \
			or not surface.get("center") is Vector2 or not surface.center.is_finite() or surface.center.length() > 512.0:
			return "material aerodynamic geometry"
		if surface.has("drag_center") and (not surface.drag_center is Vector2 or not surface.drag_center.is_finite() or surface.drag_center.length()>512.0):
			return "invalid material drag centroid"
		if surface.has("supported_fraction") and (not _number(surface.supported_fraction) or float(surface.supported_fraction) < 0.0 or float(surface.supported_fraction) > float(surface.area_fraction)):
			return "invalid supported area fraction"
		if surface.has("attached_fraction") and (not _number(surface.attached_fraction) or float(surface.attached_fraction) < float(surface.get("supported_fraction", surface.area_fraction)) or float(surface.attached_fraction) > float(surface.area_fraction)):
			return "invalid attached area fraction"
		if surface.has("control_authority") and (not _number(surface.control_authority) or float(surface.control_authority) < 0.0 or float(surface.control_authority) > 1.0):
			return "invalid regional control authority"
		if surface.has("drag_multiplier") and (not _number(surface.drag_multiplier) or float(surface.drag_multiplier) < 1.0 or float(surface.drag_multiplier) > 4.0):
			return "invalid regional drag multiplier"
		for field: String in ["root_connected", "linkage_connected"]:
			if surface.has(field) and not surface[field] is bool:
				return "invalid regional connectivity observation"
	var availability: Variant = material.get("surface_availability", {})
	if not availability is Dictionary or availability.size() > MAX_SURFACES:
		return "invalid surface availability"
	for key: Variant in availability:
		if not key is String or not _number(availability[key]) or float(availability[key]) < 0.0 or float(availability[key]) > 1.0:
			return "invalid surface availability fraction"
	return ""


func _validate_atmosphere(atmosphere: Dictionary, surface_data: Array, geometry: Array) -> String:
	if not bool(atmosphere.get("valid", true)) or not _number(atmosphere.get("density")) or float(atmosphere.density) < 0.0 or float(atmosphere.density) > 4.0 \
		or not atmosphere.get("wind") is Vector2 or not Vector2(atmosphere.wind).is_finite() or Vector2(atmosphere.wind).length() > 321.0:
		return "invalid atmosphere"
	if atmosphere.has("surface_samples"):
		var samples: Variant = atmosphere.surface_samples
		var required: Dictionary = {}
		for index: int in surface_data.size():
			required[str(surface_data[index].id)] = geometry[index].drag_offset != geometry[index].offset
		if not samples is Array or samples.size() != required.size() or samples.size() > MAX_SURFACES:
			return "surface atmosphere capacity or incomplete sample set"
		for sample: Variant in samples:
			if not sample is Dictionary or not sample.get("id") is String or not required.has(sample.id):
				return "surface atmosphere identity"
			var needs_drag: bool = bool(required[sample.id])
			required.erase(sample.id)
			if not sample.get("valid", true) is bool or not bool(sample.get("valid", true)) or not _number(sample.get("density")) or float(sample.density) < 0.0 or float(sample.density) > 4.0 \
				or not sample.get("wind") is Vector2 or not Vector2(sample.wind).is_finite() or Vector2(sample.wind).length() > 321.0:
				return "invalid surface atmosphere"
			if needs_drag:
				var drag: Variant = sample.get("drag_sample")
				if not drag is Dictionary or not drag.get("valid",true) is bool or not bool(drag.get("valid",true)) or not _number(drag.get("density")) or float(drag.density)<0.0 or float(drag.density)>4.0 \
					or not drag.get("wind") is Vector2 or not Vector2(drag.wind).is_finite() or Vector2(drag.wind).length()>321.0:
					return "missing or invalid separate drag atmosphere"
	return ""


func _surfaces() -> Array:
	if _profile.model == "lumped":
		return [{"id": "main_wing", "offset": _profile.wing_offset, "area": _profile.wing_area,
			"incidence": 0.0, "lift_slope": _profile.lift_slope, "camber": _profile.camber,
			"drag_coefficient": _profile.drag_coefficient, "induced_drag": _profile.induced_drag,
			"stall_angle": _profile.stall_angle}]
	if _profile.model == "surfaces":
		return _profile.surfaces
	return []


func _material_surfaces(material: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for entry: Dictionary in material.get("aerodynamic_surfaces", []):
		result[str(entry.id)] = entry
	return result


func _surface_geometry(surface: Dictionary, motion: Dictionary, material: Dictionary, regions: Dictionary) -> Dictionary:
	var id: String = str(surface.id)
	var fraction: float = float(material.get("surface_availability", {}).get(id, 1.0))
	var center: Vector2 = _vector(surface.offset)
	var retained_fraction: float = fraction
	if regions.has(id):
		retained_fraction = float(regions[id].area_fraction)
		# Occupied matter and structurally supported lifting matter are separate.
		fraction = float(regions[id].get("supported_fraction", retained_fraction))
		# A surviving supported control cable cannot replace a failed structural
		# root. Keep native counts observable, but remove functional wing lift.
		if not bool(regions[id].get("root_connected", true)):
			fraction = 0.0
		center = regions[id].center
	var material_center: Vector2 = center
	if _profile.model == "lumped" and bool(_profile.lumped_at_center_of_mass):
		center = motion.get("center_of_mass", Vector2.ZERO)
	var drag_center: Vector2 = center
	if _profile.model == "surfaces" and float(_profile.separate_drag_centers)==1.0 and regions.has(id):
		drag_center = regions[id].get("drag_center",center)
	return {"fraction": fraction, "retained_fraction": retained_fraction,
		"center": center, "material_center": material_center,"drag_center":drag_center}


func _empty(reason: String, start_usec: int) -> Dictionary:
	return {"valid": false, "reason": reason, "model": str(_profile.get("model", "unconfigured")),
		"forces": [], "total_force": Vector2.ZERO, "total_torque": 0.0, "control_torque": 0.0,
		"lift": Vector2.ZERO, "drag": Vector2.ZERO, "thrust": Vector2.ZERO, "effective_weight": Vector2.ZERO,
		"gravity_modifier": Vector2.ZERO, "gravity_multiplier": 1.0, "surfaces": [],
		"powered": false, "boost_active": false, "aerodynamic_usec": Time.get_ticks_usec() - start_usec}


static func _aerodynamic_torque(entries: Array, com: Vector2) -> float:
	var result: float = 0.0
	for entry: Dictionary in entries:
		if entry.kind in ["lift", "drag", "body_drag"]:
			result += (Vector2(entry.offset) - com).cross(Vector2(entry.force))
	return result


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _pair(value: Variant, maximum: float) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1]) \
		and absf(float(value[0])) <= maximum and absf(float(value[1])) <= maximum


static func _vector(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))


static func _length(value: Vector2) -> float:
	return sqrt(float(value.x) * float(value.x) + float(value.y) * float(value.y))


static func _limited(value: Vector2, maximum: float) -> Vector2:
	var magnitude: float = _length(value)
	return value * (maximum / magnitude) if magnitude > maximum else value
