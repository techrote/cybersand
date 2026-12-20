extends SceneTree
# Research-only RID-level witness. No CyberSand cellular adapter, scenes or saves.
const SERVER: StringName = &"RapierPhysicsServer2D"
const DT: float = 1.0 / 60.0
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func has_method_named(name: StringName) -> bool:
	for item: Dictionary in ClassDB.class_get_method_list(SERVER):
		if StringName(item.name) == name:
			return true
	return false

func step_space(space: RID) -> void:
	ClassDB.class_call_static(SERVER, &"space_step", space, DT)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)

func make_case() -> Dictionary:
	var space: RID = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, false)
	var floor_shape: RID = PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(floor_shape, Vector2(64, 0.5))
	var body_shape: RID = PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(body_shape, Vector2(4, 7))
	var floor_body: RID = PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(floor_body, PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_add_shape(floor_body, floor_shape, Transform2D(0, Vector2(64, 80)))
	PhysicsServer2D.body_set_space(floor_body, space)
	var body: RID = PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_add_shape(body, body_shape)
	PhysicsServer2D.body_set_space(body, space)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_MASS, 1.0)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0, Vector2(64, 30)))
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(0, 300))
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(body, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	PhysicsServer2D.body_apply_central_impulse(body, Vector2(2, 0))
	return {"space": space, "floor": floor_body, "body": body, "floor_shape": floor_shape, "body_shape": body_shape}

func free_case(c: Dictionary) -> void:
	for key: String in ["body", "floor", "body_shape", "floor_shape", "space"]:
		PhysicsServer2D.free_rid(c[key])

func ray_hits_floor(c: Dictionary, x: float) -> bool:
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(c.space)
	if state == null:
		return false
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, 10), Vector2(x, 100))
	var hit: Dictionary = state.intersect_ray(q)
	return hit.get("rid", RID()) == c.floor

func shape_hits_floor(c: Dictionary) -> bool:
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(c.space)
	if state == null:
		return false
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape_rid = c.body_shape
	q.transform = Transform2D(0, Vector2(10, 80))
	for hit: Dictionary in state.intersect_shape(q, 16):
		if hit.get("rid", RID()) == c.floor:
			return true
	return false

func sample(c: Dictionary) -> Array:
	var pose: Transform2D = PhysicsServer2D.body_get_state(c.body, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var vel: Vector2 = PhysicsServer2D.body_get_state(c.body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = PhysicsServer2D.body_get_state(c.body, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var asleep: bool = PhysicsServer2D.body_get_state(c.body, PhysicsServer2D.BODY_STATE_SLEEPING)
	return [pose.origin.x, pose.origin.y, pose.x.x, pose.x.y, pose.y.x, pose.y.y, vel.x, vel.y, omega, asleep]

func trajectory(ticks: int, interval: int, label: String) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var c := make_case()
	var samples: Array = [sample(c)]
	var max_y: float = 30.0
	var min_y: float = 30.0
	var active_seen: bool = false
	var batch_ok: bool = true
	var finite: bool = true
	var impulse: Vector2 = PhysicsServer2D.body_get_state(c.body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	for i: int in range(ticks):
		step_space(c.space)
		var active: Variant = ClassDB.class_call_static(SERVER, &"space_get_active_bodies", c.space)
		if active is Array:
			active_seen = active_seen or active.has(c.body)
			if i % interval == 0:
				var transforms: Variant = ClassDB.class_call_static(SERVER, &"space_get_bodies_transform", c.space, active)
				batch_ok = batch_ok and transforms is Array and transforms.size() == active.size()
		else:
			batch_ok = false
		var s := sample(c)
		for j: int in range(9):
			finite = finite and is_finite(float(s[j]))
		max_y = maxf(max_y, s[1])
		min_y = minf(min_y, s[1])
		if (i + 1) % interval == 0 or i + 1 == ticks:
			samples.append(s)
		# Browser adaptation may yield between blocks; headless fixture is synchronous.
	var ray := ray_hits_floor(c, 10.0)
	var shape := shape_hits_floor(c)
	var last: Array = samples.back()
	free_case(c)
	expect(impulse.x > 0.0, label + ": impulse not applied")
	expect(active_seen and batch_ok, label + ": active transform contract")
	expect(finite, label + ": non-finite state")
	expect(max_y > 35.0 and max_y <= 74.0, label + ": thin floor / progression")
	expect(ray and shape, label + ": post-step query contract")
	return {"label": label, "ticks": ticks, "sample_interval": interval,
		"elapsed_usec": Time.get_ticks_usec() - started, "samples": samples,
		"trace_sha256": JSON.stringify(samples).sha256_text(), "final": last,
		"max_y": max_y, "min_y": min_y, "ray": ray, "shape": shape,
		"active_seen": active_seen, "batch_ok": batch_ok, "finite": finite}

func query_visibility() -> Dictionary:
	var c := make_case()
	step_space(c.space)
	var initial := ray_hits_floor(c, 10.0)
	PhysicsServer2D.body_set_state(c.floor, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0, Vector2(200, 0)))
	var immediately := [ray_hits_floor(c, 10.0), ray_hits_floor(c, 210.0)]
	var supports_update := has_method_named(&"space_update_queries")
	var updated: Array = []
	if supports_update:
		ClassDB.class_call_static(SERVER, &"space_update_queries", c.space)
		updated = [ray_hits_floor(c, 10.0), ray_hits_floor(c, 210.0)]
	step_space(c.space)
	var after := [ray_hits_floor(c, 10.0), ray_hits_floor(c, 210.0)]
	free_case(c)
	expect(initial, "query visibility: initial static floor missing")
	expect(after == [false, true], "query visibility: post-step static move not observed")
	# Immediate/explicit-update results are observations, not an assumption of equivalence.
	return {"initial": initial, "immediately": immediately, "update_method": supports_update,
		"after_explicit_update": updated, "after_step": after}

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	var report: Dictionary = {"schema": "cybersand-rapier-r03-rid-probe/v1",
		"engine": Engine.get_version_info(), "platform": OS.get_name(),
		"threads_feature": OS.has_feature("threads"),
		"configured_engine": ProjectSettings.get_setting("physics/2d/physics_engine", ""),
		"solver_threads_setting_exists": ProjectSettings.has_setting("physics/rapier/solver/num_threads")}
	expect(ClassDB.class_exists(SERVER), "Rapier server class missing")
	expect(report.configured_engine == "Rapier2D", "Rapier engine not configured")
	if failures.is_empty():
		for name: StringName in [&"space_step", &"space_get_active_bodies", &"space_get_bodies_transform", &"space_flush_queries"]:
			expect(has_method_named(name), "Missing static method " + String(name))
	if failures.is_empty():
		var reset_start: int = Time.get_ticks_usec()
		var resets: int = 0
		for i: int in range(100):
			var c := make_case()
			step_space(c.space)
			var s := sample(c)
			expect(is_finite(float(s[0])) and is_finite(float(s[1])), "Reset invalid state " + str(i))
			free_case(c)
			resets += 1
		report.reset_cycles = resets
		report.reset_elapsed_usec = Time.get_ticks_usec() - reset_start
		var first := trajectory(3600, 60, "repeat-a")
		var second := trajectory(3600, 60, "repeat-b")
		report.repeats = [first, second]
		report.same_process_exact_sample_repeat = first.trace_sha256 == second.trace_sha256
		# Cross-run bit identity is an observation, not an acceptance claim.
		report.endurance = trajectory(36000, 600, "endurance")
		report.query_visibility = query_visibility()
	report.failures = failures
	report.ok = failures.is_empty()
	report.elapsed_usec = Time.get_ticks_usec() - started
	var json := JSON.stringify(report)
	print("R03_RID_PROBE " + json)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__rapierR03Result = " + json, true)
	quit(0 if report.ok else 1)
