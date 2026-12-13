extends RefCounted
# TRACK-LAB-001: real wheels and constraints, one external physics step owner.
# Contact observations precede this call's commands and describe the last step.
# Pinned Rapier exposes NORMAL contact impulses only; friction is not invented.

var bogie_mode: bool = false
var _host: Node2D
var _chassis: RigidBody2D
var _config: Dictionary = {}
var _wheels: Array[RigidBody2D] = []
var _rockers: Array[RigidBody2D] = []
var _joints: Array[Joint2D] = []
var _wheel_joints: Array[Joint2D] = []
var _carriers: Array[RigidBody2D] = []
var _mounts := PackedVector2Array()
var _spring_scale := PackedFloat64Array()
var _lost := PackedByteArray()
var _wheel_torques := PackedFloat64Array()
var _spring_rows: Array[Dictionary] = []
var _original: Dictionary = {}
var _last_rows: Array[Dictionary] = []
var _last_dt: float = 1.0 / 60.0
var _thrown: bool = false
var _traction_scale: float = 1.0
var _fault: String = ""
var _actual_power: float = 0.0
var _actual_torque: float = 0.0

func configure(host: Node2D, chassis: RigidBody2D, config: Dictionary) -> void:
	if is_instance_valid(_chassis):
		_fault = "already configured"
		return
	_host = host
	_chassis = chassis
	_config = config.duplicate(true)
	if not is_instance_valid(host) or not host.is_inside_tree() or not is_instance_valid(chassis):
		_fault = "configuration requires live owner and chassis"
		return
	var count: int = int(_config.get("wheel_count", 4))
	if count < 2 or count > 6 or (bogie_mode and count % 2 != 0):
		_fault = "wheel count must be 2..6 and even for bogies"
		return
	for key: String in ["mass_total", "mount_span", "radius", "rest_length", "travel", "spring_rate", "gravity", "max_speed", "max_force", "max_power"]:
		var value: Variant = _config.get(key)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or float(value) <= 0.0:
			_fault = "invalid positive configuration: " + key
			return
	if float(_config.rest_length) >= float(_config.travel):
		_fault = "rest extension must lie inside suspension travel"
		return
	var damping: float = float(_config.get("damping", 16.0))
	var mu: float = float(_config.get("terrain_mu", 0.8))
	if not is_finite(damping) or damping < 0.0 or not is_finite(mu) or mu < 0.0 or mu > 2.0:
		_fault = "invalid damping or terrain coefficient"
		return
	var size: Vector2 = _config.get("chassis_size", Vector2(40.0, 10.0))
	var total: float = float(_config.mass_total)
	var chassis_pose: Transform2D = _pose(_chassis)
	_original = {"mass": _chassis.mass, "inertia": _chassis.inertia,
		"com_mode": _chassis.center_of_mass_mode, "com": _chassis.center_of_mass}
	var target_inertia: float = total * size.length_squared() / 12.0
	var wheel_mass: float = total * 0.04
	var rocker_mass: float = total * 0.02
	var radius: float = float(_config.radius)
	var rest: float = float(_config.rest_length)
	var span: float = float(_config.mount_span)
	var mount_y: float = size.y * 0.25
	for index: int in range(count):
		var x: float = lerpf(-span * 0.5, span * 0.5, float(index) / float(count - 1))
		var wheel := _body("TrackWheel%d" % index, wheel_mass,
			chassis_pose * Vector2(x, mount_y + rest), Vector2.ONE * radius * 2.0, true)
		_wheels.append(wheel)
		_lost.append(0)
		_wheel_torques.append(0.0)
	if bogie_mode:
		for pair_index: int in range(count / 2):
			var left_index: int = pair_index * 2
			var left_x: float = lerpf(-span * 0.5, span * 0.5, float(left_index) / float(count - 1))
			var right_x: float = lerpf(-span * 0.5, span * 0.5, float(left_index + 1) / float(count - 1))
			var mount := Vector2((left_x + right_x) * 0.5, mount_y)
			var rocker := _body("TrackBogie%d" % pair_index, rocker_mass,
				chassis_pose * (mount + Vector2.DOWN * rest),
				Vector2(right_x - left_x, maxf(1.0, radius * 0.25)), false)
			rocker.collision_layer = 0
			rocker.collision_mask = 0
			_rockers.append(rocker)
			_carriers.append(rocker)
			_mounts.append(mount)
			_spring_scale.append(1.0)
			_spring_rows.append({})
			_rail(rocker, mount, pair_index)
			for offset: int in range(2):
				var wheel: RigidBody2D = _wheels[left_index + offset]
				var pin := PinJoint2D.new()
				pin.name = "BogieAxle%d" % (left_index + offset)
				pin.position = _host.to_local(_pose(wheel).origin)
				pin.disable_collision = true
				_host.add_child(pin)
				pin.node_a = pin.get_path_to(rocker)
				pin.node_b = pin.get_path_to(wheel)
				_joints.append(pin)
				_wheel_joints.append(pin)
	else:
		for index: int in range(count):
			var x: float = lerpf(-span * 0.5, span * 0.5, float(index) / float(count - 1))
			_mounts.append(Vector2(x, mount_y))
			_carriers.append(_wheels[index])
			_spring_scale.append(1.0)
			_spring_rows.append({})
			_wheel_joints.append(_rail(_wheels[index], _mounts[index], index))
	# Match TOTAL mass, initial assembly COM and pitch inertia. Extra wheels
	# do not silently make this specimen heavier than the reduced models.
	var auxiliary_mass: float = 0.0
	var auxiliary_moment := Vector2.ZERO
	var auxiliary_inertia: float = 0.0
	for part: RigidBody2D in _auxiliaries():
		var local_position: Vector2 = chassis_pose.affine_inverse() * _pose(part).origin
		auxiliary_mass += part.mass
		auxiliary_moment += local_position * part.mass
		auxiliary_inertia += part.inertia + part.mass * local_position.length_squared()
	_chassis.mass = total - auxiliary_mass
	_chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	_chassis.center_of_mass = -auxiliary_moment / _chassis.mass
	_chassis.inertia = maxf(0.01, target_inertia - auxiliary_inertia -
		_chassis.mass * _chassis.center_of_mass.length_squared())
	var assembly: Array[RigidBody2D] = _assembly()
	for a: int in range(assembly.size()):
		for b: int in range(a + 1, assembly.size()):
			assembly[a].add_collision_exception_with(assembly[b])
			assembly[b].add_collision_exception_with(assembly[a])

func _body(label: String, mass: float, point: Vector2, size: Vector2, circle: bool) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.name = label
	body.position = _host.to_local(point)
	body.rotation = _pose(_chassis).get_rotation() - _host.global_rotation
	body.mass = mass
	body.inertia = mass * size.x * size.x / 8.0 if circle else mass * size.length_squared() / 12.0
	body.gravity_scale = float(_config.gravity) / maxf(0.001, float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.max_contacts_reported = 16
	body.contact_monitor = true
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.collision_layer = 2
	body.collision_mask = 1
	var material := PhysicsMaterial.new()
	material.friction = clampf(float(_config.get("terrain_mu", 0.8)), 0.0, 1.0)
	material.bounce = 0.0
	body.physics_material_override = material
	var collider := CollisionShape2D.new()
	if circle:
		var shape := CircleShape2D.new()
		shape.radius = size.x * 0.5
		collider.shape = shape
	else:
		var shape := RectangleShape2D.new()
		shape.size = size
		collider.shape = shape
	body.add_child(collider)
	_host.add_child(body)
	PhysicsServer2D.body_set_space(body.get_rid(), PhysicsServer2D.body_get_space(_chassis.get_rid()))
	return body

func _rail(carrier: RigidBody2D, mount: Vector2, index: int) -> GrooveJoint2D:
	var pose: Transform2D = _pose(_chassis)
	var rail := GrooveJoint2D.new()
	rail.name = "TrackSuspension%d" % index
	rail.position = _host.to_local(pose * mount)
	rail.rotation = pose.get_rotation() - _host.global_rotation
	rail.length = float(_config.travel)
	rail.initial_offset = float(_config.rest_length)
	rail.disable_collision = true
	_host.add_child(rail)
	rail.node_a = rail.get_path_to(_chassis)
	rail.node_b = rail.get_path_to(carrier)
	_joints.append(rail)
	return rail

func step(dt: float, command: Dictionary) -> Array[Dictionary]:
	if not _fault.is_empty() or not is_instance_valid(_chassis):
		return []
	if not is_finite(dt) or dt <= 0.0 or dt > 1.0 / 30.0:
		_fault = "step requires finite fixed delta in (0, 1/30]"
		return []
	_last_dt = dt
	var drive: float = 0.5 * (_axis(command.get("left", 0.0)) + _axis(command.get("right", 0.0)))
	var brake: bool = bool(command.get("brake", false))
	_last_rows = _observe(dt)
	var all_asleep: bool = true
	for part: RigidBody2D in _assembly():
		all_asleep = all_asleep and bool(PhysicsServer2D.body_get_state(part.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING))
	if all_asleep and absf(drive) < 0.0001 and not brake:
		_actual_power = 0.0
		_actual_torque = 0.0
		return _last_rows.duplicate(true)
	if absf(drive) > 0.0001 or brake:
		for part: RigidBody2D in _assembly():
			PhysicsServer2D.body_set_state(part.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	var pose: Transform2D = _pose(_chassis)
	var down: Vector2 = pose.y.normalized()
	var stiffness: float = float(_config.spring_rate) * (2.0 if bogie_mode else 1.0)
	var damping: float = float(_config.get("damping", 16.0)) * (2.0 if bogie_mode else 1.0)
	var preload_force: float = float(_config.get("preload", 0.0)) * (2.0 if bogie_mode else 1.0)
	var rest: float = float(_config.rest_length)
	var travel: float = float(_config.travel)
	var force_limit: float = float(_config.mass_total) * float(_config.gravity) * 6.0 / float(_carriers.size())
	var forces := PackedVector2Array()
	var mount_points := PackedVector2Array()
	var carrier_points := PackedVector2Array()
	var bushing_torques := PackedFloat64Array()
	# Read every spring before applying any impulse: iteration order cannot
	# contaminate the later spring's damping measurement within this step.
	for index: int in range(_carriers.size()):
		var carrier: RigidBody2D = _carriers[index]
		var mount: Vector2 = pose * _mounts[index]
		var point: Vector2 = _pose(carrier).origin
		var extension: float = (point - mount).dot(down)
		var relative_speed: float = (_velocity(carrier) - _point_velocity(_chassis, mount)).dot(down)
		var spring: float = stiffness * (rest - extension) * _spring_scale[index] + preload_force
		var damper: float = -damping * relative_speed * _spring_scale[index]
		var bump: float = stiffness * 4.0 * maxf(0.0, travel * 0.12 - extension)
		var force: float = clampf(spring + damper + bump, -force_limit, force_limit)
		if not bogie_mode and _lost[index] != 0:
			force = 0.0
		forces.append(down * force)
		mount_points.append(mount)
		carrier_points.append(point)
		_spring_rows[index] = {"extension": extension, "travel": travel,
			"compression": maxf(0.0, rest - extension), "spring_force": spring,
			"damping_force": damper, "bump_stop_force": bump,
			"suspension_force": force, "saturation": extension < travel * 0.12 or extension > travel * 0.98}
		var restoring_torque: float = 0.0
		if bogie_mode:
			# Finite angular bushing, not scripted orientation or a second owner.
			var angle: float = wrapf(_pose(carrier).get_rotation() - pose.get_rotation(), -PI, PI)
			var omega: float = _omega(carrier) - _omega(_chassis)
			var angular_k: float = float(_config.mass_total) * float(_config.gravity) * float(_config.mount_span) * 0.15 / float(_rockers.size())
			var stop: float = maxf(0.0, absf(angle) - 0.55) * signf(angle)
			restoring_torque = clampf(-angular_k * (angle + 4.0 * stop) - angular_k * 0.1 * omega,
				-angular_k * 3.0, angular_k * 3.0)
		bushing_torques.append(restoring_torque)
	var radius: float = float(_config.radius)
	var target: float = drive * float(_config.max_speed) / radius
	var torque_budget: float = float(_config.max_force) * radius
	var gain: float = float(_config.mass_total) * radius * radius * 5.0 / float(_wheels.size())
	var sum_torque: float = 0.0
	var sum_power: float = 0.0
	for index: int in range(_wheels.size()):
		var carrier: RigidBody2D = _rockers[index / 2] if bogie_mode else _chassis
		var relative_omega: float = _omega(_wheels[index]) - _omega(carrier)
		var torque: float = 0.0
		if _lost[index] == 0 and not _thrown and (absf(drive) > 0.0001 or brake):
			torque = ((0.0 if brake else target) - relative_omega) * gain
		_wheel_torques[index] = torque
		sum_torque += absf(torque)
		sum_power += absf(torque * relative_omega)
	var scale: float = minf(1.0, torque_budget / maxf(sum_torque, 0.000001))
	scale = minf(scale, float(_config.max_power) / maxf(sum_power, 0.000001))
	_actual_power = sum_power * scale
	_actual_torque = sum_torque * scale
	for index: int in range(_carriers.size()):
		_impulse(_carriers[index], forces[index] * dt, carrier_points[index])
		_impulse(_chassis, -forces[index] * dt, mount_points[index])
		if bogie_mode:
			_torque(_carriers[index], bushing_torques[index] * dt)
			_torque(_chassis, -bushing_torques[index] * dt)
	for index: int in range(_wheels.size()):
		_wheel_torques[index] *= scale
		var carrier: RigidBody2D = _rockers[index / 2] if bogie_mode else _chassis
		_torque(_wheels[index], _wheel_torques[index] * dt)
		_torque(carrier, -_wheel_torques[index] * dt)
	for row: Dictionary in _last_rows:
		var index: int = int(row.wheel_index)
		row["traction_requested"] = _wheel_torques[index] / radius / float(maxi(1, int(row.wheel_contact_count)))
		row["motor_torque"] = _wheel_torques[index]
		row["commanded_belt_speed"] = drive * float(_config.max_speed)
		row["spring"] = _spring_rows[index / 2 if bogie_mode else index].duplicate(true)
		row["suspension_fraction"] = 1.0 - clampf(float(row.spring.extension) / float(row.spring.travel), 0.0, 1.0)
		row["saturation"] = bool(row.spring.saturation)
	return _last_rows.duplicate(true)

func _observe(dt: float) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var radius: float = float(_config.radius)
	for index: int in range(_wheels.size()):
		var wheel: RigidBody2D = _wheels[index]
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(wheel.get_rid())
		var wheel_pose: Transform2D = _pose(wheel)
		var contact_count: int = state.get_contact_count() if state != null else 0
		for contact_index: int in range(maxi(1, contact_count)):
			var contact: bool = contact_count > 0 and _lost[index] == 0
			var point: Vector2 = wheel_pose.origin + Vector2.DOWN * radius
			var normal := Vector2.UP
			var normal_impulse: float = 0.0
			var relative: Vector2 = _velocity(wheel)
			if contact_count > 0:
				point = state.get_contact_local_position(contact_index)
				normal = state.get_contact_local_normal(contact_index).normalized()
				normal_impulse = absf(state.get_contact_impulse(contact_index).dot(normal))
				relative -= state.get_contact_collider_velocity_at_position(contact_index)
			var tangent := Vector2(-normal.y, normal.x)
			var relative_speed: float = relative.dot(tangent)
			var belt_speed: float = _omega(wheel) * radius
			var slip: float = (belt_speed - relative_speed) / maxf(1.0, maxf(absf(belt_speed), absf(relative_speed)))
			rows.append({"contact_id": "wheel_%d_%d" % [index, contact_index],
				"wheel_index": index, "wheel_contact_count": contact_count,
				"contact": contact, "position": point, "normal": normal, "tangent": tangent,
				"center": wheel_pose.origin, "radius": radius,
				"footprint": Vector2(radius * 0.6, 2.0 * float(_config.get("track_width", 6.0))), "footprint_is_model": true,
				"footprint_source": "nominal_patch_for_two_projected_tracks", "footprint_measured": false,
				"normal_load": normal_impulse / dt if contact else 0.0,
				"normal_load_source": "rapier_normal_impulse",
				"traction_requested": 0.0, "traction_applied": null, "traction_measured": false,
				"slip": slip if contact else 0.0, "relative_speed": relative_speed,
				"belt_speed": belt_speed, "commanded_belt_speed": 0.0,
				"normal_impulse": normal_impulse, "detached": _lost[index] != 0,
				"contact_cap_reached": contact_count >= wheel.max_contacts_reported,
				"terrain_mu": float(_config.get("terrain_mu", 0.8)) * _traction_scale,
				"spring": _spring_rows[index / 2 if bogie_mode else index].duplicate(true)})
	return rows

func damage(kind: String, index: int = 0) -> void:
	if not is_instance_valid(_chassis):
		return
	match kind:
		"lost_wheel":
			index = clampi(index, 0, _wheels.size() - 1)
			if _lost[index] == 0:
				_lost[index] = 1
				var joint: Joint2D = _wheel_joints[index]
				_joints.erase(joint)
				if is_instance_valid(joint):
					joint.free()
				# The detached body retains its actual mass and terrain contacts.
				var loose: RigidBody2D = _wheels[index]
				loose.collision_mask = 3
				for retained: RigidBody2D in _assembly():
					if retained != loose:
						loose.remove_collision_exception_with(retained)
						retained.remove_collision_exception_with(loose)
		"damaged_suspension":
			index = clampi(index, 0, _spring_scale.size() - 1)
			_spring_scale[index] = 0.2
		"thrown_track":
			_thrown = true
		"reduced_traction":
			_traction_scale = 0.25
			for wheel: RigidBody2D in _wheels:
				wheel.physics_material_override.friction = clampf(float(_config.get("terrain_mu", 0.8)) * _traction_scale, 0.0, 1.0)
	for part: RigidBody2D in _assembly():
		PhysicsServer2D.body_set_state(part.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)

func bodies() -> Array[RigidBody2D]:
	return _auxiliaries()

func _assembly() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	if is_instance_valid(_chassis):
		result.append(_chassis)
	result.append_array(_auxiliaries())
	return result

func _auxiliaries() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	for part: RigidBody2D in _wheels:
		if is_instance_valid(part):
			result.append(part)
	for part: RigidBody2D in _rockers:
		if is_instance_valid(part):
			result.append(part)
	return result

func joints() -> Array[Joint2D]:
	return _joints.duplicate()

func telemetry() -> Dictionary:
	return {"fault": _fault, "architecture": "bogie" if bogie_mode else "physical_wheels",
		"body_count": _assembly().size(), "joint_count": _joints.size(),
		"engine_power": _actual_power, "absolute_motor_torque": _actual_torque,
		"track_thrown": _thrown, "traction_scale": _traction_scale,
		"spring_rows": _spring_rows.duplicate(true), "rows": _last_rows.duplicate(true),
		"normal_impulse_available": true, "friction_impulse_available": false,
		"automatic_sleep": "continuous spring commands can keep assembly awake",
		"yaw": "side-profile commands use their mean; planar steering is separate"}

func diagnostics() -> Dictionary:
	return telemetry()

func draw(canvas: Node2D) -> void:
	if not is_instance_valid(_chassis):
		return
	var radius: float = float(_config.radius)
	var outline := PackedVector2Array()
	for index: int in range(_wheels.size()):
		var pose: Transform2D = _pose(_wheels[index])
		var center: Vector2 = canvas.to_local(pose.origin)
		var color := Color(0.36, 0.76, 0.92) if _lost[index] == 0 else Color(0.92, 0.42, 0.32)
		canvas.draw_circle(center, radius, Color(0.10, 0.16, 0.20))
		canvas.draw_arc(center, radius, 0.0, TAU, 20, color, 0.7)
		canvas.draw_line(center, canvas.to_local(pose.origin + pose.x * radius), color, 0.7)
		if _lost[index] == 0:
			for segment: int in range(12):
				outline.append(center + Vector2.from_angle(TAU * float(segment) / 12.0) * (radius + 0.6))
	if outline.size() >= 3 and not _thrown:
		var hull: PackedVector2Array = Geometry2D.convex_hull(outline)
		canvas.draw_polyline(hull, Color(0.55, 0.65, 0.66), 0.8)
	for index: int in range(_carriers.size()):
		if not bogie_mode and _lost[index] != 0:
			continue
		canvas.draw_line(canvas.to_local(_pose(_chassis) * _mounts[index]),
			canvas.to_local(_pose(_carriers[index]).origin), Color(0.84, 0.75, 0.38), 1.0)
	for rocker: RigidBody2D in _rockers:
		var pose: Transform2D = _pose(rocker)
		var half: float = float(_config.mount_span) / float(_wheels.size() - 1) * 0.5
		canvas.draw_line(canvas.to_local(pose * Vector2(-half, 0.0)),
			canvas.to_local(pose * Vector2(half, 0.0)), Color(0.92, 0.60, 0.32), 1.4)

func shutdown() -> void:
	# Constraints retire before endpoints; the model never adopts terrain.
	for joint: Joint2D in _joints:
		if is_instance_valid(joint):
			joint.free()
	_joints.clear()
	_wheel_joints.clear()
	for part: RigidBody2D in _auxiliaries():
		part.free()
	_wheels.clear()
	_rockers.clear()
	_carriers.clear()
	_mounts.clear()
	_spring_scale.clear()
	_lost.clear()
	_wheel_torques.clear()
	_spring_rows.clear()
	_last_rows.clear()
	if is_instance_valid(_chassis) and not _original.is_empty():
		_chassis.mass = float(_original.mass)
		_chassis.inertia = float(_original.inertia)
		_chassis.center_of_mass_mode = int(_original.com_mode)
		_chassis.center_of_mass = Vector2(_original.com)
	_chassis = null
	_host = null

func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)

func _velocity(body: RigidBody2D) -> Vector2:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)

func _omega(body: RigidBody2D) -> float:
	return float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))

func _point_velocity(body: RigidBody2D, point: Vector2) -> Vector2:
	var pose: Transform2D = _pose(body)
	var relative: Vector2 = point - pose * body.center_of_mass
	return _velocity(body) + Vector2(-relative.y, relative.x) * _omega(body)

func _impulse(body: RigidBody2D, impulse: Vector2, point: Vector2) -> void:
	if impulse.is_finite() and impulse.length_squared() > 0.0000000001:
		PhysicsServer2D.body_apply_impulse(body.get_rid(), impulse, point - _pose(body).origin)

func _torque(body: RigidBody2D, impulse: float) -> void:
	if is_finite(impulse) and absf(impulse) > 0.0000000001:
		PhysicsServer2D.body_apply_torque_impulse(body.get_rid(), impulse)

func _axis(value: Variant) -> float:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
		return 0.0
	return clampf(float(value), -1.0, 1.0)
