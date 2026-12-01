extends RefCounted

## Strict application-value reconstruction. Validation creates an independent
## native matter owner; it does not allocate physics bodies, advance a space,
## mutate the caller's session, or deserialize solver handles/caches.
const SCHEMA: String = "cybersand-airframe-session-v1"
const GEAR_SCHEMA: String = "cybersand-airframe-gear-v1"
const MAX_SERIAL: int = 9007199254740991
const MAX_CELLS: int = 4096
const MAX_FRAGMENTS: int = 8
const MAX_REGIONS: int = 16
const MAX_POSITION: float = 1000000.0
const MAX_VELOCITY: float = 1000000.0
const MAX_ANGLE: float = 1000000.0
const MAX_ANGULAR_VELOCITY: float = 1000000.0
const MAX_PRESSURE: float = 1000000.0
const MAX_TRIM: float = 1000000000000.0
const MAX_VALUE_NODES: int = 100000
const SESSION_FIELDS: Array[String] = ["schema", "native", "parent_motion", "fragment_motions", "parcels", "gear",
	"pressure", "control", "trim_thrust", "trim_torque", "forces_enabled", "water_enabled"]
const NATIVE_FIELDS: Array[String] = ["schema", "fixture", "version", "width", "height", "mass_scale", "revision",
	"next_fragment_id", "next_parcel_serial", "authored", "cells", "regions", "anchors"]
const NATIVE_REGION_FIELDS: Array[String] = ["id", "kind", "side", "bounds", "root", "linkage"]
const GEAR_FIELDS: Array[String] = ["schema", "extension", "collapse_impulse", "wheels"]
const GEAR_WHEEL_FIELDS: Array[String] = ["position", "angle", "velocity", "angular_velocity", "collapsed"]


static func encode_motion(motion: Dictionary) -> Array:
	var position: Variant = motion.get("position")
	var velocity: Variant = motion.get("velocity")
	if not position is Vector2 or not velocity is Vector2 \
		or not _bounded_vector(position, MAX_POSITION) or not _bounded_vector(velocity, MAX_VELOCITY) \
		or not _bounded_number(motion.get("angle"), MAX_ANGLE) \
		or not _bounded_number(motion.get("angular_velocity"), MAX_ANGULAR_VELOCITY):
		return []
	# COM is derived again from native custody on reconstruction. Serializing a
	# second independently editable COM would corrupt point-velocity continuity.
	return [position.x, position.y, float(motion.angle), velocity.x, velocity.y, float(motion.angular_velocity)]


static func decode_motion(values: Variant, native_com: Vector2) -> Dictionary:
	if not values is Array or values.size() != 6 or not _bounded_vector(native_com, 64.0):
		return {}
	var limits: Array[float] = [MAX_POSITION, MAX_POSITION, MAX_ANGLE, MAX_VELOCITY, MAX_VELOCITY, MAX_ANGULAR_VELOCITY]
	for index: int in range(6):
		if not _bounded_number(values[index], limits[index]):
			return {}
	return {"position": Vector2(float(values[0]), float(values[1])), "angle": float(values[2]),
		"velocity": Vector2(float(values[3]), float(values[4])), "angular_velocity": float(values[5]), "com": native_com}


static func validate_session(saved: Dictionary) -> Dictionary:
	if not _exact_fields(saved, SESSION_FIELDS):
		return _refuse("session_fields")
	if not saved.schema is String or saved.schema != SCHEMA:
		return _refuse("session_schema")
	if not saved.native is Dictionary or not _native_shape(saved.native):
		return _refuse("native_save_shape_or_capacity")
	if not saved.parent_motion is Array or saved.parent_motion.size() > 6 \
		or not saved.fragment_motions is Array or saved.fragment_motions.size() > MAX_FRAGMENTS \
		or not saved.parcels is Array or saved.parcels.size() > MAX_CELLS or not saved.gear is Dictionary:
		return _refuse("session_roster_type_or_capacity")
	if not _number(saved.pressure) or float(saved.pressure) < 0.0 or float(saved.pressure) > MAX_PRESSURE \
		or not _bounded_number(saved.control, 1.0) or not _bounded_number(saved.trim_thrust, MAX_TRIM) \
		or not _bounded_number(saved.trim_torque, MAX_TRIM) \
		or not saved.forces_enabled is bool or not saved.water_enabled is bool:
		return _refuse("session_force_controls")
	var budget: Array[int] = [MAX_VALUE_NODES]
	if not _plain_values(saved, 0, budget):
		return _refuse("session_requires_bounded_plain_values")
	if not ClassDB.class_exists(&"CyberAirframeLab"):
		return _refuse("source_matched_native_extension_missing")
	var candidate: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	if candidate == null:
		return _refuse("native_owner_creation_failed")
	var restored: Dictionary = candidate.restore_state(saved.native)
	if not bool(restored.get("accepted", false)):
		return _refuse("native_restore_refused:" + str(restored.get("reason", "unknown")))
	var structure: Dictionary = candidate.snapshot()
	var aero: Dictionary = candidate.aerodynamic_state()
	if not bool(structure.get("accepted", false)) or not bool(aero.get("accepted", false)):
		return _refuse("native_derived_geometry_refused")
	var parent_motion: Dictionary = {}
	if int(structure.properties.cells) > 0:
		parent_motion = decode_motion(saved.parent_motion, Vector2(structure.properties.center_of_mass))
		if parent_motion.is_empty():
			return _refuse("parent_motion_missing_or_invalid")
	elif not saved.parent_motion.is_empty():
		return _refuse("parent_motion_without_parent_matter")

	var expected_fragments: Dictionary = {}
	for fragment: Dictionary in structure.fragments:
		expected_fragments[int(fragment.id)] = fragment
	if saved.fragment_motions.size() != expected_fragments.size():
		return _refuse("fragment_motion_roster_mismatch")
	var fragment_motions: Dictionary = {}
	for row: Variant in saved.fragment_motions:
		if not row is Dictionary or not _exact_fields(row, ["id", "motion"]) or not _serial(row.id):
			return _refuse("fragment_motion_row")
		var fragment_id: int = int(row.id)
		if not expected_fragments.has(fragment_id) or fragment_motions.has(fragment_id):
			return _refuse("unknown_or_duplicate_fragment_motion")
		var motion: Dictionary = decode_motion(row.motion, Vector2(expected_fragments[fragment_id].center_of_mass))
		if motion.is_empty():
			return _refuse("invalid_fragment_motion")
		fragment_motions[fragment_id] = motion

	var expected_parcels: Dictionary = {}
	for parcel: Dictionary in structure.pending_debris:
		expected_parcels[int(parcel.serial)] = true
	if saved.parcels.size() != expected_parcels.size():
		return _refuse("parcel_placement_roster_mismatch")
	var parcel_placements: Dictionary = {}
	for row: Variant in saved.parcels:
		if not row is Dictionary or not _exact_fields(row, ["serial", "position", "velocity"]) or not _serial(row.serial):
			return _refuse("parcel_placement_row")
		var serial: int = int(row.serial)
		if not expected_parcels.has(serial) or parcel_placements.has(serial):
			return _refuse("unknown_or_duplicate_parcel_placement")
		if not _pair(row.position, MAX_POSITION) or not _pair(row.velocity, MAX_VELOCITY):
			return _refuse("invalid_parcel_placement")
		# Keep each parcel's release pose/velocity. A parcel may belong to a
		# fragment already demoted; the current parent transform cannot recover it.
		parcel_placements[serial] = {"position": Vector2(float(row.position[0]), float(row.position[1])),
			"velocity": Vector2(float(row.velocity[0]), float(row.velocity[1]))}

	var gear_state: Dictionary = saved.gear
	if not gear_state.is_empty():
		if parent_motion.is_empty():
			return _refuse("gear_requires_parent_body")
		if not _gear_shape(gear_state):
			return _refuse("invalid_gear_state")
	return {"accepted": true, "reason": "validated_application_values", "native": candidate,
		"structure": structure, "aero": aero, "parent_motion": parent_motion,
		"fragment_motions": fragment_motions, "parcel_placements": parcel_placements,
		"gear_state": gear_state.duplicate(true), "pressure": float(saved.pressure), "control": float(saved.control),
		"trim_thrust": float(saved.trim_thrust), "trim_torque": float(saved.trim_torque),
		"forces_enabled": saved.forces_enabled, "water_enabled": saved.water_enabled}


static func _native_shape(saved: Dictionary) -> bool:
	if not _exact_fields(saved, NATIVE_FIELDS):
		return false
	if not saved.authored is Array or not saved.cells is Array or not saved.regions is Array or not saved.anchors is Array \
		or saved.authored.size() > MAX_CELLS or saved.cells.size() > MAX_CELLS \
		or saved.regions.size() > MAX_REGIONS or saved.anchors.size() > MAX_REGIONS:
		return false
	for row: Variant in saved.authored:
		if not row is Array or row.size() != 5:
			return false
	for row: Variant in saved.cells:
		if not row is Array or row.size() != 4:
			return false
	for region: Variant in saved.regions:
		if not region is Dictionary or not _exact_fields(region, NATIVE_REGION_FIELDS) \
			or not region.bounds is Array or region.bounds.size() != 4:
			return false
	return true


static func _gear_shape(gear: Dictionary) -> bool:
	if not _exact_fields(gear, GEAR_FIELDS) or not gear.schema is String or gear.schema != GEAR_SCHEMA \
		or not _number(gear.extension) or float(gear.extension) < 0.0 or float(gear.extension) > 1.0 \
		or not _number(gear.collapse_impulse) or float(gear.collapse_impulse) <= 0.0 \
		or float(gear.collapse_impulse) > 1000000.0 or not gear.wheels is Array or gear.wheels.size() != 2:
		return false
	for wheel: Variant in gear.wheels:
		if not wheel is Dictionary or not _exact_fields(wheel, GEAR_WHEEL_FIELDS) or not wheel.collapsed is bool \
			or not _pair(wheel.position, MAX_POSITION) or not _pair(wheel.velocity, MAX_VELOCITY) \
			or not _bounded_number(wheel.angle, MAX_ANGLE) \
			or not _bounded_number(wheel.angular_velocity, MAX_ANGULAR_VELOCITY):
			return false
	return true


static func _exact_fields(value: Dictionary, fields: Array[String]) -> bool:
	if value.size() != fields.size():
		return false
	for key: Variant in value:
		if not key is String or key not in fields:
			return false
	return true


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _bounded_number(value: Variant, limit: float) -> bool:
	return _number(value) and absf(float(value)) <= limit


static func _bounded_vector(value: Vector2, limit: float) -> bool:
	return value.is_finite() and absf(value.x) <= limit and absf(value.y) <= limit


static func _pair(value: Variant, limit: float) -> bool:
	return value is Array and value.size() == 2 and _bounded_number(value[0], limit) and _bounded_number(value[1], limit)


static func _serial(value: Variant) -> bool:
	return _number(value) and float(value) >= 1.0 and float(value) <= float(MAX_SERIAL) and float(value) == floor(float(value))


static func _plain_values(value: Variant, depth: int, budget: Array[int]) -> bool:
	budget[0] -= 1
	if budget[0] < 0 or depth > 6:
		return false
	if value is bool or value == null:
		return true
	if value is int or value is float:
		return _number(value)
	if value is String:
		return value.length() <= 128
	if value is Array:
		if value.size() > MAX_CELLS:
			return false
		for child: Variant in value:
			if not _plain_values(child, depth + 1, budget):
				return false
		return true
	if value is Dictionary:
		if value.size() > 16:
			return false
		for key: Variant in value:
			if not key is String or key.length() > 64 or not _plain_values(value[key], depth + 1, budget):
				return false
		return true
	return false


static func _refuse(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason}
