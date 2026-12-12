extends SceneTree
# Standalone, long-lived RID/space churn. No CyberSand production runtime.
const SERVER: StringName = &"RapierPhysicsServer2D"
var failures: Array[String] = []
var config: Dictionary
var space: RID
var checks: int = 0

func _init() -> void:
	call_deferred("run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value and not failures.has(label):
		failures.append(label)

func publish(cycle: int, phase: String) -> void:
	var file := FileAccess.open(str(config.phase_path), FileAccess.WRITE)
	if file == null:
		failures.append("phase_file_unavailable")
		return
	file.store_string(JSON.stringify({"cycle":cycle,"phase":phase}))
	file.close()
	# Intentional observation window. No timing comparison with the uninstrumented campaign.
	OS.delay_msec(220)

func step() -> void:
	ClassDB.class_call_static(SERVER, &"space_step", space, 1.0 / 60.0)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)

func hits(point: Vector2, query: PhysicsPointQueryParameters2D) -> Array:
	query.position = point
	return PhysicsServer2D.space_get_direct_state(space).intersect_point(query, 16)

func exactly(point: Vector2, query: PhysicsPointQueryParameters2D, rid: RID) -> bool:
	var found := hits(point, query)
	return found.size() == 1 and found[0].rid == rid and int(found[0].shape) == 0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not raw is Dictionary:
		quit(2)
		return
	config = raw
	var count := int(config.count)
	var cycles := int(config.cycles)
	var available := ClassDB.class_has_method(SERVER, &"space_update_queries")
	expect(available == bool(config.expect_refresh), "wrong_runtime_refresh_capability")
	var query := PhysicsPointQueryParameters2D.new()
	query.collision_mask = 1
	var rows: Array = []
	publish(-1, "baseline")
	for cycle in range(cycles):
		space = PhysicsServer2D.space_create()
		PhysicsServer2D.space_set_active(space, false)
		PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, 0.0)
		var shape := PhysicsServer2D.rectangle_shape_create()
		PhysicsServer2D.shape_set_data(shape, Vector2(4.0, 4.0))
		var bodies: Array[RID] = []
		var start := Time.get_ticks_usec()
		for index in range(count):
			var rid := PhysicsServer2D.body_create()
			var mode := PhysicsServer2D.BODY_MODE_STATIC if index % 4 != 3 else PhysicsServer2D.BODY_MODE_RIGID
			PhysicsServer2D.body_set_mode(rid, mode)
			PhysicsServer2D.body_set_collision_layer(rid, 1)
			PhysicsServer2D.body_set_collision_mask(rid, 0)
			PhysicsServer2D.body_add_shape(rid, shape)
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM,
				Transform2D(0.0, Vector2(float(index % 32) * 32.0, float(floori(index / 32.0)) * 64.0)))
			PhysicsServer2D.body_set_space(rid, space)
			bodies.append(rid)
		var create_us := Time.get_ticks_usec() - start
		step()
		expect(exactly(Vector2.ZERO, query, bodies[0]), "initial_footprint")
		publish(cycle, "live")
		var target := Vector2(-100.0, -100.0)
		PhysicsServer2D.body_set_state(bodies[0], PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, target))
		start = Time.get_ticks_usec()
		var refreshed := false
		if available:
			refreshed = bool(ClassDB.class_call_static(SERVER, &"space_update_queries", space))
		var refresh_us := Time.get_ticks_usec() - start
		var immediate := exactly(target, query, bodies[0]) and hits(Vector2.ZERO, query).is_empty()
		if available:
			expect(refreshed and immediate, "immediate_refreshed_footprint")
		publish(cycle, "refresh")
		var step_times: Array = []
		for _index in range(8):
			start = Time.get_ticks_usec()
			step()
			step_times.append(Time.get_ticks_usec() - start)
		expect(exactly(target, query, bodies[0]) and hits(Vector2.ZERO, query).is_empty(), "integrated_footprint")
		start = Time.get_ticks_usec()
		for rid in bodies:
			PhysicsServer2D.free_rid(rid)
		bodies.clear()
		step()
		expect(hits(target, query).is_empty() and hits(Vector2.ZERO, query).is_empty(), "retired_footprint")
		PhysicsServer2D.free_rid(shape)
		PhysicsServer2D.free_rid(space)
		space = RID()
		var retire_us := Time.get_ticks_usec() - start
		publish(cycle, "retired")
		rows.append({"cycle":cycle,"admitted":count,"retired":count,
			"immediate":immediate,"refreshed":refreshed,"create_us":create_us,
			"refresh_us":refresh_us,"retire_us":retire_us,"step_us":step_times})
	var result := {"ok":failures.is_empty(),"failures":failures,"checks":checks,
		"cycles":cycles,"count":count,"rows":rows,"available":available}
	var output := FileAccess.open(str(config.output), FileAccess.WRITE)
	if output == null:
		quit(2)
		return
	output.store_string(JSON.stringify(result))
	output.close()
	print("RAPIER_RESOURCE_CHURN ", JSON.stringify({"ok":result.ok,"cycles":cycles,"count":count}))
	quit(0 if failures.is_empty() else 1)
