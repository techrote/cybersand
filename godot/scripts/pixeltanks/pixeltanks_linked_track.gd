extends RefCounted

# Laboratory-only closed physical belt. Twenty-four actual rectangular links
# and revolute constraints surround four suspended road wheels. Frictional
# wheel/belt drive is a bounded witness, not a toothed-sprocket acceptance claim.
const LINK_COUNT: int = 24
const LINK_THICKNESS: float = 1.4
var _links: Array[RigidBody2D] = []
var _pins: Array[PinJoint2D] = []
var _local_a := PackedVector2Array()
var _local_b := PackedVector2Array()
var _wheels: Array[RigidBody2D] = []
var _span: float = 0.0
var _radius: float = 0.0
var _y: float = 0.0
var _origin := Vector2.ZERO
var _last: Dictionary = {}

func configure(host: Node2D, chassis: RigidBody2D, wheels: Array[RigidBody2D], definition: Dictionary, origin: Vector2) -> Error:
	if not _links.is_empty() or wheels.size() < 2: return ERR_INVALID_PARAMETER
	_wheels = wheels.duplicate()
	_span = Vector2(definition.chassis_size).x * 0.72
	var inner_radius: float = float(definition.wheel_radius) + LINK_THICKNESS * 0.5 + 0.15
	_radius = inner_radius
	# Arc links are chords. Leave clearance at the inner chord face, not just
	# its endpoints, to avoid initializing a belt penetrating the drive wheels.
	for iteration: int in range(6):
		var tentative_pitch: float = (2.0 * _span + TAU * _radius) / float(LINK_COUNT)
		_radius = inner_radius / cos(minf(0.7, tentative_pitch / (2.0 * _radius)))
	_y = Vector2(definition.chassis_size).y * 0.25 + float(definition.suspension_rest)
	_origin = origin
	var perimeter: float = 2.0 * _span + TAU * _radius
	var pitch: float = perimeter / float(LINK_COUNT)
	var points := PackedVector2Array()
	for index: int in range(LINK_COUNT):
		points.append(_path_point(float(index) * pitch))
	for index: int in range(LINK_COUNT):
		var a: Vector2 = points[index]
		var b: Vector2 = points[(index + 1) % LINK_COUNT]
		var body: RigidBody2D = host._make_body(Vector2(a.distance_to(b) * 1.03, LINK_THICKNESS), 0.06, (a + b) * 0.5, false)
		body.name = "TrackLink%d" % index
		body.physics_material_override.friction = 1.0
		body.linear_damp = 0.02
		body.angular_damp = 0.02
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D((b - a).angle(), (a + b) * 0.5))
		_links.append(body)
		body.add_collision_exception_with(chassis)
		chassis.add_collision_exception_with(body)
	for index: int in range(LINK_COUNT):
		var previous: int = (index + LINK_COUNT - 1) % LINK_COUNT
		var pin := PinJoint2D.new()
		pin.name = "TrackPin%d" % index
		pin.position = host.to_local(points[index])
		pin.disable_collision = true
		pin.softness = 0.005
		host.add_child(pin)
		pin.node_a = pin.get_path_to(_links[previous])
		pin.node_b = pin.get_path_to(_links[index])
		PhysicsServer2D.joint_set_param(pin.get_rid(), PhysicsServer2D.JOINT_PARAM_MAX_FORCE, 15000.0)
		_pins.append(pin)
		var pose_a: Transform2D = PhysicsServer2D.body_get_state(_links[previous].get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		var pose_b: Transform2D = PhysicsServer2D.body_get_state(_links[index].get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		_local_a.append(pose_a.affine_inverse() * points[index])
		_local_b.append(pose_b.affine_inverse() * points[index])
	# Entire belt self-collision is deliberately suppressed. Terrain and the
	# driven physical wheels still collide with every link. This caps contact
	# growth and leaves folding/derailment visible instead of transform repair.
	for a: int in range(_links.size()):
		for b: int in range(a + 1, _links.size()):
			_links[a].add_collision_exception_with(_links[b])
			_links[b].add_collision_exception_with(_links[a])
	return OK

func _path_point(distance: float) -> Vector2:
	var arc: float = PI * _radius
	var total: float = 2.0 * _span + 2.0 * arc
	var s: float = fposmod(distance, total)
	var left: float = -_span * 0.5
	var right: float = _span * 0.5
	if s < _span: return _origin + Vector2(left + s, _y - _radius)
	s -= _span
	if s < arc:
		var angle: float = -PI * 0.5 + s / _radius
		return _origin + Vector2(right, _y) + Vector2.RIGHT.rotated(angle) * _radius
	s -= arc
	if s < _span: return _origin + Vector2(right - s, _y + _radius)
	s -= _span
	var angle: float = PI * 0.5 + s / _radius
	return _origin + Vector2(left, _y) + Vector2.RIGHT.rotated(angle) * _radius

func links() -> Array[RigidBody2D]:
	return _links.duplicate()

func joint_count() -> int:
	return _pins.size()

func observation() -> Dictionary:
	var maximum_error: float = 0.0
	var mean_error: float = 0.0
	var solver_contacts: int = 0
	var polygon := PackedVector2Array()
	for index: int in range(_links.size()):
		var body: RigidBody2D = _links[index]
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		polygon.append(pose.origin)
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		if direct != null: solver_contacts += direct.get_contact_count()
		var previous: int = (index + _links.size() - 1) % _links.size()
		var other: Transform2D = PhysicsServer2D.body_get_state(_links[previous].get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		var error: float = (other * _local_a[index]).distance_to(pose * _local_b[index])
		maximum_error = maxf(maximum_error, error)
		mean_error += error
	var outside: int = 0
	for wheel: RigidBody2D in _wheels:
		var pose: Transform2D = PhysicsServer2D.body_get_state(wheel.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		if polygon.size() >= 3 and not Geometry2D.is_point_in_polygon(pose.origin, polygon): outside += 1
	_last = {"link_count": _links.size(), "joint_count": _pins.size(),
		"maximum_anchor_error": maximum_error, "mean_anchor_error": mean_error / float(maxi(1, _links.size())),
		"solver_link_contacts": solver_contacts, "contacts_per_link_cap": 8, "wheel_outside_loop_count": outside,
		"fidelity": "laboratory", "drive": "frictional road wheels; no toothed sprocket",
		"self_collision": "all link/link pairs excluded", "tension_measured": false,
		"containment_note": "wheel/loop containment is a derailment heuristic, not solver failure"}
	return _last.duplicate(true)

func shutdown() -> void:
	for pin: PinJoint2D in _pins:
		if is_instance_valid(pin): pin.free()
	_pins.clear()
	_links.clear()
	_wheels.clear()
	_local_a.clear()
	_local_b.clear()
	_last.clear()
