extends RefCounted

# Reusable value reconstruction for a bounded owned assembly. This is not a
# native World save, opaque solver snapshot, or arbitrary scene serializer.
const Owner = preload("res://scripts/rapier_owned_session.gd")
const MAX_BODIES: int = 256
const MAX_SHAPES: int = 1024
const MAX_JOINTS: int = 512
const MAX_VALUE: float = 1000000.0
const BODY_KEYS: Array = ["id", "rest_pose", "pose", "velocity", "omega", "sleeping", "can_sleep",
	"static", "mass", "inertia", "com", "gravity", "linear_damp", "angular_damp", "friction",
	"bounce", "layer", "mask", "ccd", "shapes"]
const JOINT_KEYS: Array = ["id", "kind", "a", "b", "anchor_a", "anchor_b", "collisions_disabled", "parameters"]
const PIN_PARAMS: Dictionary = {"softness": PhysicsServer2D.PIN_JOINT_SOFTNESS,
	"lower": PhysicsServer2D.PIN_JOINT_LIMIT_LOWER, "upper": PhysicsServer2D.PIN_JOINT_LIMIT_UPPER,
	"motor_velocity": PhysicsServer2D.PIN_JOINT_MOTOR_TARGET_VELOCITY}
const SPRING_PARAMS: Dictionary = {"rest_length": PhysicsServer2D.DAMPED_SPRING_REST_LENGTH,
	"stiffness": PhysicsServer2D.DAMPED_SPRING_STIFFNESS, "damping": PhysicsServer2D.DAMPED_SPRING_DAMPING}

var _view: SubViewport
var _owner: RefCounted
var _bodies: Dictionary = {}
var _joints: Dictionary = {}
var _spec: Dictionary = {}
var _active: bool = false
var _retired: bool = false
var _advancing: bool = false
var _retire_requested: bool = false
var _retirement: Dictionary = {}
var _retiring_body_ids := PackedInt64Array()
var _retiring_view_id: int = 0
var _replacement_witness: Dictionary = {}
var _transaction_changes: Dictionary = {}
var _retained_terrain_accounting: Dictionary = {}
var _retiring_world: World2D

static func _main_thread() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()

static func _keys(value: Dictionary, expected: Array) -> bool:
	if value.size() != expected.size():
		return false
	for key: String in expected:
		if not value.has(key):
			return false
	return true

static func _id(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value > 0 and value <= Owner.MAX_ID

static func _number(value: Variant, low: float, high: float) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value)) and float(value) >= low and float(value) <= high

static func _vector(value: Variant, limit: float = MAX_VALUE) -> bool:
	return typeof(value) == TYPE_VECTOR2 and value.is_finite() and absf(value.x) <= limit and absf(value.y) <= limit

static func _pose(value: Variant) -> bool:
	if typeof(value) != TYPE_TRANSFORM2D:
		return false
	var pose: Transform2D = value
	return pose.is_finite() and _vector(pose.origin) and absf(pose.x.length_squared() - 1.0) < 0.00001 and absf(pose.y.length_squared() - 1.0) < 0.00001 and absf(pose.x.dot(pose.y)) < 0.00001 and absf(pose.determinant() - 1.0) < 0.00001

static func validate(value: Dictionary) -> String:
	if not _keys(value, ["schema", "source_generation", "source_step", "fixed_delta", "bodies", "joints"]) or typeof(value.get("schema")) != TYPE_INT or value.get("schema") != 1:
		return "schema"
	if typeof(value.source_generation) != TYPE_INT or value.source_generation < 0 or value.source_generation > Owner.MAX_ID or typeof(value.source_step) != TYPE_INT or value.source_step < 0:
		return "source_identity"
	if not _number(value.fixed_delta, 0.000001, 1.0):
		return "fixed_delta"
	if typeof(value.bodies) != TYPE_ARRAY or value.bodies.is_empty() or value.bodies.size() > MAX_BODIES or typeof(value.joints) != TYPE_ARRAY or value.joints.size() > MAX_JOINTS:
		return "capacity"
	var ids: Dictionary = {}
	var shape_count: int = 0
	for raw: Variant in value.bodies:
		if typeof(raw) != TYPE_DICTIONARY or not _keys(raw, BODY_KEYS):
			return "body_schema"
		var body: Dictionary = raw
		if not _id(body.id) or ids.has(body.id):
			return "body_identity"
		if not _pose(body.rest_pose) or not _pose(body.pose) or not _vector(body.velocity) or not _number(body.omega, -MAX_VALUE, MAX_VALUE):
			return "motion"
		for flag: String in ["sleeping", "can_sleep", "static"]:
			if typeof(body[flag]) != TYPE_BOOL:
				return "body_flag"
		if (body.sleeping and (not body.can_sleep or body.velocity != Vector2.ZERO or body.omega != 0.0)) or (body.static and (body.velocity != Vector2.ZERO or body.omega != 0.0 or body.sleeping)):
			return "incompatible_motion"
		if not _number(body.mass, 0.000001, MAX_VALUE) or not _number(body.inertia, 0.000001, 1000000000.0) or not _vector(body.com, 4096):
			return "mass_properties"
		if not _number(body.gravity, -100.0, 100.0) or not _number(body.linear_damp, 0.0, 1000.0) or not _number(body.angular_damp, 0.0, 1000.0) or not _number(body.friction, 0.0, 1.0) or not _number(body.bounce, 0.0, 1.0):
			return "body_parameters"
		for key: String in ["layer", "mask"]:
			if typeof(body[key]) != TYPE_INT or body[key] < 0 or body[key] > 4294967295:
				return "collision_filter"
		if typeof(body.ccd) != TYPE_INT or body.ccd not in [0, 1, 2] or typeof(body.shapes) != TYPE_ARRAY or body.shapes.is_empty():
			return "geometry"
		for raw_shape: Variant in body.shapes:
			if typeof(raw_shape) != TYPE_DICTIONARY or not _keys(raw_shape, ["kind", "data", "pose", "disabled"]) or not _pose(raw_shape.pose) or typeof(raw_shape.disabled) != TYPE_BOOL:
				return "shape_schema"
			if raw_shape.kind == "rectangle":
				if not _vector(raw_shape.data, 8192) or raw_shape.data.x <= 0.0 or raw_shape.data.y <= 0.0:
					return "rectangle"
			elif raw_shape.kind == "circle":
				if not _number(raw_shape.data, 0.000001, 4096):
					return "circle"
			else:
				return "unsupported_shape"
			shape_count += 1
			if shape_count > MAX_SHAPES:
				return "shape_capacity"
		ids[body.id] = body
	var joint_ids: Dictionary = {}
	for raw: Variant in value.joints:
		if typeof(raw) != TYPE_DICTIONARY or not _keys(raw, JOINT_KEYS):
			return "joint_schema"
		var joint: Dictionary = raw
		if not _id(joint.id) or joint_ids.has(joint.id) or not _id(joint.a) or not _id(joint.b) or joint.a == joint.b or not ids.has(joint.a) or not ids.has(joint.b) or (ids[joint.a].static and ids[joint.b].static):
			return "joint_identity"
		if not _vector(joint.anchor_a, 4096) or not _vector(joint.anchor_b, 4096) or typeof(joint.collisions_disabled) != TYPE_BOOL or typeof(joint.parameters) != TYPE_DICTIONARY:
			return "joint_geometry"
		var parameters: Dictionary = joint.parameters
		if joint.kind == "pin":
			if not _keys(parameters, ["softness", "lower", "upper", "motor_velocity", "limit_enabled", "motor_enabled"]) or not _number(parameters.softness, 0.0, 1.0) or not _number(parameters.lower, -TAU, TAU) or not _number(parameters.upper, -TAU, TAU) or parameters.lower > parameters.upper or not _number(parameters.motor_velocity, -10000.0, 10000.0) or typeof(parameters.limit_enabled) != TYPE_BOOL or typeof(parameters.motor_enabled) != TYPE_BOOL:
				return "pin_parameters"
			var a: Vector2 = ids[joint.a].rest_pose * joint.anchor_a
			var b: Vector2 = ids[joint.b].rest_pose * joint.anchor_b
			if not a.is_equal_approx(b):
				return "authored_pin_anchor_mismatch"
		elif joint.kind == "spring":
			if not _keys(parameters, ["rest_length", "stiffness", "damping"]) or not _number(parameters.rest_length, 0.000001, 8192) or not _number(parameters.stiffness, 0.000001, MAX_VALUE) or not _number(parameters.damping, 0.0, MAX_VALUE):
				return "spring_parameters"
		else:
			return "unsupported_joint"
		joint_ids[joint.id] = true
	return ""

func _new_body() -> RigidBody2D:
	return RigidBody2D.new()

func _new_joint() -> RID:
	return PhysicsServer2D.joint_create()

func _new_owner() -> RefCounted:
	# Consumer adapters may specialize value sampling while retaining this
	# assembly's single owned lease. The factory must return a fresh owner;
	# an already-used external session never becomes this candidate's custody.
	return Owner.new()

func _construct_body(description: Dictionary) -> bool:
	var body: RigidBody2D = _new_body()
	if body == null:
		return false
	_bodies[description.id] = body
	body.name = "Mechanical_%d" % int(description.id)
	body.transform = description.rest_pose
	body.mass = description.mass
	body.inertia = description.inertia
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = description.com
	body.gravity_scale = description.gravity
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = description.linear_damp
	body.angular_damp = description.angular_damp
	body.can_sleep = description.can_sleep
	body.freeze_mode = RigidBody2D.FREEZE_MODE_STATIC
	body.freeze = description.static
	body.collision_layer = description.layer
	body.collision_mask = description.mask
	var material := PhysicsMaterial.new()
	material.friction = description.friction
	material.bounce = description.bounce
	body.physics_material_override = material
	for shape_spec: Dictionary in description.shapes:
		var collision := CollisionShape2D.new()
		if shape_spec.kind == "rectangle":
			var rectangle := RectangleShape2D.new()
			rectangle.size = shape_spec.data
			collision.shape = rectangle
		else:
			var circle := CircleShape2D.new()
			circle.radius = shape_spec.data
			collision.shape = circle
		collision.transform = shape_spec.pose
		collision.disabled = shape_spec.disabled
		body.add_child(collision)
	_view.add_child(body)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(body.get_rid(), description.ccd)
	return true

func _construct_joint(description: Dictionary, by_id: Dictionary) -> bool:
	var rid: RID = _new_joint()
	if not rid.is_valid():
		return false
	_joints[description.id] = rid
	var a: Vector2 = by_id[description.a].rest_pose * description.anchor_a
	var b: Vector2 = by_id[description.b].rest_pose * description.anchor_b
	var body_a: RID = _bodies[description.a].get_rid()
	var body_b: RID = _bodies[description.b].get_rid()
	if description.kind == "pin":
		PhysicsServer2D.joint_make_pin(rid, a, body_a, body_b)
		for key: String in PIN_PARAMS:
			PhysicsServer2D.pin_joint_set_param(rid, PIN_PARAMS[key], description.parameters[key])
		PhysicsServer2D.pin_joint_set_flag(rid, PhysicsServer2D.PIN_JOINT_FLAG_ANGULAR_LIMIT_ENABLED, description.parameters.limit_enabled)
		PhysicsServer2D.pin_joint_set_flag(rid, PhysicsServer2D.PIN_JOINT_FLAG_MOTOR_ENABLED, description.parameters.motor_enabled)
	else:
		PhysicsServer2D.joint_make_damped_spring(rid, a, b, body_a, body_b)
		for key: String in SPRING_PARAMS:
			PhysicsServer2D.damped_spring_joint_set_param(rid, SPRING_PARAMS[key], description.parameters[key])
	PhysicsServer2D.joint_disable_collisions_between_bodies(rid, description.collisions_disabled)
	return true

func stage(tree: SceneTree, value: Dictionary) -> Dictionary:
	if not _main_thread() or _retired or _view != null or tree == null:
		return {"ok": false, "reason": "lifecycle"}
	var reason: String = validate(value)
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	var delta: float = 1.0 / maxf(float(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60.0)), 1.0)
	if float(value.fixed_delta) != delta:
		return {"ok": false, "reason": "fixed_delta_mismatch"}
	var copy: Dictionary = value.duplicate(true)
	_view = SubViewport.new()
	_view.name = "PreparedMechanicalWorld"
	_view.disable_3d = true
	_view.size = Vector2i(64, 64)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.world_2d = World2D.new()
	tree.root.add_child(_view)
	PhysicsServer2D.space_set_active(_view.world_2d.space, false)
	var by_id: Dictionary = {}
	for body: Dictionary in copy.bodies:
		by_id[body.id] = body
		if not _construct_body(body):
			retire()
			return {"ok": false, "reason": "body_allocation"}
	for joint: Dictionary in copy.joints:
		if not _construct_joint(joint, by_id):
			retire()
			return {"ok": false, "reason": "joint_allocation"}
	# Build constraints from authored rest geometry, then restore live poses.
	# This preserves local anchors in an already loaded or deflected mechanism.
	for body: Dictionary in copy.bodies:
		var rid: RID = _bodies[body.id].get_rid()
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, body.pose)
		if not body.static:
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, body.velocity)
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, body.omega)
	for body: Dictionary in copy.bodies:
		if not body.static:
			PhysicsServer2D.body_set_state(_bodies[body.id].get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, body.sleeping)
	var bodies: Array[RigidBody2D] = []
	var sizes := PackedVector2Array()
	var ids := PackedInt64Array()
	for description: Dictionary in copy.bodies:
		bodies.append(_bodies[description.id])
		ids.append(description.id)
		var bound := Rect2()
		var first: bool = true
		for shape: Dictionary in description.shapes:
			var size: Vector2 = shape.data if shape.kind == "rectangle" else Vector2.ONE * float(shape.data) * 2.0
			var rect: Rect2 = shape.pose * Rect2(-size * 0.5, size)
			bound = rect if first else bound.merge(rect)
			first = false
		sizes.append(bound.size)
	var prepared_owner: RefCounted = _new_owner()
	if not prepared_owner is Owner or prepared_owner.is_initialized() or prepared_owner.generation() != 0:
		# Retire only the nodes/joints created here. A foreign live owner remains
		# with its existing caller and must never be shut down by our refusal.
		retire()
		return {"ok": false, "reason": "owner_factory"}
	_owner = prepared_owner
	var initialized: int = _owner.initialize_owned(_view.world_2d.space, bodies, sizes, ids)
	if initialized != OK:
		retire()
		return {"ok": false, "reason": "owner_initialization", "error": initialized}
	# The generic bridge selects cast-shape CCD. Restore this fully authored
	# assembly's per-body choice explicitly without changing its sleep state.
	for body: Dictionary in copy.bodies:
		var rid: RID = _bodies[body.id].get_rid()
		PhysicsServer2D.body_set_continuous_collision_detection_mode(rid, body.ccd)
		if not body.static:
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, body.sleeping)
	_owner.refresh_all_states()
	_spec = copy
	reason = _verify_configuration()
	if reason.is_empty():
		reason = _verify_prepared_motion()
	if not reason.is_empty():
		retire()
		return {"ok": false, "reason": reason}
	return {"ok": true, "reason": "prepared_inactive", "generation": _owner.generation(),
		"source_generation": copy.source_generation, "source_step": copy.source_step,
		"executed_steps": _owner.manual_step_count(), "resources": resources()}

static func _changed_ids(before: Array, after: Array) -> Dictionary:
	var original: Dictionary = {}
	var proposed: Dictionary = {}
	for row: Dictionary in before:
		original[row.id] = row
	for row: Dictionary in after:
		proposed[row.id] = row
	var added := PackedInt64Array()
	var removed := PackedInt64Array()
	var changed := PackedInt64Array()
	for id: int in proposed:
		if not original.has(id):
			added.append(id)
		elif original[id] != proposed[id]:
			changed.append(id)
	for id: int in original:
		if not proposed.has(id):
			removed.append(id)
	added.sort()
	removed.sort()
	changed.sort()
	return {"added": added, "removed": removed, "changed": changed}

func stage_transaction(tree: SceneTree, expected: Dictionary, replacement: Dictionary) -> Dictionary:
	# This is explicit authored structural replacement, not a weakened replay
	# comparison. The old completed witness and new physical description retain
	# separate detached authority throughout preparation and activation.
	if not _main_thread() or _retired or _view != null or tree == null:
		return {"ok": false, "reason": "lifecycle"}
	var reason: String = validate(expected)
	if not reason.is_empty():
		return {"ok": false, "reason": "witness_" + reason}
	if int(expected.source_generation) <= 0:
		return {"ok": false, "reason": "witness_generation"}
	reason = validate(replacement)
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	if replacement.source_generation != expected.source_generation or replacement.source_step != expected.source_step or replacement.fixed_delta != expected.fixed_delta:
		return {"ok": false, "reason": "transaction_source_identity"}
	var witness: Dictionary = expected.duplicate(true)
	var result: Dictionary = stage(tree, replacement)
	if not result.get("ok", false):
		return result
	_replacement_witness = witness
	var bodies: Dictionary = _changed_ids(witness.bodies, _spec.bodies)
	var joints: Dictionary = _changed_ids(witness.joints, _spec.joints)
	_transaction_changes = {"added_bodies": bodies.added, "removed_bodies": bodies.removed,
		"changed_bodies": bodies.changed, "added_joints": joints.added,
		"removed_joints": joints.removed, "changed_joints": joints.changed}
	result["replacement_kind"] = "structural"
	result["changes"] = _transaction_changes.duplicate(true)
	result["scope"] = "authored mechanical replacement; no native material transfer or conservation proof"
	return result

func generation() -> int:
	return _owner.generation() if _main_thread() and _owner != null and not _retired else 0

func resources() -> Dictionary:
	if not _main_thread():
		return {}
	var pending_bodies: int = 0
	for id: int in _retiring_body_ids:
		if is_instance_id_valid(id):
			pending_bodies += 1
	var pending_view: int = int(_retiring_view_id != 0 and is_instance_id_valid(_retiring_view_id))
	var body_nodes: int = pending_bodies
	for body: Variant in _bodies.values():
		if is_instance_valid(body):
			body_nodes += 1
	var view_count: int = pending_view + int(is_instance_valid(_view))
	var terrain: Dictionary = _owner.terrain_resource_accounting() if _owner != null else _retained_terrain_accounting
	var terrain_rids: int = int(terrain.get("registered_bodies", 0)) + int(terrain.get("registered_shapes", 0)) + terrain.get("unreleased", []).size()
	var retained_worlds: int = int(_retiring_world != null)
	return {"body_nodes": body_nodes, "joint_rids": _joints.size(), "viewport": view_count,
		"terrain_rids": terrain_rids, "retained_worlds": retained_worlds,
		"owner_initialized": _owner != null and _owner.is_initialized(), "active": _active, "retired": _retired,
		"pending_body_nodes": pending_bodies, "pending_viewports": pending_view,
		"retirement_complete": _retired and body_nodes == 0 and view_count == 0 and _joints.is_empty() and terrain_rids == 0 and retained_worlds == 0}

func observe() -> Dictionary:
	return _owner.observe() if _main_thread() and _owner != null and not _retired else {}

func command_status() -> Dictionary:
	return _owner.command_status() if _main_thread() and _owner != null and not _retired else {}

func consumer_command_boundary() -> Dictionary:
	if not _main_thread() or _owner == null or _retired or not _owner.has_method("interval_status"):
		return {}
	var boundary: Dictionary = _owner.interval_status().duplicate(true)
	var delta: float = _owner.fixed_delta()
	if boundary.get("phase") == "prepared":
		var count: int = int(boundary.get("segment_count", 0))
		var completed: int = int(boundary.get("completed_segments", -1))
		if count > 0 and completed >= 0 and completed < count:
			delta = float(boundary.interval_delta) - float(boundary.consumed_delta) if completed + 1 == count \
				else float(boundary.interval_delta) / count
		else:
			delta = 0.0
	boundary["command_delta"] = delta
	return boundary

func capture_for_commands() -> Dictionary:
	# A bounded planning read, not semantic reconstruction. In a prepared native
	# segment the World has outstanding work, while the mechanical observation
	# still describes the previous completed segment. Keep both times distinct.
	if not _main_thread() or not _active or _retired or _advancing:
		return {"ok": false, "reason": "inactive_or_reentrant"}
	if not _owner.has_method("interval_status"):
		return capture()
	var boundary: Dictionary = consumer_command_boundary()
	if boundary.get("phase", "") not in ["idle", "prepared"]:
		return {"ok": false, "reason": "consumer_interval_boundary"}
	var status: Dictionary = _owner.command_status()
	var observation: Dictionary = _owner.observe()
	if status.get("retained_count", -1) != 0 \
		or status.get("accepted_sequence", -1) != status.get("settled_sequence", status.get("dispatched_sequence", -2)) \
		or status.get("completed_step", -1) != observation.get("step", -2) \
		or status.get("published_step", -1) != observation.get("step", -2) \
		or status.get("published_sequence", -1) != status.get("dispatched_sequence", -2) \
		or status.get("published_sequence", -1) != observation.get("applied_sequence", -2):
		return {"ok": false, "reason": "consumer_pending_frontier"}
	var reason: String = _verify_configuration()
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	var state: Dictionary = _spec.duplicate(true)
	state.source_generation = observation.generation
	state.source_step = observation.step
	state.fixed_delta = observation.fixed_delta
	for body: Dictionary in state.bodies:
		var rid: RID = _bodies[body.id].get_rid()
		body.pose = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		body.velocity = Vector2.ZERO if body.static else PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		body.omega = 0.0 if body.static else PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		body.sleeping = false if body.static else PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)
	reason = validate(state)
	if status != _owner.command_status() or boundary != consumer_command_boundary():
		reason = "consumer_frontier_changed"
	return {"ok": reason.is_empty(), "reason": reason, "state": state if reason.is_empty() else {},
		"command_boundary": boundary, "scope": "completed public mechanics for command planning only; not native ownership capture or reconstruction"}

func submit_commands(envelope: Dictionary) -> Dictionary:
	if not _main_thread() or not _active or _retired:
		return {"accepted": false, "reason": "inactive"}
	return _owner.submit_commands(envelope)

func advance() -> Dictionary:
	if not _main_thread() or not _active or _retired or _advancing:
		return {"accepted": false, "reason": "inactive_or_reentrant"}
	_advancing = true
	var result: Dictionary = _owner.advance()
	_advancing = false
	if _retire_requested:
		retire()
		result["retired"] = true
	return result

func activate(previous: RefCounted = null, host_boundary: Dictionary = {}) -> Dictionary:
	if not _main_thread() or _active or _retired or _view == null or _owner == null:
		return {"ok": false, "reason": "lifecycle"}
	if not _replacement_witness.is_empty() and previous == null:
		return {"ok": false, "reason": "previous_required"}
	var reason: String = _verify_configuration()
	if reason.is_empty():
		reason = _verify_prepared_motion()
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	if previous != null:
		var prior: Dictionary = previous.capture(host_boundary)
		if not prior.get("ok", false):
			return {"ok": false, "reason": "previous_capture_refused", "detail": prior.get("reason", "")}
		# Same-step edits are meaningful too. Generation/step equality alone
		# must never overwrite newly changed velocity, pose, or sleep state.
		var expected: Dictionary = _spec if _replacement_witness.is_empty() else _replacement_witness
		if prior.state != expected:
			return {"ok": false, "reason": "stale_replacement"}
	_active = true
	var previous_retirement: Dictionary = {}
	if previous != null:
		previous_retirement = previous.retire()
	return {"ok": true, "reason": "activated", "generation": generation(),
		"executed_steps": _owner.manual_step_count(), "previous_retired": previous != null,
		"previous_retirement": previous_retirement,
		"replacement_kind": "reconstruction" if _replacement_witness.is_empty() else "structural",
		"changes": _transaction_changes.duplicate(true)}

static func _same_float32(actual: float, expected: float) -> bool:
	if actual == expected:
		return true
	# At most two float32 ULPs for the engine/backend unit-conversion roundtrip.
	# This is a representation check, never a continued-trajectory tolerance.
	var bits := PackedByteArray()
	bits.resize(8)
	bits.encode_float(0, actual)
	bits.encode_float(4, expected)
	var a: int = bits.decode_u32(0)
	var b: int = bits.decode_u32(4)
	return (a >> 31) == (b >> 31) and absi(a - b) <= 2

static func _same_vector(actual: Vector2, expected: Vector2) -> bool:
	return _same_float32(actual.x, expected.x) and _same_float32(actual.y, expected.y)

static func _same_rotation(actual: Transform2D, expected: Transform2D) -> bool:
	# Rapier's evolving rotation basis can accumulate a small radial scale;
	# setting that pose rebuilds an orthonormal basis from its identical angle.
	# Compare semantic orientation, retaining the existing unit-basis admission
	# bound and two-float32-ULP angular limit. Do not compare each raw sine/cosine
	# component as though its radial normalization were persistent solver state.
	if not _pose(actual) or not _pose(expected):
		return false
	var angle: float = actual.get_rotation()
	var wanted: float = expected.get_rotation()
	if absf(angle - wanted) > PI:
		angle += TAU if angle < wanted else -TAU
	return _same_float32(angle, wanted)

func _verify_prepared_motion() -> String:
	for body: Dictionary in _spec.bodies:
		var rid: RID = _bodies[body.id].get_rid()
		var actual: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		if not _same_vector(actual.origin, body.pose.origin) or not _same_rotation(actual, body.pose):
			return "prepared_pose_drift"
		if not body.static:
			var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var omega: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
			if not _same_vector(velocity, body.velocity) or not _same_float32(omega, body.omega) or PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING) != body.sleeping:
				return "prepared_motion_drift"
	return ""

func _verify_configuration() -> String:
	if _view == null or _owner == null or not _owner.is_initialized() or _bodies.size() != _spec.bodies.size() or _joints.size() != _spec.joints.size():
		return "configuration_lifetime"
	if _owner.hard_surface_shape_count() != 0:
		return "unsupported_terrain"
	if _view.get_child_count() != _bodies.size():
		return "unregistered_scene_membership"
	for body: Dictionary in _spec.bodies:
		if not _bodies.has(body.id) or not is_instance_valid(_bodies[body.id]):
			return "body_lifetime"
		var rid: RID = _bodies[body.id].get_rid()
		if _bodies[body.id].get_parent() != _view or PhysicsServer2D.body_get_space(rid) != _view.world_2d.space or PhysicsServer2D.body_get_shape_count(rid) != body.shapes.size():
			return "body_membership"
		var expected_mode: int = PhysicsServer2D.BODY_MODE_STATIC if body.static else PhysicsServer2D.BODY_MODE_RIGID
		if PhysicsServer2D.body_get_mode(rid) != expected_mode or PhysicsServer2D.body_get_collision_layer(rid) != body.layer or PhysicsServer2D.body_get_collision_mask(rid) != body.mask:
			return "body_configuration_drift"
		for index: int in range(body.shapes.size()):
			var shape_spec: Dictionary = body.shapes[index]
			var shape: RID = PhysicsServer2D.body_get_shape(rid, index)
			var expected_type: int = PhysicsServer2D.SHAPE_RECTANGLE if shape_spec.kind == "rectangle" else PhysicsServer2D.SHAPE_CIRCLE
			var data: Variant = PhysicsServer2D.shape_get_data(shape)
			var expected: Variant = Vector2(shape_spec.data) * 0.5 if shape_spec.kind == "rectangle" else float(shape_spec.data)
			var collision: CollisionShape2D = _bodies[body.id].get_child(index) as CollisionShape2D
			# PhysicsServer2D has no disabled-slot getter. This exclusive helper
			# retains the authored CollisionShape2D flag; raw out-of-band slot
			# mutation is outside its supported reconstruction contract.
			if collision == null or PhysicsServer2D.shape_get_type(shape) != expected_type or not PhysicsServer2D.body_get_shape_transform(rid, index).is_equal_approx(shape_spec.pose) or collision.disabled != shape_spec.disabled:
				return "shape_configuration_drift"
			if (expected is Vector2 and (not data is Vector2 or not Vector2(data).is_equal_approx(expected))) or (not expected is Vector2 and (not _number(data, 0.0, MAX_VALUE) or not is_equal_approx(float(data), float(expected)))):
				return "shape_data_drift"
		# Fixed colliders still own contact material; a capture may not silently
		# reconstruct stale friction or bounce merely because mass is unused.
		var parameters: Array = [[PhysicsServer2D.BODY_PARAM_FRICTION, body.friction],
			[PhysicsServer2D.BODY_PARAM_BOUNCE, body.bounce]]
		if not body.static:
			parameters.append_array([[PhysicsServer2D.BODY_PARAM_MASS, body.mass], [PhysicsServer2D.BODY_PARAM_INERTIA, body.inertia],
				[PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, body.gravity], [PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, body.linear_damp],
				[PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP, body.angular_damp]])
		for pair: Array in parameters:
			if not is_equal_approx(float(PhysicsServer2D.body_get_param(rid, pair[0])), float(pair[1])):
				return "body_parameter_drift"
		if not body.static:
			var center: Variant = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
			if not center is Vector2 or not Vector2(center).is_equal_approx(body.com) or PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_CAN_SLEEP) != body.can_sleep:
				return "body_mass_or_sleep_drift"
		# Selected addon 0.35.2 stores CCD as an enabled flag and reports
		# CAST_RAY for either enabled Godot mode. Keep the authored request in
		# the schema, but verify only the backend distinction it implements.
		if (PhysicsServer2D.body_get_continuous_collision_detection_mode(rid) != PhysicsServer2D.CCD_MODE_DISABLED) != (body.ccd != PhysicsServer2D.CCD_MODE_DISABLED):
			return "body_ccd_drift"
	for joint: Dictionary in _spec.joints:
		var rid: RID = _joints[joint.id]
		var expected_type: int = PhysicsServer2D.JOINT_TYPE_PIN if joint.kind == "pin" else PhysicsServer2D.JOINT_TYPE_DAMPED_SPRING
		if PhysicsServer2D.joint_get_type(rid) != expected_type or PhysicsServer2D.joint_is_disabled_collisions_between_bodies(rid) != joint.collisions_disabled:
			return "joint_configuration_drift"
		if joint.kind == "pin":
			for key: String in PIN_PARAMS:
				if not is_equal_approx(PhysicsServer2D.pin_joint_get_param(rid, PIN_PARAMS[key]), joint.parameters[key]):
					return "pin_parameter_drift"
			if PhysicsServer2D.pin_joint_get_flag(rid, PhysicsServer2D.PIN_JOINT_FLAG_ANGULAR_LIMIT_ENABLED) != joint.parameters.limit_enabled or PhysicsServer2D.pin_joint_get_flag(rid, PhysicsServer2D.PIN_JOINT_FLAG_MOTOR_ENABLED) != joint.parameters.motor_enabled:
				return "pin_flag_drift"
		else:
			for key: String in SPRING_PARAMS:
				if not is_equal_approx(PhysicsServer2D.damped_spring_joint_get_param(rid, SPRING_PARAMS[key]), joint.parameters[key]):
					return "spring_parameter_drift"
	return ""

func capture(host_boundary: Dictionary = {}) -> Dictionary:
	if not _main_thread() or not _active or _retired or _advancing:
		return {"ok": false, "reason": "inactive_or_reentrant"}
	var frontier: Dictionary = _owner.capture_frontier(host_boundary)
	if not frontier.ok:
		return {"ok": false, "reason": frontier.reason, "frontier": frontier}
	var reason: String = _verify_configuration()
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	var state: Dictionary = _spec.duplicate(true)
	state.source_generation = _owner.generation()
	state.source_step = _owner.manual_step_count()
	for body: Dictionary in state.bodies:
		var rid: RID = _bodies[body.id].get_rid()
		body.pose = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		# Static motion/sleep are inapplicable. Preserve the actual static pose.
		body.velocity = Vector2.ZERO if body.static else PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		body.omega = 0.0 if body.static else PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		body.sleeping = false if body.static else PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)
	reason = validate(state)
	return {"ok": reason.is_empty(), "reason": reason, "state": state if reason.is_empty() else {},
		"frontier": frontier, "scope": "owned public mechanics; no native material transfer or opaque solver caches"}

func retire() -> Dictionary:
	if not _main_thread():
		return {"ok": false, "reason": "owner_thread"}
	if _advancing:
		_retire_requested = true
		return {"ok": true, "reason": "deferred_after_step", "complete": false}
	if _retired:
		_retire_owner_resources()
		return _retirement_receipt()
	var before: Dictionary = resources()
	# Raw terrain RIDs belong to this exact physics space. A refused release
	# must not let viewport destruction retire the space before those RIDs.
	# Retain only the World2D resource so unrelated scene nodes still retire.
	if _view != null:
		_retiring_world = _view.world_2d
	_retire_owner_resources()
	if _view != null:
		PhysicsServer2D.space_set_active(_view.world_2d.space, false)
	for rid: RID in _joints.values():
		if rid.is_valid():
			PhysicsServer2D.free_rid(rid)
	_joints.clear()
	if _view != null:
		# A scene's _exit_tree can run while the common root is removing a
		# sibling. Immediate free() of this private viewport then violates the
		# tree's busy-parent boundary. Close physical authority now, and let the
		# engine retire the owned node subtree at its safe deletion boundary.
		_retiring_view_id = _view.get_instance_id()
		for body: Variant in _bodies.values():
			if is_instance_valid(body):
				_retiring_body_ids.append(body.get_instance_id())
		_view.queue_free()
	_view = null
	_bodies.clear()
	_active = false
	_retired = true
	_retire_requested = false
	_retirement = {"ok": true, "before": before,
		"terrain": _retained_terrain_accounting.duplicate(true),
		"scope": "owned resource retirement; external memory evidence is separate"}
	_spec.clear()
	_replacement_witness.clear()
	_transaction_changes.clear()
	return _retirement_receipt()

func _retire_owner_resources() -> void:
	if _owner == null:
		_retiring_world = null
		return
	_owner.shutdown()
	_retained_terrain_accounting = _owner.terrain_resource_accounting()
	# Even a terrain-free assembly owns the bridge's default raw terrain body.
	# A failed per-resource release must retain its owner and lease for retry;
	# deleting scene nodes cannot truthfully settle that separate RID custody.
	if not _owner.is_initialized() and _retained_terrain_accounting.unreleased.is_empty() \
			and int(_retained_terrain_accounting.registered_bodies) == 0 \
			and int(_retained_terrain_accounting.registered_shapes) == 0:
		_owner = null
		_retiring_world = null

func _retirement_receipt() -> Dictionary:
	var after: Dictionary = resources()
	_retirement["terrain"] = _retained_terrain_accounting.duplicate(true)
	_retirement["after"] = after
	_retirement["complete"] = after.retirement_complete
	_retirement["reason"] = "retired" if after.retirement_complete else ("resource_retirement_pending" if after.terrain_rids > 0 else "node_retirement_pending")
	return _retirement.duplicate(true)
