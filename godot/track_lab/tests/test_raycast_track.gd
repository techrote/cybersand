extends SceneTree

const Model = preload("res://track_lab/models/raycast_track.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0 / 60.0
const CONFIG: Dictionary = {"mass_total": 6.0, "chassis_size": Vector2(40, 10), "mount_span": 30.0, "wheel_count": 4, "radius": 4.5, "rest_length": 7.0, "travel": 10.0, "spring_rate": 110.0, "damping": 16.0, "gravity": 156.0, "max_speed": 46.0, "max_force": 220.0, "max_power": 8000.0, "terrain_mu": 0.8}
var failures: Array[String] = []
var checks: int = 0
var ticks: int = 0
var evidence: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)

func _run() -> void:
	if not ClassDB.class_exists("RapierPhysicsServer2D") or str(ProjectSettings.get_setting("physics/2d/physics_engine", "")) != "Rapier2D":
		check(false, "real selected Rapier required; substitute qualification forbidden")
	else:
		await _flat_and_damage()
		await _creep()
		await _surface_rejection()
		await _zero_grip_and_air()
		await _dynamic_support()
		await _hill_hold()
		await _edge_failures()
		await _projection_and_budget()
	var report: Dictionary = {"schema_version": 1, "model": "raycast", "checks": checks, "failures": failures, "ticks": ticks, "godot": Engine.get_version_info(), "backend": ProjectSettings.get_setting("physics/2d/physics_engine", ""), "rows": evidence, "physical_owner_qualification": false}
	var destination: String = OS.get_environment("TRACK_LAB_RAYCAST_REPORT")
	if not destination.is_empty():
		var output: FileAccess = FileAccess.open(destination, FileAccess.WRITE)
		if output == null:
			check(false, "requested evidence file opens")
		else:
			output.store_string(JSON.stringify(report, "\t") + "\n")
			output.close()
	print("TRACK_LAB_RAYCAST " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func fixture(origin: Vector2 = Vector2(100, 150), rectangles: PackedInt32Array = PackedInt32Array([-1000, 180, 4000, 32]), configuration: Dictionary = {}) -> Dictionary:
	var host := Node2D.new()
	root.add_child(host)
	var chassis := RigidBody2D.new()
	chassis.mass = 6.0
	chassis.inertia = 850.0
	chassis.position = origin
	chassis.collision_layer = 2
	chassis.collision_mask = 1
	chassis.gravity_scale = 156.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	chassis.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	chassis.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	chassis.linear_damp = 0.05
	chassis.angular_damp = 0.05
	chassis.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	chassis.max_contacts_reported = 16
	chassis.contact_monitor = true
	var material := PhysicsMaterial.new()
	material.friction = 0.0
	chassis.physics_material_override = material
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40, 10)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	chassis.add_child(collision)
	host.add_child(chassis)
	var bridge: RefCounted = Bridge.new()
	var body_list: Array[RigidBody2D] = [chassis]
	check(bridge.initialize(host.get_world_2d().space, body_list, PackedVector2Array([shape.size])) == OK, "raycast fixture initializes existing bridge")
	bridge.rebuild_hard_surface_colliders_from_rectangles(rectangles)
	var config: Dictionary = CONFIG.duplicate(true)
	config.merge(configuration, true)
	var model: RefCounted = Model.new()
	model.configure(host, chassis, config)
	return {"host": host, "chassis": chassis, "bridge": bridge, "model": model, "last": []}

func step(f: Dictionary, command: Dictionary, count: int) -> void:
	for _index: int in range(count):
		f.last = f.model.step(DT, command)
		integrate(f)

func integrate(f: Dictionary) -> void:
	f.bridge.step()
	ticks += 1

func destroy(f: Dictionary) -> void:
	f.model.shutdown()
	check(f.model.bodies().is_empty() and f.model.joints().is_empty(), "virtual model releases its bounded state")
	f.bridge.shutdown()
	f.host.free()

func pose(f: Dictionary) -> Transform2D:
	return PhysicsServer2D.body_get_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)

func velocity(f: Dictionary) -> Vector2:
	return PhysicsServer2D.body_get_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)

func _flat_and_damage() -> void:
	var f: Dictionary = fixture()
	await process_frame
	step(f, {}, 720)
	var settled: Vector2 = pose(f).origin
	var settled_velocity: Vector2 = velocity(f)
	var settled_diagnostics: Dictionary = f.model.diagnostics()
	check(absf(settled.x - 100.0) < 0.001 and absf(pose(f).get_rotation()) < 0.0001, "symmetric spring samples do not create stationary drift")
	check(settled.y > 165.0 and settled.y < 172.0, "real unilateral support carries chassis above floor")
	check(velocity(f).length() < 0.1, "spring-damper converges to rest")
	check(bool(PhysicsServer2D.body_get_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)), "force-balanced quiescence reaches actual sleeping body")
	step(f, {"left": 1.0, "right": 1.0}, 240)
	var moved: Vector2 = pose(f).origin
	check(moved.x - settled.x > 100.0 and velocity(f).x > 35.0, "drive wakes and moves actual chassis through contact impulses")
	check(not bool(PhysicsServer2D.body_get_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)), "drive input wakes actual Rapier body")
	var worst_ratio: float = 0.0
	for row: Dictionary in f.last:
		var cap: float = float(row.terrain_mu) * float(row.normal_load)
		check(absf(float(row.traction_applied)) <= cap + 0.00001, "contact obeys finite Coulomb traction cap")
		if cap > 0.0:
			worst_ratio = maxf(worst_ratio, absf(float(row.traction_applied)) / cap)
	check(float(f.model.diagnostics().traction_absolute) <= 220.00001, "all footprints share one force budget")
	check(float(f.model.diagnostics().drive_power_bound_used) <= 8000.001, "all footprints share one power budget")
	step(f, {"brake": 1.0}, 240)
	var braked_velocity: Vector2 = velocity(f)
	var braked_diagnostics: Dictionary = f.model.diagnostics()
	check(absf(velocity(f).x) < 0.05, "bounded braking stops real motion")
	var stop: Vector2 = pose(f).origin
	step(f, {"left": -1.0, "right": -1.0}, 240)
	check(pose(f).origin.x < stop.x - 100.0, "reverse uses the same contact budget")
	f.model.damage("thrown_track")
	step(f, {"left": 1.0, "right": 1.0}, 1)
	check(float(f.model.diagnostics().traction_absolute) == 0.0 and float(f.model.diagnostics().normal_load) > 0.0, "thrown virtual belt removes propulsion while wheels still support")
	f.model.damage("repair")
	f.model.damage("lost_wheel")
	step(f, {"brake": 1.0}, 120)
	check(int(f.model.diagnostics().contact_stations) <= 3 and pose(f).origin.is_finite(), "lost wheel removes one support station with finite remaining chassis")
	f.model.damage("repair")
	step(f, {"brake": 1.0}, 600)
	var before_remove: float = pose(f).origin.y
	f.bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array())
	step(f, {}, 60)
	check(pose(f).origin.y > before_remove + 60.0, "sleeping suspension wakes after real support removal")
	var before_invalid: Vector2 = velocity(f)
	check(f.model.step(NAN, {"left": 1.0, "right": 1.0}).is_empty() and velocity(f) == before_invalid, "nonfinite delta refuses before impulse")
	evidence.append({"specimen": "flat_damage_sleep", "settled_position": settled, "settled_velocity": settled_velocity, "settled_diagnostics": settled_diagnostics, "braked_velocity": braked_velocity, "braked_diagnostics": braked_diagnostics, "driven_position": moved, "maximum_traction_fraction": worst_ratio, "last_position": pose(f).origin})
	destroy(f)
	await process_frame

func _creep() -> void:
	var f: Dictionary = fixture()
	await process_frame
	step(f, {"brake": 1.0}, 360)
	var start: float = pose(f).origin.x
	step(f, {"left": 0.02, "right": 0.02}, 240)
	var displacement: float = pose(f).origin.x - start
	check(displacement > 2.0 and displacement < 5.0 and velocity(f).x < 1.0, "two-percent input produces actual sub-cell-per-second crawl")
	evidence.append({"specimen": "crawl", "input": 0.02, "ticks": 240, "distance_cells": displacement, "speed_cells_per_second": velocity(f).x})
	destroy(f)
	await process_frame

func _surface_rejection() -> void:
	for kind: String in ["wall", "ceiling"]:
		var rectangles := PackedInt32Array([-20, -100, 40, 400]) if kind == "wall" else PackedInt32Array([-200, 100, 400, 20])
		var f: Dictionary = fixture(Vector2(30, 100) if kind == "wall" else Vector2(100, 132), rectangles)
		await process_frame
		f.chassis.gravity_scale = 0.0
		var transform := Transform2D(PI * 0.5 if kind == "wall" else PI, Vector2(30, 100) if kind == "wall" else Vector2(100, 132))
		PhysicsServer2D.body_set_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, transform)
		integrate(f)
		var before: Vector2 = velocity(f)
		var rows: Array[Dictionary] = f.model.step(DT, {"left": 1.0, "right": 1.0})
		check(int(f.model.diagnostics().normal_rejections) > 0, kind + " witness reaches actual rejected Rapier surface")
		check(float(f.model.diagnostics().normal_load) == 0.0 and float(f.model.diagnostics().traction_absolute) == 0.0 and velocity(f).distance_to(before) < 0.000001, kind + " cannot create suspension adhesion or traction")
		check(rows.size() == 8, "unsupported stations remain observable")
		evidence.append({"specimen": kind, "rejected_rays": f.model.diagnostics().normal_rejections, "normal_load": f.model.diagnostics().normal_load})
		destroy(f)
		await process_frame

func _zero_grip_and_air() -> void:
	var f: Dictionary = fixture(Vector2(100, 150), PackedInt32Array([-1000, 180, 4000, 32]), {"terrain_mu": 0.0})
	await process_frame
	step(f, {}, 360)
	var start: Vector2 = pose(f).origin
	step(f, {"left": 1.0, "right": 1.0}, 120)
	check(absf(pose(f).origin.x - start.x) < 0.001 and float(f.model.diagnostics().traction_absolute) == 0.0, "zero grip cannot produce propulsion")
	check(float(f.model.diagnostics().maximum_slip) > 0.99, "full command on zero grip exposes slip")
	destroy(f)
	await process_frame
	f = fixture(Vector2(100, 0), PackedInt32Array())
	await process_frame
	step(f, {"left": 1.0, "right": 1.0}, 60)
	check(absf(pose(f).origin.x - 100.0) < 0.001 and float(f.model.diagnostics().normal_load) == 0.0, "airborne command cannot propel or support chassis")
	check(velocity(f).y > 100.0, "airborne chassis remains under actual gravity")
	destroy(f)
	await process_frame

func _momentum(body: RigidBody2D) -> Vector3:
	var transform: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var linear: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float = float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	return Vector3(body.mass * linear.x, body.mass * linear.y, body.inertia * angular + transform.origin.cross(linear * body.mass))

func _dynamic_support() -> void:
	var f: Dictionary = fixture(Vector2(100, 168), PackedInt32Array())
	f.chassis.gravity_scale = 0.0
	f.chassis.linear_damp = 0.0
	f.chassis.angular_damp = 0.0
	var platform := RigidBody2D.new()
	platform.position = Vector2(110, 183)
	platform.mass = 20.0
	platform.inertia = 20.0 * (200.0 * 200.0 + 6.0 * 6.0) / 12.0
	platform.gravity_scale = 0.0
	platform.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	platform.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	platform.linear_damp = 0.0
	platform.angular_damp = 0.0
	platform.collision_layer = 1
	platform.collision_mask = 2
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(200, 6)
	collision.shape = shape
	platform.add_child(collision)
	f.host.add_child(platform)
	await process_frame
	integrate(f)
	var before: Vector3 = _momentum(f.chassis) + _momentum(platform)
	var rows: Array[Dictionary] = f.model.step(DT, {"left": 0.7, "right": 0.7})
	integrate(f)
	var after: Vector3 = _momentum(f.chassis) + _momentum(platform)
	var dynamic_count: int = 0
	for row: Dictionary in rows:
		if bool(row.dynamic_support):
			dynamic_count += 1
	check(dynamic_count == 8, "all suspension footprints witness real dynamic support")
	check(Vector2(after.x - before.x, after.y - before.y).length() < 0.0001, "equal opposite contact forces conserve linear momentum through integration")
	check(absf(after.z - before.z) < 0.05, "same-point reaction conserves angular momentum through integration")
	check(velocity(f).y < 0.0 and Vector2(PhysicsServer2D.body_get_state(platform.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)).y > 0.0, "support load reacts downward on independent platform")
	evidence.append({"specimen": "dynamic_support", "linear_momentum_residual": Vector2(after.x - before.x, after.y - before.y).length(), "angular_momentum_residual": absf(after.z - before.z), "dynamic_footprints": dynamic_count})
	destroy(f)
	await process_frame

func _hill_hold() -> void:
	var f: Dictionary = fixture(Vector2(100, 165), PackedInt32Array())
	var slope := StaticBody2D.new()
	slope.position = Vector2(100, 192)
	slope.rotation = -atan(0.1)
	slope.collision_layer = 1
	slope.collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = Vector2(600, 24)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	slope.add_child(collision)
	f.host.add_child(slope)
	await process_frame
	step(f, {"brake": 1.0}, 360)
	var held: Vector2 = pose(f).origin
	step(f, {"brake": 1.0}, 600)
	var drift: float = pose(f).origin.distance_to(held)
	check(drift < 0.5 and velocity(f).length() < 0.05, "bounded static brake holds actual gentle slope")
	var after_hold: Vector2 = pose(f).origin
	step(f, {}, 120)
	check(pose(f).origin.x < after_hold.x - 1.0, "neutral releases hill hold and permits gravity descent")
	evidence.append({"specimen": "gentle_slope_hold", "slope": 0.1, "hold_ticks": 600, "drift_cells": drift, "neutral_descent_cells": after_hold.x - pose(f).origin.x, "last_velocity": velocity(f)})
	destroy(f)
	await process_frame

func _edge_failures() -> void:
	# Actual hull collision can perch between sparse rays. Preserve this
	# no-traction specimen as a limitation of the production candidate.
	var f: Dictionary = fixture(Vector2(100,145),PackedInt32Array([99,180,2,80]))
	await process_frame
	var peak_contacts: int = 0
	for _index: int in range(360):
		step(f,{},1)
		var landing_state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(f.chassis.get_rid())
		peak_contacts = maxi(peak_contacts,landing_state.get_contact_count())
	var start: Vector2 = pose(f).origin
	step(f,{"left":0.7,"right":0.7},240)
	var distance: float = pose(f).origin.x-start.x
	var contact_state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(f.chassis.get_rid())
	check(pose(f).origin.is_finite() and absf(distance)<0.01 and int(f.model.diagnostics().contact_stations)==0 and peak_contacts>0,"retained thin ledge has actual hull contact but no ray traction")
	evidence.append({"specimen":"negative_thin_ledge_alias","width_cells":2,"ray_spacing_cells":10,"traversed":false,"distance_cells":distance,"ray_contacts":f.model.diagnostics().contact_stations,"hull_contacts":contact_state.get_contact_count(),"peak_landing_contacts":peak_contacts,"hull_y":pose(f).origin.y})
	destroy(f)
	await process_frame
	for height: int in [4,12,20]:
		f=fixture(Vector2(80,150),PackedInt32Array([-1000,180,4000,32,160,180-height,160,height]))
		await process_frame
		step(f,{},240)
		step(f,{"left":0.7,"right":0.7},600)
		check(pose(f).origin.is_finite() and absf(velocity(f).x)<200.0,"step impact remains bounded at height "+str(height))
		evidence.append({"specimen":"step_clearance","step_height_cells":height,"ticks":600,"input":0.7,"final_x":pose(f).origin.x,"final_y":pose(f).origin.y,"traversed":pose(f).origin.x>340.0,"raw_velocity":velocity(f),"maximum_slip":f.model.diagnostics().maximum_slip})
		destroy(f)
		await process_frame

func _projection_and_budget() -> void:
	var f: Dictionary=fixture()
	await process_frame
	step(f,{},360)
	step(f,{"left":1.0,"right":1.0},1)
	check(float(f.model.diagnostics().traction_absolute)>100.0 and float(f.model.diagnostics().traction_absolute)<=220.00001 and float(f.model.diagnostics().drive_power_bound_used)<=8000.001,"starting under full command obeys common force and power caps")
	step(f,{"left":1.0,"right":-1.0},1)
	check(float(f.model.diagnostics().traction_absolute)==0.0,"opposite commands project to zero longitudinal drive without fictitious side-profile yaw")
	step(f,{"left":1.0,"right":0.0},1)
	for row: Dictionary in f.last:
		check(is_equal_approx(float(row.commanded_speed),23.0) and float(row.left_command)==1.0 and float(row.right_command)==0.0,"one-track command preserves original input and projects to matched half drive")
	destroy(f)
	await process_frame
