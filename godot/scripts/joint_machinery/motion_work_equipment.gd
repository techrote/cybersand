extends "res://scripts/machinery_lab/equipment.gd"
## Opt-in blade work: native authority, actual tip motion, bounded command credit,
## and explicitly approximate reaction on the physical blade at its real lip.
const Act = preload("res://scripts/joint_machinery/actuation.gd")
const CELLS_PER_TRAVEL: float = 2.0
const MAX_CELLS_PER_REQUEST: int = 4
const MAX_CREDIT: float = 4.0
const MAX_TRAVEL_PER_STEP: float = 8.0
const IMPULSE_PER_MOVED_CELL: float = 0.5
const MAX_PROXY_FORCE: float = 240.0
const MAX_PROXY_POWER: float = 10000.0
var _motion_direction: int = 0
var _sampled_tip := Vector2.ZERO
var _motion_credit: float = 0.0
var _motion_dt: float = 1.0 / 60.0
var _pending_motion: Dictionary = {}
var _motion_totals: Dictionary = _empty_totals()

static func _empty_totals() -> Dictionary:
	return {"requests": 0, "proposed_cells": 0, "moved_cells": 0, "blocked": 0,
		"zero_credit_opportunities": 0, "observed_forward_travel": 0.0, "proxy_impulse_sum": 0.0,
		"proxy_absolute_work_bound": 0.0, "peak_proxy_force": 0.0, "last": {}}

func bind_terrain(terrain: RefCounted) -> Error:
	var result: Error = super.bind_terrain(terrain)
	_motion_direction = 0
	_motion_credit = 0.0
	_pending_motion.clear()
	_motion_totals = _empty_totals()
	return result

func _lip(direction: int) -> Vector2:
	return _pose(_parts[0]) * Vector2(2.5 * direction, 5.0)

func advance(input: Dictionary, delta: float) -> void:
	if configured and str(_spec.get("kind","")) == "blade" and not _parts.is_empty():
		_motion_dt = delta
		var drive: float = float(input.get("drive", 0.0)) if _finite_number(input.get("drive", 0.0)) else 0.0
		var direction: int = 1 if drive > 0.05 else (-1 if drive < -0.05 else 0)
		if input.get("tool", false) != true: direction = 0
		if direction == 0 or direction != _motion_direction:
			_motion_credit = 0.0
			_motion_direction = direction
			if direction != 0: _sampled_tip = _lip(direction)
		else:
			var point: Vector2 = _lip(direction)
			var travel: float = (point.x - _sampled_tip.x) * direction
			_sampled_tip = point
			if not is_finite(travel) or travel < -0.01 or travel > MAX_TRAVEL_PER_STEP:
				# Reverse motion or pose discontinuity cannot purchase transfers.
				_motion_credit = 0.0
			else:
				var forward: float = maxf(0.0, travel)
				_motion_totals.observed_forward_travel += forward
				_motion_credit = minf(MAX_CREDIT, _motion_credit + forward * CELLS_PER_TRAVEL)
	super.advance(input, delta)

func _queue_tool(input: Dictionary) -> void:
	if str(_spec.get("kind", "")) != "blade":
		super._queue_tool(input)
		return
	if not bool(_spec.get("tool_enabled", false)) or _parts.is_empty() or not _pending_motion.is_empty():
		return
	if _motion_direction == 0 or _motion_credit < 1.0:
		_motion_totals.zero_credit_opportunities += 1
		return
	var point: Vector2 = _lip(_motion_direction)
	if not point.is_finite() or point.x < 0 or point.y < 0 or point.x >= _terrain_extent.x or point.y >= _terrain_extent.y:
		return
	var budget: int = mini(MAX_CELLS_PER_REQUEST, floori(_motion_credit))
	_motion_credit -= budget
	_request_serial += 1
	_pending_motion = {"serial": _request_serial, "point": point, "direction": _motion_direction, "budget": budget}
	_requests.append({"kind": "push", "origin": Vector2i(point.floor()), "direction": Vector2i(_motion_direction, -1),
		"radius": 3, "reach": 8, "max_cells": budget, "bucket_id": _bucket_id, "request_id": _request_serial})
	_motion_totals.requests += 1
	_motion_totals.proposed_cells += budget

func accept_material_receipt(receipt: Dictionary) -> bool:
	if str(_spec.get("kind","")) != "blade": return super.accept_material_receipt(receipt)
	if _pending_motion.is_empty() or not _finite_integer(receipt.get("equipment_request_id", receipt.get("request_id")), int(_pending_motion.serial), int(_pending_motion.serial)):
		fault = "Unowned motion-work receipt"
		return false
	var budget: int = int(_pending_motion.budget)
	if not bool(receipt.get("ok", false)) or not _finite_integer(receipt.get("moved"), 0, budget):
		fault = "Native motion-work receipt exceeds admitted budget"
		return false
	if not super.accept_material_receipt(receipt): return false
	var moved: int = int(receipt.moved)
	var direction: int = int(_pending_motion.direction)
	var tip: Vector2 = _pending_motion.point
	var body: RigidBody2D = _parts[0]
	var axis := Vector2(direction, 0)
	var v: float = _velocity_at(body, tip).dot(axis)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if direct == null or not is_finite(v) or not is_finite(direct.inverse_mass) or not is_finite(direct.inverse_inertia):
		fault = "Motion-work application-point mass unavailable"
		return false
	var arm: Vector2 = tip - _pose(body) * direct.center_of_mass_local
	var inverse_mass: float = direct.inverse_mass + pow(arm.cross(axis), 2.0) * direct.inverse_inertia
	var j: float = 0.0
	if moved > 0 and v > 0.0 and inverse_mass > 0.0:
		var requested: float = -minf(moved * IMPULSE_PER_MOVED_CELL, v / inverse_mass)
		j = Act.bounded_impulse(requested, v, inverse_mass, MAX_PROXY_FORCE, MAX_PROXY_POWER, _motion_dt)
		PhysicsServer2D.body_apply_impulse(body.get_rid(), axis * j, tip - _pose(body).origin)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	var work_bound: float = absf(j * v) + 0.5 * inverse_mass * j * j
	_motion_totals.moved_cells += moved
	_motion_totals.blocked += int(receipt.get("blocked", 0))
	_motion_totals.proxy_impulse_sum += absf(j)
	_motion_totals.proxy_absolute_work_bound += work_bound
	_motion_totals.peak_proxy_force = maxf(float(_motion_totals.peak_proxy_force), absf(j) / _motion_dt)
	_motion_totals.last = {"native_request_id": receipt.request_id, "equipment_request_id": _pending_motion.serial,
		"budget": budget, "moved": moved, "tip": [tip.x,tip.y], "direction": direction,
		"relative_tip_speed": v, "applied_impulse": j, "estimated_kinetic_work": j * v + 0.5 * inverse_mass * j * j,
		"absolute_work_bound": work_bound, "native_momentum_closure": false}
	_pending_motion.clear()
	return true

func finish_material_observation() -> bool:
	if not _pending_motion.is_empty():
		fault = "Missing motion-work receipt before native step"
		return false
	return super.finish_material_observation()

func refresh_observation() -> Dictionary:
	var o: Dictionary = super.refresh_observation()
	o["motion_work"] = _motion_totals.duplicate(true)
	o.motion_work["credit"] = _motion_credit
	o.motion_work["pending"] = not _pending_motion.is_empty()
	o.motion_work["scope"] = "native push custody; motion-gated transfer budget; bounded dissipative application-point proxy, not calibrated soil force or closed momentum exchange"
	return o

func clear_actions() -> void:
	super.clear_actions()
	_motion_direction = 0
	_motion_credit = 0.0
	_pending_motion.clear()
