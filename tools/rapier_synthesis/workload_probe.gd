extends SceneTree
# Real owner-session, native World and terrain; no donor branch integration.
const Session = preload("res://scripts/rapier_owned_session.gd")
const Legacy = preload("res://scripts/rapier_physics_bridge.gd")
const SERVER: StringName = &"RapierPhysicsServer2D"
const DT: float = 1.0 / 60.0
var config: Dictionary = {}
var failures: Array[String] = []
var checks: int = 0
var world: Object
var viewport: SubViewport
var bridge
var bodies: Array[RigidBody2D] = []
var sizes := PackedVector2Array()
var initial_positions: Array[Vector2] = []
var joints: Array[RID] = []
var joint_anchors: Array[Dictionary] = []
var anchor: RID
var observations: Array = []
var timings: Array = []
var joint_error_max: float = 0.0
var contact_count_max: int = 0
var mutation: Dictionary = {}
var command_sequence: int = 0
var accepted_commands: int = 0

func _init() -> void:
	_run.call_deferred()

func expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition and not failures.has(label): failures.append(label)

func body_state(body: RigidBody2D) -> Array:
	var rid: RID = body.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	expect(pose.is_finite() and velocity.is_finite() and is_finite(angular), "finite_body_state")
	return [pose.origin.x, pose.origin.y, pose.x.x, pose.x.y, velocity.x, velocity.y, angular,
		bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING))]

func sample() -> Array:
	var result: Array = []
	for body: RigidBody2D in bodies: result.append(body_state(body))
	return result

func make_body(index: int, scenario: String) -> void:
	var body := RigidBody2D.new()
	var dimensions := Vector2(6, 6)
	var position := Vector2(20 + (index % 32) * 28, 32 + (index / 32) * 24)
	if scenario == "fragments": position = Vector2(24 + (index % 16) * 10, 392 - (index / 16) * 10)
	if scenario in ["chain", "breakup"]: position = Vector2(100 + index * 8, 100)
	if scenario == "vehicle":
		dimensions = Vector2(30, 8) if index == 0 else Vector2(8, 8)
		position = Vector2(100, 380) if index == 0 else Vector2(90 + (index - 1) * 20, 387)
	if scenario == "terrain_removal": position = Vector2(20 + index * 32, 170)
	body.mass = 2.0 if scenario == "vehicle" and index == 0 else 1.0
	body.gravity_scale = 0.0 if scenario == "free" else 1.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.position = position
	body.max_contacts_reported = 8
	if scenario in ["chain", "breakup"]: body.collision_mask = 0
	var collision := CollisionShape2D.new()
	if scenario == "vehicle" and index > 0:
		var circle := CircleShape2D.new()
		circle.radius = 4.0
		collision.shape = circle
	else:
		var rectangle := RectangleShape2D.new()
		rectangle.size = dimensions
		collision.shape = rectangle
	body.add_child(collision)
	viewport.add_child(body)
	bodies.append(body)
	sizes.append(dimensions)
	initial_positions.append(position)

func pin(first: RID, second: RID, point: Vector2, first_local: Vector2, second_local: Vector2) -> void:
	var joint: RID = PhysicsServer2D.joint_create()
	PhysicsServer2D.joint_make_pin(joint, point, first, second)
	PhysicsServer2D.joint_disable_collisions_between_bodies(joint, true)
	expect(PhysicsServer2D.joint_get_type(joint) == PhysicsServer2D.JOINT_TYPE_PIN, "pin_installed")
	joints.append(joint)
	joint_anchors.append({"first":first, "second":second, "a":first_local, "b":second_local})

func build() -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	var extent := Vector2i(int(config.extent[0]), int(config.extent[1]))
	expect(world.diagnostic_reset({"workers":int(config.workers), "extent":extent}), "native_world_admitted")
	world.simulation_window_enabled = false
	var scenario: String = config.scenario
	if scenario == "terrain_removal":
		world.diagnostic_fill_rect(Vector2i(16, 200), Vector2i(8, 4), 1)
		world.diagnostic_fill_rect(Vector2i(48, 200), Vector2i(8, 4), 1)
	elif scenario not in ["empty", "free", "chain", "breakup"]:
		world.diagnostic_fill_rect(Vector2i(0, 400), Vector2i(extent.x, 4), 1)
	if scenario == "terrain":
		for x: int in range(16, extent.x - 16, 32):
			world.diagnostic_fill_rect(Vector2i(x, 396), Vector2i(4, 4), 1)
	if scenario == "sand": world.diagnostic_fill_rect(Vector2i(300, 180), Vector2i(160, 60), 2)
	viewport = SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = Vector2i(32, 32)
	root.add_child(viewport)
	PhysicsServer2D.space_set_active(viewport.world_2d.space, false)
	for index: int in range(int(config.bodies)): make_body(index, scenario)
	if bodies.is_empty(): return
	bridge = Legacy.new() if str(config.get("backend", "owned")) == "legacy" else Session.new()
	expect(bridge.initialize(viewport.world_2d.space, bodies, sizes) == OK, "owned_session_admitted")
	bridge.rebuild_hard_surface_colliders_from_rectangles_chunked(world.get_hard_surface_rectangles(), extent.x, extent.y)
	for index: int in range(bodies.size()): bridge.reset_body(index, initial_positions[index], 0.0)
	if scenario in ["chain", "breakup"]:
		anchor = PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(anchor, PhysicsServer2D.BODY_MODE_STATIC)
		PhysicsServer2D.body_set_space(anchor, viewport.world_2d.space)
		PhysicsServer2D.body_set_state(anchor, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0, Vector2(96, 100)))
		for index: int in range(bodies.size()):
			var previous: RID = anchor if index == 0 else bodies[index - 1].get_rid()
			pin(bodies[index].get_rid(), previous, Vector2(96 + index * 8, 100), Vector2(-4, 0), Vector2.ZERO if index == 0 else Vector2(4, 0))
	if scenario == "vehicle":
		for index: int in range(1, 3):
			pin(bodies[index].get_rid(), bodies[0].get_rid(), initial_positions[index], Vector2.ZERO, initial_positions[index] - initial_positions[0])

func observe_constraints() -> void:
	for entry: Dictionary in joint_anchors:
		var first: Transform2D = PhysicsServer2D.body_get_state(entry.first, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var second: Transform2D = PhysicsServer2D.body_get_state(entry.second, PhysicsServer2D.BODY_STATE_TRANSFORM)
		joint_error_max = maxf(joint_error_max, (first * Vector2(entry.a)).distance_to(second * Vector2(entry.b)))
	for body: RigidBody2D in bodies:
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		if direct != null: contact_count_max = maxi(contact_count_max, direct.get_contact_count())

func terrain_hits(point: Vector2) -> int:
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(viewport.world_2d.space)
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	var result: int = 0
	for hit: Dictionary in state.intersect_point(query, 32):
		if bridge._hard_surface_chunk_bodies.has(hit.rid): result += 1
	return result

func mutate(index: int) -> void:
	if index != int(config.warmup) + int(config.steps) / 2: return
	if config.scenario == "breakup":
		mutation = {"kind":"release_actual_pins", "step":index, "before":sample(), "removed_joints":joints.size()}
		for joint: RID in joints: PhysicsServer2D.free_rid(joint)
		joints.clear()
		joint_anchors.clear()
		mutation.after = sample()
		expect(mutation.before == mutation.after, "breakup_release_preserves_pose_velocity")
		for body: RigidBody2D in bodies:
			PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	if config.scenario == "terrain_removal":
		var before_step: int = bridge.manual_step_count()
		var before_hits: Array = [terrain_hits(Vector2(20, 202)), terrain_hits(Vector2(52, 202))]
		var start: int = Time.get_ticks_usec()
		world.diagnostic_fill_rect(Vector2i(16, 200), Vector2i(8, 4), 0)
		expect(bridge.queue_hard_surface_chunk_snapshot(world.get_hard_surface_chunk_rectangles()), "terrain_delta_admitted")
		for batch: int in range(128):
			if bridge.pending_hard_surface_chunks() == 0: break
			bridge.process_hard_surface_collider_budget(32, 0)
		expect(bridge.pending_hard_surface_chunks() == 0, "terrain_delta_bounded_completion")
		mutation = {"kind":"remove_first_native_terrain_rectangle", "step":index, "install_us":Time.get_ticks_usec() - start,
			"before_hits":before_hits, "manual_steps_during_install":bridge.manual_step_count() - before_step}
		expect(mutation.manual_steps_during_install == 0, "terrain_install_does_not_step")

func admit_drives(index: int) -> void:
	var commands: Array = []
	if config.scenario == "free" and index == 0:
		for slot: int in range(bodies.size()):
			commands.append({"kind":"velocity", "body_id":slot + 1, "linear":Vector2(12, 0), "angular":0.0})
	if config.scenario == "vehicle":
		var velocity: Vector2 = bridge.body_linear_velocity(0)
		var impulse_x: float = clampf((30.0 - velocity.x) * bodies[0].mass, -2.0, 2.0)
		commands.append({"kind":"impulse", "body_id":1, "impulse":Vector2(impulse_x, 0), "torque":0.0})
	if commands.is_empty(): return
	if not bridge.has_method("submit_commands"):
		for command: Dictionary in commands:
			var rid: RID = bodies[int(command.body_id) - 1].get_rid()
			if command.kind == "velocity":
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, command.linear)
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, command.angular)
			elif command.kind == "impulse":
				PhysicsServer2D.body_apply_central_impulse(rid, command.impulse)
				PhysicsServer2D.body_apply_torque_impulse(rid, command.torque)
		return
	command_sequence += 1
	var before: Array = sample() if index == 0 else []
	var result: Dictionary = bridge.submit_commands({"generation":bridge.generation(),
		"sequence":command_sequence, "target_step":bridge.next_step(), "commands":commands})
	expect(bool(result.get("accepted", false)), "command_batch_admitted")
	if bool(result.get("accepted", false)): accepted_commands += commands.size()
	if index == 0: expect(before == sample(), "command_admission_has_no_physical_effect")

func one_tick(index: int) -> void:
	var started: int = Time.get_ticks_usec()
	mutate(index)
	var mutation_end: int = Time.get_ticks_usec()
	var receipt: Dictionary = {}
	if bridge != null:
		admit_drives(index)
		if bridge.has_method("advance"):
			receipt = bridge.advance()
			expect(bool(receipt.get("accepted", false)), "owner_step_accepted")
		else:
			bridge.step()
	else:
		ClassDB.class_call_static(SERVER, &"space_step", viewport.world_2d.space, DT)
		ClassDB.class_call_static(SERVER, &"space_flush_queries", viewport.world_2d.space)
	var physics_end: int = Time.get_ticks_usec()
	var packed := PackedFloat32Array()
	if bridge != null: packed = bridge.pack_body_states()
	world.prepare_rigid_body_coupling(packed)
	var prepare_end: int = Time.get_ticks_usec()
	expect(world.simulation_tick(), "native_tick_completes")
	var native_end: int = Time.get_ticks_usec()
	if bridge != null: bridge.apply_cellular_results(index + 1, world.rigid_body_results())
	var apply_end: int = Time.get_ticks_usec()
	if index >= int(config.warmup):
		timings.append([mutation_end - started, physics_end - mutation_end, prepare_end - physics_end,
			native_end - prepare_end, apply_end - native_end, apply_end - started,
			bridge.last_active_body_count() if bridge != null else 0,
			float(bridge.last_step_time_ms()) * 1000.0 if bridge != null else 0.0,
			int(receipt.get("command_latency_usec", 0)), int(receipt.get("publication_usec", 0))])
	if index % 30 == 0:
		observations.append({"tick":index + 1, "bodies":sample()})
		observe_constraints()
		if bridge != null and bridge.has_method("observe"):
			var published: Dictionary = bridge.observe()
			expect(published.get("step") == index + 1, "publication_matches_completed_step")
			expect(published.get("generation") == bridge.generation(), "publication_matches_generation")
			expect(published.get("body_ids", PackedInt64Array()).size() == bodies.size(), "publication_body_count")

func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--config="): config = JSON.parse_string(FileAccess.get_file_as_string(argument.substr(9)))
	if config.is_empty() or not config.has("output"):
		push_error("workload probe requires --config with output")
		quit(2)
		return
	expect(ClassDB.class_exists(SERVER), "rapier_server_present")
	expect(ClassDB.class_exists(&"CyberNativeCellWorld"), "real_native_world_present")
	if not failures.is_empty():
		finish({})
		return
	var setup_start: int = Time.get_ticks_usec()
	build()
	var setup_us: int = Time.get_ticks_usec() - setup_start
	if not failures.is_empty():
		finish({"setup_us":setup_us})
		return
	var ticks: int = int(config.warmup) + int(config.steps)
	for index: int in range(ticks): one_tick(index)
	var final: Array = sample()
	expect(world.get_tick_index() == ticks, "exact_native_tick_count")
	if bridge != null: expect(bridge.manual_step_count() == ticks, "exact_manual_rapier_step_count")
	var max_free_error: float = 0.0
	if config.scenario == "free":
		for index: int in range(final.size()):
			var expected := initial_positions[index] + Vector2(12 * DT * ticks, 0)
			max_free_error = maxf(max_free_error, Vector2(final[index][0], final[index][1]).distance_to(expected))
		expect(max_free_error < 0.02, "known_free_motion_with_native_coupling")
	if config.scenario in ["chain", "vehicle"]:
		expect(joints.size() == (8 if config.scenario == "chain" else 2), "live_joint_count")
		expect(joint_error_max < 2.0, "actual_pin_anchor_separation_bounded")
	if config.scenario == "vehicle": expect(float(final[0][0]) > initial_positions[0].x + 2.0, "vehicle_proxy_moves")
	if config.scenario == "breakup": expect(not mutation.is_empty() and joints.is_empty(), "breakup_released_constraints")
	if config.scenario == "terrain_removal":
		mutation.after_hits = [terrain_hits(Vector2(20, 202)), terrain_hits(Vector2(52, 202))]
		expect(mutation.after_hits == [0, 1], "removed_anchor_not_query_visible")
		expect(float(final[0][1]) > 220.0 and float(final[1][1]) < 201.0, "removed_anchor_not_collision_support")

	var report: Dictionary = {"setup_us":setup_us, "completed_ticks":int(world.get_tick_index()),
		"manual_steps":bridge.manual_step_count() if bridge != null else ticks,
		"empty_space_note":"Zero-body bridge intentionally not admitted; empty real Rapier space stepped" if bridge == null else "",
		"body_count":bodies.size(), "dynamic_collider_count":bodies.size(), "joint_count":joints.size(),
		"terrain_shape_count":bridge.hard_surface_shape_count() if bridge != null else 0,
		"max_observed_contacts_per_body":contact_count_max, "maximum_anchor_error_pixels":joint_error_max,
		"free_motion_max_error_pixels":max_free_error, "final_bodies":final,
		"observations":observations, "trace_sha256":JSON.stringify(observations).sha256_text(),
		"timing_columns":["mutation_us", "bridge_physics_us", "pack_prepare_us", "native_tick_us", "apply_results_us",
			"transaction_us", "active_batch_count", "space_step_us", "command_latency_us", "publication_us"],
		"timings":timings, "mutation":mutation, "accepted_command_count":accepted_commands,
		"native_workers":int(world.get_worker_threads()), "native_scanned_last_tick":int(world.scanned_last_tick),
		"native_jobs_last_tick":int(world.scheduler_jobs_last_tick),
		"limitations":["Headless serialized prototype, not ordinary Workbench frame rate",
			"Broadphase/barrier/worker occupancy not separately instrumented",
			"Circular wheels use existing conservative rectangle native masks",
			"Breakup proxy releases joints; no ObjectShard material fracture"]}
	var teardown_start: int = Time.get_ticks_usec()
	for joint: RID in joints: PhysicsServer2D.free_rid(joint)
	joints.clear()
	if anchor.is_valid(): PhysicsServer2D.free_rid(anchor)
	if bridge != null: bridge.shutdown()
	viewport.free()
	world = null
	report.teardown_us = Time.get_ticks_usec() - teardown_start
	finish(report)

func finish(report: Dictionary) -> void:
	report.schema = "cybersand-rapier-synthesis-workload/v1"
	report.config = config
	report.engine = Engine.get_version_info().string
	report.platform = OS.get_name()
	report.checks = checks
	report.failures = failures
	report.ok = failures.is_empty()
	var file := FileAccess.open(config.output, FileAccess.WRITE)
	if file == null:
		push_error("workload result output unavailable")
		quit(2)
		return
	file.store_string(JSON.stringify(report, "  ") + "\n")
	file.close()
	print("RAPIER_SYNTHESIS_WORKLOAD ", JSON.stringify({"id":config.id, "ok":report.ok, "checks":checks, "failures":failures}))
	quit(0 if report.ok else 1)
