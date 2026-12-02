extends RefCounted
## Experimental isolated RID apparatus, not a World owner or save codec.
## All calls are main-thread only. Caller supplies a proven capture frontier.
const SERVER: StringName = &"RapierPhysicsServer2D"
const MAX_BODIES := 128
const MAX_SHAPES := 512
const MAX_JOINTS := 128
const MAX_UNITS := 32768
const DT := 1.0 / 60.0
const TOL := 0.001
const FRONTIER := ["generation", "native_tick", "physics_step", "published_step", "native_pending", "response_pending", "commands_pending", "terrain_pending", "geometry_pending", "query_pending", "replacing"]
const BODY_KEYS := ["id", "mode", "rest", "pose", "velocity", "omega", "sleep", "can_sleep", "mass", "inertia", "com", "gravity", "linear_damp", "angular_damp", "friction", "bounce", "layer", "mask", "ccd", "revision", "shapes"]
const JOINT_KEYS := ["id", "a", "b", "anchor_a", "anchor_b", "disable_collision"]
var world: World2D
var space := RID()
var bodies: Dictionary = {}
var shapes: Array[RID] = []
var joints: Array[RID] = []
var description: Dictionary = {}
var completed_steps := 0
var retired := false
var adopted := false
var mismatch: Dictionary = {}
var static_motion_readbacks: Dictionary = {}

static func owner_thread() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()

static func keys_equal(value: Dictionary, required: Array) -> bool:
	if value.size() != required.size():
		return false
	for k in required:
		if not value.has(k):
			return false
	return true

static func ident(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value > 0 and value <= 9007199254740991

static func scalar(value: Variant, lo: float, hi: float) -> bool:
	return (typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT) and is_finite(float(value)) and float(value) >= lo and float(value) <= hi

static func vec(value: Variant, bound: float = 1000000.0) -> bool:
	return typeof(value) == TYPE_VECTOR2 and value.is_finite() and absf(value.x) <= bound and absf(value.y) <= bound

static func pose_valid(value: Variant) -> bool:
	if typeof(value) != TYPE_TRANSFORM2D:
		return false
	var t: Transform2D = value
	return t.is_finite() and vec(t.origin) and absf(t.x.length_squared() - 1.0) < TOL and absf(t.y.length_squared() - 1.0) < TOL and absf(t.x.dot(t.y)) < TOL and absf(t.determinant() - 1.0) < TOL

static func frontier_reason(f: Dictionary) -> String:
	if not keys_equal(f, FRONTIER) or not ident(f.get("generation")):
		return "frontier_schema"
	for k in ["native_tick", "physics_step", "published_step"]:
		if typeof(f[k]) != TYPE_INT or f[k] < 0:
			return "frontier_counter"
	if f.physics_step != f.published_step:
		return "publication_pending"
	for k in ["native_pending", "response_pending", "commands_pending", "terrain_pending", "geometry_pending", "query_pending", "replacing"]:
		if typeof(f[k]) != TYPE_BOOL:
			return "frontier_flag"
		if f[k]:
			return k
	return ""

static func validate(d: Dictionary) -> String:
	if not keys_equal(d, ["frontier", "bodies", "pins", "material_units"]):
		return "description_schema"
	if typeof(d.frontier) != TYPE_DICTIONARY:
		return "frontier_type"
	var boundary := frontier_reason(d.frontier)
	if boundary != "":
		return boundary
	if typeof(d.bodies) != TYPE_ARRAY or d.bodies.is_empty() or d.bodies.size() > MAX_BODIES or typeof(d.pins) != TYPE_ARRAY or d.pins.size() > MAX_JOINTS or typeof(d.material_units) != TYPE_ARRAY or d.material_units.size() > MAX_UNITS:
		return "capacity"
	var ids: Dictionary = {}
	var total_shapes := 0
	for item in d.bodies:
		if typeof(item) != TYPE_DICTIONARY or not keys_equal(item, BODY_KEYS):
			return "body_schema"
		var b: Dictionary = item
		if not ident(b.id) or ids.has(b.id) or typeof(b.mode) != TYPE_STRING or b.mode not in ["static", "rigid"]:
			return "body_identity"
		if not pose_valid(b.rest) or not pose_valid(b.pose) or not vec(b.velocity) or not scalar(b.omega, -10000, 10000):
			return "motion"
		if typeof(b.sleep) != TYPE_BOOL or typeof(b.can_sleep) != TYPE_BOOL or (b.sleep and not b.can_sleep):
			return "sleep"
		if b.mode == "static" and (b.velocity != Vector2.ZERO or b.omega != 0.0 or b.sleep):
			return "static_motion"
		if b.sleep and (b.velocity.length() > TOL or absf(b.omega) > TOL):
			return "sleep_motion"
		if not scalar(b.mass, 0.01, 100000) or not scalar(b.inertia, 0.01, 100000000) or not vec(b.com, 4096):
			return "mass"
		if not scalar(b.gravity, -10, 10) or not scalar(b.linear_damp, 0, 100) or not scalar(b.angular_damp, 0, 100) or not scalar(b.friction, 0, 1) or not scalar(b.bounce, 0, 1):
			return "configuration"
		for k in ["layer", "mask"]:
			if typeof(b[k]) != TYPE_INT or b[k] < 0 or b[k] > 4294967295:
				return "collision_filter"
		if typeof(b.ccd) != TYPE_INT or b.ccd not in [0, 1, 2] or not ident(b.revision):
			return "revision_or_ccd"
		if typeof(b.shapes) != TYPE_ARRAY or b.shapes.is_empty():
			return "geometry"
		for s in b.shapes:
			if typeof(s) != TYPE_DICTIONARY or not keys_equal(s, ["half", "local"]) or not vec(s.half, 4096) or s.half.x < 0.1 or s.half.y < 0.1 or not pose_valid(s.local):
				return "rectangle"
			total_shapes += 1
			if total_shapes > MAX_SHAPES:
				return "shape_capacity"
		ids[b.id] = b
	var joint_ids: Dictionary = {}
	for item in d.pins:
		if typeof(item) != TYPE_DICTIONARY or not keys_equal(item, JOINT_KEYS):
			return "pin_schema"
		var j: Dictionary = item
		if not ident(j.id) or joint_ids.has(j.id) or not ident(j.a) or not ident(j.b) or not ids.has(j.a) or not ids.has(j.b) or j.a == j.b or (ids[j.a].mode == "static" and ids[j.b].mode == "static"):
			return "pin_reference"
		if not vec(j.anchor_a, 4096) or not vec(j.anchor_b, 4096) or typeof(j.disable_collision) != TYPE_BOOL:
			return "pin_config"
		var pa: Vector2 = ids[j.a].rest * j.anchor_a
		var pb: Vector2 = ids[j.b].rest * j.anchor_b
		if pa.distance_to(pb) > TOL:
			return "pin_authored_anchor_mismatch"
		# A grossly separated loaded pin is not silently repaired by teleporting.
		pa = ids[j.a].pose * j.anchor_a
		pb = ids[j.b].pose * j.anchor_b
		if pa.distance_to(pb) > 8.0:
			return "pin_capture_error"
		joint_ids[j.id] = true
	var units: Dictionary = {}
	for item in d.material_units:
		if typeof(item) != TYPE_DICTIONARY or not keys_equal(item, ["id", "owner", "material", "quantity", "temperature"]):
			return "unit_schema"
		if not ident(item.id) or units.has(item.id) or typeof(item.owner) != TYPE_INT or item.owner < 0 or (item.owner != 0 and (not ids.has(item.owner) or ids[item.owner].mode != "rigid")):
			return "exclusive_material_owner"
		if not ident(item.material) or typeof(item.quantity) != TYPE_INT or item.quantity <= 0 or item.quantity > 255 or not scalar(item.temperature, -100000, 100000):
			return "material_value"
		units[item.id] = true
	return ""

static func inventory(d: Dictionary) -> Dictionary:
	# Pure representative value ledger, NOT native World material readback.
	var result: Dictionary = {}
	for unit in d.material_units:
		var id: int = unit.id
		result[id] = [unit.owner, unit.material, unit.quantity, unit.temperature]
	return result

func resource_counts() -> Dictionary:
	return {"registered_bodies": bodies.size(), "registered_shapes": shapes.size(), "registered_joints": joints.size(), "registered_space": int(world != null)}

func _body_motion(id: int) -> Dictionary:
	var rid: RID = bodies[id]
	if PhysicsServer2D.body_get_mode(rid) == PhysicsServer2D.BODY_MODE_STATIC:
		# Static bodies have no persistent dynamic motion/sleep disposition.
		# Keep the actual transform; canonicalize only inapplicable state.
		return {"pose": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
			"velocity": Vector2.ZERO, "omega": 0.0, "sleep": false}
	return {"pose": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
		"velocity": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"omega": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"sleep": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)}

func _set_pose(rid: RID, transform: Transform2D) -> void:
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, transform)

func _add_body(b: Dictionary) -> bool:
	var rid := PhysicsServer2D.body_create()
	if not rid.is_valid():
		return false
	bodies[b.id] = rid
	PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_STATIC if b.mode == "static" else PhysicsServer2D.BODY_MODE_RIGID)
	_set_pose(rid, b.rest)
	for s in b.shapes:
		var shape := PhysicsServer2D.rectangle_shape_create()
		if not shape.is_valid():
			return false
		shapes.append(shape)
		PhysicsServer2D.shape_set_data(shape, s.half)
		PhysicsServer2D.body_add_shape(rid, shape, s.local)
	PhysicsServer2D.body_set_collision_layer(rid, b.layer)
	PhysicsServer2D.body_set_collision_mask(rid, b.mask)
	PhysicsServer2D.body_set_space(rid, space)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_FRICTION, b.friction)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_BOUNCE, b.bounce)
	if b.mode == "rigid":
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, b.mass)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, b.inertia)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, b.com)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, b.gravity)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, b.linear_damp)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP, b.angular_damp)
		PhysicsServer2D.body_set_continuous_collision_detection_mode(rid, b.ccd)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_CAN_SLEEP, b.can_sleep)
	return true

func _verify(d: Dictionary) -> String:
	mismatch.clear()
	static_motion_readbacks.clear()
	for b in d.bodies:
		mismatch = {"id": b.id, "mode": b.mode}
		var rid: RID = bodies[b.id]
		if PhysicsServer2D.body_get_space(rid) != space or PhysicsServer2D.body_get_shape_count(rid) != b.shapes.size():
			return "membership_readback"
		if PhysicsServer2D.body_get_collision_layer(rid) != b.layer or PhysicsServer2D.body_get_collision_mask(rid) != b.mask:
			return "filter_readback"
		var mode: int = PhysicsServer2D.BODY_MODE_STATIC if b.mode == "static" else PhysicsServer2D.BODY_MODE_RIGID
		if PhysicsServer2D.body_get_mode(rid) != mode:
			return "mode_readback"
		for i in range(b.shapes.size()):
			var s: Dictionary = b.shapes[i]
			var actual: Variant = PhysicsServer2D.shape_get_data(PhysicsServer2D.body_get_shape(rid, i))
			if typeof(actual) != TYPE_VECTOR2 or not actual.is_equal_approx(s.half) or not PhysicsServer2D.body_get_shape_transform(rid, i).is_equal_approx(s.local):
				return "geometry_readback"
		for pair in [[PhysicsServer2D.BODY_PARAM_FRICTION, b.friction], [PhysicsServer2D.BODY_PARAM_BOUNCE, b.bounce]]:
			if not is_equal_approx(float(PhysicsServer2D.body_get_param(rid, pair[0])), float(pair[1])):
				return "surface_readback"
		if b.mode == "rigid":
			for pair in [[PhysicsServer2D.BODY_PARAM_MASS, b.mass], [PhysicsServer2D.BODY_PARAM_INERTIA, b.inertia], [PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, b.gravity], [PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, b.linear_damp], [PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP, b.angular_damp]]:
				if not is_equal_approx(float(PhysicsServer2D.body_get_param(rid, pair[0])), float(pair[1])):
					return "mass_or_damping_readback"
			var com: Variant = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
			if typeof(com) != TYPE_VECTOR2 or not com.is_equal_approx(b.com):
				return "com_readback"
			if PhysicsServer2D.body_get_continuous_collision_detection_mode(rid) != b.ccd or PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_CAN_SLEEP) != b.can_sleep:
				return "ccd_or_sleep_eligibility_readback"
		var actual_motion := _body_motion(b.id)
		if b.mode == "static":
			static_motion_readbacks[b.id] = {
				"sleep_reported": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING),
				"velocity_reported": str(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)),
				"omega_reported": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)}
		for field in ["pose", "velocity", "omega", "sleep"]:
			var equal: bool
			match field:
				"pose", "velocity": equal = actual_motion[field].is_equal_approx(b[field])
				"omega": equal = is_equal_approx(actual_motion[field], b[field])
				_: equal = actual_motion[field] == b[field]
			if not equal:
				mismatch["field"] = field
				mismatch["expected"] = var_to_str(b[field])
				mismatch["actual"] = var_to_str(actual_motion[field])
				return "motion_readback"
	if joints.size() != d.pins.size():
		return "pin_count"
	for rid in joints:
		if PhysicsServer2D.joint_get_type(rid) != PhysicsServer2D.JOINT_TYPE_PIN:
			return "pin_readback"
	mismatch.clear()
	return ""

func stage(input: Dictionary, fixture_fail_after_bodies: int = -1) -> Dictionary:
	if not owner_thread() or retired or world != null:
		return {"ok": false, "reason": "lifecycle"}
	var reason := validate(input)
	if reason != "":
		return {"ok": false, "reason": reason}
	if not ClassDB.class_exists(SERVER):
		return {"ok": false, "reason": "rapier_unavailable"}
	var d := input.duplicate(true)
	world = World2D.new()
	space = world.space
	if not space.is_valid():
		retire()
		return {"ok": false, "reason": "space_allocation"}
	PhysicsServer2D.space_set_active(space, false)
	for b in d.bodies:
		if not _add_body(b):
			retire()
			return {"ok": false, "reason": "body_allocation"}
		if bodies.size() == fixture_fail_after_bodies:
			retire()
			return {"ok": false, "reason": "injected_partial_allocation"}
	# Build pin local anchors from the authored transforms, not the loaded
	# displaced transforms. Restore dynamic poses only after topology exists.
	var by_id: Dictionary = {}
	for b in d.bodies:
		by_id[b.id] = b
	for p in d.pins:
		var rid := PhysicsServer2D.joint_create()
		if not rid.is_valid():
			retire()
			return {"ok": false, "reason": "joint_allocation"}
		joints.append(rid)
		var anchor: Vector2 = by_id[p.a].rest * p.anchor_a
		PhysicsServer2D.joint_make_pin(rid, anchor, bodies[p.a], bodies[p.b])
		PhysicsServer2D.joint_disable_collisions_between_bodies(rid, p.disable_collision)
	for b in d.bodies:
		var rid: RID = bodies[b.id]
		_set_pose(rid, b.pose)
		if b.mode == "rigid":
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, b.velocity)
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, b.omega)
	for b in d.bodies:
		if b.mode == "rigid":
			PhysicsServer2D.body_set_state(bodies[b.id], PhysicsServer2D.BODY_STATE_SLEEPING, b.sleep)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	reason = _verify(d)
	if reason != "":
		var details := mismatch.duplicate(true)
		var static_raw := static_motion_readbacks.duplicate(true)
		retire()
		return {"ok": false, "reason": reason, "mismatch": details, "static_raw": static_raw}
	description = d
	completed_steps = d.frontier.physics_step
	return {"ok": true, "reason": "staged_not_adopted", "counts": resource_counts(), "static_raw": static_motion_readbacks.duplicate(true)}

func admit_for_fixture(new_generation: int) -> bool:
	# NOT production admission. No worker, host or global authority is changed.
	if not owner_thread() or retired or adopted or world == null or not ident(new_generation) or new_generation <= description.frontier.generation:
		return false
	description.frontier.generation = new_generation
	adopted = true
	return true

func step_fixture() -> bool:
	if not owner_thread() or retired or not adopted:
		return false
	ClassDB.class_call_static(SERVER, &"space_step", space, DT)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	completed_steps += 1
	return true

func capture(frontier: Dictionary) -> Dictionary:
	if not owner_thread() or retired or not adopted:
		return {"ok": false, "reason": "lifecycle"}
	var reason := frontier_reason(frontier)
	if reason != "":
		return {"ok": false, "reason": reason}
	if frontier.generation != description.frontier.generation or frontier.physics_step != completed_steps:
		return {"ok": false, "reason": "stale_frontier"}
	var d := description.duplicate(true)
	d.frontier = frontier.duplicate(true)
	for b in d.bodies:
		var motion := _body_motion(b.id)
		for k in motion:
			b[k] = motion[k]
	reason = validate(d)
	if reason == "":
		# Reject configuration drift rather than trusting authored metadata alone.
		reason = _verify(d)
	return {"ok": reason == "", "reason": reason, "mismatch": mismatch.duplicate(true), "description": d if reason == "" else {}}

func observe() -> Dictionary:
	if retired or world == null or not owner_thread():
		return {}
	var rows: Array = []
	var poses: Dictionary = {}
	var bytes := PackedByteArray()
	var energy := 0.0
	for b in description.bodies:
		var m := _body_motion(b.id)
		poses[b.id] = m.pose
		var values: Array = [m.pose.origin.x, m.pose.origin.y, m.pose.get_rotation(), m.velocity.x, m.velocity.y, m.omega, 1.0 if m.sleep else 0.0]
		for v in values:
			if not is_finite(float(v)):
				return {}
			var offset := bytes.size()
			bytes.resize(offset + 8)
			bytes.encode_double(offset, float(v))
		rows.append({"id": b.id, "values": values})
		if b.mode == "rigid":
			energy += 0.5 * b.mass * m.velocity.length_squared() + 0.5 * b.inertia * m.omega * m.omega
	var anchor_error := 0.0
	for p in description.pins:
		var a: Vector2 = poses[p.a] * p.anchor_a
		var b: Vector2 = poses[p.b] * p.anchor_b
		anchor_error = maxf(anchor_error, a.distance_to(b))
	return {"rows": rows, "bits": bytes.hex_encode(), "pin_error": anchor_error, "kinetic_energy": energy, "material_units": inventory(description), "step": completed_steps}

func retire() -> Dictionary:
	if not owner_thread():
		return {"refused": true}
	if retired:
		return resource_counts()
	for rid in joints:
		PhysicsServer2D.free_rid(rid)
	joints.clear()
	for rid in bodies.values():
		PhysicsServer2D.free_rid(rid)
	bodies.clear()
	for rid in shapes:
		PhysicsServer2D.free_rid(rid)
	shapes.clear()
	space = RID()
	world = null
	description.clear()
	adopted = false
	retired = true
	return resource_counts()
