extends RefCounted
## Semantic state only. Fresh-owner restore; no serialized RIDs or solver caches.
const Act = preload("res://scripts/joint_machinery/actuation.gd")
const Body = preload("res://scripts/machinery_lab/crane_tools.gd")
const VERSION: int = 1
const ANCHOR_TOLERANCE: float = 0.75
const MAX_TICK: int = 1000000000

static func _pair(v: Vector2) -> Array:
	return [v.x, v.y]

static func _vector(raw: Variant, bound: float) -> bool:
	return raw is Array and raw.size() == 2 and Act._number(raw[0], -bound, bound) and Act._number(raw[1], -bound, bound)

static func _v(raw: Array) -> Vector2:
	return Vector2(float(raw[0]), float(raw[1]))

static func _integer(raw: Variant, lo: int, hi: int) -> bool:
	return Act._number(raw, lo, hi) and float(raw) == floorf(float(raw))

static func capture(f: RefCounted) -> Dictionary:
	if f == null or f._closed or f.bridge == null or not f.fault.is_empty():
		return {}
	var parts: Array[Dictionary] = []
	for i: int in range(f.bodies.size()):
		var body: RigidBody2D = f.bodies[i]
		var pose: Transform2D = Body.pose(body)
		parts.append({"id": "part_%02d" % i, "position": _pair(pose.origin), "angle": pose.get_rotation(),
			"velocity": _pair(Body.velocity(body)), "omega": Body.omega(body), "mass": body.mass,
			"inertia": body.inertia, "com": _pair(body.center_of_mass), "size": _pair(f.sizes[i]),
			"gravity_scale": body.gravity_scale, "frozen": body.freeze,
			"sleeping": bool(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING))})
	return {"schema": VERSION, "kind": f.kind, "ticks": f.ticks, "load": f.load_scale_value,
		"gravity": f.gravity_scale_value, "released": f.released, "parts": parts,
		"native_joints": f.joints.size()}

static func _validate(f: RefCounted, state: Dictionary) -> String:
	if f == null or f._closed or f.bridge == null or not f.fault.is_empty() or f.ticks != 0 or f.bridge.manual_step_count() != 0 or f.released or f.has_meta("joint_machinery_restored"):
		return "fresh_owner_required"
	if not _integer(state.get("schema"), VERSION, VERSION) or state.get("kind") != f.kind or not _integer(state.get("ticks"), 0, MAX_TICK):
		return "schema_kind_or_clock"
	if not Act._number(state.get("load"), 0.25, 4.0) or not is_equal_approx(float(state.load), f.load_scale_value) or not Act._number(state.get("gravity"), 0, 2) or not is_equal_approx(float(state.gravity), f.gravity_scale_value):
		return "configuration_mismatch"
	if not state.get("released") is bool or not state.get("parts") is Array or state.parts.size() != f.bodies.size():
		return "inventory_mismatch"
	if not _integer(state.get("native_joints"), 0, f.joints.size()) or int(state.native_joints) != (0 if state.released else f.joints.size()):
		return "topology_mismatch"
	var frames: Array[Transform2D] = []
	for i: int in range(f.bodies.size()):
		var raw: Variant = state.parts[i]
		if not raw is Dictionary: return "invalid_part"
		var p: Dictionary = raw
		var body: RigidBody2D = f.bodies[i]
		if p.get("id") != "part_%02d" % i or not _vector(p.get("position"), 20000.0) or not _vector(p.get("velocity"), 4000.0):
			return "invalid_identity_or_pose"
		if not Act._number(p.get("angle"), -PI - 0.0001, PI + 0.0001) or not Act._number(p.get("omega"), -1000.0, 1000.0):
			return "invalid_motion"
		if not p.get("frozen") is bool or p.frozen != body.freeze or not p.get("sleeping") is bool:
			return "invalid_body_flags"
		if not _vector(p.get("size"), 512.0) or not _v(p.size).is_equal_approx(f.sizes[i]) or not _vector(p.get("com"), 512.0) or not _v(p.com).is_equal_approx(body.center_of_mass):
			return "geometry_mismatch"
		for key: String in ["mass", "inertia", "gravity_scale"]:
			if not Act._number(p.get(key), 0.0, 1000000.0) or not is_equal_approx(float(p[key]), float(body.get(key))):
				return "property_mismatch"
		var frame := Transform2D(float(p.angle), _v(p.position))
		if body.freeze:
			if not frame.is_equal_approx(Body.pose(body)) or _v(p.velocity).length() > 0.01 or absf(float(p.omega)) > 0.01:
				return "fixed_frame_mismatch"
		frames.append(frame)
	if not state.released:
		for pin: Dictionary in f.pins:
			var ia: int = f.bodies.find(pin.a)
			var ib: int = f.bodies.find(pin.b)
			if ia < 0 or ib < 0 or (frames[ia] * Vector2(pin.la)).distance_to(frames[ib] * Vector2(pin.lb)) > ANCHOR_TOLERANCE:
				return "disconnected_pin"
		for rail: Dictionary in f.guides:
			var ia: int = f.bodies.find(rail.a)
			var ib: int = f.bodies.find(rail.b)
			if ia < 0 or ib < 0: return "unknown_guide"
			var origin: Vector2 = frames[ia] * Vector2(rail.start)
			var axis: Vector2 = Vector2(rail.axis).rotated(frames[ia].get_rotation())
			var offset: Vector2 = frames[ib] * Vector2(rail.lb) - origin
			var along: float = offset.dot(axis)
			if absf(offset.cross(axis)) > ANCHOR_TOLERANCE or along < -ANCHOR_TOLERANCE or along > float(rail.length) + ANCHOR_TOLERANCE:
				return "disconnected_guide"
		if f.kind == "loaded_hinge":
			var angle: float = wrapf(frames[1].get_rotation() - frames[0].get_rotation(), -PI, PI)
			if absf(angle) > 1.35: return "angular_limit"
	return ""

static func restore(f: RefCounted, state: Dictionary) -> Dictionary:
	var reason: String = _validate(f, state)
	if not reason.is_empty(): return {"ok": false, "reason": reason}
	# Apply only to a fully private candidate after validating every record.
	if state.released: f.release()
	for i: int in range(f.bodies.size()):
		var p: Dictionary = state.parts[i]
		var body: RigidBody2D = f.bodies[i]
		var frame := Transform2D(float(p.angle), _v(p.position))
		body.global_transform = frame
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, frame)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, _v(p.velocity))
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, float(p.omega))
	for i: int in range(f.bodies.size()):
		PhysicsServer2D.body_set_state(f.bodies[i].get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, bool(state.parts[i].sleeping))
	f.bridge.refresh_all_states()
	f.ticks = int(state.ticks)
	f.restored_tick_offset = f.ticks
	f.set_meta("joint_machinery_restored", true)
	f._refresh_line()
	return {"ok": true, "reason": "", "semantic_ticks": f.ticks, "fresh_actual_steps": f.bridge.manual_step_count(),
		"scope": "public body state and authored topology; no opaque solver-cache continuity"}
