extends SceneTree

# Standalone upstream-style reproduction. Requires only Godot + the pinned
# Rapier2D addon; run/main_scene, CyberSand adapters and native APIs are unused.
#   godot --headless --path PROJECT --script /absolute/flight_diagnostics_minimal.gd -- \
#     --case=initial|mutation|ccd --receipt=/absolute/result.json
# Optional visible interventions: --warmup, --pending-pulse, --ccd,
# --target=static|kinematic|dynamic, --target-ccd, --force.
# The defaults exercise the failure. Exit 1 means the physical oracle failed.
const SERVER := &"RapierPhysicsServer2D"
const DT := 1.0 / 60.0
var space: RID
var subject: RID
var target: RID
var shapes: Array[RID] = []
var events: Array = []
var receipt_path := ""
var arguments := {}


func _init() -> void:
	call_deferred("run")


func snapshot(body: RID) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var direct := PhysicsServer2D.body_get_direct_state(body)
	var center: Vector2 = PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	return {"position": [pose.origin.x, pose.origin.y], "velocity": [velocity.x, velocity.y],
		"angular_velocity": PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"mass": PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_MASS),
		"inertia": PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_INERTIA),
		"inverse_mass": direct.inverse_mass, "inverse_inertia": direct.inverse_inertia, "center_of_mass": [center.x, center.y],
		"ccd_mode": PhysicsServer2D.body_get_continuous_collision_detection_mode(body),
		"contacts": direct.get_contact_count()}


func record(operation: String) -> void:
	events.append({"operation": operation, "state": snapshot(subject)})


func step() -> void:
	ClassDB.class_call_static(SERVER, &"space_step", space, DT)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	record("space_step(1/60); space_flush_queries")


func create_body(position: Vector2, circle: bool, mode: int = PhysicsServer2D.BODY_MODE_RIGID) -> RID:
	var body := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_MASS, 2.0)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_INERTIA, 200.0)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, Vector2.ZERO)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP_MODE, PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP_MODE, PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, 0.0)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP, 0.0)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_FRICTION, 0.0)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_BOUNCE, 0.0)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_CAN_SLEEP, false)
	PhysicsServer2D.body_set_max_contacts_reported(body, 8)
	var shape := PhysicsServer2D.circle_shape_create() if circle else PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape, 0.125 if circle else Vector2(0.125, 32.0))
	shapes.append(shape)
	PhysicsServer2D.body_add_shape(body, shape)
	PhysicsServer2D.body_set_space(body, space)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, position))
	PhysicsServer2D.body_set_mode(body, mode)
	return body


func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		arguments[pair[0]] = pair[1] if pair.size() == 2 else true
	receipt_path = str(arguments.get("receipt", ""))
	if receipt_path.is_empty() or not ClassDB.class_exists(SERVER):
		push_error("Registered Rapier2D and --receipt=/absolute/path are required")
		quit(2)
		return
	var kind: String = arguments.get("case", "initial")
	if kind not in ["initial", "mutation", "ccd"] or str(arguments.get("target", "kinematic")) not in ["static", "kinematic", "dynamic"]:
		push_error("Unknown case or target mode")
		quit(2)
		return
	space = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, false)
	subject = create_body(Vector2(16.0, 32.0) if kind == "ccd" else Vector2.ZERO, kind == "ccd")
	record("create custom mass=2 inertia=200 COM=(0,0) before space attachment")
	var passed := false
	var measurement := {}
	if kind == "ccd":
		var target_mode: int = {"static": PhysicsServer2D.BODY_MODE_STATIC,
			"kinematic": PhysicsServer2D.BODY_MODE_KINEMATIC, "dynamic": PhysicsServer2D.BODY_MODE_RIGID}[str(arguments.get("target", "kinematic"))]
		target = create_body(Vector2(128.0, 32.0), false, target_mode)
		PhysicsServer2D.body_set_param(target, PhysicsServer2D.BODY_PARAM_MASS, 1000000.0)
		PhysicsServer2D.body_set_continuous_collision_detection_mode(target,
			PhysicsServer2D.CCD_MODE_CAST_SHAPE if arguments.has("target-ccd") else PhysicsServer2D.CCD_MODE_DISABLED)
		PhysicsServer2D.body_set_continuous_collision_detection_mode(subject,
			PhysicsServer2D.CCD_MODE_CAST_SHAPE if arguments.has("ccd") else PhysicsServer2D.CCD_MODE_DISABLED)
		PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(12000.0, 0.0))
		record("launch vx=12000 with explicit CCD flags")
		var crossed := false
		var contacts := 0
		var penetration := -INF
		for _tick: int in range(12):
			step()
			var state := snapshot(subject)
			var wall := snapshot(target)
			crossed = crossed or state.position[0] - 0.125 > wall.position[0] + 0.125
			penetration = maxf(penetration, state.position[0] + 0.125 - (wall.position[0] - 0.125))
			contacts = maxi(contacts, state.contacts)
			events[-1].target = wall
		measurement = {"full_traversal": crossed, "contacts": contacts, "max_penetration": penetration,
			"final_velocity_x": snapshot(subject).velocity[0], "subject_ccd_mode": snapshot(subject).ccd_mode,
			"target_ccd_mode": snapshot(target).ccd_mode}
		passed = not crossed and contacts > 0 and penetration <= 0.25 and absf(measurement.final_velocity_x) <= 1.0
	else:
		if arguments.has("warmup") or kind == "mutation":
			step() # Explicitly requested; its presence is in arguments and events.
		if kind == "mutation":
			PhysicsServer2D.body_set_param(subject, PhysicsServer2D.BODY_PARAM_MASS, 10.0)
			PhysicsServer2D.body_set_param(subject, PhysicsServer2D.BODY_PARAM_INERTIA, 1000.0)
			PhysicsServer2D.body_set_param(subject, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, Vector2(2.0, 0.0))
			record("set mass=10; inertia=1000; COM=(2,0)")
		if arguments.has("pending-pulse"):
			PhysicsServer2D.body_set_param(subject, PhysicsServer2D.BODY_PARAM_INERTIA, 0.0)
			PhysicsServer2D.body_set_param(subject, PhysicsServer2D.BODY_PARAM_INERTIA, 1000.0 if kind == "mutation" else 200.0)
			PhysicsServer2D.body_apply_central_impulse(subject, Vector2.ZERO)
			record("explicit diagnostic inertia=0; restore inertia; zero impulse")
		if arguments.has("force"):
			PhysicsServer2D.body_apply_force(subject, Vector2(0.0, 120.0), Vector2(3.0, 0.0))
			record("apply force=(0,120) offset=(3,0)")
		else:
			PhysicsServer2D.body_apply_impulse(subject, Vector2(0.0, 2.0), Vector2(3.0, 0.0))
			record("apply impulse=(0,2) offset=(3,0)")
		var immediate := snapshot(subject)
		step()
		var observed := snapshot(subject) if arguments.has("force") else immediate
		var expected_vy := 0.2 if kind == "mutation" else 1.0
		var expected_omega := 0.002 if kind == "mutation" else 0.03
		passed = absf(observed.velocity[1] - expected_vy) <= 0.0001 and absf(observed.angular_velocity - expected_omega) <= 0.0001
		measurement = {"expected_velocity_y": expected_vy, "expected_angular_velocity": expected_omega,
			"immediate": immediate, "observed": observed}
	var receipt := {"schema": "rapier.flight_diagnostics.minimal.v1", "arguments": arguments,
		"godot": Engine.get_version_info(), "source_sha256": FileAccess.get_sha256(get_script().resource_path),
		"passed": passed, "measurement": measurement, "events": events}
	var file := FileAccess.open(receipt_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t", true, true))
	file.close()
	if target.is_valid():
		PhysicsServer2D.free_rid(target)
	PhysicsServer2D.free_rid(subject)
	for shape: RID in shapes:
		PhysicsServer2D.free_rid(shape)
	PhysicsServer2D.free_rid(space)
	print("FLIGHT_MINIMAL ", kind, " ", "PASS" if passed else "FAIL", " ", JSON.stringify(measurement))
	quit(0 if passed else 1)
