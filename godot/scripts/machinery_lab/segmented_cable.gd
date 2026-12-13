class_name CyberMachinerySegmentedCable
extends Node2D

# REFERENCE only: real massful links and pins, constructed from a validated
# recovery attachment before the host registers its final bridge body roster.
# This has no force-limited winch, no topology-changing reel and no persistence.
const MIN_LINKS: int = 2
const MAX_LINKS: int = 12
const Recovery = preload("res://scripts/machinery_lab/recovery.gd")

var configured: bool = false
var reason: String = "not_configured"
var _generation: int = 0
var _source: WeakRef
var _target: WeakRef
var _links: Array[RigidBody2D] = []
var _sizes := PackedVector2Array()
var _pins: Array[PinJoint2D] = []
var _anchors: Array[Dictionary] = []
var _source_point: Vector2
var _target_point: Vector2
var _target_static_pose: Transform2D
var _support_normal: Vector2
var _rest_length: float = 0.0
var _mass: float = 0.0


func configure(recovery: Node, link_count: int = 8, total_mass: float = 0.16) -> Error:
	if configured or not is_inside_tree() or not is_instance_valid(recovery) \
		or not recovery.has_method("reference_attachment"):
		return ERR_INVALID_PARAMETER
	if link_count < MIN_LINKS or link_count > MAX_LINKS \
		or not is_finite(total_mass) or total_mass < 0.01 or total_mass > 8.0:
		return ERR_INVALID_PARAMETER
	var attachment: Dictionary = recovery.reference_attachment()
	if attachment.is_empty():
		return ERR_UNAVAILABLE
	var source: Variant = attachment.source.get_ref()
	var target: Variant = attachment.target.get_ref()
	if not is_instance_valid(source) or not source is RigidBody2D or not source.is_inside_tree() \
		or not is_instance_valid(target) or not target is PhysicsBody2D or not target.is_inside_tree() \
		or source.get_world_2d().space != get_world_2d().space \
		or target.get_world_2d().space != get_world_2d().space:
		return ERR_INVALID_PARAMETER
	var start: Vector2 = attachment.start
	var end: Vector2 = attachment.end
	var distance: float = start.distance_to(end)
	if not start.is_finite() or not end.is_finite() or distance < 8.0 or distance > 192.0:
		return ERR_INVALID_PARAMETER
	_source = attachment.source
	_target = attachment.target
	_generation = int(attachment.generation)
	_source_point = Recovery._pose(source).affine_inverse() * start
	var target_pose: Transform2D = PhysicsServer2D.body_get_state(target.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	_target_point = target_pose.affine_inverse() * end
	_target_static_pose = target_pose
	_support_normal = Vector2(attachment.normal)
	_rest_length = distance
	_mass = total_mass
	var segment_length: float = distance / float(link_count)
	var angle: float = (end - start).angle()
	var previous: PhysicsBody2D = source
	for index: int in range(link_count):
		var body := RigidBody2D.new()
		body.name = "ReferenceCable" + str(index)
		body.position = to_local(start.lerp(end, (float(index) + 0.5) / float(link_count)))
		body.rotation = angle - global_rotation
		body.mass = total_mass / float(link_count)
		var size := Vector2(segment_length, 0.6)
		body.inertia = maxf(0.00001, body.mass * size.length_squared() / 12.0)
		body.gravity_scale = source.gravity_scale
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0.0
		body.angular_damp = 0.05
		body.collision_layer = 2
		body.collision_mask = 1
		body.max_contacts_reported = 8
		body.contact_monitor = true
		body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
		var collider := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = size
		collider.shape = rectangle
		body.add_child(collider)
		add_child(body)
		body.add_collision_exception_with(source)
		body.add_collision_exception_with(target)
		_links.append(body)
		_sizes.append(size)
		_make_pin(previous, body, start.lerp(end, float(index) / float(link_count)))
		previous = body
	_make_pin(previous, target, end)
	# One connection mechanism at a time; no parallel endpoint spring remains.
	recovery.detach_tether("replaced_by_segmented_reference")
	configured = true
	reason = ""
	return OK


func _make_pin(a: PhysicsBody2D, b: PhysicsBody2D, point: Vector2) -> void:
	var pin := PinJoint2D.new()
	pin.name = "CablePin" + str(_pins.size())
	pin.position = to_local(point)
	pin.softness = 0.0
	add_child(pin)
	pin.node_a = pin.get_path_to(a)
	pin.node_b = pin.get_path_to(b)
	pin.disable_collision = true
	_pins.append(pin)
	var pose_a: Transform2D = PhysicsServer2D.body_get_state(a.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var pose_b: Transform2D = PhysicsServer2D.body_get_state(b.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	_anchors.append({"a": weakref(a), "b": weakref(b),
		"local_a": pose_a.affine_inverse() * point, "local_b": pose_b.affine_inverse() * point})


func bodies() -> Array[RigidBody2D]:
	return _links.duplicate()


func body_sizes() -> PackedVector2Array:
	return _sizes.duplicate()


func advance(generation: int) -> bool:
	if not configured:
		return false
	if generation != _generation:
		retire("world_replaced")
		return false
	var source: Variant = _source.get_ref()
	var target: Variant = _target.get_ref()
	if not is_instance_valid(source) or not source.is_inside_tree() \
		or not is_instance_valid(target) or not target.is_inside_tree():
		retire("endpoint_retired")
		return false
	if PhysicsServer2D.body_get_space(source.get_rid()) != get_world_2d().space \
		or PhysicsServer2D.body_get_space(target.get_rid()) != get_world_2d().space:
		retire("endpoint_space_changed")
		return false
	if target is StaticBody2D:
		var pose: Transform2D = PhysicsServer2D.body_get_state(target.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		if pose != _target_static_pose:
			retire("static_support_moved")
			return false
		var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(get_world_2d().space)
		var point: Vector2 = pose * _target_point
		var excluded: Array[RID] = [source.get_rid()]
		for link: RigidBody2D in _links:
			excluded.append(link.get_rid())
		var query := PhysicsRayQueryParameters2D.create(point + _support_normal * 1.5,
			point - _support_normal * 1.5, 1, excluded)
		var hit: Dictionary = direct.intersect_ray(query) if direct != null else {}
		if hit.is_empty() or hit.get("collider") != target or Vector2(hit.position).distance_to(point) > 0.75:
			retire("static_support_removed")
			return false
	queue_redraw()
	return true


func observation() -> Dictionary:
	var contacts: int = 0
	var sleeping: int = 0
	var finite: bool = true
	var maximum_gap: float = 0.0
	for body: RigidBody2D in _links:
		if not is_instance_valid(body):
			finite = false
			continue
		finite = finite and Recovery._pose(body).is_finite() and Recovery._velocity(body).is_finite() \
			and is_finite(Recovery._omega(body))
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		if state != null:
			contacts += state.get_contact_count()
			sleeping += 1 if state.sleeping else 0
	for anchor: Dictionary in _anchors:
		var a: Variant = anchor.a.get_ref()
		var b: Variant = anchor.b.get_ref()
		if not is_instance_valid(a) or not is_instance_valid(b):
			finite = false
			continue
		var pa: Transform2D = PhysicsServer2D.body_get_state(a.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		var pb: Transform2D = PhysicsServer2D.body_get_state(b.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		maximum_gap = maxf(maximum_gap, (pa * Vector2(anchor.local_a)).distance_to(pb * Vector2(anchor.local_b)))
	return {"active": configured, "reason": reason, "bodies": _links.size(), "joints": _pins.size(),
		"extra_mass": _mass, "length": _rest_length, "contacts": contacts, "sleeping": sleeping,
		"maximum_joint_gap": maximum_gap, "finite": finite,
		"reaction_force": null, "force_cap": false, "winch_retraction": false,
		"disposition": "REFERENCE"}


func retire(cause: String = "operator") -> void:
	# The host must retire/readmit its bridge roster before another physics step.
	for pin: PinJoint2D in _pins:
		if is_instance_valid(pin):
			PhysicsServer2D.joint_clear(pin.get_rid())
			pin.queue_free()
	_pins.clear()
	_anchors.clear()
	for body: RigidBody2D in _links:
		if is_instance_valid(body):
			body.queue_free()
	_links.clear()
	_sizes.clear()
	_source = null
	_target = null
	configured = false
	reason = cause


func _exit_tree() -> void:
	retire("shutdown")


func _draw() -> void:
	for body: RigidBody2D in _links:
		if is_instance_valid(body):
			var index: int = _links.find(body)
			var pose: Transform2D = Recovery._pose(body)
			if pose.is_finite():
				draw_line(to_local(pose * Vector2(-_sizes[index].x * 0.5, 0.0)),
					to_local(pose * Vector2(_sizes[index].x * 0.5, 0.0)), Color("#d7c091"), 1.5)
