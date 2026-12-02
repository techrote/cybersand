extends SceneTree

# Actual retained Rapier integration. Native-world/material qualification is
# separately owned; these scenarios qualify force semantics and flight response.
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const AircraftRig = preload("res://scripts/pixelflyers/aircraft_rig.gd")
const DT: float = 1.0 / 60.0
const SERVER: StringName = &"RapierPhysicsServer2D"
var assertions: int = 0
var failures: Array[String] = []
var cases: Array = []
var owner: Node2D
var body: RigidBody2D
var space: RID
var flight: RefCounted
var atmosphere: RefCounted
var semantic_tick: int = 0
var receipt: Dictionary = {}
var maximum_speed: float = 0.0
var maximum_angular_speed: float = 0.0
var cost_samples: Array[int] = []

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error("PIXELFLYERS_FLIGHT_PHYSICS: " + message)

func setup(profile: Dictionary = {}, velocity: Vector2 = Vector2.ZERO, angle: float = 0.0,
		atmosphere_config: Dictionary = {}) -> bool:
	owner = Node2D.new()
	root.add_child(owner)
	space = owner.get_world_2d().space
	PhysicsServer2D.space_set_active(space, false)
	body = RigidBody2D.new()
	body.mass = 2.0
	body.inertia = 200.0
	body.position = Vector2(100.0, 100.0)
	body.rotation = angle
	body.gravity_scale = float(profile.get("gravity", 156.0)) / 980.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.can_sleep = false
	body.max_contacts_reported = 8
	body.contact_monitor = true
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16.0, 6.0)
	collider.shape = shape
	body.add_child(collider)
	owner.add_child(body)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, velocity)
	flight = Flight.new()
	atmosphere = Atmosphere.new()
	var accepted: bool = flight.configure(profile)
	check(accepted, "flight fixture configures")
	var field: Dictionary = {"density": 1.0, "minimum_density": 1.0, "reference_y": 100.0, "density_scale_height": 1000000.0}
	field.merge(atmosphere_config, true)
	check(atmosphere.configure(field), "atmospheric fixture configures")
	semantic_tick = 0
	maximum_speed = velocity.length()
	maximum_angular_speed = 0.0
	cost_samples.clear()
	return accepted

func state() -> Dictionary:
	var transform: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position": transform.origin, "velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angle": transform.get_rotation(), "angular_velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"mass": body.mass, "inertia": body.inertia, "center_of_mass": body.center_of_mass}

func step(controls: Dictionary = {}, material: Dictionary = {}, spatial_air: bool = false) -> Dictionary:
	var before: Dictionary = state()
	var field: Dictionary = atmosphere.sample(before.position, semantic_tick * DT)
	if spatial_air:
		field["surface_samples"] = []
		for point: Dictionary in flight.sampling_points(before, material):
			var local: Dictionary = atmosphere.sample(point.position, semantic_tick * DT)
			local["id"] = point.id
			field.surface_samples.append(local)
	receipt = flight.advance(before, controls, field, DT, material)
	if not receipt.valid:
		check(false, "valid runtime forces: " + str(receipt.reason))
		return before
	PhysicsServer2D.body_set_constant_force(body.get_rid(), receipt.total_force)
	PhysicsServer2D.body_set_constant_torque(body.get_rid(), receipt.total_torque)
	var started: int = Time.get_ticks_usec()
	ClassDB.class_call_static(SERVER, &"space_step", space, DT)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	cost_samples.append(Time.get_ticks_usec() - started)
	PhysicsServer2D.body_set_constant_force(body.get_rid(), Vector2.ZERO)
	PhysicsServer2D.body_set_constant_torque(body.get_rid(), 0.0)
	semantic_tick += 1
	var after: Dictionary = state()
	maximum_speed = maxf(maximum_speed, Vector2(after.velocity).length())
	maximum_angular_speed = maxf(maximum_angular_speed, absf(float(after.angular_velocity)))
	check(Vector2(after.position).is_finite() and Vector2(after.velocity).is_finite()
		and is_finite(float(after.angle)) and is_finite(float(after.angular_velocity)), "finite actual body state")
	return after

func close_fixture() -> void:
	flight.cancel()
	owner.free()
	body = null
	owner = null
	await process_frame

func test_force_and_torque() -> void:
	setup({"model": "thrust", "gravity": 0.0, "max_thrust": 120.0, "thrust_axis": [1.0, 0.0],
		"thrust_response_seconds": 0.001, "body_drag_area": 0.0, "angular_damping": 0.0, "torque": 1200.0})
	var result: Dictionary = step({"thrust": 1.0, "torque": 1.0})
	check(absf(Vector2(result.velocity).x - 1.0) < 0.002, "one real force step agrees with F*dt/m")
	check(absf(float(result.angular_velocity) - 0.1) < 0.001, "one real torque step agrees with tau*dt/I")
	cases.append({"name": "force_torque_oracle", "steps": semantic_tick, "state": result, "force": receipt.total_force, "torque": receipt.total_torque})
	await close_fixture()

func test_gravity_controls() -> void:
	for mode: String in ["ordinary", "pump", "unweight", "both"]:
		setup({"model": "thrust", "max_thrust": 0.0, "body_drag_area": 0.0})
		var controls: Dictionary = {"pump": mode in ["pump", "both"], "unweight": mode in ["unweight", "both"]}
		var result: Dictionary
		for _tick: int in range(60):
			result = step(controls)
		var multiplier: float = 2.0 if mode == "pump" else (0.2 if mode == "unweight" else 1.0)
		check(absf(Vector2(result.velocity).y - 156.0 * multiplier) < 0.03, "actual " + mode + " acceleration matches gravity oracle")
		check(result.mass == 2.0 and result.inertia == 200.0, "actual modifier retains mass properties")
		cases.append({"name": "gravity_" + mode, "steps": semantic_tick, "state": result, "expected_velocity_y": 156.0 * multiplier})
		await close_fixture()

func test_model_comparison_and_glide() -> void:
	var endpoints: Dictionary = {}
	for model: String in Flight.MODELS:
		setup({"model": model, "max_thrust": 0.0}, Vector2(160.0, 0.0), -0.1)
		var trace: Array = []
		var result: Dictionary
		for tick: int in range(1200):
			result = step({"glide": true})
			if tick % 120 == 119:
				trace.append({"tick": tick + 1, "position": result.position, "velocity": result.velocity,
					"angle": result.angle, "lift": receipt.lift, "drag": receipt.drag})
		endpoints[model] = result
		check(maximum_speed < 1000.0 and maximum_angular_speed < 80.0, "bounded unpowered " + model + " motion")
		cases.append({"name": "unpowered_" + model, "steps": semantic_tick, "duration_seconds": semantic_tick * DT,
			"end": result, "max_speed": maximum_speed, "max_angular_speed": maximum_angular_speed,
			"trace": trace, "scope": "actual Rapier flight; no native cellular world"})
		await close_fixture()
	var bare_descent: float = Vector2(endpoints.thrust.position).y - 100.0
	for model: String in ["lumped", "surfaces"]:
		var displacement: Vector2 = Vector2(endpoints[model].position) - Vector2(100, 100)
		check(displacement.x > 1200.0, model + " sustains meaningful unpowered forward glide")
		check(displacement.y < bare_descent * 0.35, model + " reduces descent relative to no-lift control")
		check(Vector2(endpoints[model].velocity).x > 20.0, model + " retains forward motion at 20 seconds")

func test_thermal_and_airbrake() -> void:
	var endpoints: Dictionary = {}
	for fixture: String in ["clear", "updraft", "airbrake"]:
		var atmosphere_config: Dictionary = {"wind": [0.0, -75.0]} if fixture == "updraft" else {}
		setup({"model": "lumped", "max_thrust": 0.0}, Vector2(160.0, 0.0), -0.1, atmosphere_config)
		var result: Dictionary
		for _tick: int in range(600):
			result = step({"glide": true, "airbrake": fixture == "airbrake"})
		endpoints[fixture] = result
		cases.append({"name": "environment_" + fixture, "steps": semantic_tick, "end": result,
			"max_speed": maximum_speed, "lift": receipt.lift, "drag": receipt.drag})
		await close_fixture()
	check(Vector2(endpoints.updraft.position).y < Vector2(endpoints.clear.position).y - 200.0,
		"rising air physically supports glider versus identical calm start")
	check(Vector2(endpoints.airbrake.position).x < Vector2(endpoints.clear.position).x * 0.7,
		"airbrake reduces forward travel through aerodynamic forces")

func test_glide_attitude_assistance() -> void:
	var results: Dictionary = {}
	for mode: String in ["manual", "glide", "broken_control", "zero_strength", "half_strength"]:
		var strength: float = 0.0 if mode == "zero_strength" else (0.5 if mode == "half_strength" else 1.0)
		setup({"model": "surfaces", "max_thrust": 0.0, "assistance_scale": strength}, Vector2(160.0, 0.0), -0.1,
			{"wind": [12.0, 0.0], "shear": [20.0, 0.0]})
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.8)
		var angle_error_sum: float = 0.0
		var result: Dictionary
		var peak_angle_error: float = 0.0
		for tick: int in range(600):
			result = step({"glide": true, "assistance": "manual" if mode == "manual" else "glide"},
				{"control_authority": 0.0 if mode == "broken_control" else 1.0}, true)
			var error: float = absf(wrapf(float(result.angle) + 0.1, -PI, PI))
			angle_error_sum += error * DT
			peak_angle_error = maxf(peak_angle_error, error)
			check(receipt.thrust == Vector2.ZERO and receipt.assistance_force == Vector2.ZERO,
				"actual glide-assistance witness has no engine or translational assistance")
			if mode in ["broken_control", "zero_strength"]:
				check(receipt.stabilisation_torque == 0.0, "lost native authority disables actual glide-assist torque")
		results[mode] = {"end": result, "integrated_pitch_error": angle_error_sum,
			"peak_pitch_error": peak_angle_error, "max_angular_speed": maximum_angular_speed}
		cases.append({"name": "unpowered_attitude_" + mode, "steps": semantic_tick,
			"measurements": results[mode], "scope": "actual Rapier and per-surface air samples; optional bounded game stabilisation, no translational actuation"})
		await close_fixture()
	check(float(results.glide.integrated_pitch_error) < float(results.manual.integrated_pitch_error) * 0.75,
		"glide assistance materially reduces accumulated pitch disturbance")
	check(Vector2(results.broken_control.end.position).distance_to(results.manual.end.position) < 0.0001
		and absf(float(results.broken_control.integrated_pitch_error) - float(results.manual.integrated_pitch_error)) < 0.00001,
		"disabled glide assistance exactly retains the unassisted physical trajectory")
	check(Vector2(results.zero_strength.end.position).distance_to(results.manual.end.position) < 0.0001
		and absf(float(results.zero_strength.integrated_pitch_error) - float(results.manual.integrated_pitch_error)) < 0.00001,
		"zero owner assistance strength exactly retains the manual trajectory")
	check(float(results.half_strength.integrated_pitch_error) > float(results.glide.integrated_pitch_error)
		and float(results.half_strength.integrated_pitch_error) < float(results.manual.integrated_pitch_error),
		"half assistance produces a measured intermediate response to the same disturbance")


func test_spatial_surface_forces() -> void:
	var profile: Dictionary = Flight.default_profile("surfaces")
	profile.gravity = 0.0
	profile.max_thrust = 0.0
	profile.surfaces[0].offset = [8.0, -6.0]
	profile.surfaces[1].offset = [-8.0, 6.0]
	var endpoints: Dictionary = {}
	for spatial: bool in [false, true]:
		setup(profile, Vector2(120.0, 0.0), 0.2, {"wind": [12.0, 0.0], "shear": [300.0, 0.0]})
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.7)
		var maximum_linear_error: float = 0.0
		var maximum_angular_error: float = 0.0
		var max_sample_separation: float = 0.0
		var first: Dictionary = {}
		var result: Dictionary
		for tick: int in range(180):
			var before: Dictionary = state()
			result = step({}, {}, spatial)
			if tick == 0: first = receipt.duplicate(true)
			var expected_velocity: Vector2 = Vector2(before.velocity) + Vector2(receipt.total_force) * DT / float(before.mass)
			var expected_omega: float = float(before.angular_velocity) + float(receipt.total_torque) * DT / float(before.inertia)
			maximum_linear_error = maxf(maximum_linear_error, Vector2(result.velocity).distance_to(expected_velocity))
			maximum_angular_error = maxf(maximum_angular_error, absf(float(result.angular_velocity) - expected_omega))
			if spatial:
				max_sample_separation = maxf(max_sample_separation, Vector2(receipt.surfaces[0].wind).distance_to(receipt.surfaces[1].wind))
				for region: Dictionary in receipt.surfaces:
					check(region.spatial_air_sample, "actual distributed flight consumes each local atmospheric sample")
		check(maximum_linear_error < 0.002 and maximum_angular_error < 0.001,
			"spatial-force integration agrees with independent actual F*dt/m and torque*dt/I")
		if spatial:
			check(max_sample_separation > 1.0, "rotating aircraft encounters distinct spatial shear across surfaces")
			check(Vector2(first.surfaces[0].point_velocity) != Vector2(first.surfaces[1].point_velocity),
				"actual rotating surface-point velocities are distinct")
		endpoints[str(spatial)] = result
		cases.append({"name": "distributed_local_air" if spatial else "distributed_centre_air_reference",
			"steps": semantic_tick, "end": result, "first_forces": first,
			"maximum_linear_step_error": maximum_linear_error, "maximum_angular_step_error": maximum_angular_error,
			"max_local_wind_separation": max_sample_separation,
			"scope": "same authored body/profile in actual Rapier; bounded analytic shear; local sampling is the only differing policy"})
		await close_fixture()
	check(Vector2(endpoints["true"].position).distance_to(endpoints["false"].position) > 0.1,
		"local atmospheric structure changes the physical trajectory versus centre-sampled reference")


func test_rotational_drag_dissipation() -> void:
	var profile: Dictionary = Flight.default_profile("surfaces")
	profile.max_thrust = 0.0
	profile.gravity = 0.0
	profile.angular_damping = 0.0
	profile.body_drag_area = 0.0
	profile.post_stall_drag = 0.0
	profile.aero_scale = 0.1
	profile.surfaces = [{"id": "main_wing", "offset": [20.0, 0.0], "area": 1000.0,
		"incidence": 0.0, "lift_slope": 0.0, "camber": 0.0, "drag_coefficient": 8.0,
		"induced_drag": 0.0, "stall_angle": 0.3}]
	setup(profile, Vector2.ZERO, 0.0)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.3)
	var before: Dictionary = state()
	var after: Dictionary = step({}, {}, true)
	var initial_energy: float = 0.5 * float(before.inertia) * float(before.angular_velocity) * float(before.angular_velocity)
	var final_energy: float = 0.5 * float(after.mass) * Vector2(after.velocity).length_squared() \
		+ 0.5 * float(after.inertia) * float(after.angular_velocity) * float(after.angular_velocity)
	check(final_energy <= initial_energy + 0.00001,
		"actual isolated high-drag rotation dissipates energy without a numerical reversal")
	check(absf(Vector2(after.velocity).y + 0.96) < 0.002 and absf(float(after.angular_velocity) - 0.108) < 0.001,
		"actual point-drag impulse agrees with independent effective-mass oracle")
	cases.append({"name": "rotational_drag_dissipation", "steps": semantic_tick, "before": before, "end": after,
		"initial_energy": initial_energy, "final_energy": final_energy, "force": receipt.total_force,
		"torque": receipt.total_torque, "scope": "bounded adversarial drag-only profile on actual Rapier; no gravity, thrust, assistance or damping"})
	await close_fixture()


func test_thin_wall_ccd() -> void:
	setup({"model": "thrust", "gravity": 0.0, "max_thrust": 0.0, "body_drag_area": 0.0}, Vector2(1000.0, 0.0))
	var wall := StaticBody2D.new()
	wall.position = Vector2(256.0, 100.0)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(1.0, 400.0)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	wall.add_child(collider)
	owner.add_child(wall)
	var result: Dictionary
	var peak_x: float = 100.0
	var contacts: int = 0
	for _tick: int in range(60):
		result = step()
		peak_x = maxf(peak_x, Vector2(result.position).x)
		contacts = maxi(contacts, body.get_contact_count())
	check(peak_x <= 248.1, "1000-cell/s CAST_SHAPE body cannot tunnel through one-cell wall")
	check(contacts > 0 and absf(Vector2(result.velocity).x) < 0.5, "actual hard contact arrests forward velocity")
	cases.append({"name": "thin_wall_ccd", "steps": semantic_tick, "initial_speed": 1000.0,
		"wall_thickness": 1.0, "peak_body_center_x": peak_x, "max_contacts": contacts, "end": result})
	await close_fixture()

func test_sustained_flight() -> void:
	setup({"model": "thrust", "assistance": "hover"}, Vector2.ZERO, 0.0,
		{"wind": [20.0, 0.0], "gust_amplitude": 12.0, "turbulence": 9.0})
	var started: int = Time.get_ticks_usec()
	var initial_memory: int = OS.get_static_memory_usage()
	var result: Dictionary
	var trace: Array = []
	for tick: int in range(18000):
		result = step({"pump": tick % 1800 < 120, "unweight": tick % 1800 >= 900 and tick % 1800 < 1020,
			"brace": tick % 600 < 120})
		if tick % 1800 == 1799:
			trace.append({"tick": tick + 1, "position": result.position, "velocity": result.velocity,
				"mass": result.mass, "memory_bytes": OS.get_static_memory_usage()})
	var wall_seconds: float = float(Time.get_ticks_usec() - started) / 1000000.0
	check(maximum_speed < 12.0 and maximum_angular_speed < 1.0, "five-minute assisted hover remains bounded through loading/gusts")
	check(Vector2(result.position).distance_to(Vector2(100, 100)) < 160.0, "hover drifts physically without position snaps")
	cost_samples.sort()
	cases.append({"name": "sustained_hover", "steps": semantic_tick, "duration_seconds": semantic_tick * DT,
		"wall_seconds": wall_seconds, "semantic_steps_per_wall_second": semantic_tick / wall_seconds,
		"max_speed": maximum_speed, "max_angular_speed": maximum_angular_speed, "body_count": 1, "collider_count": 1,
		"initial_memory_bytes": initial_memory, "final_memory_bytes": OS.get_static_memory_usage(),
		"physics_median_usec": cost_samples[cost_samples.size() / 2], "physics_p95_usec": cost_samples[int(cost_samples.size() * 0.95)],
		"trace": trace, "end": result, "scope": "actual Rapier single-body flight; no native World/rendering"})
	await close_fixture()

func timing_summary(values: Array[int]) -> Dictionary:
	values.sort()
	return {"samples":values.size(),"p50_usec":values[values.size()/2],
		"p95_usec":values[int(floor(0.95*(values.size()-1)))],"maximum_usec":values[-1]}

func test_mixed_population() -> void:
	if not ClassDB.class_exists(&"CyberAircraftStructure"):
		check(false,"mixed population requires actual native aircraft geometry")
		return
	var population_owner := Node2D.new()
	root.add_child(population_owner)
	var population_space: RID = population_owner.get_world_2d().space
	PhysicsServer2D.space_set_active(population_space,false)
	var before_stats: Dictionary = ClassDB.class_call_static(SERVER,&"get_stats")
	var initial_memory: int = OS.get_static_memory_usage()
	var rigs: Array[AircraftRig] = []
	var descriptions: Array[Dictionary] = []
	var shapes := 0
	var models: Array[String] = Aircraft.ids()
	check(models.size()==10,"mixed population contains all ten implemented archetypes")
	for index: int in models.size():
		var id: String = models[index]
		var authored: Dictionary = Aircraft.initial_state(id)
		var origin := Vector2(100.0+4096.0*index,100.0+4096.0*index)
		authored.atmosphere = Atmosphere.preset("gusts",Vector2(8192,1024))
		authored.atmosphere.seed = 701+index
		authored.atmosphere.reference_y = origin.y+512.0
		authored.assistance = "hover" if authored.flight.model=="thrust" else "attitude"
		var rig := AircraftRig.new()
		population_owner.add_child(rig)
		var accepted: bool = rig.configure(Aircraft.definition(id,authored),origin,index,1)==OK
		check(accepted,"mixed actual native aircraft configures "+id)
		if not accepted:
			population_owner.free()
			await process_frame
			return
		var aircraft_body: RigidBody2D = rig.bodies()[0]
		var attached_shapes: int = PhysicsServer2D.body_get_shape_count(aircraft_body.get_rid())
		check(PhysicsServer2D.body_get_space(aircraft_body.get_rid())==population_space and attached_shapes>0,
			"mixed aircraft has live backend body/shapes "+id)
		shapes += attached_shapes
		descriptions.append({"id":id,"model":authored.flight.model,"mass":aircraft_body.mass,
			"inertia":aircraft_body.inertia,"shapes":attached_shapes,"seed":authored.atmosphere.seed,
			"native_cells":rig.structure.mechanical_state().occupied_cells,
			"max_acceleration":authored.flight.max_acceleration,
			"max_angular_acceleration":authored.flight.max_angular_acceleration,
			"powered":float(authored.flight.max_thrust)>0.0})
		rigs.append(rig)
	var admitted_stats: Dictionary = ClassDB.class_call_static(SERVER,&"get_stats")
	check(int(admitted_stats.collision_objects)-int(before_stats.collision_objects)==rigs.size(),
		"backend collision-object delta equals ten live aircraft bodies")
	check(int(admitted_stats.shapes)-int(before_stats.shapes)==shapes,
		"backend shape delta equals actual attached compound shapes")
	check(int(admitted_stats.joints)==int(before_stats.joints),"mixed airframes create no orphan joints")
	var flight_times: Array[int] = []
	var physics_times: Array[int] = []
	var trace: Array = []
	var peak_speed := 0.0
	var peak_omega := 0.0
	var peak_memory := OS.get_static_memory_usage()
	var started: int = Time.get_ticks_usec()
	for tick: int in range(1800):
		var flight_started: int = Time.get_ticks_usec()
		for index: int in rigs.size():
			var rig: AircraftRig = rigs[index]
			var description: Dictionary = descriptions[index]
			var controls := {"thrust":0.0 if description.model=="thrust" else 0.35,
				"glide":not bool(description.powered),"pump":tick%600>=120 and tick%600<140,
				"unweight":tick%600>=300 and tick%600<320,"brace":tick%300<30,
				"boost":bool(description.powered) and tick%600==0}
			rig.advance({"pixelflyers":controls},DT,true)
			var force: Dictionary = rig._flight_forces
			var aircraft_body: RigidBody2D = rig.bodies()[0]
			check(str(rig.fault).is_empty() and bool(force.get("valid",false)),
				"mixed live aircraft admits force "+str(description.id))
			check((Vector2(force.total_force)-Vector2(force.gravity_modifier)).length()
				<=aircraft_body.mass*float(description.max_acceleration)+0.01
				and absf(float(force.total_torque))<=aircraft_body.inertia*float(description.max_angular_acceleration)+0.01,
				"mixed actual actuation respects acceleration limits "+str(description.id))
			check(aircraft_body.mass==float(description.mass) and aircraft_body.inertia==float(description.inertia),
				"mixed loading controls preserve each native aircraft mass and inertia "+str(description.id))
		flight_times.append(Time.get_ticks_usec()-flight_started)
		var physics_started: int = Time.get_ticks_usec()
		ClassDB.class_call_static(SERVER,&"space_step",population_space,DT)
		ClassDB.class_call_static(SERVER,&"space_flush_queries",population_space)
		physics_times.append(Time.get_ticks_usec()-physics_started)
		var sample: Array = []
		for index: int in rigs.size():
			var rig: AircraftRig = rigs[index]
			rig.complete_step()
			var aircraft_body: RigidBody2D = rig.bodies()[0]
			var rid: RID = aircraft_body.get_rid()
			var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var omega: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
			check(pose.is_finite() and velocity.is_finite() and is_finite(omega),
				"mixed physical aircraft remains finite "+str(descriptions[index].id))
			peak_speed = maxf(peak_speed,velocity.length())
			peak_omega = maxf(peak_omega,absf(omega))
			if tick%300==299:
				sample.append({"id":descriptions[index].id,"position":pose.origin,"velocity":velocity,
					"angle":pose.get_rotation(),"angular_velocity":omega,"mass":aircraft_body.mass})
		if tick%300==299:
			peak_memory = maxi(peak_memory,OS.get_static_memory_usage())
			trace.append({"tick":tick+1,"aircraft":sample,"godot_static_bytes":OS.get_static_memory_usage()})
	var wall_seconds: float = float(Time.get_ticks_usec()-started)/1000000.0
	var final_stats: Dictionary = ClassDB.class_call_static(SERVER,&"get_stats")
	for key: String in ["collision_objects","shapes","joints"]:
		check(final_stats[key]==admitted_stats[key],"mixed backend population stays constant: "+key)
	var retained_memory: int = OS.get_static_memory_usage()
	for rig: AircraftRig in rigs:
		rig.close()
		rig.free()
	rigs.clear()
	population_owner.free()
	await process_frame
	await process_frame
	var retired_stats: Dictionary = ClassDB.class_call_static(SERVER,&"get_stats")
	for key: String in ["collision_objects","shapes","joints"]:
		check(retired_stats[key]==before_stats[key],"mixed teardown returns backend "+key+" to baseline")
	cases.append({"name":"mixed_native_aircraft_population","steps":1800,"duration_seconds":30.0,
		"aircraft_updates":1800*models.size(),"body_count":models.size(),"attached_shape_count":shapes,
		"aircraft":descriptions,"wall_seconds":wall_seconds,"semantic_steps_per_wall_second":1800.0/wall_seconds,
		"flight_update_batch":timing_summary(flight_times),"physics_step_and_flush":timing_summary(physics_times),
		"max_speed":peak_speed,"max_angular_speed":peak_omega,"before_backend":before_stats,
		"admitted_backend":admitted_stats,"final_backend":final_stats,"retired_backend":retired_stats,
		"godot_static_initial_bytes":initial_memory,"godot_static_peak_sampled_bytes":peak_memory,
		"godot_static_before_teardown_bytes":retained_memory,"godot_static_after_teardown_bytes":OS.get_static_memory_usage(),
		"trace":trace,"scope":"Ten actual catalogue AircraftRig/native material owners in one manually stepped Rapier space with distinct seeded gust fields. No cellular World, terrain, rendering, fleet interaction guarantee or owner-PC throughput claim. Allocator measurements are not RSS."})

func json_value(value: Variant) -> Variant:
	if value is Vector2:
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

func rapier_runtime_path() -> String:
	var name: String = "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if OS.get_name() == "Windows" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
	return "res://addons/godot-rapier2d/bin/" + name

func run() -> void:
	var started: int = Time.get_ticks_usec()
	if not ClassDB.class_exists(SERVER) or str(ProjectSettings.get_setting("physics/2d/physics_engine")) != "Rapier2D":
		push_error("Actual Rapier2D runtime required; no fallback physics qualification")
		quit(2)
		return
	check(FileAccess.file_exists(rapier_runtime_path()) and FileAccess.get_sha256(rapier_runtime_path()).length() == 64, "actual platform runtime hash is available")
	await test_force_and_torque()
	await test_gravity_controls()
	await test_model_comparison_and_glide()
	await test_thermal_and_airbrake()
	await test_spatial_surface_forces()
	await test_glide_attitude_assistance()
	await test_rotational_drag_dissipation()
	await test_thin_wall_ccd()
	await test_sustained_flight()
	await test_mixed_population()
	var report: Dictionary = {"suite": "pixelflyers_flight_physics", "engine": Engine.get_version_info().string,
		"physics_engine": "Rapier2D", "assertions": assertions, "failures": failures, "passed": failures.is_empty(),
		"wall_seconds": float(Time.get_ticks_usec() - started) / 1000000.0, "cases": cases,
		"flight_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/flight_model.gd"),
		"atmosphere_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/atmosphere.gd"),
		"rapier_runtime_path": rapier_runtime_path(),
		"rapier_runtime_sha256": FileAccess.get_sha256(rapier_runtime_path()),
		"aircraft_rig_sha256":FileAccess.get_sha256("res://scripts/pixelflyers/aircraft_rig.gd"),
		"catalogue_sha256":FileAccess.get_sha256("res://scripts/pixelflyers/catalogue.gd"),
		"test_sha256":FileAccess.get_sha256("res://tests/pixelflyers/test_flight_physics.gd")}
	report = json_value(report)
	var output_path: String = OS.get_environment("PIXELFLYERS_FLIGHT_REPORT")
	if not output_path.is_empty():
		var file = FileAccess.open(output_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "\t"))
	print("PIXELFLYERS_FLIGHT_PHYSICS_REPORT=" + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
