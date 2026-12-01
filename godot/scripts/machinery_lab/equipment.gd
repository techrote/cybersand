extends "res://scripts/machinery_lab/recovery.gd"
const Excavation = preload("res://scripts/machinery_lab/excavation.gd")
var excavation: RefCounted
var grade_enabled: bool = false
var _profile := PackedVector2Array([Vector2(148,345), Vector2(420,345)])
var _material_batch: Array[Dictionary] = []
var _terrain_extent := Vector2i(8192, 2048)

func bind_terrain(terrain: RefCounted) -> Error:
	excavation = Excavation.new()
	_material_batch.clear()
	var result: Error = excavation.configure(terrain, _bucket_id)
	if result != OK: return result
	_terrain_extent = terrain.extent
	return excavation.set_grade(_profile)

func set_grade_profile(points: PackedVector2Array, enabled: bool = true) -> Error:
	if excavation == null: return ERR_UNCONFIGURED
	var result: Error = excavation.set_grade(points)
	if result != OK: return result
	_profile = points.duplicate()
	grade_enabled = enabled
	return OK

func _queue_tool(input: Dictionary) -> void:
	if not grade_enabled or str(_spec.kind) != "blade":
		super._queue_tool(input)
		return
	if excavation == null or not bool(_spec.tool_enabled) or _requests.size() >= 4 or _parts.is_empty(): return
	var drive: float = clampf(float(input.get("drive", 0.0)), -1.0, 1.0) if _finite_number(input.get("drive", 0.0)) else 0.0
	if absf(drive) < 0.05 and input.get("tool", false) != true: return
	var tip: Vector2 = _pose(_parts[0]) * Vector2(-2.5 if drive < 0.0 else 2.5, 5.0)
	for proposal: Dictionary in excavation.propose_grade(tip, -1 if drive < 0.0 else 1):
		if _requests.size() >= 4: break
		_request_serial += 1
		var command: Dictionary = proposal.duplicate(true)
		command["bucket_id"] = _bucket_id
		command["request_id"] = _request_serial
		_requests.append(command)

func accept_material_receipt(receipt: Dictionary) -> bool:
	var accepted: bool = super.accept_material_receipt(receipt)
	if not accepted:
		fault = "Equipment refused native material receipt."
		return false
	if _material_batch.size() >= 4:
		fault = "Material observation batch capacity exceeded."
		return false
	_material_batch.append(receipt.duplicate(true))
	return true

func finish_material_observation() -> bool:
	if excavation == null: return false
	if _material_batch.is_empty(): return true
	var accepted: bool = excavation.observe_receipts(_material_batch)
	_material_batch.clear()
	if not accepted: fault = "Native cargo audit refused: " + str(excavation.fault)
	return accepted

func refresh_observation() -> Dictionary:
	var result: Dictionary = super.refresh_observation()
	result["grade_enabled"] = grade_enabled
	result["excavation"] = excavation.telemetry() if excavation != null else {}
	return result

func export_state() -> Dictionary:
	var result: Dictionary = super.export_state()
	var points: Array = []
	for point: Vector2 in _profile: points.append([point.x, point.y])
	result["machinery_grade"] = {"schema": 1, "enabled": grade_enabled, "points": points}
	return result

func restore_state(state: Dictionary) -> Error:
	var saved: Variant = state.get("machinery_grade")
	if not saved is Dictionary or saved.get("schema") != 1 or not saved.get("enabled") is bool or not saved.get("points") is Array:
		return ERR_INVALID_DATA
	var points := PackedVector2Array()
	if saved.points.size() < 2 or saved.points.size() > 8: return ERR_INVALID_DATA
	for row: Variant in saved.points:
		if not row is Array or row.size() != 2 or not _finite_number(row[0]) or not _finite_number(row[1]): return ERR_INVALID_DATA
		var point := Vector2(float(row[0]), float(row[1]))
		if point.x < 0.0 or point.y < 0.0 or point.x >= _terrain_extent.x or point.y >= _terrain_extent.y: return ERR_INVALID_DATA
		if not points.is_empty() and point.x <= points[-1].x: return ERR_INVALID_DATA
		points.append(point)
	if points[-1].x - points[0].x > 512.0: return ERR_INVALID_DATA
	var result: Error = super.restore_state(state)
	if result != OK: return result
	_profile = points
	grade_enabled = saved.enabled
	_material_batch.clear()
	return OK

func shutdown() -> void:
	_material_batch.clear()
	excavation = null
	super.shutdown()
