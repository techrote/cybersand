extends RefCounted

# Bounded friction-driven closed physical belt: 32 rigid links, 32 pins,
# four actual wheels and four suspension grooves. There is no ground-facing
# virtual propulsion, belt-position servo or teleport-based derailment repair.
const LINK_COUNT: int = 32
const LINK_THICKNESS: float = 1.25
const CONTACTS_PER_BODY: int = 8
var _host: Node2D
var _chassis: RigidBody2D
var _config: Dictionary = {}
var _wheels: Array[RigidBody2D] = []
var _links: Array[RigidBody2D] = []
var _joints: Array[Joint2D] = []
var _pins: Array[PinJoint2D] = []
var _local_a := PackedVector2Array()
var _local_b := PackedVector2Array()
var _mounts := PackedVector2Array()
var _rows: Array[Dictionary] = []
var _sizes := PackedVector2Array()
var _last: Dictionary = {}
var _span: float = 30.0
var _path_radius: float = 3.875
var _wheel_radius: float = 2.9
var _loop_y: float = 9.5
var _wheel_mass: float = 0.18
var _link_mass: float = 0.025
var _spring_scale: float = 1.0
var _traction_scale: float = 1.0
var _thrown: bool = false
var _lost_wheel: int = -1
var _commanded_speed: float = 0.0
var _torque: float = 0.0
var _saturation: int = 0
var _motor_work: float = 0.0
var _initial_com_error: float = 0.0
var _inertia_error: float = 0.0
var _extensions := PackedFloat64Array()

func configure(host: Node2D, chassis: RigidBody2D, config: Dictionary) -> void:
	_host = host
	_chassis = chassis
	_config = config.duplicate(true)
	_span = float(config.get("mount_span", 30.0))
	var outer_radius: float = float(config.get("radius", 4.5))
	_path_radius = maxf(1.5, outer_radius - LINK_THICKNESS * 0.5)
	var perimeter: float = 2.0 * _span + TAU * _path_radius
	var pitch: float = perimeter / float(LINK_COUNT)
	# Fit the wheel inside each chord's inner face. Common radius names the
	# outside belt envelope, not an extra larger wheel hidden inside it.
	_wheel_radius = maxf(1.0, _path_radius * cos(pitch / (2.0 * _path_radius)) - LINK_THICKNESS * 0.5 - 0.12)
	var size: Vector2 = config.get("chassis_size", Vector2(40, 10))
	var rest: float = float(config.get("rest_length", 7.0))
	_loop_y = size.y * 0.25 + rest
	_extensions.resize(4)
	_extensions.fill(rest)
	var origin: Transform2D = _pose(_chassis)
	var total_mass: float = float(config.get("mass_total", 6.0))
	_wheel_mass = total_mass * 0.03
	_link_mass = total_mass * (0.8 / 6.0) / float(LINK_COUNT)
	var auxiliary_mass: float = 4.0 * _wheel_mass + float(LINK_COUNT) * _link_mass
	_chassis.mass = total_mass - auxiliary_mass
	for index: int in range(4):
		var mount := Vector2(lerpf(-_span * 0.5, _span * 0.5, float(index) / 3.0), size.y * 0.25)
		_mounts.append(mount)
		var center: Vector2 = origin * (mount + Vector2.DOWN * rest)
		var wheel: RigidBody2D = _make_body("BeltWheel%d" % index, Vector2.ONE * _wheel_radius * 2.0, _wheel_mass, Transform2D(origin.get_rotation(), center), true)
		wheel.physics_material_override.friction = 1.0
		_wheels.append(wheel)
		var groove := GrooveJoint2D.new()
		groove.name = "BeltSuspension%d" % index
		groove.position = host.to_local(origin * (mount + Vector2.DOWN * 0.5))
		groove.rotation = origin.get_rotation() - host.global_rotation
		groove.length = maxf(0.5, float(config.get("travel", 10.0)) - 0.5)
		groove.initial_offset = clampf(rest - 0.5, 0.0, groove.length)
		groove.disable_collision = true
		host.add_child(groove)
		groove.node_a = groove.get_path_to(chassis)
		groove.node_b = groove.get_path_to(wheel)
		PhysicsServer2D.joint_set_param(groove.get_rid(), PhysicsServer2D.JOINT_PARAM_MAX_FORCE, 100000.0)
		_joints.append(groove)
	var points := PackedVector2Array()
	for index: int in range(LINK_COUNT): points.append(origin * _path_point(float(index) * pitch))
	for index: int in range(LINK_COUNT):
		var a: Vector2 = points[index]
		var b: Vector2 = points[(index + 1) % LINK_COUNT]
		var link: RigidBody2D = _make_body("BeltLink%d" % index, Vector2(a.distance_to(b) * 1.015, LINK_THICKNESS), _link_mass, Transform2D((b - a).angle(), (a + b) * 0.5), false)
		link.physics_material_override.friction = float(config.get("terrain_mu", 0.8))
		_links.append(link)
	for index: int in range(LINK_COUNT):
		var previous: int = (index + LINK_COUNT - 1) % LINK_COUNT
		var pin := PinJoint2D.new()
		pin.name = "BeltPin%d" % index
		pin.position = host.to_local(points[index])
		pin.disable_collision = true
		pin.softness = 0.001
		host.add_child(pin)
		pin.node_a = pin.get_path_to(_links[previous])
		pin.node_b = pin.get_path_to(_links[index])
		PhysicsServer2D.joint_set_param(pin.get_rid(), PhysicsServer2D.JOINT_PARAM_MAX_FORCE, 30000.0)
		_pins.append(pin)
		_joints.append(pin)
		_local_a.append(_pose(_links[previous]).affine_inverse() * points[index])
		_local_b.append(_pose(_links[index]).affine_inverse() * points[index])
	# Link self-collision is omitted to bound the reference contact population.
	# Folding remains visible; terrain/link and wheel/link collisions are real.
	for i: int in range(_links.size()):
		for j: int in range(i + 1, _links.size()): _exclude(_links[i], _links[j])
	for i: int in range(_wheels.size()):
		for j: int in range(i + 1, _wheels.size()): _exclude(_wheels[i], _wheels[j])
	for body: RigidBody2D in bodies(): _exclude(body, chassis)
	_preserve_initial_mass_properties(origin, size, total_mass)
	_spring_scale = 1.0
	_traction_scale = 1.0
	_thrown = false
	_lost_wheel = -1
	_observe(1.0 / 60.0)

func _make_body(body_name: String, size: Vector2, body_mass: float, pose: Transform2D, circle: bool) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.name = body_name
	body.transform = _host.global_transform.affine_inverse() * pose
	body.mass = body_mass
	body.inertia = body_mass * size.length_squared() / 12.0
	body.gravity_scale = float(_config.get("gravity", 156.0)) / maxf(0.001, float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.03
	body.angular_damp = 0.03
	body.max_contacts_reported = CONTACTS_PER_BODY
	body.contact_monitor = true
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.collision_layer = 4
	body.collision_mask = 1 | 4
	var material := PhysicsMaterial.new()
	material.friction = 0.8
	material.bounce = 0.0
	body.physics_material_override = material
	var collider := CollisionShape2D.new()
	if circle:
		var shape := CircleShape2D.new()
		shape.radius = size.x * 0.5
		collider.shape = shape
		body.inertia = body_mass * shape.radius * shape.radius * 0.5
	else:
		var shape := RectangleShape2D.new()
		shape.size = size
		collider.shape = shape
	body.add_child(collider)
	_host.add_child(body)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, pose)
	_sizes.append(size)
	return body

func _preserve_initial_mass_properties(origin: Transform2D, size: Vector2, total_mass: float) -> void:
	var weighted_position := Vector2.ZERO
	var auxiliary_inertia: float = 0.0
	for body: RigidBody2D in bodies():
		var local: Vector2 = origin.affine_inverse() * _pose(body).origin
		weighted_position += local * body.mass
		auxiliary_inertia += body.inertia + body.mass * local.length_squared()
	_chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	_chassis.center_of_mass = -weighted_position / _chassis.mass
	var target_inertia: float = total_mass * size.length_squared() / 12.0
	_chassis.inertia = maxf(0.01, target_inertia - auxiliary_inertia - _chassis.mass * _chassis.center_of_mass.length_squared())
	_initial_com_error = (_chassis.center_of_mass * _chassis.mass + weighted_position).length() / total_mass
	_inertia_error = _chassis.inertia + auxiliary_inertia + _chassis.mass * _chassis.center_of_mass.length_squared() - target_inertia

func _exclude(a: RigidBody2D, b: RigidBody2D) -> void:
	a.add_collision_exception_with(b)
	b.add_collision_exception_with(a)

func _path_point(distance: float) -> Vector2:
	var arc: float = PI * _path_radius
	var s: float = fposmod(distance, 2.0 * _span + 2.0 * arc)
	if s < _span: return Vector2(-_span * 0.5 + s, _loop_y - _path_radius)
	s -= _span
	if s < arc: return Vector2(_span * 0.5, _loop_y) + Vector2.RIGHT.rotated(-PI * 0.5 + s / _path_radius) * _path_radius
	s -= arc
	if s < _span: return Vector2(_span * 0.5 - s, _loop_y + _path_radius)
	s -= _span
	return Vector2(-_span * 0.5, _loop_y) + Vector2.RIGHT.rotated(PI * 0.5 + s / _path_radius) * _path_radius

func step(dt: float, command: Dictionary) -> Array[Dictionary]:
	if not is_instance_valid(_chassis) or dt <= 0.0 or not is_finite(dt): return []
	var chassis_pose: Transform2D = _pose(_chassis)
	var down: Vector2 = chassis_pose.y.normalized()
	var rest: float = float(_config.get("rest_length", 7.0))
	var travel: float = float(_config.get("travel", 10.0))
	var spring: float = float(_config.get("spring_rate", 110.0)) * _spring_scale
	var damping: float = float(_config.get("damping", 16.0)) * sqrt(_spring_scale)
	var weight: float = float(_config.get("mass_total", 6.0)) * float(_config.get("gravity", 156.0))
	_saturation = 0
	var spring_impulses := PackedVector2Array()
	var spring_points := PackedVector2Array()
	var spring_mounts := PackedVector2Array()
	var spring_indices := PackedInt32Array()
	for index: int in range(_wheels.size()):
		if index == _lost_wheel: continue
		var wheel: RigidBody2D = _wheels[index]
		var point: Vector2 = _pose(wheel).origin
		var mount: Vector2 = chassis_pose * _mounts[index]
		var extension: float = (point - mount).dot(down)
		_extensions[index] = extension
		var speed: float = (_point_velocity(wheel, point) - _point_velocity(_chassis, mount)).dot(down)
		var force: float = spring * (rest - extension) + float(_config.get("preload", 0.0)) - damping * speed
		if extension < 0.5:
			force += (0.5 - extension) * spring * 4.0
			_saturation += 1
		elif extension > travel - 0.5:
			force -= (extension - travel + 0.5) * spring * 4.0
			_saturation += 1
		force = clampf(force, -weight, weight)
		var impulse: Vector2 = down * force * dt
		spring_impulses.append(impulse)
		spring_points.append(point)
		spring_mounts.append(mount)
		spring_indices.append(index)
	var brake: float = _axis(command.get("brake", 0.0), 0.0, 1.0)
	var drive: float = 0.5 * (_axis(command.get("left", 0.0), -1.0, 1.0) + _axis(command.get("right", 0.0), -1.0, 1.0))
	_commanded_speed = drive * float(_config.get("max_speed", 46.0)) * (1.0 - brake)
	_torque = 0.0
	_motor_work = 0.0
	# One end wheel is the drive; the opposite end is a genuine free idler.
	if not _thrown and _lost_wheel != 3 and (absf(drive) > 0.0001 or brake > 0.0001):
		var omega: float = _omega(_wheels[3]) - _omega(_chassis)
		var desired: float = _commanded_speed / _wheel_radius
		var torque_limit: float = float(_config.get("max_force", 220.0)) * _wheel_radius * _traction_scale
		if brake < 0.0001: torque_limit = minf(torque_limit, float(_config.get("max_power", 8000.0)) / maxf(1.0, absf(omega)))
		_torque = clampf((desired - omega) * 55.0, -torque_limit, torque_limit)
		_motor_work = _torque * omega * dt
	# Every force was evaluated from the same pre-step state.
	for i: int in range(spring_indices.size()):
		_apply(_wheels[spring_indices[i]], spring_impulses[i], spring_points[i])
		_apply(_chassis, -spring_impulses[i], spring_mounts[i])
	if absf(_torque) > 0.000001:
		PhysicsServer2D.body_apply_torque_impulse(_wheels[3].get_rid(), _torque * dt)
		PhysicsServer2D.body_apply_torque_impulse(_chassis.get_rid(), -_torque * dt)
	_observe(dt)
	return _rows.duplicate(true)

func _observe(dt: float) -> void:
	_rows.clear()
	var maximum_error: float = 0.0
	var error_sum: float = 0.0
	var contacts: int = 0
	var sleeping: int = 0
	var polygon := PackedVector2Array()
	var all_rids: Array[RID] = [_chassis.get_rid()]
	for body: RigidBody2D in bodies(): all_rids.append(body.get_rid())
	for index: int in range(_links.size()):
		var link: RigidBody2D = _links[index]
		var pose: Transform2D = _pose(link)
		polygon.append(pose.origin)
		var previous: int = (index + LINK_COUNT - 1) % LINK_COUNT
		var error: float = (_pose(_links[previous]) * _local_a[index]).distance_to(pose * _local_b[index])
		maximum_error = maxf(maximum_error, error)
		error_sum += error
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(link.get_rid())
		if direct == null: continue
		if direct.sleeping: sleeping += 1
		contacts += direct.get_contact_count()
		var external_contacts: int = 0
		for c: int in range(direct.get_contact_count()):
			if direct.get_contact_collider(c) not in all_rids: external_contacts += 1
		for contact: int in range(direct.get_contact_count()):
			if direct.get_contact_collider(contact) in all_rids: continue
			var point: Vector2 = direct.get_contact_collider_position(contact)
			var local_point: Vector2 = _pose(_chassis).affine_inverse() * point
			var nearest: int = clampi(int(round((local_point.x / _span + 0.5) * 3.0)), 0, 3)
			var extension: float = _extensions[nearest]
			var travel: float = float(_config.get("travel", 10.0))
			var normal: Vector2 = direct.get_contact_local_normal(contact).normalized()
			var tangent := Vector2(-normal.y, normal.x)
			var support_velocity: Vector2 = direct.get_contact_collider_velocity_at_position(contact)
			var chassis_speed: float = (_point_velocity(_chassis, point) - support_velocity).dot(tangent)
			var belt_speed: float = (_point_velocity(_chassis, point) - _point_velocity(link, point)).dot(tangent)
			var slip: float = (belt_speed - chassis_speed) / maxf(1.0, maxf(absf(belt_speed), absf(chassis_speed)))
			var impulse: Vector2 = direct.get_contact_impulse(contact)
			_rows.append({"position": point, "normal": normal, "tangent": tangent,
				"tangential_direction": tangent, "footprint": Vector2(_sizes[4 + index].x / float(maxi(1, external_contacts)), 2.0 * float(_config.get("track_width", 6.0))),
				"footprint_measured": false, "side": "both_projected", "footprint_kind": "one link length partitioned among its external contacts",
				"normal_load": absf(impulse.dot(normal)) / dt,
				"traction_requested": 0.0, "traction_requested_available": false,
				"traction_applied": 0.0, "traction_applied_available": false,
				"slip": slip, "relative_speed": chassis_speed, "belt_speed": belt_speed,
				"commanded_belt_speed": _commanded_speed, "contact_id": index * CONTACTS_PER_BODY + contact,
				"normal_load_measured": true, "traction_measured": false,
				"measurement_kind": "previous completed normal-only solver contact impulse", "contact_step_age": 1,
				"suspension_compression": maxf(0.0, float(_config.get("rest_length", 7.0)) - extension),
				"suspension_fraction": clampf(1.0 - extension / travel, 0.0, 1.0),
				"saturation": extension < 0.5 or extension > travel - 0.5,
				"suspension_mapping": "nearest road wheel", "model": "articulated"})
	var outside: int = 0
	for wheel: RigidBody2D in _wheels:
		if not Geometry2D.is_point_in_polygon(_pose(wheel).origin, polygon): outside += 1
	_last = {"body_count": 1 + _wheels.size() + _links.size(), "joint_count": _joints.size(),
		"link_count": _links.size(), "wheel_count": _wheels.size(), "solver_link_contacts": contacts,
		"terrain_contact_count": _rows.size(), "maximum_anchor_error": maximum_error,
		"mean_anchor_error": error_sum / float(maxi(1, _links.size())),
		"wheel_outside_loop_count": outside, "sleeping_link_count": sleeping,
		"suspension_saturated": _saturation, "suspension_count": 4,
		"motor_torque": _torque, "motor_work": _motor_work,
		"assembly_traction_requested": _torque / _wheel_radius,
		"wheel_radius": _wheel_radius, "outer_radius": _path_radius + LINK_THICKNESS * 0.5,
		"initial_com_error": _initial_com_error, "initial_inertia_error": _inertia_error,
		"thrown": _thrown, "lost_wheel": _lost_wheel,
		"drive_kind": "single friction-driven end wheel; free idler",
		"self_collision": "all link/link pairs excluded; wheel/link and terrain/link physical",
		"derailment_kind": "wheel-center containment heuristic; no pose repair",
		"contacts_per_body_cap": CONTACTS_PER_BODY,
		"tangent_force_available": false, "normal_frame": "pinned Rapier world frame"}

func _axis(value: Variant, low: float, high: float) -> float:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL] or not is_finite(float(value)): return 0.0
	return clampf(float(value), low, high)

func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)

func _omega(body: RigidBody2D) -> float:
	return float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))

func _point_velocity(body: RigidBody2D, point: Vector2) -> Vector2:
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var offset: Vector2 = point - _pose(body) * body.center_of_mass
	return velocity + Vector2(-offset.y, offset.x) * _omega(body)

func _apply(body: RigidBody2D, impulse: Vector2, point: Vector2) -> void:
	if impulse.length_squared() < 0.000000001 or not impulse.is_finite(): return
	PhysicsServer2D.body_apply_impulse(body.get_rid(), impulse, point - _pose(body).origin)

func bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = _wheels.duplicate()
	result.append_array(_links)
	return result

func joints() -> Array[Joint2D]: return _joints.duplicate()
func diagnostics() -> Dictionary: return _last.duplicate(true)

func damage(kind: String) -> void:
	match kind:
		"lost_wheel":
			# Retain the detached wheel as an independent body: the bridge census
			# does not silently lose an owned body during a topology experiment.
			if _lost_wheel < 0 and not _joints.is_empty():
				_lost_wheel = 0
				var joint: Joint2D = _joints[0]
				_joints.remove_at(0)
				joint.free()
		"suspension", "damaged_suspension": _spring_scale = 0.35
		"traction", "reduced_traction": _traction_scale = 0.35
		"thrown_track":
			if not _thrown and not _pins.is_empty():
				_thrown = true
				var pin: PinJoint2D = _pins.pop_back()
				_joints.erase(pin)
				pin.free()
		"repair":
			# Topology repair requires reconstruction, not unphysical snapping.
			_spring_scale = 1.0
			_traction_scale = 1.0

func draw(canvas: Node2D) -> void:
	if not is_instance_valid(_chassis): return
	var chassis_pose: Transform2D = _pose(_chassis)
	for index: int in range(_wheels.size()):
		var wheel_pose: Transform2D = _pose(_wheels[index])
		var center: Vector2 = canvas.to_local(wheel_pose.origin)
		canvas.draw_circle(center, _wheel_radius, Color(0.24, 0.28, 0.31))
		canvas.draw_arc(center, _wheel_radius, 0.0, TAU, 18, Color(0.78, 0.80, 0.82), 0.7, true)
		canvas.draw_line(center, canvas.to_local(wheel_pose * Vector2(_wheel_radius, 0)), Color(0.94, 0.59, 0.32), 0.7)
		if index != _lost_wheel:
			canvas.draw_line(canvas.to_local(chassis_pose * _mounts[index]), center, Color(0.65, 0.75, 0.85), 0.7)
	for index: int in range(_links.size()):
		var pose: Transform2D = _pose(_links[index])
		var half: float = _sizes[4 + index].x * 0.5
		canvas.draw_line(canvas.to_local(pose * Vector2(-half, 0)), canvas.to_local(pose * Vector2(half, 0)), Color(0.98, 0.48, 0.29), LINK_THICKNESS, true)

func shutdown() -> void:
	# Retire constraints before their bodies. The principal retains its chassis.
	for joint: Joint2D in _joints:
		if is_instance_valid(joint): joint.free()
	_joints.clear()
	_pins.clear()
	for body: RigidBody2D in bodies():
		if is_instance_valid(body): body.free()
	_wheels.clear()
	_links.clear()
	_mounts.clear()
	_local_a.clear()
	_local_b.clear()
	_sizes.clear()
	_extensions.clear()
	_rows.clear()
	_last.clear()
	_chassis = null
	_host = null
