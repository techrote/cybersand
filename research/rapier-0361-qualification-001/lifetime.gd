extends SceneTree
# Candidate-specific zero-dt and RID retirement witness, not native cellular coupling.
const SERVER := &"RapierPhysicsServer2D"
const DT := 1.0 / 60.0
var failures: Array[String] = []
var rows: Array = []
func _init() -> void:
	call_deferred("_run")
func expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
func step(space: RID, dt: float) -> void:
	ClassDB.class_call_static(SERVER, &"space_step", space, dt)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
func position(rid: RID) -> Vector2:
	var state: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	return state.origin
func make_body(space: RID, shape: RID, at: Vector2, mode: int) -> RID:
	var rid := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(rid, mode)
	PhysicsServer2D.body_add_shape(rid, shape)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, at))
	PhysicsServer2D.body_set_space(rid, space)
	return rid
func hit(space: RID, at: Vector2) -> RID:
	var query := PhysicsRayQueryParameters2D.create(at - Vector2(0, 10), at + Vector2(0, 10))
	var result := PhysicsServer2D.space_get_direct_state(space).intersect_ray(query)
	return result.get("rid", RID())
func stats() -> Dictionary:
	return ClassDB.class_call_static(SERVER, &"get_stats")
func grid(i: int) -> Vector2:
	return Vector2(32.0 * (i % 32), 32.0 * floori(i / 32.0))
func cycle(index: int) -> void:
	var space := PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, false)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, 0.0)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_LINEAR_DAMP, 0.0)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_ANGULAR_DAMP, 0.0)
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape, Vector2(5, 5))
	var leaves: Array[RID] = []
	for i in 1024:
		leaves.append(make_body(space, shape, grid(i), PhysicsServer2D.BODY_MODE_STATIC))
	var moving := make_body(space, shape, Vector2(-1000, 0), PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(120, 0))
	step(space, DT)
	var initial := position(moving)
	expect(hit(space, grid(700)) == leaves[700], "Initial untouched query")
	var start := Time.get_ticks_usec()
	var checks := 0
	for round in 8:
		for i in 64:
			var at := grid(i) + Vector2(0, 1500 if round % 2 == 0 else 0)
			PhysicsServer2D.body_set_state(leaves[i], PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, at))
		var before := position(moving)
		step(space, 0.0)
		expect(position(moving).distance_to(before) < 0.01, "Zero step integrated moving body")
		for i in [0, 17, 63]:
			var old := grid(i) + Vector2(0, 0 if round % 2 == 0 else 1500)
			var new := grid(i) + Vector2(0, 1500 if round % 2 == 0 else 0)
			expect(not hit(space, old).is_valid(), "Stale moved-leaf query")
			expect(hit(space, new) == leaves[i], "Missing moved-leaf query")
			checks += 2
		for i in [200, 700, 1023]:
			expect(hit(space, grid(i)) == leaves[i], "Untouched leaf disappeared")
			checks += 1
		step(space, DT)
		expect(position(moving).x > before.x + 0.5, "Positive step did not advance")
	PhysicsServer2D.free_rid(leaves[700])
	step(space, DT)
	expect(not hit(space, grid(700)).is_valid(), "Retired leaf still visible")
	leaves[700] = make_body(space, shape, grid(700), PhysicsServer2D.BODY_MODE_STATIC)
	step(space, DT)
	expect(hit(space, grid(700)) == leaves[700], "Recreated leaf absent")
	var advanced := position(moving).x - initial.x
	expect(is_finite(advanced) and advanced > 5.0, "Motion witness failed")
	PhysicsServer2D.free_rid(moving)
	for rid in leaves:
		PhysicsServer2D.free_rid(rid)
	PhysicsServer2D.free_rid(shape)
	PhysicsServer2D.free_rid(space)
	rows.append({"cycle":index,"leaves":1024,"zero_steps":8,"positive_steps":11,
		"zero_query_checks":checks,"advanced_x":advanced,"elapsed_usec":Time.get_ticks_usec()-start})
func _run() -> void:
	if not ClassDB.class_exists(SERVER) or not ClassDB.class_has_method(SERVER, &"get_stats"):
		push_error("Candidate stats API unavailable")
		quit(2)
		return
	var version: String = ClassDB.class_call_static(SERVER, &"get_version")
	expect(version == "0.36.1", "Unexpected addon identity")
	var before := stats()
	for index in 12:
		cycle(index)
		var after_cycle := stats()
		for key in ["ids","active_spaces","spaces","collision_objects","joints","shapes","physics_engine_shapes","physics_worlds"]:
			expect(before.has(key) and after_cycle.has(key) and before.get(key) == after_cycle.get(key),
				"Retirement count mismatch: " + key)
	var report := {"ok":failures.is_empty(),"version":version,"rows":rows,"failures":failures,
		"before":before,"after":stats(),"requested":OS.get_environment("GODOT_RAPIER_NUM_THREADS")}
	print("MIGRATION_LIFETIME_RESULT ", JSON.stringify(report))
	quit(0 if report.ok else 1)
