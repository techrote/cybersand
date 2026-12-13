extends SceneTree

const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Rig = preload("res://scripts/pixelflyers/aircraft_rig.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const DT: float = 1.0 / 60.0
var assertions: int = 0
var failures: Array[String] = []
var calls: Array[Vector2] = []
var cases: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error("PIXELFLYERS_SPATIAL_RIG: " + message)

func field_at(point: Vector2) -> Dictionary:
	# Independent bounded affine field: each queried position has a distinct
	# wind/density. This callback owns no clock, material or physical body.
	return {"valid": true, "wind": Vector2(point.x * 0.07 + point.y * 0.05, point.y * 0.04 - point.x * 0.03),
		"density": 0.8 + point.y * 0.0002}

func sample_at(point: Vector2) -> Dictionary:
	calls.append(point)
	return field_at(point)

func actual_state(body: RigidBody2D) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position": pose.origin, "angle": pose.get_rotation(), "center_of_mass": body.center_of_mass,
		"mass": body.mass, "inertia": body.inertia,
		"velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)}

func specimen(owner: Node2D, label: String) -> void:
	var model: String = "pxf_albatross" if label == "lumped_ballast" else ("pxf_wisp" if label == "thrust_only" else "pxf_zephyr")
	var state: Dictionary = Aircraft.initial_state(model)
	if label in ["shifted_ballast", "lumped_ballast"]:
		state.ballast = 3.0
		state.ballast_offset = [-16.0, 5.0]
	if label == "native_wing_cut":
		var native := Structure.new()
		check(native.restore(state.structure).accepted, "sampling fixture restores native wing structure")
		var removed: Dictionary = native.remove_rect(Rect2i(29, 8, 3, 1))
		check(removed.accepted and int(removed.changed_cells) == 3, "sampling fixture removes actual supported wing material")
		state.structure = native.export_state()
	var rig := Rig.new()
	owner.add_child(rig)
	check(rig.configure(Aircraft.definition(model, state), Vector2(300.0, 400.0), 0, 1, -1, {}, false, 0.47) == OK,
		label + " actual native aircraft rig configures")
	if not rig.configured:
		rig.free()
		return
	var body: RigidBody2D = rig.bodies()[0]
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(130.0, -12.0))
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.65)
	rig.reseed_motion_observation()
	var before: Dictionary = actual_state(body)
	var world_com: Vector2 = Vector2(before.position) + Vector2(before.center_of_mass).rotated(float(before.angle))
	if label != "thrust_only":
		check(world_com.distance_to(before.position) > 2.0, label + " exercises a materially displaced COM")
	var native_view: Dictionary = rig.structure.mechanical_state()
	var regions: Dictionary = {}
	for region: Dictionary in native_view.aerodynamic_surfaces:
		regions[str(region.id)] = region
	calls.clear()
	rig.bind_weather_sampler(sample_at)
	rig.advance({}, DT)
	var observed: Dictionary = rig.observation()
	check(str(observed.fault).is_empty(), label + " shared sampler admits the actual force step")
	var force: Dictionary = observed.pixelflyers.forces
	if not bool(force.get("valid", false)):
		rig.close()
		rig.free()
		return
	check(calls.size() == force.surfaces.size() + 1, label + " queries one COM sample plus each actual lifting region")
	check(calls[0].distance_to(world_com) < 0.0001, label + " central atmosphere is sampled at actual world COM")
	check(Vector2(force.wind).distance_to(field_at(world_com).wind) < 0.0001
		and absf(float(force.density) - float(field_at(world_com).density)) < 0.000001,
		label + " body drag and pressure authority consume COM wind and density")
	check(Vector2(force.relative_velocity).distance_to(Vector2(before.velocity) - Vector2(field_at(world_com).wind)) < 0.0001,
		label + " central airflow subtracts ambient wind exactly once from COM velocity")
	var points: Array = []
	for index: int in range(force.surfaces.size()):
		var surface: Dictionary = force.surfaces[index]
		var local: Vector2 = regions[str(surface.id)].center
		if state.flight.model == "lumped" and state.flight.lumped_at_center_of_mass:
			local = before.center_of_mass
		var expected_point: Vector2 = Vector2(before.position) + local.rotated(float(before.angle))
		var lever: Vector2 = expected_point - world_com
		var expected_velocity: Vector2 = Vector2(before.velocity) + Vector2(-lever.y, lever.x) * float(before.angular_velocity)
		check(calls[index + 1].distance_to(expected_point) < 0.0001,
			label + " surface query follows native centroid and declared lumped COM policy")
		check(Vector2(surface.wind).distance_to(field_at(expected_point).wind) < 0.0001
			and absf(float(surface.density) - float(field_at(expected_point).density)) < 0.000001,
			label + " applied surface force consumes that point's sampled atmosphere")
		check(Vector2(surface.point_velocity).distance_to(expected_velocity) < 0.0001
			and Vector2(surface.relative_velocity).distance_to(expected_velocity - Vector2(field_at(expected_point).wind)) < 0.0001,
			label + " local relative flow includes actual rotation about displaced COM")
		points.append({"id": surface.id, "point": expected_point, "wind": surface.wind, "point_velocity": surface.point_velocity})
	var expected_velocity: Vector2 = Vector2(before.velocity) + (Vector2(force.total_force) / float(before.mass)
		+ Vector2(0.0, float(state.flight.gravity))) * DT
	var expected_omega: float = float(before.angular_velocity) + float(force.total_torque) * DT / float(before.inertia)
	ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_step", owner.get_world_2d().space, DT)
	ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_flush_queries", owner.get_world_2d().space)
	rig.complete_step()
	var after: Dictionary = actual_state(body)
	var linear_error: float = Vector2(after.velocity).distance_to(expected_velocity)
	var angular_error: float = absf(float(after.angular_velocity) - expected_omega)
	check(linear_error < 0.002 and angular_error < 0.001,
		label + " actual rig applies sampled force and torque once with current Rapier mass properties")
	cases.append({"case": label, "before": before, "after": after, "sampled_com": calls[0], "surface_points": points,
		"central_wind": force.wind, "linear_step_error": linear_error, "angular_step_error": angular_error,
		"sample_count": calls.size(), "control_authority": force.control_authority, "native_revision": native_view.revision})
	rig.close()
	rig.free()

func json_value(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [float(value.x), float(value.y)]
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value: result[str(key)] = json_value(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(json_value(item))
		return result
	return value

func run() -> void:
	if not ClassDB.class_exists("CyberAircraftStructure") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		push_error("Native aircraft structure and selected Rapier runtime required")
		quit(2)
		return
	var owner := Node2D.new()
	root.add_child(owner)
	PhysicsServer2D.space_set_active(owner.get_world_2d().space, false)
	for label: String in ["intact", "shifted_ballast", "native_wing_cut", "lumped_ballast", "thrust_only"]:
		specimen(owner, label)
		await process_frame
	owner.free()
	var report: Dictionary = {"suite": "pixelflyers_spatial_rig_sampling", "passed": failures.is_empty(),
		"assertions": assertions, "failures": failures, "cases": cases, "engine": Engine.get_version_info().string,
		"scope": "ordinary AircraftRig, actual native structure and selected Rapier; bounded copied sampler fixture, no cellular World or independent atmosphere scheduler",
		"rig_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/aircraft_rig.gd"),
		"flight_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/flight_model.gd"),
		"catalogue_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/catalogue.gd"),
		"test_source_sha256": FileAccess.get_sha256(get_script().resource_path),
		"native_runtime_sha256": FileAccess.get_sha256("res://addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so")),
		"rapier_runtime_sha256": FileAccess.get_sha256("res://addons/godot-rapier2d/bin/" + ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if OS.get_name() == "Windows" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"))}
	print("PIXELFLYERS_SPATIAL_RIG_REPORT=" + JSON.stringify(json_value(report)))
	quit(0 if failures.is_empty() else 1)
