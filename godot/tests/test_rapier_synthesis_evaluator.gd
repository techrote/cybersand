extends SceneTree
## Real-scene regression; synthetic verdict files never attest owner acceptance.

const Workshop = preload("res://rapier_synthesis.tscn")
const STEPS: int = 180
const CASES: Dictionary = {"bodies":32, "terrain":2, "fragments":64,
	"mechanism":8, "vehicle":3, "breakup":8, "water":1}
const OBSERVATION_STRIDE: int = 10
# Same mechanical tolerances as tools/rapier_synthesis/workload_probe.gd.
const MAX_PIN_ERROR_PX: float = 2.0
const MIN_VEHICLE_DISPLACEMENT_PX: float = 2.0

var failures: Array[String] = []
var assertions: int = 0
var rows: Array[Dictionary] = []
var observation_files: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, detail: String) -> bool:
	assertions += 1
	if not condition:
		failures.append(detail)
		push_error("Rapier evaluator: " + detail)
	return condition


func _finite_observation(session: RefCounted, generation: int, count: int, label: String) -> Dictionary:
	var observation: Dictionary = session.observe()
	var values: PackedFloat64Array = observation.get("states", PackedFloat64Array())
	var ids: PackedInt64Array = observation.get("body_ids", PackedInt64Array())
	_check(not observation.get("retired", true) and observation.get("generation", 0) == generation,
		label + " retains its live generation")
	_check(int(observation.get("stride", 0)) == OBSERVATION_STRIDE
		and values.size() == count * OBSERVATION_STRIDE and ids.size() == count,
		label + " publishes the complete admitted cohort")
	var finite: bool = true
	for value: float in values:
		finite = finite and is_finite(value)
	_check(finite, label + " publishes finite body values")
	return observation


func _real_joint_count(scene: Node, label: String) -> int:
	var joints: Array = scene.get("_joints")
	var valid: bool = true
	for value: Variant in joints:
		if typeof(value) != TYPE_RID or not value.is_valid():
			valid = false
			continue
		var kind: int = PhysicsServer2D.joint_get_type(value)
		valid = valid and kind == PhysicsServer2D.JOINT_TYPE_PIN
	_check(valid, label + " joints exist in the real physics server")
	return joints.size()


func _status(scene: Node, key: String, generation: int, count: int) -> Dictionary:
	var status: Dictionary = scene.call("evaluation_status")
	var complete: bool = true
	for field: String in ["specimen", "generation", "physics_steps", "native_tick", "body_count",
			"joint_count", "support_present", "terrain_pending", "failures", "bodies",
			"sleeping_bodies", "contacts", "joint_error_px"]:
		complete = complete and status.has(field)
	if not _check(complete, key + " publishes the complete evaluator status"):
		return status
	_check(status.specimen == key and int(status.generation) == generation
		and int(status.body_count) == count, key + " status identifies the active cohort")
	var session: RefCounted = scene.get("_session")
	_check(int(status.physics_steps) == session.manual_step_count()
		and int(status.native_tick) == int(status.physics_steps),
		key + " status reflects completed coupled native/physics steps")
	_check(int(status.sleeping_bodies) >= 0 and int(status.sleeping_bodies) <= count
		and int(status.contacts) >= 0 and int(status.terrain_pending) >= 0,
		key + " status counters remain in range")
	_check(is_finite(float(status.joint_error_px)) and float(status.joint_error_px) >= 0.0,
		key + " constraint observation is finite")
	return status.duplicate(true)


func _server_states(scene: Node) -> Array:
	var result: Array = []
	for body: RigidBody2D in scene.get("_bodies"):
		var rid: RID = body.get_rid()
		result.append([PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)])
	return result


func _terrain_hits(scene: Node, point: Vector2) -> int:
	var viewport: SubViewport = scene.get("_viewport")
	var session: RefCounted = scene.get("_session")
	var terrain_bodies: Array = session.get("_hard_surface_chunk_bodies")
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(viewport.world_2d.space)
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	var count: int = 0
	for hit: Dictionary in state.intersect_point(query, 32):
		if terrain_bodies.has(hit.rid): count += 1
	return count


func _exercise_case(scene: Node, key: String, count: int) -> void:
	if not _check(bool(scene.call("select_specimen", key)), key + " selection admitted"):
		return
	scene.set_physics_process(false)
	var session: RefCounted = scene.get("_session")
	if not _check(session != null, key + " has an owned physics session"):
		return
	var generation: int = session.generation()
	_status(scene, key, generation, count)
	var before: Dictionary = _finite_observation(session, generation, count, key + " initial")
	var initial_step: int = int(before.get("step", -1))
	var previous_step: int = initial_step
	var joints_before: int = _real_joint_count(scene, key + " initial")
	if key in ["mechanism", "vehicle", "breakup"]:
		_check(joints_before == (2 if key == "vehicle" else 8),
			key + " starts with its complete real pin count")
	var terrain_before: Array = []
	var terrain_unstepped: Array = []
	var terrain_after_first_step: Array = []
	if key == "terrain":
		terrain_unstepped = [_terrain_hits(scene, Vector2(400, 312)), _terrain_hits(scene, Vector2(432, 312))]
	var initial_values: PackedFloat64Array = before.get("states", PackedFloat64Array())
	var action_admitted: bool = false
	for index: int in range(STEPS):
		if index == 60 and key == "terrain":
			# Query visibility is observed after owner steps refresh the backend query tree,
			# as in the existing workload probe; creating RIDs alone does not publish it.
			terrain_before = [_terrain_hits(scene, Vector2(400, 312)), _terrain_hits(scene, Vector2(432, 312))]
			_check(terrain_before == [1, 1], "both native terrain supports are query-visible before removal")
			action_admitted = bool(scene.call("request_support_removal"))
			_check(action_admitted, "terrain support removal admitted")
			_check(_terrain_hits(scene, Vector2(400, 312)) == 1,
				"support request alone does not mutate live terrain colliders")
		if index == 60 and key == "breakup":
			var body_state_before: Array = _server_states(scene)
			action_admitted = bool(scene.call("request_breakup"))
			_check(action_admitted, "breakup request admitted")
			_check(_server_states(scene) == body_state_before and _real_joint_count(scene, "queued breakup") == 8,
				"breakup admission preserves pose, velocity and joints until its owner turn")
		scene.call("_tick")
		if key == "water":
			var water: Dictionary = scene.call("water_interaction_status")
			_check(water.quantity_preserved and water.initial_water_integer>0,"closed Water basin keeps its exact quantity on every completed turn")
			_check(session.last_stale_results_rejected()==0,"Water response stays on its admitted sample frontier")
		if index == 0 and key == "terrain":
			terrain_after_first_step = [_terrain_hits(scene, Vector2(400, 312)), _terrain_hits(scene, Vector2(432, 312))]
			_check(terrain_after_first_step == [1, 1], "first real owner step publishes both native support queries")
		var observation: Dictionary = _finite_observation(session, generation, count,
			"%s call %d" % [key, index + 1])
		var step: int = int(observation.get("step", -1))
		_check(step == previous_step or step == previous_step + 1,
			"%s call %d advances at most one physics step" % [key, index + 1])
		previous_step = step
	_check(previous_step - initial_step == STEPS, key + " completes all 180 coupled physics steps")
	var host_failures: Array = scene.get("_failures")
	_check(host_failures.is_empty(), key + " has no stopped evaluator failure")
	var joints_after: int = _real_joint_count(scene, key + " completed")
	if key in ["mechanism", "vehicle"]:
		_check(joints_after == joints_before, key + " retains its articulated constraints")
	if key == "breakup":
		_check(action_admitted and joints_after == 0, "breakup retires all prior joints")
	var final_status: Dictionary = _status(scene, key, generation, count)
	_check(int(final_status.get("joint_count", -1)) == joints_after,
		key + " joint counter matches the real physics constraints")
	var final_values: PackedFloat64Array = session.observe().get("states", PackedFloat64Array())
	var mechanics: Dictionary = {"joint_error_max_px":float(final_status.get("joint_error_max_px", INF))}
	if key in ["mechanism", "vehicle"]:
		_check(mechanics.joint_error_max_px < MAX_PIN_ERROR_PX,
			key + " pin anchor error remains below the existing two-pixel gate")
	if key == "vehicle" and not initial_values.is_empty() and not final_values.is_empty():
		mechanics.vehicle_displacement_x = final_values[0] - initial_values[0]
		_check(mechanics.vehicle_displacement_x > MIN_VEHICLE_DISPLACEMENT_PX,
			"vehicle chassis moves beyond the existing two-pixel gate")
	if key == "terrain":
		_check(action_admitted and not bool(final_status.get("support_present", true))
			and int(final_status.get("terrain_pending", -1)) == 0,
			"terrain support removal completes its collider installation")
		var hits: Array = [_terrain_hits(scene, Vector2(400, 312)), _terrain_hits(scene, Vector2(432, 312))]
		mechanics.terrain_query_unstepped = terrain_unstepped
		mechanics.terrain_query_after_first_step = terrain_after_first_step
		mechanics.terrain_query_before = terrain_before
		mechanics.terrain_query_after = hits
		_check(hits == [0, 1], "removed support is absent while retained support remains query-visible")
		if final_values.size() >= 2 * OBSERVATION_STRIDE:
			mechanics.left_y = final_values[1]
			mechanics.right_y = final_values[OBSERVATION_STRIDE + 1]
			# Workload terrain fixture translated down 110 pixels: >220/<201 becomes >330/<311.
			_check(final_values[1] > 330.0 and final_values[OBSERVATION_STRIDE + 1] < 311.0,
				"left body falls through removed support while right body stays supported")
	if key == "water":
		mechanics.water = final_status.water_interaction
		_check(mechanics.water.native_contact_reports>0 and mechanics.water.absolute_native_impulse>0.0,
			"actual moving body receives nonzero native Water contact and reaction")
		_check(Vector2(final_values[0],final_values[1]).distance_to(Vector2(initial_values[0],initial_values[1]))>0.1
			and absf(final_values[2]-initial_values[2])>0.01,"Water specimen visibly translates and rotates")
		_check(scene.get("_texture").get_size()==Vector2(128,128),"Water specimen renders its exact smaller extent")
	rows.append({"specimen":key, "body_count":count, "generation":generation,
		"owner_calls":STEPS, "completed_steps":previous_step - initial_step,
		"joints_before":joints_before, "joints_after":joints_after,
		"status":final_status, "mechanics":mechanics})


func _replacement(scene: Node) -> void:
	var old_session: RefCounted = scene.get("_session")
	if not _check(old_session != null, "replacement starts with a live owner"):
		return
	var old_generation: int = old_session.generation()
	var old_bodies: Array[WeakRef] = []
	var old_ids: Array[int] = []
	for body: RigidBody2D in scene.get("_bodies"):
		old_bodies.append(weakref(body))
		old_ids.append(body.get_instance_id())
	if not _check(bool(scene.call("select_specimen", "bodies")), "replacement cohort admitted"):
		return
	scene.set_physics_process(false)
	var new_session: RefCounted = scene.get("_session")
	_check(new_session != old_session and new_session.generation() > old_generation,
		"replacement changes owner and generation")
	var old_publication: Dictionary = old_session.observe()
	_check(old_publication.get("retired", false) and old_publication.get("states", PackedFloat64Array()).is_empty(),
		"retained old owner exposes only retirement")
	for body: RigidBody2D in scene.get("_bodies"):
		_check(not old_ids.has(body.get_instance_id()), "replacement never reuses an old body object")
	var before: Dictionary = new_session.observe()
	var ids: PackedInt64Array = before.body_ids
	var refused: Dictionary = new_session.submit_commands({"generation":old_generation,
		"sequence":1, "target_step":new_session.next_step(),
		"commands":[{"kind":"impulse", "body_id":ids[0], "impulse":Vector2(0, -10), "torque":0.0}]})
	_check(not refused.get("accepted", true) and refused.get("reason", "") == "generation",
		"old generation cannot command the replacement even when logical IDs recur")
	_check(new_session.observe() == before, "stale command leaves replacement publication unchanged")
	await process_frame
	await process_frame
	for body: WeakRef in old_bodies:
		_check(body.get_ref() == null, "replacement releases the old body instance")


func _record_file(scene: Node, verdict: String, directory: String) -> void:
	var note: String = "Automated regression " + verdict + "; this is not owner physical acceptance."
	var saved: Dictionary = scene.call("record_observation", verdict, note, directory)
	if not _check(saved.get("ok", false) and saved.get("accepted", false), verdict + " observation file saved"):
		return
	var path: String = str(saved.get("path", ""))
	if not _check(not path.is_empty() and FileAccess.file_exists(path), verdict + " file exists"):
		return
	for previous: Dictionary in observation_files:
		_check(previous.path != path, "distinct verdicts retain distinct observation files")
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not _check(typeof(value) == TYPE_DICTIONARY, verdict + " file contains complete JSON"):
		return
	var record: Dictionary = value
	_check(record.get("verdict", "") == verdict, verdict + " verdict is preserved")
	_check(record.get("note", "") == note, verdict + " note is preserved")
	_check(record.get("owner_physical_acceptance", true) == false,
		verdict + " observation cannot automatically assert physical acceptance")
	observation_files.append({"path":path, "sha256":FileAccess.get_sha256(path),
		"verdict":verdict, "synthetic_test_record":true,
		"physics_steps":int(record.get("evaluation", {}).get("physics_steps", -1))})


func _record_observations(scene: Node) -> void:
	var directory: String = "user://rapier-synthesis-evaluator-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var premature: Dictionary = scene.call("record_observation", "PASS", "Premature synthetic PASS", directory)
	_check(not premature.get("ok", true) and not premature.get("accepted", true)
		and not premature.has("path"), "PASS refuses before 180 completed replacement steps")
	_record_file(scene, "FAIL", directory)
	var session: RefCounted = scene.get("_session")
	var generation: int = session.generation()
	var before: Dictionary = session.observe()
	var raw_before: Array = _server_states(scene)
	_check(bool(scene.call("request_sleep", true)), "sleep command admitted")
	_check(session.observe() == before and _server_states(scene) == raw_before,
		"sleep admission alone preserves publication and server state")
	scene.call("_tick")
	var sleeping: Dictionary = scene.call("evaluation_status")
	_check(int(sleeping.sleeping_bodies) == 32 and int(sleeping.command_sequence) == 1,
		"one owner turn applies the bounded sleep cohort command")
	before = session.observe()
	raw_before = _server_states(scene)
	_check(bool(scene.call("request_sleep", false)), "wake command admitted")
	_check(session.observe() == before and _server_states(scene) == raw_before,
		"wake admission alone preserves publication and server state")
	scene.call("_tick")
	var awake: Dictionary = scene.call("evaluation_status")
	_check(int(awake.sleeping_bodies) == 0 and int(awake.command_sequence) == 2,
		"next owner turn applies the bounded wake cohort command")
	for _index: int in range(STEPS - 2):
		scene.call("_tick")
	_finite_observation(session, generation, 32, "replacement qualification")
	var complete: Dictionary = _status(scene, "bodies", generation, 32)
	_check(int(complete.physics_steps) == STEPS, "replacement reaches the actual 180-step PASS boundary")
	_record_file(scene, "PASS", directory)
	for record: Dictionary in observation_files:
		_check(FileAccess.get_sha256(record.path) == record.sha256,
			"later observation preserves earlier verdict bytes")
	_check(observation_files.size() == 2, "both FAIL and PASS observations are retained")



func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var scene: Node = Workshop.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	for key: String in CASES:
		_exercise_case(scene, key, int(CASES[key]))
		if key=="water" and not OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE").is_empty() and DisplayServer.get_name()!="headless":
			# Manual qualification turns do not wait for the bounded UI cadence.
			# Capture completed status beside the actual completed Water frame.
			scene.call("_update_status", true)
			_check("Physics / native ticks 180 / 180" in str(scene.get("_status").text),
				"Water capture labels the actual completed coupled turn")
			await process_frame
			await RenderingServer.frame_post_draw
			var water_capture: String = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
			DirAccess.make_dir_recursive_absolute(water_capture)
			_check(root.get_texture().get_image().save_png(water_capture.path_join("physics-workshop-water.png"))==OK,"actual rendered Water specimen captured")
	await _replacement(scene)
	if scene.get("_session") != null:
		_record_observations(scene)
	_check(rows.size() == CASES.size(), "all declared specimens completed their bounded calls")
	var last_session: RefCounted = scene.get("_session")
	var last_bodies: Array[WeakRef] = []
	for body: RigidBody2D in scene.get("_bodies"):
		last_bodies.append(weakref(body))
	await process_frame
	for control: Node in scene.find_children("*", "Button", true, false):
		if control.is_visible_in_tree():
			var rect: Rect2 = control.get_global_rect()
			_check(rect.position.x >= 0 and rect.position.y >= 0 and rect.end.x <= 1920 and rect.end.y <= 1080,
				"workshop control fits the owner viewport: " + control.text)
	var capture: String = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
	if not capture.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(capture)
		_check(root.get_texture().get_image().save_png(capture.path_join("physics-workshop.png")) == OK,
			"actual rendered workshop captured")
	scene.queue_free()
	await process_frame
	await process_frame
	_check(last_session != null and last_session.observe().get("retired", false), "scene teardown retires the final owner")
	for body: WeakRef in last_bodies:
		_check(body.get_ref() == null, "scene teardown releases final bodies")
	var report: Dictionary = {"schema":"cybersand-rapier-synthesis-evaluator-regression/v1",
		"ok":failures.is_empty(), "assertions":assertions, "failures":failures,
		"cases":rows, "observation_files":observation_files, "owner_physical_acceptance":false,
		"engine":Engine.get_version_info().get("string", ""), "platform":OS.get_name(),
		"source_sha256":FileAccess.get_sha256("res://scripts/rapier_synthesis_workshop.gd"),
		"test_sha256":FileAccess.get_sha256("res://tests/test_rapier_synthesis_evaluator.gd")}
	print("RAPIER_SYNTHESIS_EVALUATOR_TEST ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

