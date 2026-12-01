extends SceneTree
# Native cells -> occupied aerodynamic region/centroid -> actual Rapier motion.
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const MassSync = preload("res://scripts/pixelflyers/mass_properties_sync.gd")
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
	check(MassSync.synchronize(body),"material fixture uses production custom mass synchronization")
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

func material_point_velocity(state: Dictionary, point: Vector2) -> Vector2:
	var radius: Vector2 = (point-Vector2(state.center_of_mass)).rotated(float(state.angle))
	return Vector2(state.velocity)+Vector2(-radius.y,radius.x)*float(state.angular_velocity)

func compound_controls(tick: int) -> Dictionary:
	var both: bool = tick >= 720 and tick < 750
	return {"thrust":0.55,"glide":false,"trim":0.1,
		"boost":tick==180 or tick==600,
		"pump":(tick>=180 and tick<240) or both,
		"unweight":(tick>=480 and tick<540) or both,
		"brace":(tick>=170 and tick<260) or (tick>=480 and tick<620)}

func live_geometry_change(compound: bool = false, lab_wind: bool = false) -> Dictionary:
	var structure: RefCounted = structure_fixture()
	var original: Dictionary = structure.snapshot()
	var body := body_fixture(original)
	var model := Flight.new()
	var profile := Flight.default_profile("surfaces")
	profile.max_thrust = float(original.mass)*60.0 if compound else 0.0
	var scale: float = float(original.mass)/2.0
	for surface: Dictionary in profile.surfaces: surface.area = float(surface.area)*scale
	profile.body_drag_area = float(profile.body_drag_area)*scale
	check(model.configure(profile),"live modification uses the same flight model")
	# Separate diagnostic samples must not consume extra control timesteps on
	# the actual flown model during the cut. Both use the production evaluator.
	var diagnostic_model := Flight.new()
	check(diagnostic_model.configure(profile),"geometry force diagnostic uses production evaluator")
	var atmosphere := Atmosphere.new()
	var weather: Dictionary = Atmosphere.preset("lab_gust_damage" if lab_wind else "storm",Vector2(8192,1024))
	weather.seed = 17
	if compound:check(atmosphere.configure(weather),"compound geometry run configures actual seeded storm")
	var field := {"valid":true,"density":1.0,"wind":Vector2(12,-8)}
	var change := {}
	var trace: Array = []
	var current := observe(body)
	var maximum_omega := 0.0
	var maximum_speed := 0.0
	var maximum_linear_step_error := 0.0
	var maximum_angular_step_error := 0.0
	var expected_material_mass: float = float(original.mass)
	var wind_changes := 0
	var previous_wind := Vector2.ZERO
	var observed: Dictionary = {"boost":false,"pump":false,"unweight":false,"both":false,"brace":false,"cut_during_boost_and_pump":false}
	for tick: int in range(900):
		var controls: Dictionary = compound_controls(tick) if compound else {"glide":true}
		if compound:
			field = atmosphere.sample(current.position,tick*DT)
			check(bool(field.valid),"compound storm sample is admitted")
			if tick>0 and Vector2(field.wind)!=previous_wind:wind_changes+=1
			previous_wind=field.wind
		var diagnostic_controls: Dictionary = {"glide":true,"trim":float(controls.get("trim",0.0))}
		if tick==180:
			var before: Dictionary = current.duplicate(true)
			var before_force := diagnostic_model.advance(before,diagnostic_controls,field,DT,structure.mechanical_state())
			var removed: Dictionary = structure.remove_rect(Rect2i(25,5,11,3))
			check(removed.accepted and removed.changed_cells==33,"mid-flight edit removes actual native wing cells")
			var geometry: Dictionary = structure.snapshot()
			var corrected := Structure.velocity_after_com_shift(before.velocity,float(before.angular_velocity),
				float(before.angle),before.center_of_mass,geometry.center_of_mass)
			# The space is explicitly inactive outside these manual steps. This is
			# the same safe-boundary geometry replacement contract used by Workbench.
			for collider: Node in body.get_children():
				body.remove_child(collider)
				collider.free()
			for rectangle: Dictionary in geometry.collision_rects:
				var shape := RectangleShape2D.new()
				shape.size = rectangle.size
				var collider := CollisionShape2D.new()
				collider.shape = shape
				collider.position = rectangle.center
				body.add_child(collider)
			body.mass = geometry.mass
			body.inertia = geometry.inertia
			body.center_of_mass = geometry.center_of_mass
			check(MassSync.synchronize(body),"live material fixture synchronizes actual custom solver properties")
			expected_material_mass = float(geometry.mass)
			PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,corrected)
			current = observe(body)
			var after_force := diagnostic_model.advance(current,diagnostic_controls,field,DT,structure.mechanical_state())
			check(Vector2(before.position).distance_to(current.position)<0.000001
				and absf(float(before.angle)-float(current.angle))<0.000001,"live collider edit preserves pose")
			check(absf(float(before.angular_velocity)-float(current.angular_velocity))<0.000001,"live edit preserves angular velocity")
			var maximum_error := 0.0
			for point: Vector2 in [Vector2.ZERO,Vector2(-20,-2),Vector2(10,-3),Vector2(19,0)]:
				maximum_error = maxf(maximum_error,material_point_velocity(before,point).distance_to(material_point_velocity(current,point)))
			check(maximum_error<0.0001,"remaining material velocity field is continuous through COM shift")
			check(body.get_child_count()==geometry.collision_rects.size(),"every rebuilt collider corresponds to remaining native geometry")
			check(is_equal_approx(float(PhysicsServer2D.body_get_param(body.get_rid(),PhysicsServer2D.BODY_PARAM_MASS)),float(geometry.mass)),"live native mass is actual Rapier mass")
			check(is_equal_approx(float(PhysicsServer2D.body_get_param(body.get_rid(),PhysicsServer2D.BODY_PARAM_INERTIA)),float(geometry.inertia)),"live native inertia is actual Rapier inertia")
			check(absf(float(after_force.aerodynamic_torque)-float(before_force.aerodynamic_torque))>1.0,"live geometry change immediately changes actual aerodynamic torque")
			# Accounting oracle: if the removed parcels inherit the pre-cut rigid
			# velocity field, remaining body + parcels conserve linear and angular
			# momentum. Parcels remain in the actual native ownership outbox here;
			# this is not a claim about later at-rest cellular World deposition.
			var old_momentum: Vector2 = Vector2(before.velocity)*float(before.mass)
			var new_momentum: Vector2 = Vector2(current.velocity)*float(current.mass)
			var old_radius: Vector2 = Vector2(before.center_of_mass).rotated(float(before.angle))
			var new_radius: Vector2 = Vector2(current.center_of_mass).rotated(float(current.angle))
			var old_angular: float = float(before.inertia)*float(before.angular_velocity)+old_radius.cross(old_momentum)
			var new_angular: float = float(current.inertia)*float(current.angular_velocity)+new_radius.cross(new_momentum)
			var removed_mass := 0.0
			for parcel: Dictionary in structure.pending_parcels(64):
				var mass: float = float(parcel.mass)
				var point: Vector2 = parcel.local_position
				var momentum: Vector2 = material_point_velocity(before,point)*mass
				removed_mass += mass
				new_momentum += momentum
				new_angular += point.rotated(float(before.angle)).cross(momentum)+mass*float(before.angular_velocity)/6.0
			var linear_error: float = old_momentum.distance_to(new_momentum)
			var angular_error: float = absf(old_angular-new_angular)
			check(absf(float(before.mass)-float(current.mass)-removed_mass)<0.000001,"native outbox accounts for every removed unit of mass")
			check(linear_error<0.001,"rigid-field momentum accounting closes after live cut")
			check(angular_error<0.005,"rigid-field angular momentum accounting includes cell spin inertia")
			change = {"at_tick":tick,"before":before,"after":current.duplicate(true),"force_before":before_force,
				"force_after":after_force,"removed_cells":removed.changed_cells,"removed_mass":removed_mass,
				"collider_count":body.get_child_count(),"point_velocity_error":maximum_error,
				"linear_momentum_error":linear_error,"angular_momentum_error":angular_error,
				"momentum_scope":"remaining rigid body and pending parcels assigned pre-cut material-point velocity; not at-rest World transfer"}
		var force := model.advance(current,controls,field,DT,structure.mechanical_state())
		check(force.valid,"live edited geometry produces admitted forces")
		if compound:
			var pump: bool = bool(controls.get("pump",false))
			var unweight: bool = bool(controls.get("unweight",false))
			var multiplier: float = 2.0 if pump and not unweight else (0.2 if unweight and not pump else 1.0)
			check(absf(float(force.gravity_multiplier)-multiplier)<0.000001,
				"compound loading uses exact local gravity multiplier")
			check(absf(body.mass-expected_material_mass)<0.000001 and float(force.mass)==body.mass
				and float(force.inertia)==body.inertia,"compound controls preserve actual native inertial properties")
			check((Vector2(force.total_force)-Vector2(force.gravity_modifier)).length()<=body.mass*float(profile.max_acceleration)+0.01
				and absf(float(force.total_torque))<=body.inertia*float(profile.max_angular_acceleration)+0.01,
				"compound material/weather actuation remains within physical acceleration bounds")
			observed.boost = bool(observed.boost) or bool(force.boost_active)
			observed.pump = bool(observed.pump) or (pump and not unweight)
			observed.unweight = bool(observed.unweight) or (unweight and not pump)
			observed.both = bool(observed.both) or (pump and unweight)
			observed.brace = bool(observed.brace) or bool(controls.get("brace",false))
			if tick==180:
				observed.cut_during_boost_and_pump = bool(force.boost_active) and pump
				change["applied_force_at_cut"]=force.duplicate(true)
				change["atmosphere_at_cut"]=field.duplicate(true)
				change["controls_at_cut"]=controls.duplicate(true)
		var expected_velocity: Vector2 = Vector2(current.velocity)+(Vector2(force.total_force)/body.mass+Vector2(0.0,156.0))*DT
		var expected_omega: float = float(current.angular_velocity)+float(force.total_torque)/body.inertia*DT
		PhysicsServer2D.body_set_constant_force(body.get_rid(),force.total_force)
		PhysicsServer2D.body_set_constant_torque(body.get_rid(),force.total_torque)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_step",root_owner.get_world_2d().space,DT)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_flush_queries",root_owner.get_world_2d().space)
		PhysicsServer2D.body_set_constant_force(body.get_rid(),Vector2.ZERO)
		PhysicsServer2D.body_set_constant_torque(body.get_rid(),0.0)
		current = observe(body)
		check(Vector2(current.position).is_finite() and Vector2(current.velocity).is_finite()
			and is_finite(float(current.angular_velocity)),"physical motion remains finite through live geometry change")
		maximum_omega = maxf(maximum_omega,absf(float(current.angular_velocity)))
		maximum_speed = maxf(maximum_speed,Vector2(current.velocity).length())
		if compound:
			maximum_linear_step_error = maxf(maximum_linear_step_error,Vector2(current.velocity).distance_to(expected_velocity))
			maximum_angular_step_error = maxf(maximum_angular_step_error,absf(float(current.angular_velocity)-expected_omega))
		if tick%60==59 or tick in [180,201,240,480,540,600,620,720,750]:
			trace.append({"tick":tick+1,"state":current.duplicate(true),"lift":force.lift,"aero_torque":force.aerodynamic_torque,
				"thrust":force.thrust,"gravity_multiplier":force.gravity_multiplier,"boost_active":force.boost_active,
				"controls":controls,"wind":field.wind,"density":field.density})
	if compound:
		for event: String in observed:check(bool(observed[event]),"compound physical witness exercised "+event)
		check(wind_changes>800,"compound material flight samples changing seeded storm throughout")
		check(maximum_linear_step_error<0.002 and maximum_angular_step_error<0.001,
			"actual compound force steps agree with current F*dt/m and torque*dt/I after material change")
		var ledger: Dictionary=structure.snapshot()
		check(int(ledger.pending_material_cells)==33 and absf(float(ledger.mass_balance_error))<0.000001,
			"compound forces do not duplicate or discard cut native material")
	var result := {"case":"compound_geometry_wind_lab" if lab_wind else ("compound_geometry_controls_storm" if compound else "live_wing_removal"),"steps":900,"semantic_seconds":15.0,"change":change,
		"end":current,"trace":trace,"max_angular_speed":maximum_omega,"max_speed":maximum_speed,"geometry_rebuilds":structure.mechanical_state().geometry_rebuilds,
		"controls_observed":observed if compound else {},"wind_changes":wind_changes,
		"maximum_linear_step_error":maximum_linear_step_error,"maximum_angular_step_error":maximum_angular_step_error,
		"atmosphere_configuration":weather if compound else {},"flight_configuration":profile}
	check(int(result.geometry_rebuilds)==2,"mid-flight edit causes one bounded geometry cache revision")
	body.free()
	return result

func test_native_control_proxy() -> void:
	var structure: RefCounted = structure_fixture()
	var before: Dictionary = structure.mechanical_state()
	check(before.get("control_authority", -1.0) == 1.0, "intact native tail retains baseline authority")
	var change: Dictionary = structure.remove_rect(Rect2i(4,4,3,4))
	var after: Dictionary = structure.mechanical_state()
	check(change.accepted and change.changed_cells == 12 and after.control_authority == 0.5,
		"actual half-tail removal changes native occupancy control proxy")
	check(float(after.mass) < float(before.mass) and float(after.inertia) != float(before.inertia),
		"native control damage also changes material mass and inertia")
	check(int(after.pending_material_cells) == 12 and absf(float(after.mass_balance_error)) < 0.000001,
		"control damage retains removed matter in existing native custody")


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
	test_native_control_proxy()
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
	await process_frame
	var live := live_geometry_change()
	await process_frame
	var compound := live_geometry_change(true)
	await process_frame
	var lab_compound := live_geometry_change(true, true)
	cases = [intact, damaged, live, compound, lab_compound]
	root_owner.free()
	var report: Dictionary = {"suite": "pixelflyers_native_material_flight", "engine": Engine.get_version_info().string,
		"physics_engine": "Rapier2D", "assertions": assertions, "failures": failures, "passed": failures.is_empty(), "cases": cases,
		"scope": "actual native aircraft cells and Rapier flight; no main native cellular World or rendered Workbench",
		"flight_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/flight_model.gd"),
		"structure_adapter_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/aircraft_structure.gd"),
		"atmosphere_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/atmosphere.gd"),
		"wind_lab_source_sha256": FileAccess.get_sha256("res://scripts/atmosphere_lab/wind_field.gd"),
		"mass_sync_source_sha256": FileAccess.get_sha256("res://scripts/pixelflyers/mass_properties_sync.gd"),
		"test_source_sha256": FileAccess.get_sha256("res://tests/pixelflyers/test_material_flight.gd"),
		"native_runtime_sha256": FileAccess.get_sha256("res://addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"))}
	report = json_value(report)
	var output_path: String = OS.get_environment("PIXELFLYERS_FLIGHT_REPORT")
	if not output_path.is_empty():
		var file = FileAccess.open(output_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "\t"))
	print("PIXELFLYERS_MATERIAL_FLIGHT_REPORT=" + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
