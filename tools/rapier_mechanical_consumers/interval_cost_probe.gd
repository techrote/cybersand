extends SceneTree

# Sole-owner actual-native interval census. The native World contains its own
# retained cellular workload; these free mechanical bodies deliberately have
# no native occupancy proxy. Coupling/contact admission belongs to the separate
# consumer fixtures. No synthetic receipt or inherited outside-owner step exists.
const Owner = preload("res://scripts/mechanical_interval_session.gd")
const DT: float = 1.0 / 60.0
const SIZE := Vector2(4, 4)
const MASS: float = 2.0
const INERTIA: float = 5.0
const COM := Vector2(0.25, -0.5)
const LOAD := Vector2(24, 12)
const OFFSET := Vector2(3, -2)
const MOMENT: float = 2.0
const COLUMNS: Array[String] = ["interval", "command_us", "begin_us", "prepare_us", "advance_us",
	"complete_us", "observe_us", "coordination_us", "inclusive_us", "solver_us", "publication_us",
	"bodies", "active_bodies"]

var config: Dictionary = {}
var failures: Array[String] = []
var checks: int = 0
var world: Object
var view: SubViewport
var owner: RefCounted
var bodies: Array[RigidBody2D] = []
var origins: Array[Vector2] = []
var rows: Array = []
var cold_rows: Array = []
var traces: Array = []
var segment_rows: Array = []
var command_count: int = 0
var completed_intervals: int = 0
var completed_segments: int = 0
var native_operations: int = 0
var initial_native_hash: String = ""
var max_motion_error: float = 0.0
var max_wrench_error: float = 0.0
var expected_linear: Array[Vector2] = []
var expected_angular: Array[float] = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value and not failures.has(label): failures.append(label)
	return value

func state(node: RigidBody2D) -> Array:
	var rid: RID = node.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return [pose.origin.x, pose.origin.y, pose.get_rotation(), velocity.x, velocity.y,
		float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
		bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING))]

func build() -> bool:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world != null, "actual native World available"): return false
	if not check(world.diagnostic_reset({"workers":int(config.workers), "extent":Vector2i(512, 512)}),
			"actual native World reset"): return false
	world.simulation_window_enabled = false
	if config.native_load == "water":
		world.diagnostic_fill_rect(Vector2i(0, 400), Vector2i(512, 4), 1)
		world.diagnostic_fill_rect(Vector2i(160, 240), Vector2i(64, 16), 3)
	initial_native_hash = str(world.get_physical_state_hash())
	view = SubViewport.new()
	view.world_2d = World2D.new()
	view.size = Vector2i(512, 512)
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	var sizes := PackedVector2Array()
	var ids := PackedInt64Array()
	for index: int in range(int(config.bodies)):
		var node := RigidBody2D.new()
		node.position = Vector2(8 + (index % 16) * 8, 8 + floori(index / 16.0) * 8)
		node.rotation = 0.37
		node.mass = MASS
		node.inertia = INERTIA
		node.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		node.center_of_mass = COM
		node.gravity_scale = 0.0
		node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.linear_damp = 0.0
		node.angular_damp = 0.0
		node.collision_layer = 0
		node.collision_mask = 0
		node.can_sleep = config.phase == "sleeping"
		var shape := RectangleShape2D.new()
		shape.size = SIZE
		var collision := CollisionShape2D.new()
		collision.shape = shape
		node.add_child(collision)
		view.add_child(node)
		PhysicsServer2D.body_set_state(node.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, config.phase == "sleeping")
		bodies.append(node)
		origins.append(node.position)
		sizes.append(SIZE)
		ids.append(index + 1)
		expected_linear.append(Vector2.ZERO)
		expected_angular.append(0.0)
	owner = Owner.new()
	if not check(owner.initialize_cohort(view.world_2d.space, bodies, sizes, ids) == OK,
			"actual cohort admits complete population including zero"): return false
	if not check(owner.bind_native_world(world).accepted, "sole owner binds actual native World"): return false
	return check(world.get_worker_threads() == int(config.workers), "native worker count is independently read back")

func queue_drive(index: int) -> void:
	if bodies.is_empty() or config.phase == "sleeping": return
	if config.drive == "velocity" and index != 0: return
	if config.get("control", "") == "drop_velocity": return
	var commands: Array = []
	for slot: int in range(bodies.size()):
		match str(config.drive):
			"velocity": commands.append({"kind":"velocity", "body_id":slot + 1, "linear":Vector2(12, 0), "angular":0.0})
			"force": commands.append({"kind":"force", "body_id":slot + 1, "force":LOAD, "torque":MOMENT})
			"force_at": commands.append({"kind":"force_at", "body_id":slot + 1, "force":LOAD, "offset":OFFSET})
			"torque": commands.append({"kind":"torque", "body_id":slot + 1, "torque":MOMENT})
	var frontier: Dictionary = owner.command_status()
	var admitted: Dictionary = owner.submit_commands({"generation":owner.generation(),
		"roster_revision":frontier.roster_revision, "sequence":frontier.accepted_sequence + 1,
		"target_step":owner.next_step(), "commands":commands})
	if check(admitted.accepted and admitted.command_count == bodies.size(), "exact consumer command population admitted"):
		command_count += commands.size()

func integrate_wrench(delta: float) -> void:
	# Numerical specimens use the independently read completed body orientation
	# and authored COM. They do not assume the scene transform cache is current.
	for slot: int in range(bodies.size()):
		var before: Array = state(bodies[slot])
		var impulse := Vector2.ZERO if config.drive == "torque" else LOAD * delta
		var torque: float = MOMENT * delta
		if config.drive == "force_at": torque = (OFFSET - COM.rotated(before[2])).cross(impulse)
		expected_linear[slot] += impulse / MASS
		expected_angular[slot] += torque / INERTIA

func observe(interval: int, observation: Dictionary) -> void:
	var values: PackedFloat64Array = observation.get("states", PackedFloat64Array())
	var ids: PackedInt64Array = observation.get("body_ids", PackedInt64Array())
	if not check(ids.size() == bodies.size() and values.size() == bodies.size() * 10,
			"detached completed population is exact"): return
	var snapshot: Array = []
	for slot: int in range(bodies.size()):
		var actual: Array = state(bodies[slot])
		var offset: int = slot * 10
		check(ids[slot] == slot + 1 and values[offset] == actual[0] and values[offset + 1] == actual[1]
			and values[offset + 3] == actual[3] and values[offset + 4] == actual[4]
			and values[offset + 5] == actual[5], "publication equals independent completed server state")
		check(values[offset + 6] == MASS and values[offset + 7] == SIZE.x and values[offset + 8] == SIZE.y,
			"completed authored mass and geometry stay exact")
		if config.phase == "sleeping" or config.drive == "velocity":
			var expected: Vector2 = origins[slot] + (Vector2.ZERO if config.phase == "sleeping" else Vector2(12 * DT * interval, 0))
			max_motion_error = maxf(max_motion_error, Vector2(actual[0], actual[1]).distance_to(expected))
			check(max_motion_error < 0.02, "independent free or sleeping motion keeps original 0.02 pixel tolerance")
			check(bool(actual[6]) == (config.phase == "sleeping"), "actual sleep state matches workload")
		else:
			max_wrench_error = maxf(max_wrench_error, Vector2(actual[3], actual[4]).distance_to(expected_linear[slot]))
			max_wrench_error = maxf(max_wrench_error, absf(float(actual[5]) - expected_angular[slot]))
			check(max_wrench_error < 0.00002, "actual segmented force torque and COM response matches independent impulse integral")
		snapshot.append(actual)
	traces.append({"interval":interval, "bodies":snapshot})

func interval(index: int) -> bool:
	var start: int = Time.get_ticks_usec()
	queue_drive(index)
	var command_end: int = Time.get_ticks_usec()
	var began: Dictionary = owner.begin_interval(int(config.segments), DT)
	var begin_end: int = Time.get_ticks_usec()
	if not check(began.accepted, "actual native interval begins"): return false
	var prepared_us: int = 0
	var advanced_us: int = 0
	var solver_us: float = 0.0
	var publication_us: int = 0
	var receipts: Array = []
	for segment: int in range(int(config.segments)):
		if config.get("control", "") == "skip_final_segment" and segment + 1 == int(config.segments): break
		var prepare_start: int = Time.get_ticks_usec()
		var prepared: Dictionary = owner.prepare_segment()
		var prepare_end: int = Time.get_ticks_usec()
		prepared_us += prepare_end - prepare_start
		if not check(prepared.accepted, "actual native segment preparation accepted"): return false
		if config.phase == "active" and config.drive != "velocity": integrate_wrench(float(prepared.segment_delta))
		var advance_start: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.advance_segment()
		var advance_end: int = Time.get_ticks_usec()
		advanced_us += advance_end - advance_start
		if not check(advanced.accepted, "actual native and mechanical segment both complete"): return false
		completed_segments += 1
		var outcome: Dictionary = owner.outcome()
		solver_us += float(owner.last_step_time_ms()) * 1000.0
		publication_us += int(outcome.get("publication_usec", 0))
		receipts.append(advanced)
		if index >= int(config.warmup):
			segment_rows.append([index + 1, segment, prepare_end - prepare_start, advance_end - advance_start,
				float(owner.last_step_time_ms()) * 1000.0, int(outcome.get("publication_usec", 0))])
	var complete_start: int = Time.get_ticks_usec()
	var completed: Dictionary = owner.complete_interval()
	if config.get("control", "") == "timed_native_delay": OS.delay_usec(2000)
	var complete_end: int = Time.get_ticks_usec()
	if not check(completed.accepted, "actual native semantic tick completes once"): return false
	completed_intervals += 1
	native_operations += int(completed.native_receipt.get("committed_native_operations", 0))
	var observation: Dictionary = owner.observe()
	var observed_end: int = Time.get_ticks_usec()
	var measured_total: int = observed_end - start
	var coordination_us: int = measured_total - (command_end - start) - (begin_end - command_end) \
		- prepared_us - advanced_us - (complete_end - complete_start) - (observed_end - complete_end)
	if config.get("control", "") == "exclude_complete_cost": measured_total -= complete_end - complete_start
	var row: Array = [index + 1, command_end - start, begin_end - command_end, prepared_us, advanced_us,
		complete_end - complete_start, observed_end - complete_end, coordination_us, measured_total,
		solver_us, publication_us, bodies.size(), owner.last_active_body_count()]
	if index >= int(config.warmup): rows.append(row)
	else: cold_rows.append(row)
	check(owner.manual_step_count() == (index + 1) * int(config.segments), "mechanical advancement count is exact")
	check(world.get_tick_index() == index + 1, "native semantic advancement count is exact")
	check(absf(float(completed.consumed_delta) - DT) <= 1e-12
		and absf(float(completed.native_consumed_delta) - DT) <= 1e-12, "native and mechanical duration both equal admitted elapsed time")
	check(observation.step == owner.manual_step_count() and observation.native_tick_completed,
		"observation identifies completed native and mechanical frontiers")
	for segment: int in range(receipts.size()):
		var receipt: Dictionary = receipts[segment]
		check(receipt.observation.step == index * int(config.segments) + segment + 1
			and receipt.observation.segment_index == segment, "detached segment observations keep identity and order")
	if index % 30 == 0 or index + 1 == int(config.warmup) + int(config.steps) or config.drive != "velocity":
		observe(index + 1, observation)
	return true

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--config="): config = JSON.parse_string(FileAccess.get_file_as_string(argument.substr(9)))
	if config.is_empty() or not config.has("output"):
		push_error("interval probe requires explicit JSON configuration and output")
		quit(2)
		return
	# The Windows console executable is a launcher. Publish the actual engine
	# identity before setup/timing; the external sampler verifies its parent,
	# executable and lifetime before observing process memory.
	if OS.get_name() == "Windows":
		var target_file := FileAccess.open(str(config.output) + ".process-target.json", FileAccess.WRITE)
		if target_file != null:
			target_file.store_string(JSON.stringify({"pid":OS.get_process_id(), "executable":OS.get_executable_path()}))
			target_file.close()
	check(int(config.bodies) in [0, 1, 4, 16, 32, 64, 128, 256], "registered population")
	check(int(config.segments) in [1, 2, 4, 8, 16] and int(config.workers) in [1, 2, 4, 6], "registered segment and native worker count")
	check(config.phase in ["active", "sleeping"] and config.native_load in ["empty", "water"]
		and config.drive in ["velocity", "force", "force_at", "torque"], "registered physical workload")
	var setup_start: int = Time.get_ticks_usec()
	var admitted: bool = failures.is_empty() and build()
	check(admitted, "fixture admission completed without interrupted construction")
	var setup_us: int = Time.get_ticks_usec() - setup_start
	if admitted:
		for index: int in range(int(config.warmup) + int(config.steps)):
			if not interval(index): break
	var final_native_hash: String = str(world.get_physical_state_hash()) if world != null else ""
	var native_tick: int = int(world.get_tick_index()) if world != null else -1
	var native_status: Dictionary = world.mechanical_interval_status() if world != null and world.has_method("mechanical_interval_status") else {}
	var solver_steps: int = owner.manual_step_count() if owner != null else 0
	var native_weak: WeakRef = weakref(world) if world != null else null
	check(completed_intervals == int(config.warmup) + int(config.steps) and native_tick == completed_intervals,
		"requested complete native interval census is present")
	check(completed_segments == completed_intervals * int(config.segments) and solver_steps == completed_segments,
		"requested complete mechanical segment census is present")
	var teardown_start: int = Time.get_ticks_usec()
	if owner != null:
		owner.shutdown()
		check(not owner.interval_status().native_reference_held, "retained retired owner releases its native World reference")
	if view != null: view.free()
	world = null
	if native_weak != null:
		check(native_weak.get_ref() == null, "actual native World retires while the mechanical session remains observable")
	var teardown_us: int = Time.get_ticks_usec() - teardown_start
	check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "mechanical space lease retires naturally")
	var report: Dictionary = {"schema":"cybersand.mechanical-005.interval-cost.v1", "config":config,
		"ok":failures.is_empty(), "checks":checks, "failures":failures, "setup_us":setup_us, "teardown_us":teardown_us,
		"completed_intervals":completed_intervals, "completed_segments":completed_segments, "manual_steps":solver_steps,
		"native_ticks":native_tick, "native_status":native_status, "actual_native_operations":native_operations,
		"accepted_commands":command_count, "timing_columns":COLUMNS, "timings":rows, "cold_timings":cold_rows,
		"segment_columns":["interval", "segment", "prepare_us", "advance_us", "solver_us", "publication_us"],
		"segment_timings":segment_rows, "observations":traces, "trace_sha256":JSON.stringify(traces).sha256_text(),
		"initial_native_hash":initial_native_hash, "final_native_hash":final_native_hash,
		"max_motion_error_pixels":max_motion_error, "max_wrench_error":max_wrench_error,
		"godot_static_memory_bytes":OS.get_static_memory_usage(), "godot_static_memory_peak_bytes":OS.get_static_memory_peak_usage(),
		"scope":"Actual native World and sole mechanical owner; empty native body occupancy plus optional cellular Water. "
			+ "Force modes are numerical specimens. Velocity modes measure headless intervals/segments, not graphical FPS. "
			+ "Godot static memory is not process RSS or total Rust allocation."}
	var file := FileAccess.open(config.output, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  ") + "\n")
	file.close()
	print("MECHANICAL_INTERVAL_COST ", JSON.stringify({"ok":report.ok, "checks":checks, "failures":failures,
		"completed_intervals":completed_intervals, "completed_segments":completed_segments, "native_ticks":native_tick}))
	quit(0 if report.ok else 1)
