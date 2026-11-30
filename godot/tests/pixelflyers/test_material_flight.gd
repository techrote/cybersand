extends SceneTree
# Native cells -> occupied aerodynamic region/centroid -> actual Rapier motion.
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const DT: float = 1.0 / 60.0
var failures: Array[String] = []
var assertions: int = 0
var cases: Array = []
var root_owner: Node2D

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error("PIXELFLYERS_MATERIAL_FLIGHT: " + message)

func structure_fixture() -> RefCounted:
	var owner = Structure.new()
	var cells := PackedByteArray()
	cells.resize(48 * 20)
	for y: int in range(8, 12):
		for x: int in range(3, 45):
			cells[y * 48 + x] = 114
	for y: int in range(5, 8):
		for x: int in range(15, 36):
			cells[y * 48 + x] = 87
	for y: int in range(4, 8):
		for x: int in range(4, 10):
			cells[y * 48 + x] = 87
	var configured: Dictionary = owner.configure(Vector2i(48,20), cells, [
		{"id": "main_wing", "kind": "aerodynamic", "rect": Rect2i(15,5,21,3)},
		{"id": "tail", "kind": "aerodynamic", "rect": Rect2i(4,4,6,4)},
		{"id": "propulsion", "kind": "propulsion", "rect": Rect2i(41,8,4,4)}], 0.00001)
	check(configured.accepted, "actual material structure configures")
	return owner

func body_fixture(snapshot: Dictionary) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.mass = snapshot.mass
	body.inertia = snapshot.inertia
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = snapshot.center_of_mass
	body.position = Vector2(100,100)
	body.rotation = -0.10
	body.gravity_scale = 156.0 / 980.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.can_sleep = false
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	for rectangle: Dictionary in snapshot.collision_rects:
		var shape := RectangleShape2D.new()
		shape.size = rectangle.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = rectangle.center
		body.add_child(collider)
	root_owner.add_child(body)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(160,0))
	return body

func observe(body: RigidBody2D) -> Dictionary:
	var transform: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position": transform.origin, "angle": transform.get_rotation(),
		"velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"mass": body.mass, "inertia": body.inertia, "center_of_mass": body.center_of_mass}

func run_case(damaged: bool) -> Dictionary:
	var structure: RefCounted = structure_fixture()
	var intact: Dictionary = structure.snapshot()
	if damaged:
		var changed: Dictionary = structure.remove_rect(Rect2i(25,5,11,3))
		check(changed.accepted and changed.changed_cells == 33, "remove33 actual plywood cells from wing")
	var snapshot: Dictionary = structure.snapshot()
	var body: RigidBody2D = body_fixture(snapshot)
	var model = Flight.new()
	var profile: Dictionary = Flight.default_profile("surfaces")
	profile.max_thrust = 0.0
	# Both cases use the intact mass scale: no retuning after material damage.
	var scale: float = float(intact.mass) / 2.0
	for surface: Dictionary in profile.surfaces:
		surface.area = float(surface.area) * scale
	profile.body_drag_area = float(profile.body_drag_area) * scale
	check(model.configure(profile), "same authored aerodynamics for both cases")
	var field: Dictionary = {"valid": true, "density": 1.0, "wind": Vector2.ZERO}
	var initial: Dictionary = model.advance(observe(body), {"glide": true}, field, DT, structure.mechanical_state())
	var trace: Array = []
	var current: Dictionary = observe(body)
	var max_omega: float = 0.0
	var started: int = Time.get_ticks_usec()
	for tick: int in range(600):
		var forces: Dictionary = model.advance(current, {"glide": true}, field, DT, structure.mechanical_state())
		check(forces.valid, "material-derived force receipt valid")
		PhysicsServer2D.body_set_constant_force(body.get_rid(), forces.total_force)
		PhysicsServer2D.body_set_constant_torque(body.get_rid(), forces.total_torque)
		ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_step", root_owner.get_world_2d().space, DT)
		ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_flush_queries", root_owner.get_world_2d().space)
		PhysicsServer2D.body_set_constant_force(body.get_rid(), Vector2.ZERO)
		PhysicsServer2D.body_set_constant_torque(body.get_rid(), 0.0)
		current = observe(body)
		check(Vector2(current.position).is_finite() and Vector2(current.velocity).is_finite() and is_finite(float(current.angular_velocity)), "finite actual material aircraft flight")
		max_omega = maxf(max_omega, absf(float(current.angular_velocity)))
		if tick % 60 == 59:
			trace.append({"tick": tick + 1, "state": current.duplicate(true), "lift": forces.lift,
				"drag": forces.drag, "aero_torque": forces.aerodynamic_torque})
	var result: Dictionary = {"case": "wing_removed" if damaged else "intact", "steps": 600, "semantic_seconds": 10.0,
		"wall_seconds": float(Time.get_ticks_usec() - started) / 1000000.0, "initial_force": initial,
		"snapshot": {"mass": snapshot.mass, "inertia": snapshot.inertia, "center_of_mass": snapshot.center_of_mass,
			"occupied_cells": snapshot.occupied_cells, "aerodynamic_surfaces": snapshot.aerodynamic_surfaces,
			"collision_rectangles": snapshot.collision_rects.size(), "revision": snapshot.revision,
			"pending_material_cells": snapshot.pending_material_cells, "mass_balance_error": snapshot.mass_balance_error},
		"end": current, "max_angular_speed": max_omega, "trace": trace,
		"geometry_rebuilds": structure.mechanical_state().geometry_rebuilds}
	body.free()
	return result

func json_value(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i:
		return [float(value.x), float(value.y)]
	if value is Dictionary:
		var output: Dictionary = {}
		for key: Variant in value:
			output[str(key)] = json_value(value[key])
		return output
	if value is Array:
		var output: Array = []
		for item: Variant in value:
			output.append(json_value(item))
		return output
	return value

func run() -> void:
	if not ClassDB.class_exists("CyberAircraftStructure") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		push_error("Native CyberAircraftStructure and Rapier2D required")
		quit(2)
		return
	root_owner = Node2D.new()
	root.add_child(root_owner)
	PhysicsServer2D.space_set_active(root_owner.get_world_2d().space, false)
	var intact: Dictionary = run_case(false)
	await process_frame
	var damaged: Dictionary = run_case(true)
	check(damaged.snapshot.occupied_cells == intact.snapshot.occupied_cells - 33, "actual material geometry differs by expected cells")
	check(damaged.snapshot.mass < intact.snapshot.mass and damaged.snapshot.inertia != intact.snapshot.inertia, "actual physical mass/inertia update from density-weighted cells")
	check(Vector2(damaged.snapshot.center_of_mass).distance_to(intact.snapshot.center_of_mass) > 0.01, "actual COM shifts with material removal")
	check(damaged.snapshot.pending_material_cells == 33 and absf(float(damaged.snapshot.mass_balance_error)) < 0.000001, "removed material remains in explicit conservation ledger")
	check(Vector2(damaged.initial_force.lift).length() < Vector2(intact.initial_force.lift).length() * 0.70, "actual native wing area reduces initial lift")
	check(absf(float(damaged.initial_force.aerodynamic_torque) - float(intact.initial_force.aerodynamic_torque)) > 1.0, "actual centroid change modifies initial aerodynamic torque")
	check(Vector2(damaged.end.position).distance_to(intact.end.position) > 20.0, "native material change produces observable real flight trajectory difference")
	check(damaged.geometry_rebuilds <= 2 and intact.geometry_rebuilds <= 1, "unchanged geometry does not rescan every flight tick")
	cases = [intact, damaged]
	root_owner.free()
	var report: Dictionary = {"suite": "pixelflyers_native_material_flight", "engine": Engine.get_version_info().string,
		"physics_engine": "Rapier2D", "assertions": assertions, "failures": failures, "passed": failures.is_empty(), "cases": cases,
		"scope": "actual native aircraft cells and Rapier flight; no main native cellular World or rendered Workbench",
		"flight_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/flight_model.gd"),
		"structure_adapter_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/aircraft_structure.gd"),
		"native_runtime_sha256": FileAccess.get_sha256("res://addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"))}
	report = json_value(report)
	var output_path: String = OS.get_environment("PIXELFLYERS_FLIGHT_REPORT")
	if not output_path.is_empty():
		var file = FileAccess.open(output_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "\t"))
	print("PIXELFLYERS_MATERIAL_FLIGHT_REPORT=" + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
