extends SceneTree

# Isolated physics research.  The frozen public ObjectShard bridge is the
# control.  No native World, cellular owner, renderer or owner-hardware claim.
const Bridge = preload("res://scripts/object_shard_physics_bridge.gd")
const VariantBridge = preload("res://research/variant_bridge.gd")
const FLOOR_Y: float = 128.0
var _errors: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _require(value: bool, message: String) -> bool:
	if not value:
		_errors.append(message)
		push_error(message)
	return value

func _publication(rectangles: Array, revision: int, expected: Dictionary) -> Dictionary:
	var packed := PackedInt32Array()
	var occupied: Array[Vector2i] = []
	var sum_x: float = 0.0
	var sum_y: float = 0.0
	for raw: Array in rectangles:
		var rect := Rect2i(int(raw[0]), int(raw[1]), int(raw[2]), int(raw[3]))
		packed.append_array(PackedInt32Array([rect.position.x, rect.position.y, rect.size.x, rect.size.y]))
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				occupied.append(Vector2i(x, y))
				sum_x += float(x) + 0.5
				sum_y += float(y) + 0.5
	var mass: float = float(occupied.size())
	var com_x: float = sum_x / mass
	var com_y: float = sum_y / mass
	var inertia: float = 0.0
	occupied.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for cell: Vector2i in occupied:
		var dx: float = float(cell.x) + 0.5 - com_x
		var dy: float = float(cell.y) + 0.5 - com_y
		inertia += dx*dx + dy*dy + 1.0/6.0
	_require(mass == float(expected.mass), "independent mass oracle")
	_require(absf(com_x-float(expected.com[0])) < 1e-10 and absf(com_y-float(expected.com[1])) < 1e-10, "independent COM oracle")
	_require(absf(inertia-float(expected.inertia)) < 1e-6, "independent unit-cell inertia oracle")
	return {"session": 1, "id": 1, "generation": 1, "body_generation": 1,
		"transaction": 1, "geometry_revision": revision, "geometry_digest": "research-" + str(revision),
		"material_revision": revision, "rectangles": packed, "mass": mass,
		"com_x": com_x, "com_y": com_y, "inertia": inertia,
		"origin_x": 64.0, "origin_y": 64.0, "width": int(expected.bounds[0]), "height": int(expected.bounds[1]),
		"vx": 0.0, "vy": 0.0, "angular_velocity": 0.0}

func _sample(bridge: Variant, rectangles: Array, tick: int, phase: String) -> Dictionary:
	var rid: RID = bridge.bodies[1].rid
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var mass: float = float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS))
	var inertia: float = float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA))
	var com: Vector2 = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var world_com: Vector2 = pose * com
	var lowest: float = -INF
	for raw: Array in rectangles:
		for corner: Vector2 in [Vector2(raw[0],raw[1]), Vector2(raw[0]+raw[2],raw[1]),
			Vector2(raw[0],raw[1]+raw[3]), Vector2(raw[0]+raw[2],raw[1]+raw[3])]:
			lowest = maxf(lowest, (pose * corner).y)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	return {"tick": tick, "phase": phase, "x": pose.origin.x, "y": pose.origin.y,
		"rotation": pose.get_rotation(), "vx": velocity.x, "vy": velocity.y, "omega": omega,
		"sleeping": bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)),
		"floor_penetration": maxf(0.0, lowest-FLOOR_Y), "floor_gap": FLOOR_Y-lowest,
		"reported_contacts": direct.get_contact_count() if direct != null else -1,
		"mass": mass, "inertia": inertia, "com_x": com.x, "com_y": com.y,
		"world_com_x": world_com.x, "world_com_y": world_com.y,
		"kinetic_energy": 0.5*mass*float(velocity.length_squared()) + 0.5*inertia*omega*omega,
		"angular_momentum_world_origin": inertia*omega + mass*(world_com.x*velocity.y-world_com.y*velocity.x)}

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not _require(args.size() == 2, "need input and output paths"):
		quit(2)
		return
	var input: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not _require(input is Dictionary, "input JSON dictionary"):
		quit(2)
		return
	if not _require(ClassDB.class_exists(&"RapierPhysicsServer2D"), "accepted Rapier server class"):
		quit(2)
		return
	var variant: String = str(input.variant)
	var bridge: Variant = Bridge.new()
	var mode: String = {"exact_diff_wake": "exact_diff", "staged_full_replace_wake": "staged",
		"reverse_full_replace_wake": "reverse", "detached_full_replace_wake": "detached"}.get(variant, "")
	if not mode.is_empty():
		bridge = VariantBridge.new()
		bridge.research_mode = mode
	var result: Dictionary = bridge.initialize(1)
	_require(result.get("ok", false), "bridge initialize: " + str(result))
	result = bridge.install_terrain([{"id": 1, "session": 1, "revision": 1, "digest": "floor",
		"rectangles": PackedInt32Array([-256,int(FLOOR_Y),1024,8])}])
	_require(result.get("ok", false), "floor install: " + str(result))
	var publication: Dictionary = _publication(input.before, 1, input.original_oracle)
	var created: int = Time.get_ticks_usec()
	result = bridge.reserve_body(publication)
	var reservation_usec: int = Time.get_ticks_usec()-created
	_require(result.get("ok", false), "body reserve: " + str(result))
	result = bridge.activate(publication)
	_require(result.get("ok", false), "body activate: " + str(result))
	var rid: RID = bridge.bodies[1].rid
	if input.motion == "free_spin":
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(5.0,-2.0))
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.25)
	var samples: Array = []
	var timings: Array = []
	var mutation: Dictionary = {}
	var settle_steps: int = int(input.settle_steps)
	var after_steps: int = int(input.after_steps)
	var rectangles: Array = input.before
	for tick: int in range(settle_steps+after_steps):
		if tick == settle_steps:
			var before_sample: Dictionary = _sample(bridge, rectangles, tick, "before_mutation")
			var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var omega: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
			var prior_com: Vector2 = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
			var old_shapes: Array = bridge.bodies[1].shapes.duplicate()
			var next: Dictionary = publication if variant == "unchanged_control" else _publication(input.after, 2, input.changed_oracle)
			var begin: int = Time.get_ticks_usec()
			result = bridge.install_geometry(next)
			var install_usec: int = Time.get_ticks_usec()-begin
			_require(result.get("ok", false), "geometry install: " + str(result))
			if variant == "full_replace_restore_sleep":
				# Deliberate negative historical-policy control; source wakes instead.
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, before_sample.sleeping)
			if variant != "unchanged_control":
				rectangles = input.after
			var new_com: Vector2 = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
			var shift: Vector2 = pose.basis_xform(new_com-prior_com)
			var expected_velocity: Vector2 = velocity + Vector2(-shift.y,shift.x)*omega
			var actual_velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var retained: int = 0
			for old: RID in old_shapes:
				if old in bridge.bodies[1].shapes:
					retained += 1
			mutation = {"install_usec": install_usec, "retained_rids": retained, "before": before_sample,
				"after": _sample(bridge, rectangles, tick, "after_mutation"),
				"velocity_continuity_error": actual_velocity.distance_to(expected_velocity),
				"geometry_receipt_ok": result.get("ok", false),
				"source_wake_policy_overridden": variant == "full_replace_restore_sleep"}
			if not mode.is_empty():
				mutation["stage_usec"] = bridge.research_stages.duplicate()
		var before_step: int = int(bridge.timings.rapier_step_usec)
		var before_flush: int = int(bridge.timings.rapier_flush_usec)
		var begin: int = Time.get_ticks_usec()
		result = bridge.step()
		var outer_usec: int = Time.get_ticks_usec()-begin
		if not _require(result.get("ok", false), "bounded bridge step " + str(tick) + ": " + str(result)):
			break
		timings.append([tick,int(bridge.timings.rapier_step_usec)-before_step,
			int(bridge.timings.rapier_flush_usec)-before_flush,outer_usec])
		if tick >= maxi(0,settle_steps-120):
			samples.append(_sample(bridge,rectangles,tick,"settled_control" if tick < settle_steps else "post_mutation"))
	var output: Dictionary = {"schema": "cybersand.rr002.structural.physics.trace.v2",
		"engine_version": Engine.get_version_info(), "fixture": input, "reservation_usec": reservation_usec,
		"mutation": mutation, "samples": samples, "timings": timings,
		"timing_columns": ["tick","rapier_step_usec","query_flush_usec","bridge_step_outer_usec"],
		"errors": _errors, "finished_steps": bridge.steps, "diagnostics": bridge.diagnostics(),
		"ok": _errors.is_empty() and bridge.steps == settle_steps+after_steps}
	var shutdown_begin: int = Time.get_ticks_usec()
	bridge.shutdown()
	output["shutdown_usec"] = Time.get_ticks_usec()-shutdown_begin
	var file: FileAccess = FileAccess.open(args[1],FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(output,"\t"))
		file.close()
	else:
		_require(false,"cannot write output")
	print("RR002_STRUCTURAL_PHYSICS ",JSON.stringify({"ok":output.ok,"variant":variant,"shapes":input.before.size(),"errors":_errors}))
	quit(0 if _errors.is_empty() else 1)
