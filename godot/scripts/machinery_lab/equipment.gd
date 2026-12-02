extends "res://scripts/machinery_lab/recovery.gd"
const Excavation = preload("res://scripts/machinery_lab/excavation.gd")
var excavation: RefCounted
var grade_enabled: bool = false
var _profile := PackedVector2Array()
var _material_batch: Array[Dictionary] = []
var _terrain_extent := Vector2i(8192, 2048)
var _actuator_max_power: float = 1.0
var _actuator_work: Dictionary = {}
var _hook_max_mass: float = 48.0
var _hook_reason: String = "not_attached"

func configure(chassis: RigidBody2D, specification: Dictionary,
		space: RID = RID(), bucket_id: int = 1) -> Error:
	for key: String in ["max_actuator_power", "hook_max_mass"]:
		if specification.has(key) and (not _finite_number(specification[key])
			or float(specification[key]) <= 0.0
			or float(specification[key]) > (10000000.0 if key == "max_actuator_power" else 256.0)):
			return ERR_INVALID_PARAMETER
	var result: Error = super.configure(chassis, specification, space, bucket_id)
	if result != OK: return result
	# A finite transient reserve around rated target-speed work. This is model
	# energy, not SI hydraulic power; catalogues may author a smaller rating.
	_actuator_max_power = float(specification.get("max_actuator_power",
		float(_spec.max_torque) * float(_spec.actuator_speed) * maxi(1, _rotary.size()) * 4.0))
	_hook_max_mass = float(specification.get("hook_max_mass", 48.0))
	return OK

func bind_terrain(terrain: RefCounted) -> Error:
	excavation = Excavation.new()
	_material_batch.clear()
	var result: Error = excavation.configure(terrain, _bucket_id)
	if result != OK: return result
	_terrain_extent = terrain.extent
	# The donor's absolute (148,345)..(420,345) grade was tied to its laboratory.
	# A fresh Workshop derives a valid local profile from its actual implement.
	# Once authored, a grade remains fixed in World coordinates during travel.
	if _profile.is_empty(): _profile = _local_grade(128.0, 0.0)
	return excavation.set_grade(_profile)

func _local_grade(span: float, height_offset: float) -> PackedVector2Array:
	var point: Vector2 = tool_focus_point()
	var width: float = clampf(span, 2.0, minf(512.0, float(_terrain_extent.x - 1)))
	var left: float = clampf(point.x - width * 0.5, 0.0, float(_terrain_extent.x - 1) - width)
	var height: float = clampf(point.y + height_offset, 0.0, float(_terrain_extent.y - 1))
	return PackedVector2Array([Vector2(left, height), Vector2(left + width, height)])

func recenter_grade(span: float = 128.0, height_offset: float = 0.0) -> Error:
	if not is_finite(span) or not is_finite(height_offset) or absf(height_offset) > 96.0:
		return ERR_INVALID_PARAMETER
	if str(_spec.get("kind", "none")) != "blade": return ERR_UNAVAILABLE
	return set_grade_profile(_local_grade(span, height_offset), true)

func tool_focus_point() -> Vector2:
	if _bucket_index >= 0 and _bucket_index < _parts.size():
		return _pose(_parts[_bucket_index]) * Vector2(3.0, 5.0)
	if str(_spec.get("kind", "none")) == "blade" and not _parts.is_empty():
		return _pose(_parts[0]) * Vector2(2.5, 5.0)
	return _tether_origin() if configured else Vector2.ZERO

func operation_descriptor() -> Dictionary:
	var kind: String = str(_spec.get("kind", "none"))
	var axes: Array[String] = []
	for joint: Dictionary in _rotary: axes.append(str(joint.name).capitalize())
	return {"kind": kind, "axes": axes, "supports": not _legs.is_empty(),
		"primary": "Collect" if kind == "excavator" else "Hook" if kind == "crane" else "Push" if kind == "blade" else "Winch",
		"secondary": "Deposit" if kind == "excavator" else "Release hook" if kind == "crane" else "Release tether",
		"native_cargo": kind == "excavator", "grade": kind == "blade",
		"focus": tool_focus_point(), "max_actuator_power": _actuator_max_power,
		"hook_max_mass": _hook_max_mass, "power_units": "model energy / second; not SI"}

func retirement_refusal() -> String:
	if _bucket_count > 0 or _bucket_mass > 0.0:
		return "Deposit every native cargo cell before retiring this machine."
	if not _grapple.is_empty(): return "Release the independent payload before retiring this machine."
	if not _tether.is_empty(): return "Release the anchor or winch before retiring this machine."
	if not _requests.is_empty() or not _material_batch.is_empty():
		return "Finish the pending material transaction before retiring this machine."
	return ""

func can_retire() -> bool:
	return retirement_refusal().is_empty()

func _drive_legs(delta: float) -> void:
	super._drive_legs(delta)
	# The inherited owner calls this after sampling all rotary demands and before
	# applying them. Sample AFTER support reactions, combine shared-body impulses,
	# then cap their aggregate positive work. There is no extra physics step.
	var impulses: Dictionary = {}
	var bodies_by_id: Dictionary = {}
	for joint: Dictionary in _rotary:
		for endpoint: int in range(2):
			var body: RigidBody2D = joint.a if endpoint == 0 else joint.b
			var id: int = body.get_instance_id()
			impulses[id] = float(impulses.get(id, 0.0)) + float(joint.torque) * delta * (-1.0 if endpoint == 0 else 1.0)
			bodies_by_id[id] = body
	var positive_linear_work: float = 0.0
	var signed_linear_work: float = 0.0
	var quadratic_work: float = 0.0
	for id: int in impulses:
		var body: RigidBody2D = bodies_by_id[id]
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		if direct == null or not is_finite(float(direct.inverse_inertia)) or float(direct.inverse_inertia) < 0.0:
			fault = "Actuator inertia observation unavailable."
			for joint: Dictionary in _rotary: joint.torque = 0.0
			return
		var impulse: float = float(impulses[id])
		var work: float = _omega(body) * impulse
		signed_linear_work += work
		positive_linear_work += maxf(0.0, work)
		quadratic_work += 0.5 * impulse * impulse * float(direct.inverse_inertia)
	var energy_budget: float = _actuator_max_power * delta
	var scale: float = actuator_work_scale(positive_linear_work, quadratic_work, energy_budget)
	for joint: Dictionary in _rotary:
		joint["requested_torque"] = float(joint.torque)
		joint["power_limited"] = scale < 1.0 and absf(float(joint.torque)) > 0.0
		joint.torque = float(joint.torque) * scale
		joint.saturated = bool(joint.saturated) or bool(joint.power_limited)
		var stalled: bool = bool(joint.saturated) and absf(float(joint.error)) > 0.12 \
			and absf(_omega(joint.b) - _omega(joint.a)) < 0.04
		joint["stall_seconds"] = float(joint.get("stall_seconds", 0.0)) + delta if stalled else 0.0
	_actuator_work = {"max_power": _actuator_max_power, "scale": scale,
		"positive_work_bound": positive_linear_work * scale + quadratic_work * scale * scale,
		"kinetic_work": signed_linear_work * scale + quadratic_work * scale * scale,
		"energy_budget": energy_budget, "power_limited": scale < 1.0,
		"scope": "rotary impulses before solver; support, winch and terrain work separate"}

static func actuator_work_scale(linear_positive: float, quadratic: float, budget: float) -> float:
	if not is_finite(linear_positive) or not is_finite(quadratic) or not is_finite(budget) \
		or linear_positive < 0.0 or quadratic < 0.0 or budget <= 0.0:
		return 0.0
	if linear_positive + quadratic <= budget: return 1.0
	# Stable positive root of q*s*s + a*s = budget, including starting at rest.
	return clampf(2.0 * budget / (linear_positive + sqrt(linear_positive * linear_positive + 4.0 * quadratic * budget)), 0.0, 1.0)

func attach_grapple() -> bool:
	if not configured or str(_spec.kind) != "crane" or _bucket_index < 0 or not _grapple.is_empty(): return false
	var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	if direct == null: return false
	var origin: Vector2 = _pose(_parts[_bucket_index]).origin
	var query := PhysicsRayQueryParameters2D.create(origin, origin + Vector2.DOWN * 14.0, 1, _excluded)
	var hit: Dictionary = direct.intersect_ray(query)
	if hit.is_empty() or not hit.get("collider") is RigidBody2D:
		_hook_reason = "no_payload_in_reach"
		return false
	var payload: RigidBody2D = hit.collider
	if not is_finite(payload.mass) or payload.mass <= 0.0 or payload.mass > _hook_max_mass:
		_hook_reason = "payload_exceeds_hook_rating"
		return false
	var attached: bool = super.attach_grapple()
	_hook_reason = "attached" if attached else "payload_not_admitted"
	return attached

func advance(input: Dictionary, delta: float) -> void:
	if not _grapple.is_empty():
		var payload: Variant = _grapple.target.get_ref()
		if is_instance_valid(payload) and payload is RigidBody2D and payload.mass > _hook_max_mass:
			detach_grapple()
			_hook_reason = "payload_rating_changed"
	super.advance(input, delta)
	if not _recovery_fault.is_empty(): fault = _recovery_fault

func detach_grapple() -> void:
	var was_attached: bool = not _grapple.is_empty()
	super.detach_grapple()
	if was_attached: _hook_reason = "released"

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
	# Refuse before the inherited acknowledgement can mutate rigid cargo mass.
	if _material_batch.size() >= 4:
		fault = "Material observation batch capacity exceeded."
		return false
	var accepted: bool = super.accept_material_receipt(receipt)
	if not accepted:
		fault = "Equipment refused native material receipt."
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
	result["actuator_work"] = _actuator_work.duplicate(true)
	result["hook_rating"] = {"max_mass": _hook_max_mass, "reason": _hook_reason}
	result["operation"] = operation_descriptor()
	for index: int in range(_rotary.size()):
		result.actuators[index]["power_limited"] = bool(_rotary[index].get("power_limited", false))
		result.actuators[index]["stalled"] = float(_rotary[index].get("stall_seconds", 0.0)) >= 0.4
	return result

func export_state() -> Dictionary:
	var result: Dictionary = super.export_state()
	var points: Array = []
	for point: Vector2 in _profile: points.append([point.x, point.y])
	result["machinery_grade"] = {"schema": 1, "enabled": grade_enabled, "points": points}
	result["machinery_drive"] = {"schema": 1, "max_actuator_power": _actuator_max_power, "hook_max_mass": _hook_max_mass}
	return result

func restore_state(state: Dictionary) -> Error:
	# Older donor continuations retain their definition-derived ratings. A new
	# save must match the reconstructed equipment configuration before mutation.
	if state.has("machinery_drive"):
		var drive: Variant = state.machinery_drive
		if not drive is Dictionary or drive.get("schema") != 1 \
			or not _finite_number(drive.get("max_actuator_power")) or not _finite_number(drive.get("hook_max_mass")) \
			or not is_equal_approx(float(drive.max_actuator_power), _actuator_max_power) \
			or not is_equal_approx(float(drive.hook_max_mass), _hook_max_mass): return ERR_INVALID_DATA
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
	_actuator_work.clear()
	return OK

func shutdown() -> void:
	_material_batch.clear()
	_actuator_work.clear()
	excavation = null
	super.shutdown()
