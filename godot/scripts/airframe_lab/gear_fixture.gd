extends Node2D

## Bounded, main-thread landing-gear workload. The caller owns the physics space
## and calls before_step/after_step once around its existing solve/flush fence.
## Wheel bodies are explicit auxiliary fixture mass, not additional aircraft cells.
## State contains application values only; no solver handles enter reconstruction.
## Recovered after executor loss; qualification requires a fresh source receipt.
const SCHEMA: String = "cybersand-airframe-gear-v1"
const WHEEL_MASS: float = 0.25
const WHEEL_RADIUS: float = 4.0
const RETRACTED_LENGTH: float = 6.0
const EXTENDED_LENGTH: float = 18.0
const COMPRESSION_STOP: float = 4.0
const GROOVE_LENGTH: float = 24.0
const MOUNTS: Array[Vector2] = [Vector2(-18.0, 6.0), Vector2(18.0, 6.0)]
const MAX_GENERATION: int = 9007199254740991

var generation: int = 0
var active: bool = false
var extension: float = 1.0
var collapse_impulse: float = 80.0
var fault: String = ""
var _chassis: RigidBody2D
var _wheels: Array[RigidBody2D] = []
var _grooves: Array[GrooveJoint2D] = []
var _springs: Array[DampedSpringJoint2D] = []
var _collapsed: Array[bool] = [false, false]
var _peak_impulses: Array[float] = [0.0, 0.0]
var _contact_steps: Array[int] = [0, 0]
var _pending_extension: float = -1.0
var _pending_collapse: int = 0
var _steps: int = 0


func configure(chassis: RigidBody2D, owner_generation: int, options: Dictionary = {}) -> bool:
	if active or not is_inside_tree() or not is_instance_valid(chassis) or not chassis.is_inside_tree() \
		or chassis.get_world_2d().space != get_world_2d().space or owner_generation <= 0 \
		or owner_generation > MAX_GENERATION:
		fault = "invalid_gear_owner_or_generation"
		return false
	var extension_value: Variant = options.get("extension", 1.0)
	var impulse_value: Variant = options.get("collapse_impulse", 80.0)
	if not (extension_value is int or extension_value is float) or not (impulse_value is int or impulse_value is float):
		fault = "invalid_gear_configuration_type"
		return false
	var requested: float = float(extension_value)
	var threshold: float = float(impulse_value)
	if not is_finite(requested) or requested < 0.0 or requested > 1.0 \
		or not is_finite(threshold) or threshold <= 0.0 or threshold > 1000000.0:
		fault = "invalid_gear_configuration"
		return false
	_chassis = chassis
	generation = owner_generation
	extension = requested
	collapse_impulse = threshold
	_collapsed = [false, false]
	_peak_impulses = [0.0, 0.0]
	_contact_steps = [0, 0]
	_pending_extension = -1.0
	_pending_collapse = 0
	_steps = 0
	for side: int in range(2):
		_make_wheel(side)
		_make_joints(side)
	active = true
	fault = ""
	queue_redraw()
	return true


func request_extension(value: float, owner_generation: int) -> bool:
	if not _current(owner_generation) or not is_finite(value) or value < 0.0 or value > 1.0:
		return false
	_pending_extension = value
	return true


func request_collapse(side: int, owner_generation: int) -> bool:
	if not _current(owner_generation) or side < 0 or side >= 2 or _collapsed[side]:
		return false
	_pending_collapse |= 1 << side
	return true


func before_step(owner_generation: int) -> bool:
	if not _current(owner_generation):
		return false
	if _pending_extension >= 0.0:
		extension = _pending_extension
		_pending_extension = -1.0
		for spring: DampedSpringJoint2D in _springs:
			if is_instance_valid(spring):
				spring.rest_length = _rest_length()
				spring.length = _rest_length()
	var collapse_bits: int = _pending_collapse
	_pending_collapse = 0
	for side: int in range(2):
		if collapse_bits & (1 << side):
			_collapse(side)
	queue_redraw()
	return true


func after_step(owner_generation: int) -> bool:
	if not _current(owner_generation):
		return false
	_steps += 1
	for side: int in range(2):
		if not is_instance_valid(_wheels[side]):
			fault = "missing_owned_wheel"
			return false
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(_wheels[side].get_rid())
		if state == null:
			continue
		var impulse: float = 0.0
		var contacts: int = state.get_contact_count()
		for contact: int in range(contacts):
			impulse += state.get_contact_impulse(contact).length()
		if contacts > 0:
			_contact_steps[side] += 1
		_peak_impulses[side] = maxf(_peak_impulses[side], impulse)
		if not _collapsed[side] and impulse > collapse_impulse:
			_pending_collapse |= 1 << side
	queue_redraw()
	return true


func wheels() -> Array[RigidBody2D]:
	return _wheels.duplicate()


func snapshot() -> Dictionary:
	var positions: Array = []
	var finite: bool = true
	for wheel: RigidBody2D in _wheels:
		var motion: Dictionary = _wheel_motion(wheel)
		positions.append(motion.position)
		finite = finite and Vector2(motion.position).is_finite() and Vector2(motion.velocity).is_finite() \
			and is_finite(float(motion.angle)) and is_finite(float(motion.angular_velocity))
	return {"generation": generation, "active": active, "extension": extension, "collapsed": _collapsed.duplicate(),
		"peak_impulses": _peak_impulses.duplicate(), "contact_steps": _contact_steps.duplicate(),
		"live_joints": _live_joint_count(), "body_count": _wheels.size(), "steps": _steps,
		"positions": positions, "finite": finite, "fault": fault}


func export_state() -> Dictionary:
	var rows: Array = []
	for side: int in range(_wheels.size()):
		var motion: Dictionary = _wheel_motion(_wheels[side])
		rows.append({"position": [motion.position.x, motion.position.y], "angle": motion.angle,
			"velocity": [motion.velocity.x, motion.velocity.y], "angular_velocity": motion.angular_velocity,
			"collapsed": _collapsed[side]})
	return {"schema": SCHEMA, "extension": extension, "collapse_impulse": collapse_impulse, "wheels": rows}


func reconstruct(chassis: RigidBody2D, owner_generation: int, saved: Dictionary) -> bool:
	if saved.size() != 4 or not saved.get("schema") is String or saved.get("schema") != SCHEMA \
		or not _number(saved.get("extension")) or float(saved.extension) < 0.0 or float(saved.extension) > 1.0 \
		or not _number(saved.get("collapse_impulse")) or float(saved.collapse_impulse) <= 0.0 \
		or float(saved.collapse_impulse) > 1000000.0 or not saved.get("wheels") is Array or saved.wheels.size() != 2:
		fault = "invalid_gear_save"
		return false
	for value: Variant in saved.wheels:
		if not value is Dictionary:
			fault = "invalid_gear_wheel_save"
			return false
		var row: Dictionary = value
		if row.size() != 5 or not _pair(row.get("position")) or not _pair(row.get("velocity")) \
			or not _number(row.get("angle")) or absf(float(row.angle)) > 1000000.0 \
			or not _number(row.get("angular_velocity")) or absf(float(row.angular_velocity)) > 1000000.0 \
			or not row.get("collapsed") is bool:
			fault = "invalid_gear_wheel_save"
			return false
	if not configure(chassis, owner_generation, {"extension": saved.extension, "collapse_impulse": saved.collapse_impulse}):
		return false
	for side: int in range(2):
		var row: Dictionary = saved.wheels[side]
		var wheel: RigidBody2D = _wheels[side]
		var pose := Transform2D(float(row.angle), Vector2(float(row.position[0]), float(row.position[1])))
		wheel.global_transform = pose
		wheel.linear_velocity = Vector2(float(row.velocity[0]), float(row.velocity[1]))
		wheel.angular_velocity = float(row.angular_velocity)
		PhysicsServer2D.body_set_state(wheel.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, pose)
		PhysicsServer2D.body_set_state(wheel.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, wheel.linear_velocity)
		PhysicsServer2D.body_set_state(wheel.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, wheel.angular_velocity)
		if bool(row.collapsed):
			_collapse(side)
	return true


func close() -> void:
	# Retire admission before freeing any handles. Joints are always freed before
	# the bodies they reference; detached wheels remain until this teardown.
	active = false
	_pending_extension = -1.0
	_pending_collapse = 0
	for joint: Joint2D in _grooves:
		if is_instance_valid(joint):
			joint.free()
	for joint: Joint2D in _springs:
		if is_instance_valid(joint):
			joint.free()
	_grooves.clear()
	_springs.clear()
	for wheel: RigidBody2D in _wheels:
		if is_instance_valid(wheel):
			wheel.free()
	_wheels.clear()
	_chassis = null
	queue_redraw()


func _current(owner_generation: int) -> bool:
	return active and generation == owner_generation and is_instance_valid(_chassis) and _chassis.is_inside_tree()


func _rest_length() -> float:
	return lerpf(RETRACTED_LENGTH, EXTENDED_LENGTH, extension)


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1]) \
		and absf(float(value[0])) <= 1000000.0 and absf(float(value[1])) <= 1000000.0


func _wheel_motion(wheel: RigidBody2D) -> Dictionary:
	if wheel.freeze and wheel.has_meta("intended_motion"):
		return wheel.get_meta("intended_motion").duplicate(true)
	var pose: Transform2D = PhysicsServer2D.body_get_state(wheel.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = Vector2(wheel.get_meta("initial_velocity", Vector2.ZERO)) if wheel.freeze \
		else Vector2(PhysicsServer2D.body_get_state(wheel.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY))
	var spin: float = float(wheel.get_meta("initial_omega", 0.0)) if wheel.freeze \
		else float(PhysicsServer2D.body_get_state(wheel.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	return {"position": pose.origin, "angle": pose.get_rotation(), "velocity": velocity, "angular_velocity": spin}


func _make_wheel(side: int) -> void:
	var chassis_pose: Transform2D = PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var local_center: Vector2 = MOUNTS[side] + Vector2(0.0, _rest_length())
	var world_center: Vector2 = chassis_pose * local_center
	var wheel := RigidBody2D.new()
	wheel.name = "LeftWheel" if side == 0 else "RightWheel"
	wheel.mass = WHEEL_MASS
	wheel.inertia = WHEEL_MASS * WHEEL_RADIUS * WHEEL_RADIUS * 0.5
	wheel.can_sleep = false
	wheel.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	wheel.contact_monitor = true
	wheel.max_contacts_reported = 8
	wheel.gravity_scale = _chassis.gravity_scale
	wheel.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	wheel.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	wheel.linear_damp = 0.05
	wheel.angular_damp = 0.05
	# Set the admission pose before adding the body and then binding joints.
	wheel.position = to_local(world_center)
	wheel.rotation = chassis_pose.get_rotation() - global_rotation
	var source: Dictionary = _wheel_motion(_chassis)
	var offset: Vector2 = (local_center - _chassis.center_of_mass).rotated(chassis_pose.get_rotation())
	wheel.linear_velocity = Vector2(source.velocity) + Vector2(-offset.y, offset.x) * float(source.angular_velocity)
	wheel.angular_velocity = float(source.angular_velocity)
	var collider := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = WHEEL_RADIUS
	collider.shape = circle
	wheel.add_child(collider)
	add_child(wheel)
	_wheels.append(wheel)


func _make_joints(side: int) -> void:
	var chassis_pose: Transform2D = PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var anchor: Vector2 = chassis_pose * MOUNTS[side]
	var groove := GrooveJoint2D.new()
	# A compression stop keeps the spring away from its zero-length radial
	# singularity when a large retraction command or hard landing overshoots.
	groove.position = to_local(anchor + Vector2(0.0, COMPRESSION_STOP).rotated(chassis_pose.get_rotation()))
	groove.rotation = chassis_pose.get_rotation() - global_rotation
	groove.length = GROOVE_LENGTH - COMPRESSION_STOP
	groove.initial_offset = _rest_length() - COMPRESSION_STOP
	_attach_joint(groove, _wheels[side])
	_grooves.append(groove)
	var spring := DampedSpringJoint2D.new()
	spring.position = to_local(anchor)
	spring.rotation = groove.rotation
	spring.length = _rest_length()
	spring.rest_length = _rest_length()
	spring.stiffness = 500.0
	spring.damping = 0.8
	_attach_joint(spring, _wheels[side])
	_springs.append(spring)


func _attach_joint(joint: Joint2D, wheel: RigidBody2D) -> void:
	joint.disable_collision = true
	add_child(joint)
	joint.node_a = joint.get_path_to(_chassis)
	joint.node_b = joint.get_path_to(wheel)
	PhysicsServer2D.joint_set_param(joint.get_rid(), PhysicsServer2D.JOINT_PARAM_MAX_FORCE, 10000.0)


func _collapse(side: int) -> void:
	if _collapsed[side]:
		return
	_collapsed[side] = true
	if is_instance_valid(_grooves[side]):
		_grooves[side].free()
	if is_instance_valid(_springs[side]):
		_springs[side].free()
	_grooves[side] = null
	_springs[side] = null


func _live_joint_count() -> int:
	var count: int = 0
	for joint: Joint2D in _grooves:
		count += int(is_instance_valid(joint))
	for joint: Joint2D in _springs:
		count += int(is_instance_valid(joint))
	return count


func _draw() -> void:
	if not active or not is_instance_valid(_chassis):
		return
	var chassis_pose: Transform2D = PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	for side: int in range(2):
		var wheel_pose: Transform2D = PhysicsServer2D.body_get_state(_wheels[side].get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		var point: Vector2 = to_local(wheel_pose.origin)
		if not _collapsed[side]:
			draw_line(to_local(chassis_pose * MOUNTS[side]), point, Color("8fc8ce"), 1.5, true)
		draw_circle(point, WHEEL_RADIUS, Color("ef805c") if _collapsed[side] else Color("8fc8ce"), false, 1.5, true)
