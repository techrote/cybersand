extends RefCounted

# Experimental immutable-rectangle bridge for the mixed environmental witness.
# Uses the selected interval owner's completed body observation and live RID
# readback. Native World validates session/epoch, immutable geometry and serial.
# No independent advancement, material writes or reciprocal force delivery.
const Owner = preload("res://scripts/rapier_owned_session.gd")
const DT: float = 1.0 / 60.0
const SERIAL_LIMIT: int = 1000000

static func pack(observation: Dictionary, rids: Dictionary, ids: Array[int],
		generation: int, revision: int) -> Dictionary:
	if generation <= 0 or revision <= 0 or ids.is_empty() or ids.size() > 3:
		return {}
	if observation.get("generation") != generation or observation.get("roster_revision") != revision:
		return {}
	if not observation.get("body_ids") is PackedInt64Array or not observation.get("states") is PackedFloat64Array:
		return {}
	var observed_ids: PackedInt64Array = observation.body_ids
	var observed: PackedFloat64Array = observation.states
	if observed.size() != observed_ids.size() * Owner.OBSERVATION_STRIDE:
		return {}
	var states := PackedFloat64Array()
	var geometry := PackedFloat64Array()
	var bodies: Array[Dictionary] = []
	var serial: int = int(observation.step) % SERIAL_LIMIT
	var seen: Dictionary = {}
	for id: int in ids:
		if id <= 0 or seen.has(id) or not rids.has(id):
			return {}
		seen[id] = true
		var at: int = observed_ids.find(id)
		if at < 0:
			return {}
		at *= Owner.OBSERVATION_STRIDE
		var rid: RID = rids[id]
		if not rid.is_valid() or PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_RIGID:
			return {}
		if PhysicsServer2D.body_get_shape_count(rid) != 1:
			return {}
		var shape: RID = PhysicsServer2D.body_get_shape(rid, 0)
		if PhysicsServer2D.shape_get_type(shape) != PhysicsServer2D.SHAPE_RECTANGLE:
			return {}
		var shape_pose: Transform2D = PhysicsServer2D.body_get_shape_transform(rid, 0)
		if shape_pose.x != Vector2.RIGHT or shape_pose.y != Vector2.DOWN:
			return {}
		var size: Vector2 = Vector2(PhysicsServer2D.shape_get_data(shape)) * 2.0
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var mass: float = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS)
		var inertia: float = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA)
		var friction: float = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_FRICTION)
		var local_com: Vector2 = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
		if pose.origin != Vector2(observed[at], observed[at + 1]) or pose.get_rotation() != observed[at + 2] \
			or velocity != Vector2(observed[at + 3], observed[at + 4]) or omega != observed[at + 5]:
			return {}
		if not pose.is_finite() or not size.is_finite() or size.x < 1.0 or size.y < 1.0 \
			or not local_com.is_finite() or not velocity.is_finite() or not is_finite(omega) \
			or not is_finite(mass) or mass <= 0.0 or not is_finite(inertia) or inertia <= 0.0 \
			or not is_finite(friction) or friction < 0.0 or friction > 16.0:
			return {}
		var com: Vector2 = pose * local_com
		var center: Vector2 = pose * shape_pose.origin
		var relative: Vector2 = shape_pose.origin - local_com
		var proxy: int = bodies.size() + 1
		geometry.append_array(PackedFloat64Array([relative.x, relative.y, size.x, size.y]))
		# DT denotes the native material interval, not a mechanical substep.
		states.append_array(PackedFloat64Array([proxy, center.x, center.y, pose.get_rotation(),
			size.x, size.y, velocity.x, velocity.y, omega, mass, serial, inertia,
			com.x, com.y, friction, DT, generation]))
		bodies.append({"id": proxy, "instance_id": id, "generation": generation,
			"first_proxy": proxy, "count": 1, "budget": 20, "gravity": 0.0,
			"external_drive": false, "local_com": local_com})
	return {"states": states, "geometry": geometry, "bodies": bodies,
		"session": generation, "epoch": revision}
