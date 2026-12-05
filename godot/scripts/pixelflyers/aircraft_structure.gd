extends RefCounted

## Value adapter for the native aircraft material owner. Scripts never keep an
## authoritative mutable cell array. Geometry changes are explicit transactions;
## the host reconstructs masks/colliders at its existing safe owner boundary.
const INTERFACE_VERSION: int = 1
const SupportAuthoring = preload("res://scripts/pixelflyers/support_authoring.gd")
const MAX_CELLS: int = 4096
const MAX_RECTANGLES: int = 128
const BALLAST_SIZE := Vector2i(4,4)
const BALLAST_DEFAULT_OFFSET := Vector2(0.0,22.0)
var _native: RefCounted
var _cached_revision: int = -1
var _snapshot: Dictionary = {}
var _mechanical_snapshot: Dictionary = {}


func available() -> bool:
	return ClassDB.class_exists("CyberAircraftStructure")


func configure(size: Vector2i, cells: PackedByteArray, regions: Array, mass_scale: float = 0.00001) -> Dictionary:
	if not available():
		return {"accepted": false, "reason": "native_aircraft_structure_unavailable"}
	var candidate: RefCounted = ClassDB.instantiate("CyberAircraftStructure")
	var result: Dictionary = candidate.call("configure", size, cells, regions, mass_scale)
	if bool(result.get("accepted", false)):
		var topology: Dictionary = SupportAuthoring.catalogue(size,cells,regions)
		if not topology.is_empty():
			if not candidate.has_method(&"configure_support"):
				return {"accepted":false,"reason":"native_support_topology_unavailable"}
			result = candidate.call("configure_support",topology)
	if bool(result.get("accepted", false)):
		_native = candidate
		_invalidate()
	return result


func configure_support(topology: Dictionary) -> Dictionary:
	if _native == null: return _unconfigured()
	if not _native.has_method(&"configure_support"):
		return {"accepted":false,"reason":"native_support_topology_unavailable"}
	var receipt: Dictionary = _native.call("configure_support",topology)
	if bool(receipt.get("accepted",false)): _invalidate()
	return receipt


func restore(state: Dictionary) -> Dictionary:
	if not available():
		return {"accepted": false, "reason": "native_aircraft_structure_unavailable"}
	var candidate: RefCounted = ClassDB.instantiate("CyberAircraftStructure")
	var result: Dictionary = candidate.call("restore_state", state)
	if bool(result.get("accepted", false)):
		_native = candidate
		_invalidate()
	return result


func export_state() -> Dictionary:
	# Native serialization contains only JSON-compatible scalar/array/dictionary
	# values. Runtime handles, cached geometry and held controls are absent.
	return _native.call("export_state") if _native != null else {}


func revision() -> int:
	return int(_native.call("get_revision")) if _native != null else -1


func snapshot() -> Dictionary:
	_refresh()
	return _snapshot.duplicate(true)


func mechanical_state() -> Dictionary:
	# Cheap per-step view. Material cells/render runs are copied only when the
	# revision changes and never scanned by the flight force calculation.
	_refresh()
	if not _mechanical_snapshot.is_empty(): return _mechanical_snapshot.duplicate(true)
	var result: Dictionary = {}
	for key: String in ["configured", "revision", "signature", "mass", "center_of_mass", "inertia",
		"occupied_cells", "initial_cells", "occupancy_fraction", "component_count",
		"aerodynamic_surfaces", "propulsion_fraction", "compartments",
		"pending_material_cells", "pending_material_mass", "detached_material_mass",
		"geometry_rebuilds", "geometry_update_us", "contact_probe_count", "mass_balance_error", "cell_balance_error"]:
		if _snapshot.has(key):
			result[key] = _snapshot[key]
	for key: String in ["support_topology","control_authority","control_authority_source"]:
		if _snapshot.has(key): result[key] = _snapshot[key]
	# Version-one saves retain their named historical proxy. Fresh catalogue
	# structures use the authoritative support/linkage topology instead.
	if bool(_snapshot.get("support_topology",false)):
		_mechanical_snapshot = result
		return _mechanical_snapshot.duplicate(true)
	for surface: Dictionary in result.get("aerodynamic_surfaces", []):
		if surface.id == "tail" and int(surface.get("authored_cells", 0)) > 0:
			result["control_authority"] = float(surface.area_fraction)
			result["control_authority_source"] = "native_tail_occupancy_proxy"
			break
	_mechanical_snapshot = result
	return _mechanical_snapshot.duplicate(true)


func remove_rect(rect: Rect2i) -> Dictionary:
	if _native == null:
		return _unconfigured()
	return _native.call("remove_rect", rect)


func remove_disc(center_cell: Vector2, radius: float) -> Dictionary:
	if _native == null:
		return _unconfigured()
	return _native.call("remove_disc", center_cell, radius)


func damage_disc(center_cell: Vector2, radius: float, maximum_cells: int,
		expected_revision: int = -1, expected_signature: String = "") -> Dictionary:
	if _native == null: return _unconfigured()
	if not _native.has_method(&"damage_disc"):
		return {"accepted":false,"reason":"native_bounded_damage_unavailable"}
	if expected_revision<0: expected_revision = revision()
	if expected_signature.is_empty(): expected_signature = str(snapshot().get("signature",""))
	return _native.call("damage_disc",center_cell,radius,maximum_cells,expected_revision,expected_signature)


func react_contact(cell: Vector2i, environmental_material: int, probability_roll: int) -> Dictionary:
	if _native == null:
		return _unconfigured()
	return _native.call("react_contact", cell, environmental_material, probability_roll)


func preview_contact(cell: Vector2i, environmental_material: int, probability_roll: int) -> Dictionary:
	if _native == null:
		return _unconfigured()
	if not _native.has_method(&"preview_contact"):
		return {"accepted":false,"reason":"native_reaction_preview_unavailable"}
	return _native.call("preview_contact", cell, environmental_material, probability_roll)


func contact_candidates(maximum: int = 8, cursor: int = 0) -> Array:
	# A cyclic bounded view of native revision-cached exterior faces. Main only
	# transforms these copied points; the worker alone reads actual World cells.
	if _native == null or not _native.has_method(&"contact_candidates"):
		return []
	return _native.call("contact_candidates", maximum, cursor)


func pending_parcels(maximum: int = 64) -> Array:
	return _native.call("pending_parcels", maximum) if _native != null else []


func acknowledge_materials(serials: PackedInt64Array) -> Dictionary:
	if _native == null:
		return _unconfigured()
	return _native.call("acknowledge_materials", serials)


func extract_fragments(maximum: int, minimum_cells: int = 4) -> Array:
	var result: Array = []
	if _native == null:
		return result
	# Caller reserves body capacity first and must retain every returned owner,
	# including an owner awaiting physical admission. Unselected components are
	# still physically part of the principal body; material is never discarded.
	var handles: Array = _native.call("extract_fragments", maximum, minimum_cells)
	for handle: RefCounted in handles:
		var adapter: RefCounted = get_script().new()
		adapter._native = handle
		result.append(adapter)
	return result


func prepare_fragments(generation: int, maximum: int, minimum_cells: int = 4) -> Dictionary:
	if _native == null: return _unconfigured()
	if not _native.has_method(&"prepare_fragments"):
		return {"accepted":false,"reason":"native_fragment_reservation_unavailable"}
	return _native.call("prepare_fragments",generation,maximum,minimum_cells)


func adopt_fragments(plan: Dictionary, generation: int) -> Dictionary:
	if _native == null: return _unconfigured()
	if not _native.has_method(&"adopt_fragments"):
		return {"accepted":false,"reason":"native_fragment_reservation_unavailable"}
	var receipt: Dictionary = _native.call("adopt_fragments",plan,generation)
	if not bool(receipt.get("accepted",false)): return receipt
	var owners: Array = []
	for handle: RefCounted in receipt.get("fragments",[]):
		var adapter: RefCounted = get_script().new()
		adapter._native = handle
		owners.append(adapter)
	receipt.fragments = owners
	return receipt


func _refresh() -> void:
	if _native == null:
		_snapshot = {}
		_mechanical_snapshot = {}
		_cached_revision = -1
		return
	var current: int = revision()
	if current != _cached_revision:
		_snapshot = _native.call("snapshot")
		_mechanical_snapshot = {}
		_cached_revision = current


func _invalidate() -> void:
	_cached_revision = -1
	_snapshot = {}
	_mechanical_snapshot = {}


static func _unconfigured() -> Dictionary:
	return {"accepted": false, "reason": "unconfigured_aircraft_structure"}


static func velocity_after_com_shift(linear_velocity: Vector2, angular_velocity: float,
		angle: float, old_com: Vector2, new_com: Vector2) -> Vector2:
	# Preserve the rigid velocity field during loss/transfer. A physics body's
	# linear velocity is measured at its COM, so shifting COM without this term
	# creates an artificial impulse in rotating assemblies.
	var delta_world: Vector2 = (new_com - old_com).rotated(angle)
	return linear_velocity + Vector2(-delta_world.y, delta_world.x) * angular_velocity


static func ballast_mass_properties(mass: float, offset: Vector2) -> Dictionary:
	# Stored inert ballast is represented by the same uniform 4x4 square that
	# becomes a native Metal owner on release. Keeping its real rack location and
	# own inertia identical permits momentum/energy-preserving decomposition.
	if not is_finite(mass) or mass<0.0 or mass>10000.0 or not offset.is_finite(): return {}
	var own_inertia := mass*float(BALLAST_SIZE.x*BALLAST_SIZE.x+BALLAST_SIZE.y*BALLAST_SIZE.y)/12.0
	return {"mass":mass,"center":offset,"inertia":own_inertia}


static func combine_mass_properties(structural: Dictionary, additions: Array) -> Dictionary:
	var mass: float = float(structural.get("mass", 0.0))
	var center: Vector2 = structural.get("center_of_mass", Vector2.ZERO)
	var inertia: float = float(structural.get("inertia", 0.0))
	if not is_finite(mass) or mass < 0.0 or not center.is_finite() or not is_finite(inertia) or inertia < 0.0:
		return {"valid": false, "reason": "invalid_structure_mass"}
	if additions.size() > 16:
		return {"valid": false, "reason": "mass_addition_capacity"}
	var weighted: Vector2 = center * mass
	var moment_origin: float = inertia + mass * center.length_squared()
	if not weighted.is_finite() or not is_finite(moment_origin):
		return {"valid": false, "reason": "mass_property_overflow"}
	for item: Variant in additions:
		if not item is Dictionary:
			return {"valid": false, "reason": "invalid_mass_addition"}
		var extra_mass: float = float(item.get("mass", -1.0))
		var extra_center: Variant = item.get("center", Vector2.ZERO)
		var extra_inertia: float = float(item.get("inertia", 0.0))
		if not is_finite(extra_mass) or extra_mass < 0.0 or extra_mass > 10000.0 \
			or not extra_center is Vector2 or not extra_center.is_finite() \
			or not is_finite(extra_inertia) or extra_inertia < 0.0:
			return {"valid": false, "reason": "invalid_mass_addition"}
		mass += extra_mass
		weighted += Vector2(extra_center) * extra_mass
		moment_origin += extra_inertia + extra_mass * Vector2(extra_center).length_squared()
		if not is_finite(mass) or not weighted.is_finite() or not is_finite(moment_origin):
			return {"valid": false, "reason": "mass_property_overflow"}
	if mass <= 0.0:
		return {"valid": false, "reason": "empty_body"}
	center = weighted / mass
	var centered_inertia: float = moment_origin - mass * center.length_squared()
	if not center.is_finite() or not is_finite(centered_inertia):
		return {"valid": false, "reason": "mass_property_overflow"}
	return {"valid": true, "mass": mass, "center_of_mass": center,
		"inertia": maxf(0.0, centered_inertia)}
