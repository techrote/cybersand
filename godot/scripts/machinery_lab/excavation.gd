class_name CyberMachineryExcavation
extends RefCounted

# MACHINERY-LAB-001. This is a command proposer and a copied-value custody
# observer. The host executes proposals through its existing ordered native
# terrain phase, then returns the ordered receipt batch to observe_receipts().
# This object neither mutates cells nor owns a second material inventory.
const VERSION: int = 1
const MAX_PROPOSALS: int = 4
const CONTACT_RADIUS: int = 6
const MAX_PROFILE_POINTS: int = 8
const MAX_PROFILE_SPAN: float = 512.0
const MAX_SURVEY_WIDTH: int = 128
const MAX_SURVEY_HEIGHT: int = 96
const BUCKET_CAPACITY: int = 512

var fault: String = ""
var last_reason: String = "unconfigured"
var _terrain: RefCounted
var _world_ref: WeakRef
var _world_id: int = 0
var _world_generation: int = -1
var _extent := Vector2i.ZERO
var _bucket_id: int = -1
var _grade := PackedVector2Array()
var _initial_carried: int = 0
var _collected: int = 0
var _released: int = 0
var _moved: int = 0
var _blocked: int = 0
var _unsupported: int = 0
var _accepted: int = 0
var _refused: int = 0
var _last_request_id: int = 0
var _last_native_tick: int = -1


func configure(terrain: RefCounted, bucket_id: int = 0) -> Error:
	if terrain == null or bucket_id < 0 or bucket_id >= 8:
		return ERR_INVALID_PARAMETER
	for method: String in ["command", "cargo_state", "crop"]:
		if not terrain.has_method(method):
			return ERR_UNAVAILABLE
	var raw_world: Variant = terrain.get("native_world")
	var raw_extent: Variant = terrain.get("extent")
	if not is_instance_valid(raw_world) or not raw_world is Object or not raw_extent is Vector2i:
		return ERR_INVALID_DATA
	var world: Object = raw_world
	if not world.has_method("get_liquid_policy_session_generation") or not world.has_method("has_failed"):
		return ERR_UNAVAILABLE
	if world.has_failed() or raw_extent.x < 1 or raw_extent.y < 1:
		return ERR_INVALID_DATA
	var state: Dictionary = terrain.cargo_state()
	if not bool(state.get("ok", false)) or not state.get("last_request_id") is int:
		return ERR_INVALID_DATA
	_terrain = terrain
	_world_ref = weakref(world)
	_world_id = world.get_instance_id()
	_world_generation = int(world.get_liquid_policy_session_generation())
	_extent = raw_extent
	_bucket_id = bucket_id
	fault = ""
	last_reason = "configured"
	_grade.clear()
	_collected = 0
	_released = 0
	_moved = 0
	_blocked = 0
	_unsupported = 0
	_accepted = 0
	_refused = 0
	_last_request_id = int(state.last_request_id)
	_last_native_tick = int(world.get_tick_index())
	var carried: Dictionary = manifest()
	if not bool(carried.get("ok", false)):
		fault = "native_cargo_manifest_unavailable"
		return ERR_INVALID_DATA
	_initial_carried = int(carried.count)
	return OK


func _live() -> bool:
	if _terrain == null or _world_ref == null or not fault.is_empty():
		return false
	var world: Object = _world_ref.get_ref()
	if not is_instance_valid(world) or world.get_instance_id() != _world_id \
		or _terrain.get("native_world") != world or _terrain.get("extent") != _extent:
		last_reason = "native_owner_replaced"
		return false
	if int(world.get_liquid_policy_session_generation()) != _world_generation:
		last_reason = "native_world_generation_changed"
		return false
	if world.has_failed():
		last_reason = "native_world_failed"
		return false
	return true


func set_grade(points: PackedVector2Array) -> Error:
	if not _live():
		return ERR_UNCONFIGURED
	if points.size() < 2 or points.size() > MAX_PROFILE_POINTS:
		return ERR_INVALID_PARAMETER
	for index: int in range(points.size()):
		var point: Vector2 = points[index]
		if not point.is_finite() or point.x < 0.0 or point.y < 0.0 \
			or point.x >= _extent.x or point.y >= _extent.y:
			return ERR_INVALID_PARAMETER
		if index > 0 and point.x <= points[index - 1].x:
			return ERR_INVALID_PARAMETER
	if points[points.size() - 1].x - points[0].x > MAX_PROFILE_SPAN:
		return ERR_INVALID_PARAMETER
	_grade = points.duplicate()
	last_reason = "grade_configured"
	return OK


func grade_points() -> PackedVector2Array:
	return _grade.duplicate()


func grade_height(x: float) -> float:
	if _grade.size() < 2 or not is_finite(x) or x < _grade[0].x or x > _grade[-1].x:
		return NAN
	for index: int in range(1, _grade.size()):
		if x <= _grade[index].x:
			var a: Vector2 = _grade[index - 1]
			var b: Vector2 = _grade[index]
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return _grade[-1].y


func _point_admitted(point: Vector2) -> bool:
	return point.is_finite() and point.x >= 0.0 and point.y >= 0.0 \
		and point.x < _extent.x and point.y < _extent.y


func propose_capture(actual_mouth: Vector2) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _live() or not _point_admitted(actual_mouth):
		last_reason = "capture_pose_unavailable"
		return result
	result.append({"kind": "collect", "origin": Vector2i(actual_mouth.floor()),
		"bucket_id": _bucket_id, "radius": 4, "max_cells": 16, "reach": 6})
	return result


func propose_dump(actual_mouth: Vector2) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _live() or not _point_admitted(actual_mouth):
		last_reason = "dump_pose_unavailable"
		return result
	result.append({"kind": "release", "origin": Vector2i(actual_mouth.floor()),
		"bucket_id": _bucket_id, "radius": 4, "max_cells": 16, "reach": 6})
	return result


func propose_grade(actual_tip: Vector2, forward: int) -> Array[Dictionary]:
	var proposals: Array[Dictionary] = []
	if not _live() or not _point_admitted(actual_tip) or absi(forward) != 1 or _grade.size() < 2:
		last_reason = "grade_contact_or_profile_unavailable"
		return proposals
	var center := Vector2i(actual_tip.floor())
	var patch := Rect2i(center - Vector2i(CONTACT_RADIUS, CONTACT_RADIUS),
		Vector2i(CONTACT_RADIUS * 2 + 1, CONTACT_RADIUS * 2 + 1))
	patch = patch.intersection(Rect2i(Vector2i.ZERO, _extent))
	var snapshot: Dictionary = _terrain.crop(patch.position, patch.size)
	if not bool(snapshot.get("ok", false)) or not snapshot.get("cells") is PackedByteArray:
		last_reason = "native_contact_crop_unavailable"
		return proposals
	var cells: PackedByteArray = snapshot.cells
	if cells.size() != patch.size.x * patch.size.y:
		last_reason = "native_contact_crop_incomplete"
		return proposals
	# Leading cells first: destinations vacated by earlier proposals cannot be
	# mistaken for new sources. A proposal's one-cell footprint never cuts below
	# the authored profile. Native admission remains responsible for material,
	# masks, capacity and the entire finite displacement path.
	for step_x: int in range(patch.size.x):
		var local_x: int = patch.size.x - 1 - step_x if forward > 0 else step_x
		var x: int = patch.position.x + local_x
		var target_y: float = grade_height(float(x))
		if not is_finite(target_y):
			continue
		for local_y: int in range(patch.size.y - 1, -1, -1):
			var y: int = patch.position.y + local_y
			if y >= ceili(target_y) or cells[local_y * patch.size.x + local_x] == 0:
				continue
			if Vector2(x, y).distance_squared_to(actual_tip) > CONTACT_RADIUS * CONTACT_RADIUS:
				continue
			proposals.append({"kind": "push", "origin": Vector2i(x, y),
				"direction": Vector2i(forward, 0), "radius": 0, "max_cells": 1,
				"reach": 12, "bucket_id": _bucket_id})
			if proposals.size() == MAX_PROPOSALS:
				last_reason = "grade_contact_budget_full"
				return proposals
	last_reason = "grade_proposed" if not proposals.is_empty() else "no_excess_at_blade"
	return proposals


func manifest() -> Dictionary:
	if not _live():
		return {"ok": false, "reason": last_reason}
	var state: Dictionary = _terrain.cargo_state()
	if not bool(state.get("ok", false)) or not state.get("parcels") is PackedInt32Array \
		or not state.get("buckets") is Array:
		return {"ok": false, "reason": "native_cargo_manifest_unavailable"}
	var parcels: PackedInt32Array = state.parcels
	if parcels.size() % 5 != 0 or parcels.size() > 8 * BUCKET_CAPACITY * 5:
		return {"ok": false, "reason": "invalid_native_parcel_envelope"}
	var by_material: Dictionary = {}
	var tuples: Dictionary = {}
	var count: int = 0
	var temperature_min: int = 32767
	var temperature_max: int = -32768
	for offset: int in range(0, parcels.size(), 5):
		if parcels[offset] != _bucket_id:
			continue
		var material: int = parcels[offset + 1]
		var state_a: int = parcels[offset + 2]
		var state_b: int = parcels[offset + 3]
		var temperature: int = parcels[offset + 4]
		if material < 1 or material > 255 or state_a < 0 or state_a > 255 \
			or state_b < 0 or state_b > 255 or temperature < -32768 or temperature > 32767:
			return {"ok": false, "reason": "invalid_native_parcel_tuple"}
		by_material[material] = int(by_material.get(material, 0)) + 1
		var key: String = "%d/%d/%d/%d" % [material, state_a, state_b, temperature]
		tuples[key] = int(tuples.get(key, 0)) + 1
		temperature_min = mini(temperature_min, temperature)
		temperature_max = maxi(temperature_max, temperature)
		count += 1
	var bank: Dictionary = {}
	for raw: Variant in state.buckets:
		if raw is Dictionary and int(raw.get("bucket_id", -1)) == _bucket_id:
			bank = raw
			break
	if bank.is_empty() or int(bank.get("remaining", -1)) != count or count > BUCKET_CAPACITY:
		return {"ok": false, "reason": "native_cargo_count_disagreement"}
	return {"ok": true, "bucket_id": _bucket_id, "count": count,
		"native_last_request_id": int(state.get("last_request_id", -1)),
		"by_material": by_material, "tuples": tuples,
		"temperature_min": temperature_min if count > 0 else 0,
		"temperature_max": temperature_max if count > 0 else 0,
		"carried_density": int(bank.get("carried_density", 0)),
		"carried_mass": float(bank.get("carried_mass", 0.0)),
		"thermal_semantics": "raw stored temperature; chemistry paused in native cargo",
		"authority": "native MechanicalTerrain; copied observation only"}


func observe_receipt(receipt: Dictionary) -> bool:
	return observe_receipts([receipt])


func observe_receipts(receipts: Array) -> bool:
	if not _live():
		return false
	if receipts.size() > 8:
		return _custody_fault("receipt_batch_capacity")
	var serial: int = _last_request_id
	var added: int = 0
	var removed: int = 0
	var moved: int = 0
	var blocked: int = 0
	var unsupported: int = 0
	var accepted: int = 0
	var refused: int = 0
	var native_tick: int = _last_native_tick
	for raw: Variant in receipts:
		if not raw is Dictionary:
			return _custody_fault("invalid_native_receipt")
		var receipt: Dictionary = raw
		if not bool(receipt.get("ok", false)):
			refused += 1
			continue
		for key: String in ["request_id", "bucket_id", "moved", "collected", "released", "remaining"]:
			if not receipt.get(key) is int:
				return _custody_fault("noninteger_native_receipt")
		if int(receipt.bucket_id) != _bucket_id:
			last_reason = "foreign_bucket_receipt"
			_refused += 1
			return false
		if int(receipt.request_id) <= serial:
			last_reason = "stale_native_receipt"
			_refused += 1
			return false
		var row_added: int = int(receipt.collected)
		var row_removed: int = int(receipt.released)
		var row_moved: int = int(receipt.moved)
		if row_added < 0 or row_removed < 0 or row_moved < 0 or row_added + row_removed + row_moved > 64:
			return _custody_fault("native_receipt_exceeds_transfer_budget")
		added += row_added
		removed += row_removed
		moved += row_moved
		var intermediate: int = _initial_carried + _collected + added - _released - removed
		if intermediate < 0 or intermediate > BUCKET_CAPACITY or int(receipt.remaining) != intermediate:
			return _custody_fault("intermediate_cargo_receipt_disagreement")
		blocked += int(receipt.get("blocked", 0))
		unsupported += int(receipt.get("unsupported", 0))
		serial = int(receipt.request_id)
		native_tick = int(receipt.get("tick", native_tick))
		accepted += 1
	var expected: int = _initial_carried + _collected + added - _released - removed
	var actual: Dictionary = manifest()
	if not bool(actual.get("ok", false)) or int(actual.get("count", -1)) != expected:
		return _custody_fault("removed_carried_deposited_disagreement")
	if serial > int(actual.get("native_last_request_id", -1)):
		return _custody_fault("receipt_ahead_of_native_authority")
	_collected += added
	_released += removed
	_moved += moved
	_blocked += blocked
	_unsupported += unsupported
	_last_request_id = serial
	_last_native_tick = native_tick
	_accepted += accepted
	_refused += refused
	last_reason = "custody_accounted"
	return refused == 0


func _custody_fault(reason: String) -> bool:
	fault = reason
	last_reason = reason
	_refused += 1
	return false


func measure_grade(region: Rect2i) -> Dictionary:
	if not _live() or _grade.size() < 2 or region.size.x < 1 or region.size.y < 1 \
		or region.size.x > MAX_SURVEY_WIDTH or region.size.y > MAX_SURVEY_HEIGHT \
		or not Rect2i(Vector2i.ZERO, _extent).encloses(region):
		return {"ok": false, "reason": "invalid_grade_survey"}
	var snapshot: Dictionary = _terrain.crop(region.position, region.size)
	if not bool(snapshot.get("ok", false)) or not snapshot.get("cells") is PackedByteArray:
		return {"ok": false, "reason": "native_grade_crop_unavailable"}
	var cells: PackedByteArray = snapshot.cells
	if cells.size() != region.size.x * region.size.y:
		return {"ok": false, "reason": "native_grade_crop_incomplete"}
	var excess: int = 0
	var deficit: int = 0
	var columns: int = 0
	var missing_columns: int = 0
	var surface_error: float = 0.0
	var maximum_error: float = 0.0
	for local_x: int in range(region.size.x):
		var target_y: float = grade_height(float(region.position.x + local_x))
		if not is_finite(target_y) or target_y < region.position.y or target_y >= region.end.y:
			continue
		columns += 1
		var surface_y: int = region.end.y
		for local_y: int in range(region.size.y):
			var y: int = region.position.y + local_y
			var occupied: bool = cells[local_y * region.size.x + local_x] != 0
			if occupied and surface_y == region.end.y:
				surface_y = y
			if y < ceili(target_y) and occupied:
				excess += 1
			elif y >= ceili(target_y) and not occupied:
				deficit += 1
		if surface_y == region.end.y:
			missing_columns += 1
		var error: float = absf(float(surface_y) - target_y)
		surface_error += error
		maximum_error = maxf(maximum_error, error)
	if columns == 0:
		return {"ok": false, "reason": "survey_has_no_profile_overlap"}
	return {"ok": true, "columns": columns, "missing_columns": missing_columns,
		"cut_cells": excess, "fill_cells": deficit,
		"mean_surface_error": surface_error / float(columns) if columns > 0 else 0.0,
		"maximum_surface_error": maximum_error,
		"tick": int(snapshot.get("tick", -1)), "revision": int(snapshot.get("revision", -1)),
		"semantics": "bounded stored occupancy survey; no compaction or strength inference"}


func telemetry() -> Dictionary:
	var cargo: Dictionary = manifest()
	var expected: int = _initial_carried + _collected - _released
	var difference: Variant = expected - int(cargo.count) if bool(cargo.get("ok", false)) else null
	return {"version": VERSION, "active": _live(), "fault": fault, "reason": last_reason,
		"bucket_id": _bucket_id, "initial_carried": _initial_carried,
		"removed": _collected, "carried": int(cargo.get("count", -1)), "deposited": _released,
		"pushed": _moved, "accounting_difference": difference,
		"accounting_verified": bool(cargo.get("ok", false)) and difference == 0 and fault.is_empty(),
		"blocked": _blocked, "unsupported": _unsupported,
		"accepted_receipts": _accepted, "refused_receipts": _refused,
		"last_request_id": _last_request_id, "last_native_tick": _last_native_tick,
		"cargo": cargo, "contact_radius": CONTACT_RADIUS,
		"maximum_commands_per_grade_pass": MAX_PROPOSALS,
		"soil_owner": "native existing terrain contract; no new soil law"}
