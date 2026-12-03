extends "res://backend_probe_base.gd"

const DT := 1.0 / 60.0
const MEASURED_STEPS := 720
const WARMUP_STEPS := 24
const CYCLE_STEPS := 24

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 2:
		push_error("Pass fixture and output paths")
		quit(2)
		return
	config = JSON.parse_string(FileAccess.get_file_as_string(arguments[0]))
	config["friction"] = 0.0
	config["can_sleep"] = false
	make_space(0.0)
	var count := int(config["population"])
	var actors: Array[RID] = []
	var shape: RID = circle(1.0) if config["shape"] == "ball" else rectangle(Vector2.ONE)
	var barrier := rectangle(Vector2(0.5, 6.0))
	for index: int in range(count):
		var actor := body(shape, Vector2(16.0, 16.0 * index))
		PhysicsServer2D.body_set_continuous_collision_detection_mode(actor, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
		actors.append(actor)
		if config.get("treatment", "normal") != "missing_barrier":
			body(barrier, Vector2(128.0, 16.0 * index), false)
	var samples: Array = []
	var trajectory: Array = []
	var completed_steps := 0
	var max_penetration := -INF
	var positive_contact_impulses := 0
	var response_misses := 0
	var first_motion := false
	for tick: int in range(WARMUP_STEPS + MEASURED_STEPS):
		var start := Time.get_ticks_usec()
		if tick % CYCLE_STEPS == 0:
			for index: int in range(count):
				PhysicsServer2D.body_set_state(actors[index], PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(16.0, 16.0 * index)))
				PhysicsServer2D.body_set_state(actors[index], PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(12000.0, 0.0))
				PhysicsServer2D.body_set_state(actors[index], PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		var prepared := Time.get_ticks_usec()
		if config.get("treatment", "normal") != "omit_step":
			ClassDB.class_call_static(SERVER, &"space_step", space, DT)
			completed_steps += 1
		var stepped := Time.get_ticks_usec()
		ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
		var flushed := Time.get_ticks_usec()
		var states: Array = []
		for index: int in range(count):
			var row := state_of(actors[index])
			var direct := PhysicsServer2D.body_get_direct_state(actors[index])
			var contacts: Array = []
			for contact: int in range(direct.get_contact_count()):
				var impulse := direct.get_contact_impulse(contact)
				var normal := direct.get_contact_local_normal(contact)
				var point := direct.get_contact_local_position(contact)
				contacts.append([point.x, point.y, normal.x, normal.y, impulse.x, impulse.y])
				if impulse.length() > 0.0:
					positive_contact_impulses += 1
			states.append([row, contacts])
			max_penetration = maxf(max_penetration, float(row[0]) + 1.0 - 127.5)
			if tick % CYCLE_STEPS == 2 and absf(float(row[3])) > 1.0:
				response_misses += 1
			if tick == 0 and float(row[0]) > 16.0:
				first_motion = true
		var serialized := JSON.stringify(states)
		var trace_digest := serialized.sha256_text()
		var finished := Time.get_ticks_usec()
		if tick >= WARMUP_STEPS:
			trajectory.append(trace_digest)
			samples.append({"tick":tick - WARMUP_STEPS, "phase":tick % CYCLE_STEPS,
				"command_us":prepared - start, "physics_us":stepped - prepared,
				"flush_us":flushed - stepped, "observation_us":finished - flushed,
				"total_us":finished - start})
	var report := {"schema":"cybersand.ball-ccd.contact-cost-probe.v1", "parameters":config,
		"completed_steps":completed_steps, "measured_steps":samples.size(), "samples":samples,
		"trace":trajectory, "max_penetration":max_penetration, "first_motion":first_motion,
		"response_misses":response_misses, "positive_contact_impulses":positive_contact_impulses,
		"failures":failures.duplicate()}
	cleanup()
	var output := FileAccess.open(arguments[1], FileAccess.WRITE)
	output.store_string(JSON.stringify(report))
	output.close()
	print("BALL_CCD_CONTACT_COST_COMPLETE")
	quit(0 if failures.is_empty() else 1)
