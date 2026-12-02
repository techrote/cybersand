extends "res://tests/pixeltanks/equipment_loaded.gd"

# Uses the production Equipment, selected Bridge and inherited body constructor.
# Only the fixture creates/removes the authored static obstacle. No measured
# body transform is assigned after the apparatus starts.
const BLOCKED_STEPS: int = 600
const RELEASE_STEPS: int = 360
const OBSTACLE_DEPTH: float = 12.0
const MAX_PENETRATION: float = 0.75
const IMPACT_STEP: int = 540


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"), "Selected Rapier backend required")
	if not failures.is_empty():
		_finish(started)
		return
	var free: Dictionary = await _collision_case(false)
	var blocked: Dictionary = await _collision_case(true)
	if not free.is_empty() and not blocked.is_empty():
		_check(absf(float(free.obstacle_top) - float(blocked.obstacle_top)) < 0.001, "Matched initial geometry")
		_check(float(free.phase_end_y) > float(blocked.phase_end_y) + 8.0, "Named obstacle resists identical bucket actuation")
		_check(absf(float(free.final_y) - float(blocked.final_y)) < 1.0, "Removal recovers matched free endpoint")
	_check(rows.size() == 2, "Both free and blocked-then-released controls complete")
	_finish(started)


func _bucket_bottom(bucket: RigidBody2D, size: Vector2) -> float:
	var pose: Transform2D = Equipment._pose(bucket)
	var bottom: float = -INF
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			bottom = maxf(bottom, (pose * Vector2(x * size.x, y * size.y)).y)
	return bottom


func _contact_with(body: RigidBody2D, collider: RID) -> bool:
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if state == null:
		return false
	for index: int in range(state.get_contact_count()):
		if state.get_contact_collider(index) == collider:
			return true
	return false


func _collision_case(blocked: bool) -> Dictionary:
	var label: String = "blocked_then_released" if blocked else "free"
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner, Vector2(120.0, 100.0), Vector2(24.0, 8.0), 8.0)
	chassis.freeze = true
	chassis.gravity_scale = 0.0
	var equipment = Equipment.new()
	owner.add_child(equipment)
	var spec: Dictionary = Equipment.default_spec("excavator")
	spec.outriggers = false
	spec.gravity = 0.0
	_check(equipment.configure(chassis, spec, owner.get_world_2d().space, 1) == OK, label + ": production excavator admitted")
	if not equipment.configured:
		equipment.shutdown()
		owner.queue_free()
		await process_frame
		return {}
	var bodies: Array[RigidBody2D] = [chassis]
	bodies.append_array(equipment.bodies())
	var sizes := PackedVector2Array([Vector2(24.0, 8.0)])
	sizes.append_array(equipment.body_sizes())
	var bucket: RigidBody2D = equipment.bodies()[equipment._bucket_index]
	var bucket_size: Vector2 = equipment.body_sizes()[equipment._bucket_index]
	var obstacle_top: float = _bucket_bottom(bucket, bucket_size) + 6.0
	var obstacle: StaticBody2D = null
	var obstacle_rid := RID()
	if blocked:
		obstacle = StaticBody2D.new()
		obstacle.name = "NamedBucketObstacle"
		obstacle.position = Vector2(120.0, obstacle_top + OBSTACLE_DEPTH * 0.5)
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(600.0, OBSTACLE_DEPTH)
		collider.shape = shape
		obstacle.add_child(collider)
		owner.add_child(obstacle)
		obstacle_rid = obstacle.get_rid()
	var bridge = Bridge.new()
	var admitted: Error = bridge.initialize(owner.get_world_2d().space, bodies, sizes)
	_check(admitted == OK, label + ": selected sole step owner admitted")
	if admitted != OK:
		equipment.shutdown()
		owner.queue_free()
		await process_frame
		return {}
	bridge.step()
	_check(absf(obstacle_top - _bucket_bottom(bucket, bucket_size) - 6.0) < 0.05, label + ": initial six-cell obstacle clearance")
	_check(bucket.continuous_cd == RigidBody2D.CCD_MODE_CAST_SHAPE, label + ": production swept collision enabled")
	if blocked:
		var obstacle_pose: Transform2D = PhysicsServer2D.body_get_state(obstacle_rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		_check(obstacle_pose.origin.distance_to(obstacle.global_position) < 0.001, "Named obstacle has actual authored physics pose")
	var finite: bool = true
	var contact_ticks: int = 0
	var driven_contact_ticks: int = 0
	var clear_after_removal_ticks: int = 0
	var max_penetration: float = 0.0
	var max_pin_error: float = 0.0
	var max_limit_error: float = 0.0
	var max_applied_torque: float = 0.0
	var maximum_demand: float = 0.0
	var phase_end_y: float = 0.0
	var pre_impact_limit_gap: float = INF
	var impact_impulse: float = 0.0
	var removal_observed: bool = false
	var checkpoints: Array[Dictionary] = []
	var started: int = Time.get_ticks_usec()
	for tick: int in range(BLOCKED_STEPS + RELEASE_STEPS):
		if tick == BLOCKED_STEPS and blocked:
			obstacle.free()
			removal_observed = not is_instance_valid(obstacle)
		equipment.advance({"equipment_axis": Vector3(1.0, 0.0, 0.0)}, DT)
		var boom: Dictionary = equipment._rotary[0]
		var effective_torque: float = float(boom.torque)
		if tick == IMPACT_STEP:
			var relative: float = wrapf(Equipment._pose(boom.b).get_rotation() - Equipment._pose(boom.a).get_rotation(), -PI, PI)
			pre_impact_limit_gap = absf(float(boom.limits.y) - relative)
			# Declared equal/opposite actuator impulse within the same force cap.
			# In the free control the boom has already reached its physical stop.
			impact_impulse = minf(40.0, maxf(0.0, float(spec.max_torque) - absf(effective_torque)) * DT)
			PhysicsServer2D.body_apply_torque_impulse(boom.a.get_rid(), -impact_impulse)
			PhysicsServer2D.body_apply_torque_impulse(boom.b.get_rid(), impact_impulse)
			effective_torque += impact_impulse / DT
		max_applied_torque = maxf(max_applied_torque, absf(effective_torque))
		bridge.step()
		for body: RigidBody2D in bodies:
			finite = finite and Equipment._pose(body).is_finite() and Equipment._velocity(body).is_finite() and is_finite(Equipment._omega(body))
		finite = finite and equipment.fault.is_empty()
		for joint: Dictionary in equipment._rotary:
			var a: Transform2D = Equipment._pose(joint.a)
			var b: Transform2D = Equipment._pose(joint.b)
			max_pin_error = maxf(max_pin_error, (a * Vector2(joint.anchor_a)).distance_to(b * Vector2(joint.anchor_b)))
			var angle: float = wrapf(b.get_rotation() - a.get_rotation(), -PI, PI)
			var limits: Vector2 = joint.limits
			max_limit_error = maxf(max_limit_error, maxf(limits.x - angle, angle - limits.y))
			max_applied_torque = maxf(max_applied_torque, absf(float(joint.torque)))
		var bottom: float = _bucket_bottom(bucket, bucket_size)
		if blocked and tick < BLOCKED_STEPS:
			max_penetration = maxf(max_penetration, bottom - obstacle_top)
			maximum_demand = maxf(maximum_demand, absf(float(boom.error)))
			if _contact_with(bucket, obstacle_rid):
				contact_ticks += 1
				if absf(float(boom.torque)) > 1.0:
					driven_contact_ticks += 1
		elif blocked and not _contact_with(bucket, obstacle_rid):
			clear_after_removal_ticks += 1
		if tick == BLOCKED_STEPS - 1:
			phase_end_y = Equipment._pose(bucket).origin.y
		if tick in [0, 60, IMPACT_STEP, BLOCKED_STEPS - 1, BLOCKED_STEPS + RELEASE_STEPS - 1]:
			checkpoints.append({"tick": tick, "bucket_y": Equipment._pose(bucket).origin.y,
				"bucket_bottom": bottom, "boom_angle": wrapf(Equipment._pose(boom.b).get_rotation() - Equipment._pose(boom.a).get_rotation(), -PI, PI),
				"boom_target": float(boom.target), "boom_torque": float(boom.torque)})
		if tick % 120 == 119:
			await process_frame
	var final_y: float = Equipment._pose(bucket).origin.y
	_check(finite, label + ": finite poses and velocities")
	_check(max_pin_error < 2.0, label + ": inherited two-cell pin error bound")
	_check(max_limit_error < 0.12, label + ": shared 0.12-radian limit error bound")
	_check(max_applied_torque <= float(spec.max_torque) + 0.001, label + ": combined motor and impact torque bounded")
	_check(impact_impulse > 0.0 and impact_impulse <= float(spec.max_torque) * DT, label + ": bounded physical impact submitted")
	if blocked:
		_check(contact_ticks >= 60, "Sustained bucket contact with the named obstacle")
		_check(driven_contact_ticks >= 60 and maximum_demand > 0.1, "Contact resists continued actuator demand")
		_check(max_penetration <= MAX_PENETRATION, "No bucket corner tunnels through the surface beyond the fixed 0.75-cell tolerance")
		_check(removal_observed and clear_after_removal_ticks >= RELEASE_STEPS - 2, "Removing only the obstacle removes its contact")
		_check(final_y > phase_end_y + 8.0, "Obstacle removal permits further powered bucket travel")
	else:
		_check(phase_end_y > obstacle_top + 8.0, "Free control traverses deliberately blocked region")
		_check(pre_impact_limit_gap < 0.03, "Impulse strikes an actual upper joint limit")
	var ids: Array[int] = []
	for body: RigidBody2D in bodies:
		ids.append(body.get_instance_id())
	var result: Dictionary = {"case": label, "semantic_ticks": BLOCKED_STEPS + RELEASE_STEPS,
		"fixed_delta": DT, "obstacle_top": obstacle_top, "obstacle_depth": OBSTACLE_DEPTH,
		"phase_end_y": phase_end_y, "final_y": final_y, "named_contact_ticks": contact_ticks,
		"driven_contact_ticks": driven_contact_ticks, "clear_after_removal_ticks": clear_after_removal_ticks,
		"maximum_corner_penetration_cells": max_penetration, "corner_penetration_bound_cells": MAX_PENETRATION,
		"maximum_pin_error_cells": max_pin_error, "maximum_limit_error_rad": max_limit_error,
		"maximum_applied_torque": max_applied_torque, "torque_cap": float(spec.max_torque),
		"pre_impact_limit_gap_rad": pre_impact_limit_gap, "impact_impulse": impact_impulse,
		"maximum_blocked_target_error_rad": maximum_demand, "checkpoints": checkpoints,
		"wall_ms": (Time.get_ticks_usec() - started) / 1000.0,
		"scope": "real production three-link bucket; fixed reaction frame; no native soil model"}
	rows.append(result)
	bridge.shutdown()
	equipment.shutdown()
	owner.queue_free()
	await process_frame
	for identity: int in ids:
		_check(not is_instance_id_valid(identity), label + ": body retired")
	return result


func _finish(started: int) -> void:
	var result: Dictionary = {"suite": "machinery-bucket-collision-v1", "checks": checks,
		"failures": failures, "rows": rows, "wall_ms": (Time.get_ticks_usec() - started) / 1000.0,
		"owner_physically_qualified": false}
	var encoded: String = JSON.stringify(result)
	print("MACHINERY_BUCKET_COLLISION " + encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--machinery-output="):
			var output := FileAccess.open(argument.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if output != null:
				output.store_string(encoded + "\n")
	quit(0 if failures.is_empty() else 1)

