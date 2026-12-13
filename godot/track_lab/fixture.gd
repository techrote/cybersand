extends Node2D
## One common chassis and one unchanged accepted main-thread Rapier owner.
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const Terrain = preload("res://track_lab/terrain.gd")
const ARCHITECTURES: Array[String] = ["raycast", "wheels", "bogie", "continuous", "articulated"]
const MODEL_PATHS: Dictionary = {"raycast": "res://track_lab/models/raycast_track.gd", "wheels": "res://track_lab/models/wheel_track.gd", "bogie": "res://track_lab/models/bogie_track.gd", "continuous": "res://track_lab/models/continuous_track.gd", "articulated": "res://track_lab/models/articulated_track.gd"}
const DT: float = 1.0 / 60.0
var cfg: Dictionary
var architecture: String
var course: Dictionary
var chassis: RigidBody2D
var model: RefCounted
var bridge: RefCounted
var assembly: Array[RigidBody2D] = []
var terrain_bodies: Array[StaticBody2D] = []
var latest: Dictionary = {}
var footprint: Array[Dictionary] = []
var tick_count: int = 0
var initial_assembly: Dictionary = {}
var failure: String = ""
var initialized: bool = false

static func default_config() -> Dictionary:
	return {"mass_total":6.0, "chassis_size":Vector2(40,10), "mount_span":30.0,
		"wheel_count":4, "radius":4.5, "rest_length":7.0, "travel":10.0,
		"spring_rate":110.0, "damping":16.0, "gravity":156.0,
		"max_speed":46.0, "max_force":220.0, "max_power":8000.0,
		"terrain_mu":0.9, "track_width":6.0, "linear_damp":0.05,
		"angular_damp":0.05, "terrain_mask":1}

func configure(architecture_id: String, course_id: String, material_id: String = "rock", overrides: Dictionary = {}) -> Error:
	if initialized or not ARCHITECTURES.has(architecture_id) or not Terrain.COURSES.has(course_id) or not Terrain.MATERIALS.has(material_id): return ERR_INVALID_PARAMETER
	if not ClassDB.class_exists("RapierPhysicsServer2D") or str(ProjectSettings.get_setting("physics/2d/physics_engine", "")) != "Rapier2D": return ERR_UNAVAILABLE
	architecture = architecture_id
	cfg = default_config()
	cfg.terrain_mu = Terrain.MATERIALS[material_id]
	for key: Variant in overrides: cfg[key] = overrides[key]
	for key: String in ["mass_total","radius","rest_length","travel","spring_rate","damping","gravity","max_speed","max_force","max_power","terrain_mu"]:
		if not is_finite(float(cfg[key])) or float(cfg[key]) <= 0.0: return ERR_INVALID_PARAMETER
	if float(cfg.rest_length) > float(cfg.travel): return ERR_INVALID_PARAMETER
	if int(cfg.wheel_count) < 2 or int(cfg.wheel_count) > 8: return ERR_INVALID_PARAMETER
	course = Terrain.definition(course_id)
	if cfg.has("spawn"): course.spawn = cfg.spawn
	course["material"] = material_id
	terrain_bodies = Terrain.install(self, course, float(cfg.terrain_mu))
	chassis = RigidBody2D.new()
	chassis.name = "NeutralChassis"
	chassis.mass = float(cfg.mass_total)
	chassis.inertia = float(cfg.mass_total) * (cfg.chassis_size.x ** 2 + cfg.chassis_size.y ** 2) / 12.0
	chassis.gravity_scale = float(cfg.gravity) / float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
	chassis.position = course.spawn
	chassis.collision_layer = 2
	chassis.collision_mask = 1
	chassis.linear_damp = float(cfg.linear_damp)
	chassis.angular_damp = float(cfg.angular_damp)
	chassis.max_contacts_reported = 32
	chassis.contact_monitor = true
	chassis.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	var material := PhysicsMaterial.new()
	material.friction = 0.15
	material.bounce = 0.0
	chassis.physics_material_override = material
	var shape: Shape2D
	var bevel: float = clampf(float(cfg.get("nose_bevel",0.0)),0.0,float(cfg.chassis_size.y)*0.5)
	if bevel > 0.0:
		var polygon := ConvexPolygonShape2D.new()
		var half: Vector2 = Vector2(cfg.chassis_size)*0.5
		polygon.points = PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y-bevel),Vector2(half.x-bevel,half.y),Vector2(-half.x+bevel,half.y),Vector2(-half.x,half.y-bevel)])
		shape = polygon
	else:
		var rectangle := RectangleShape2D.new()
		rectangle.size = cfg.chassis_size
		shape = rectangle
	var collider := CollisionShape2D.new()
	collider.shape = shape
	chassis.add_child(collider)
	add_child(chassis)
	var script: Script = load(str(MODEL_PATHS[architecture]))
	if script == null: return ERR_CANT_OPEN
	model = script.new()
	model.configure(self,chassis,cfg.duplicate(true))
	if not str(model.diagnostics().get("fault","")).is_empty():
		failure = str(model.diagnostics().fault)
		return ERR_INVALID_DATA
	assembly = [chassis]
	assembly.append_array(model.bodies())
	var sizes := PackedVector2Array()
	for body: RigidBody2D in assembly:
		sizes.append(cfg.chassis_size if body == chassis else Vector2(float(cfg.radius)*2,float(cfg.radius)*2))
	initial_assembly = _assembly_identity()
	if absf(float(initial_assembly.mass)-float(cfg.mass_total)) > 0.0001:
		failure = "assembly_mass_mismatch"
		return ERR_INVALID_DATA
	var reference_inertia: float = float(cfg.mass_total)*(cfg.chassis_size.x**2+cfg.chassis_size.y**2)/12.0
	if Vector2(initial_assembly.com_offset_from_spawn).length()>0.001 or absf(float(initial_assembly.explicit_assembly_inertia)-reference_inertia)>0.01:
		failure = "assembly_com_or_inertia_mismatch"
		return ERR_INVALID_DATA
	bridge = Bridge.new()
	var result: Error = bridge.initialize(get_world_2d().space,assembly,sizes)
	if result != OK: return result
	initialized = true
	return OK

func advance(command: Dictionary) -> Dictionary:
	if not initialized: return {"fault":"fixture_not_ready"}
	var bounded: Dictionary = {"left":clampf(float(command.get("left",0)),-1,1), "right":clampf(float(command.get("right",0)),-1,1), "brake":clampf(float(command.get("brake",0)),0,1)}
	for value: Variant in bounded.values():
		if not is_finite(float(value)):
			failure = "nonfinite_control"
			return {"fault":failure}
	var start: int = Time.get_ticks_usec()
	footprint.assign(model.step(DT,bounded))
	for contact: Dictionary in footprint:
		if not _finite_contact(contact): failure = "nonfinite_contact_observation"
	var mechanics_us: int = Time.get_ticks_usec()-start
	bridge.step()
	tick_count += 1
	var transform: Transform2D = PhysicsServer2D.body_get_state(chassis.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(chassis.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = float(PhysicsServer2D.body_get_state(chassis.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var solver_contacts: int = 0
	var sleeping: int = 0
	var max_speed: float = 0.0
	var max_angular: float = 0.0
	for body: RigidBody2D in assembly:
		if not is_instance_valid(body):
			failure = "missing_assembly_body"
			continue
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		if state == null:
			failure = "missing_direct_state"
			continue
		solver_contacts += state.get_contact_count()
		sleeping += int(state.sleeping)
		max_speed = maxf(max_speed,state.linear_velocity.length())
		max_angular = maxf(max_angular,absf(state.angular_velocity))
		if not state.transform.is_finite() or not state.linear_velocity.is_finite() or not is_finite(state.angular_velocity): failure = "nonfinite_body"
	var slip_sum: float = 0.0
	var command_error_sum: float = 0.0
	var command_target: float = 0.0 if bounded.brake > 0.0 else (bounded.left+bounded.right)*0.5*float(cfg.max_speed)
	var command_active: bool = absf(command_target)>0.0001 or bounded.brake>0.0
	var total_load: float = 0.0
	var traction: float = 0.0
	var count: int = 0
	var saturated: int = 0
	var travel_sum: float = 0.0
	for row: Dictionary in footprint:
		var load_value: float = float(row.get("normal_load",0.0))
		if load_value <= 0.0: continue
		count += 1
		total_load += load_value
		slip_sum += absf(float(row.get("slip",0.0)))
		var relative_speed: float = float(row.get("relative_speed",0.0))
		var command_error: float = (command_target-relative_speed)/maxf(1.0,maxf(absf(command_target),absf(relative_speed))) if command_active else 0.0
		row["common_commanded_speed"] = command_target
		row["command_speed_error"] = command_error
		row["command_speed_error_active"] = command_active
		row["observation_phase"] = "pre_step_contact; previous_solver_impulse_for_physical_contacts"
		command_error_sum += absf(command_error)
		traction += absf(float(row.get("traction_requested",0.0)))
		var travel: float = float(row.get("suspension_fraction",row.get("compression_ratio",1.0-clampf(float(row.get("extension",row.get("suspension_extension",cfg.travel)))/float(cfg.travel),0.0,1.0))))
		travel_sum += travel
		saturated += int(bool(row.get("saturation",travel >= 0.98)))
	if max_speed > 1500.0 or max_angular > 500.0: failure = "bounded_motion_exceeded"
	if transform.origin.y > 700.0 or absf(transform.origin.x) > 6000.0: failure = "escaped_fixture"
	latest = {"tick":tick_count,"time":tick_count*DT,"position":transform.origin,
		"velocity":velocity,"pitch":transform.get_rotation(),"angular_velocity":omega,
		"left":bounded.left,"right":bounded.right,"brake":bounded.brake,
		"slip_abs_mean":slip_sum/maxi(count,1),"command_speed_error_abs_mean":command_error_sum/maxi(count,1),"command_speed_error_active":command_active,"footprint_contacts":count,
		"solver_contact_points":solver_contacts,"normal_load":total_load,
		"traction_requested_abs":traction,"suspension_fraction_mean":travel_sum/maxi(count,1),
		"suspension_saturated":saturated,"sleeping_bodies":sleeping,
		"body_count":assembly.size(),"joint_count":model.joints().size(),
		"mechanics_us":mechanics_us,"solver_us":bridge.last_step_time_ms()*1000.0,
		"flush_us":bridge.last_flush_time_ms()*1000.0,"total_tick_us":Time.get_ticks_usec()-start,
		"max_body_speed":max_speed,"max_body_angular_speed":max_angular,
		"diagnostics":model.diagnostics(),"contact_phase":"pre_step","pose_phase":"post_step","slip_semantics":"command_relative_proxy" if architecture in ["raycast","continuous"] else "measured_belt_relative_proxy","fault":failure}
	latest.total_tick_us = Time.get_ticks_usec()-start
	if not str(latest.diagnostics.get("fault","")).is_empty():
		failure = str(latest.diagnostics.fault)
		latest.fault = failure
	return latest

func disturb(impulse: Vector2, spin: float = 0.0) -> void:
	if not initialized: return
	PhysicsServer2D.body_apply_central_impulse(chassis.get_rid(),impulse)
	PhysicsServer2D.body_apply_torque_impulse(chassis.get_rid(),spin)

func shutdown() -> void:
	if bridge != null: bridge.shutdown()
	if model != null: model.shutdown()
	assembly.clear()
	initialized = false

func _assembly_identity() -> Dictionary:
	var mass: float = 0.0
	var weighted := Vector2.ZERO
	var parts: Array[Dictionary] = []
	for body: RigidBody2D in assembly:
		var center: Vector2 = body.global_transform*body.center_of_mass
		weighted += center*body.mass
		mass += body.mass
		parts.append({"mass":body.mass,"center":center,"inertia_property":body.inertia})
	var center: Vector2 = weighted/mass
	var inertia: float = 0.0
	for part: Dictionary in parts: inertia += float(part.inertia_property)+float(part.mass)*Vector2(part.center).distance_squared_to(center)
	return {"mass":mass,"com":center,"com_offset_from_spawn":center-Vector2(course.spawn),
		"explicit_assembly_inertia":inertia,"inertia_scope":"configured values; zero means solver computes shape inertia",
		"body_count":assembly.size(),"joint_count":model.joints().size(),"parts":parts}

func _finite_contact(row: Dictionary) -> bool:
	for key: String in ["position","normal","tangent","footprint"]:
		if not row.has(key) or not row[key] is Vector2 or not Vector2(row[key]).is_finite(): return false
	for key: String in ["normal_load","traction_requested","slip","relative_speed","belt_speed"]:
		if not row.has(key) or not is_finite(float(row[key])): return false
	if row.get("traction_applied") != null and not is_finite(float(row.traction_applied)): return false
	return true
