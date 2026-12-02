extends "res://backend_probe_base.gd"

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(2)
		return
	config = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	make_space(980.0 if str(config.profile).begins_with("pulse") else 0.0)
	var objects: Array[RID] = []
	var initial: Array[Vector2] = []
	var count := int(config.count)
	var profile := str(config.profile)
	var pulse := profile.begins_with("pulse")
	var bullet := bool(config.get("bullet", false))
	var geometry := rectangle(Vector2(5.0, 5.0)) if profile == "pulse_box" else circle(5.0)
	for index in range(count):
		var position := Vector2(index * 30.0, 0.0) if pulse else Vector2(index % 16 * 1000.0, floori(index / 16.0) * 1000.0)
		var rid := body(geometry, position)
		objects.append(rid)
		initial.append(position)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_CAN_SLEEP, true)
		if bullet and (profile != "active_targets" or index % 2 == 0):
			PhysicsServer2D.body_set_continuous_collision_detection_mode(rid, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
		if not pulse:
			PhysicsServer2D.body_set_collision_layer(rid, 0)
			PhysicsServer2D.body_set_collision_mask(rid, 0)
		if profile == "sleeping" or (profile == "mixed" and index % 2 == 0):
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, true)
		else:
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_CAN_SLEEP, false)
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(0.0,3000.0) if pulse else Vector2(600.0,0.0))
	if profile == "terrain":
		var fixed_shape := rectangle(Vector2(5.0, 5.0))
		# One collider per fixed body avoids quadratic compound authoring;
		# all32768 fixed colliders remain in the broad-phase tree.
		for rectangle_index in range(32768):
			body(fixed_shape, Vector2(rectangle_index % 256 * 32.0, 20000.0 + floori(rectangle_index / 256.0) * 32.0), false)
	if pulse:
		body(rectangle(Vector2(10000.0,0.5)), Vector2(0.0,100.0), false)
	var times: Array = []
	var trace: Array = []
	var trace_rows: Array = []
	var semantic_steps := 0
	for index in range(int(config.warmup) + int(config.steps)):
		if pulse and index % 30 == 0:
			for j in range(objects.size()):
				PhysicsServer2D.body_set_state(objects[j], PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0,initial[j]))
				PhysicsServer2D.body_set_state(objects[j], PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(0.0,3000.0))
				PhysicsServer2D.body_set_state(objects[j], PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		var elapsed := step(1.0/60.0)
		semantic_steps += 1
		if index >= int(config.warmup):
			times.append(elapsed)
			if index % 20 == 0:
				trace.clear()
				for rid in objects:
					trace.append(state_of(rid))
				trace_rows.append({"measured_tick":index - int(config.warmup),"states":trace.duplicate(true)})
	var state_counts := {"active":0,"sleeping":0}
	var final_states: Array = []
	for rid in objects:
		final_states.append(state_of(rid))
		if PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING): state_counts.sleeping += 1
		else: state_counts.active += 1
	# Retain the exact digest input and parsed rows so independent readers can
	# recompute the hash without implementing Godot's Variant binary encoding.
	var trace_digest_json := JSON.stringify(trace_rows)
	var checksum := trace_digest_json.sha256_text()
	cleanup()
	var report := {"schema":"rapier-ccd-completion-phase-cost/v1","config":config,"step_us":times,
		"semantic_steps":semantic_steps,"measured_steps":times.size(),"trace_rows":trace_rows,
		"trace_digest_json":trace_digest_json,"final_states":final_states,
		"trace_sha256":checksum,"states":state_counts,"failures":failures,
		"fixture_sha256":FileAccess.get_sha256("res://ccd_completion_cost_probe.gd"),
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"thread_name_counts":thread_inventory(),"processor_count":OS.get_processor_count(),
		"retired_resources":resources.size(),"retired_space":not space.is_valid(),
		"scope":"Isolated backend space_step timings; no native World, rendering, graphical FPS or application throughput claim."}
	var output := FileAccess.open(args[1],FileAccess.WRITE)
	output.store_string(JSON.stringify(report)); output.close()
	quit(0 if failures.is_empty() else 1)
