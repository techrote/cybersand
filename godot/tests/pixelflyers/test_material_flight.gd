extends SceneTree
# Native cells -> occupied aerodynamic region/centroid -> actual Rapier motion.
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const MassSync = preload("res://scripts/pixelflyers/mass_properties_sync.gd")
const Catalogue = preload("res://scripts/pixelflyers/catalogue.gd")
const WindLab = preload("res://scripts/atmosphere_lab/wind_field.gd")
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

func replace_native_geometry(body: RigidBody2D, geometry: Dictionary) -> Dictionary:
	var before: Dictionary = observe(body)
	var corrected: Vector2 = Structure.velocity_after_com_shift(before.velocity, float(before.angular_velocity),
		float(before.angle), before.center_of_mass, geometry.center_of_mass)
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
	check(MassSync.synchronize(body), "topology mutation publishes current mass/inertia before first force")
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, corrected)
	return observe(body)


func step_native_flight(body: RigidBody2D, forces: Dictionary) -> Dictionary:
	var before: Dictionary = observe(body)
	var expected_velocity: Vector2 = Vector2(before.velocity) + (Vector2(forces.total_force) / float(before.mass) + Vector2(0.0,156.0)) * DT
	var expected_omega: float = float(before.angular_velocity) + float(forces.total_torque) / float(before.inertia) * DT
	PhysicsServer2D.body_set_constant_force(body.get_rid(), forces.total_force)
	PhysicsServer2D.body_set_constant_torque(body.get_rid(), forces.total_torque)
	ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_step", root_owner.get_world_2d().space, DT)
	ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_flush_queries", root_owner.get_world_2d().space)
	PhysicsServer2D.body_set_constant_force(body.get_rid(), Vector2.ZERO)
	PhysicsServer2D.body_set_constant_torque(body.get_rid(), 0.0)
	var after: Dictionary = observe(body)
	check(Vector2(after.position).is_finite() and Vector2(after.velocity).is_finite() and is_finite(float(after.angular_velocity)),
		"native functional damage retains finite actual Rapier motion")
	check(Vector2(after.velocity).distance_to(expected_velocity) < 0.002 and absf(float(after.angular_velocity) - expected_omega) < 0.001,
		"native topology force uses current actual inverse mass/inertia on first step")
	return after


func topology_flight_case(label: String, cut: Rect2i) -> Dictionary:
	var authored: Dictionary = Catalogue.initial_state("pxf_albatross")
	var structure := Structure.new()
	check(structure.restore(authored.structure).accepted, "catalogue topology restores for " + label)
	var intact: Dictionary = structure.snapshot()
	check(bool(intact.get("support_topology", false)), "catalogue has actual authored native topology")
	var body: RigidBody2D = body_fixture(intact)
	var model := Flight.new()
	check(model.configure(authored.flight), "retained catalogue flight profile for " + label)
	var controls: Dictionary = {"thrust": 0.7, "torque": 0.4, "trim": -0.2}
	var field: Dictionary = {"valid": true, "wind": Vector2(12.0, -8.0), "density": 1.0}
	var before: Dictionary = observe(body)
	var before_force: Dictionary = model.advance(before, controls, field, DT, structure.mechanical_state())
	var mutation: Dictionary = structure.remove_rect(cut)
	check(mutation.accepted and int(mutation.changed_cells) > 0, "controlled edit removes actual native cells for " + label)
	var geometry: Dictionary = structure.snapshot()
	var mechanical: Dictionary = structure.mechanical_state()
	var current: Dictionary = replace_native_geometry(body, geometry)
	check(float(current.mass) < float(before.mass) and float(current.inertia) != float(before.inertia),
		"topology edit changes actual physical mass and inertia for " + label)
	check(mechanical.control_authority_source == "native_support_topology", "forces consume native support observations")
	# Diagnostic reset supplies equal actuator state for the matched pre/post
	# edit comparison without advancing the actual body twice.
	model.configure(authored.flight)
	var after_force: Dictionary = model.advance(current, controls, field, DT, mechanical)
	check(before_force.valid and after_force.valid, "actual support values form an admitted flight packet")
	match label:
		"linkage_cut":
			check(mechanical.aerodynamic_surfaces[1].area_fraction == 1.0 and mechanical.aerodynamic_surfaces[1].root_connected
				and float(mechanical.aerodynamic_surfaces[1].supported_fraction) > 0.0,
				"cut linkage leaves all tail material, structural root and passive supported area")
			check(mechanical.control_authority == 0.0 and before_force.steering_torque != 0.0 and after_force.steering_torque == 0.0,
				"native linkage cut removes actual commanded torque without deleting the tail")
		"tail_spar_cut":
			check(mechanical.aerodynamic_surfaces[1].area_fraction == 1.0 and mechanical.aerodynamic_surfaces[1].attached_fraction == 1.0,
				"skin bridge keeps visibly complete tail attached after spar cut")
			check(not mechanical.aerodynamic_surfaces[1].root_connected and after_force.surfaces[1].lift == Vector2.ZERO
				and Vector2(after_force.surfaces[1].drag).length() > 0.0, "unsupported attached tail loses lift but retains actual drag")
		"engine_support_cut":
			check(mechanical.propulsion_fraction == 0.0 and Vector2(before_force.thrust).length() > 0.0
				and after_force.thrust == Vector2.ZERO and not after_force.powered, "disconnected native engine loses actual propulsion")
		"partial_engine_loss":
			check(float(mechanical.propulsion_fraction) > 0.0 and float(mechanical.propulsion_fraction) < 1.0,
				"partial native engine loss retains intermediate supported propulsion")
			check(Vector2(after_force.thrust).length() > 0.0 and Vector2(after_force.thrust).length() < Vector2(before_force.thrust).length(),
				"partial engine loss produces intermediate actual thrust")
	var after: Dictionary = step_native_flight(body, after_force)
	var replay := Structure.new()
	check(replay.restore(structure.export_state()).accepted, "damaged native topology reconstructs for " + label)
	check(replay.mechanical_state().aerodynamic_surfaces == mechanical.aerodynamic_surfaces
		and replay.mechanical_state().control_authority == mechanical.control_authority
		and replay.mechanical_state().propulsion_fraction == mechanical.propulsion_fraction,
		"semantic reconstruction preserves actual functional damage without healing")
	check(int(geometry.cell_balance_error) == 0 and absf(float(geometry.mass_balance_error)) < 0.000001
		and int(geometry.pending_material_cells) == int(mutation.changed_cells), "functional damage retains exclusive native matter custody")
	var result: Dictionary = {"case": label, "removed_cells": mutation.changed_cells, "before": before, "after": after,
		"forces_before": before_force, "forces_after": after_force, "mechanical": mechanical,
		"scope": "actual native catalogue topology, same authored force profile and real Rapier step; no cellular World or fragment adoption"}
	body.free()
	return result


func recoverable_native_damage() -> Dictionary:
	var authored: Dictionary = Catalogue.initial_state("pxf_albatross")
	var structure := Structure.new()
	check(structure.restore(authored.structure).accepted, "recoverable aircraft restores real structure")
	var body: RigidBody2D = body_fixture(structure.snapshot())
	var model := Flight.new()
	check(model.configure(authored.flight), "recoverable aircraft retains stock authored flight coefficients")
	var field: Dictionary = {"valid": true, "wind": Vector2(8.0, -6.0), "density": 1.0}
	var trace: Array = []
	var edits: Array = []
	var peak_angle: float = 0.0
	var peak_omega: float = 0.0
	var current: Dictionary = observe(body)
	for tick: int in range(900):
		if tick in [120, 240]:
			var before: Dictionary = structure.snapshot()
			var cut := Rect2i(29 if tick == 120 else 33, 8, 3, 1)
			var mutation: Dictionary = structure.remove_rect(cut)
			check(mutation.accepted and int(mutation.changed_cells) == 3, "progressive damage removes three real wing skin cells")
			var after: Dictionary = structure.snapshot()
			current = replace_native_geometry(body, after)
			edits.append({"tick": tick, "before_mass": before.mass, "after_mass": after.mass,
				"wing_supported_fraction": structure.mechanical_state().aerodynamic_surfaces[0].supported_fraction})
		var controls: Dictionary = {"thrust": 0.5, "assistance": "attitude", "trim": -0.1}
		var forces: Dictionary = model.advance(current, controls, field, DT, structure.mechanical_state())
		check(forces.valid and forces.control_authority > 0.0, "partially damaged airframe retains real controllable flight")
		current = step_native_flight(body, forces)
		peak_angle = maxf(peak_angle, absf(wrapf(float(current.angle) + 0.1, -PI, PI)))
		peak_omega = maxf(peak_omega, absf(float(current.angular_velocity)))
		if tick % 120 == 119:
			trace.append({"tick": tick + 1, "state": current.duplicate(true), "forces": forces.duplicate(true)})
	var final: Dictionary = structure.mechanical_state()
	check(Vector2(current.position).x > 1000.0 and peak_angle < 0.6 and peak_omega < 2.0,
		"damaged aircraft sustains substantial controlled forward flight using bounded assistance forces")
	check(edits.size() == 2 and float(edits[1].wing_supported_fraction) < float(edits[0].wing_supported_fraction)
		and float(edits[0].wing_supported_fraction) < 1.0, "progressive native surface loss produces distinct intermediate aerodynamic states")
	check(int(final.pending_material_cells) == 6 and absf(float(final.mass_balance_error)) < 0.000001,
		"recoverable flight retains all six removed material cells")
	var result: Dictionary = {"case": "recoverable_progressive_wing_damage", "steps": 900, "semantic_seconds": 15.0,
		"edits": edits, "end": current, "peak_target_angle_error": peak_angle, "peak_angular_speed": peak_omega,
		"trace": trace, "mechanical": final,
		"scope": "actual stock ALBATROSS coefficients, two native edits, bounded attitude-assistance forces; no orientation/velocity override, landing or owner flight-feel claim"}
	body.free()
	return result


func native_glide_weather(label: String) -> Dictionary:
	var authored: Dictionary = Catalogue.initial_state("pxf_zephyr")
	var structure := Structure.new()
	check(structure.restore(authored.structure).accepted, "stock native ZEPHYR restores for " + label)
	var body: RigidBody2D = body_fixture(structure.snapshot())
	var frame_wind: float = -20.0 if label == "headwind" else (20.0 if label == "tailwind" else 0.0)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(float(Catalogue.record("pxf_zephyr").speed) + frame_wind, 0.0))
	var model := Flight.new()
	check(model.configure(authored.flight), "stock ZEPHYR flight profile retained for " + label)
	var field := Atmosphere.new()
	var weather: Dictionary = Atmosphere.preset("lab_clear", Vector2(4096.0, 2048.0))
	weather.reference_y = 100.0
	weather.minimum_density = 1.0
	weather.density_scale_height = 1000000.0
	weather.wind = [frame_wind, 0.0]
	if label in ["thermal", "downdraft"]:
		weather.lab_primitives = [WindLab.make_primitive(label, Vector2(1100.0, 400.0), Vector2(1100.0, 1200.0), 65.0, label)]
	elif label == "finite_gust":
		var gust: Dictionary = WindLab.make_primitive("gust", Vector2(900.0, 200.0), Vector2(450.0, 600.0), 45.0, "traversed_gust")
		gust.direction = [-1.0, 0.0]
		gust.propagation = [-30.0, 0.0]
		gust.lifetime_ticks = 180
		weather.lab_primitives = [gust]
	check(field.configure(weather), "coherent weather fixture admits for " + label)
	var trace: Array = []
	var atmosphere_times: Array[int] = []
	var force_times: Array[int] = []
	var max_wind: float = 0.0
	var max_local_difference: float = 0.0
	var peak_angle_error: float = 0.0
	var current: Dictionary = observe(body)
	var initial: Dictionary = current.duplicate(true)
	var forces: Dictionary = {}
	var sampled: Dictionary = {}
	for tick: int in range(600):
		var atmosphere_start: int = Time.get_ticks_usec()
		var world_com: Vector2 = Vector2(current.position) + Vector2(current.center_of_mass).rotated(float(current.angle))
		sampled = field.sample(world_com, tick * DT)
		sampled["surface_samples"] = []
		for point: Dictionary in model.sampling_points(current, structure.mechanical_state()):
			var local: Dictionary = field.sample(point.position, tick * DT)
			local["id"] = point.id
			sampled.surface_samples.append(local)
		atmosphere_times.append(Time.get_ticks_usec() - atmosphere_start)
		check(sampled.surface_samples.size() == 2, "stock distributed glider queries exactly two aerodynamic regions")
		forces = model.advance(current, {"glide": true, "assistance": "glide"}, sampled, DT, structure.mechanical_state())
		if tick == 0:
			check(absf(float(forces.airspeed) - float(Catalogue.record("pxf_zephyr").speed)) < 0.001
				or label in ["thermal", "downdraft", "finite_gust"], "constant-wind comparisons start at matched actual airspeed")
		check(forces.valid and forces.thrust == Vector2.ZERO and forces.assistance_force == Vector2.ZERO,
			"weather acts through actual unpowered aerodynamic forces")
		force_times.append(int(forces.aerodynamic_usec))
		max_wind = maxf(max_wind, Vector2(sampled.wind).length())
		max_local_difference = maxf(max_local_difference, Vector2(forces.surfaces[0].wind).distance_to(forces.surfaces[1].wind))
		current = step_native_flight(body, forces)
		peak_angle_error = maxf(peak_angle_error, absf(wrapf(float(current.angle) + 0.1, -PI, PI)))
		if tick % 60 == 59:
			trace.append({"tick": tick + 1, "state": current.duplicate(true), "wind": sampled.wind,
				"lift": forces.lift, "drag": forces.drag, "control_scale": forces.assistance_control_scale})
	check(Vector2(current.position).x > 800.0 and peak_angle_error < 0.7,
		"stock unpowered glider traverses coherent weather with bounded physical attitude")
	if label in ["thermal", "downdraft", "finite_gust"]:
		check(max_wind > 5.0 and max_local_difference > 0.01, "actual trajectory traverses a spatially varying atmospheric structure")
	if label == "finite_gust":
		check(Vector2(sampled.wind).length() < 0.0001, "finite propagated gust has retired by end of flight")
	atmosphere_times.sort()
	force_times.sort()
	var result: Dictionary = {"case": "native_glide_" + label, "steps": 600, "semantic_seconds": 10.0,
		"initial": initial, "end": current, "frame_wind": frame_wind,
		"max_wind": max_wind, "max_surface_wind_difference": max_local_difference,
		"peak_target_angle_error": peak_angle_error, "trace": trace, "weather": weather,
		"atmosphere_and_points_usec": {"p50": atmosphere_times[300], "p95": atmosphere_times[569], "p99": atmosphere_times[593]},
		"force_usec": {"p50": force_times[300], "p95": force_times[569], "p99": force_times[593]},
		"scope": "same stock native ZEPHYR airframe/profile; head/tailwind starts share air-relative velocity, other cases share world velocity; actual donor wind plus torque-only glide assistance; no native World/rendering or owner-PC performance claim"}
	body.free()
	return result


func native_stall_recovery(pitch_down: bool) -> Dictionary:
	var authored: Dictionary = Catalogue.initial_state("pxf_zephyr")
	var structure := Structure.new()
	check(structure.restore(authored.structure).accepted, "stock native glider restores for stall recovery")
	var body: RigidBody2D = body_fixture(structure.snapshot())
	# The fixture sets initial motion only. Every subsequent pose/velocity is
	# produced by actual Rapier integration of the unchanged catalogue forces.
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
		Transform2D(-1.1, Vector2(100.0, 100.0)))
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(145.0, 0.0))
	var model := Flight.new()
	check(model.configure(authored.flight), "stall recovery preserves stock ZEPHYR coefficients")
	var current: Dictionary = observe(body)
	var trace: Array = []
	var first: Dictionary = {}
	var final_stall_steps: int = 0
	var attached_steps: int = 0
	var recovered_at: int = -1
	var peak_omega: float = 0.0
	for tick: int in range(900):
		var controls: Dictionary = {"glide": true, "assistance": "glide",
			"torque": 0.5 if pitch_down and tick < 80 else 0.0}
		var field: Dictionary = {"valid": true, "density": 1.0, "wind": Vector2.ZERO, "surface_samples": []}
		for point: Dictionary in model.sampling_points(current, structure.mechanical_state()):
			field.surface_samples.append({"id": point.id, "wind": Vector2.ZERO, "density": 1.0})
		var forces: Dictionary = model.advance(current, controls, field, DT, structure.mechanical_state())
		check(forces.valid and forces.thrust == Vector2.ZERO and forces.assistance_force == Vector2.ZERO,
			"stall recovery uses only bounded steering, stabilisation and passive aerodynamics")
		if tick == 0:
			first = forces.duplicate(true)
		attached_steps = 0 if bool(forces.surfaces[0].stalled) else attached_steps + 1
		if recovered_at < 0 and attached_steps == 60: recovered_at = tick - 58
		if tick >= 600 and bool(forces.surfaces[0].stalled): final_stall_steps += 1
		current = step_native_flight(body, forces)
		peak_omega = maxf(peak_omega, absf(float(current.angular_velocity)))
		if tick % 60 == 59:
			trace.append({"tick": tick + 1, "state": current.duplicate(true), "main_wing_alpha": forces.surfaces[0].alpha,
				"stalled": forces.surfaces[0].stalled, "lift": forces.lift, "drag": forces.drag})
	check(bool(first.surfaces[0].stalled) and float(first.surfaces[0].stall_blend) == 1.0,
		"recovery begins with actual fully separated-flow main-wing forces")
	check(recovered_at > 0 and recovered_at < 240 and final_stall_steps == 0 and peak_omega < 4.0,
		"stock native glider returns to sustained attached flow without kinematic intervention")
	var ledger: Dictionary = structure.mechanical_state()
	check(int(ledger.pending_material_cells) == 0 and absf(float(ledger.mass_balance_error)) < 0.000001,
		"stall manoeuvre preserves actual structural material custody")
	var result: Dictionary = {"case": "native_stall_pitch_down" if pitch_down else "native_stall_target_held",
		"steps": 900, "semantic_seconds": 15.0, "first_forces": first,
		"pitch_command": {"torque": 0.5 if pitch_down else 0.0, "steps": 80 if pitch_down else 0},
		"sustained_recovery_start_step": recovered_at, "final_stall_steps": final_stall_steps,
		"peak_angular_speed": peak_omega, "end": current, "trace": trace,
		"scope": "matched actual stock native ZEPHYR at initial 1.07-rad main-wing incidence; bounded pilot pitch input and optional glide torque, no thrust or pose/velocity override after initialization; both cases can naturally recover"}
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
	for specimen: Dictionary in [
		{"id": "linkage_cut", "cut": Rect2i(12,13,1,1)},
		{"id": "tail_spar_cut", "cut": Rect2i(8,12,1,1)},
		{"id": "engine_support_cut", "cut": Rect2i(36,11,1,4)},
		{"id": "partial_engine_loss", "cut": Rect2i(41,11,3,1)}]:
		await process_frame
		cases.append(topology_flight_case(specimen.id, specimen.cut))
	await process_frame
	cases.append(recoverable_native_damage())
	var glide_weather: Dictionary = {}
	for label: String in ["calm", "thermal", "downdraft", "finite_gust", "headwind", "tailwind"]:
		await process_frame
		glide_weather[label] = native_glide_weather(label)
		cases.append(glide_weather[label])
	check(Vector2(glide_weather.thermal.end.position).y < Vector2(glide_weather.calm.end.position).y - 100.0,
		"coherent thermal improves actual stock-glider altitude versus matched calm route")
	check(Vector2(glide_weather.downdraft.end.position).y > Vector2(glide_weather.calm.end.position).y + 100.0,
		"coherent downdraft worsens actual stock-glider altitude versus matched calm route")
	check(Vector2(glide_weather.finite_gust.end.position).distance_to(glide_weather.calm.end.position) > 10.0,
		"finite gust leaves an observable physical trajectory consequence after retiring")
	for label: String in ["headwind", "tailwind"]:
		var windy: Dictionary = glide_weather[label]
		var expected: Vector2 = Vector2(glide_weather.calm.end.position) + Vector2(float(windy.frame_wind) * 10.0, 0.0)
		check(Vector2(windy.end.position).distance_to(expected) < 0.08,
			"matched air-relative flight differs by independently expected wind*time ground displacement")
		check((Vector2(windy.end.velocity) - Vector2(float(windy.frame_wind), 0.0)).distance_to(glide_weather.calm.end.velocity) < 0.01
			and absf(float(windy.end.angle) - float(glide_weather.calm.end.angle)) < 0.0001,
			"constant ambient wind preserves matching air-relative velocity and pitch response")
	await process_frame
	var stall_held: Dictionary = native_stall_recovery(false)
	cases.append(stall_held)
	await process_frame
	var stall_pitch: Dictionary = native_stall_recovery(true)
	cases.append(stall_pitch)
	check(int(stall_pitch.sustained_recovery_start_step) < int(stall_held.sustained_recovery_start_step)
		and Vector2(stall_pitch.end.position).x > Vector2(stall_held.end.position).x + 400.0,
		"bounded nose-down command hastens the tested stall recovery and restores stronger forward glide")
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
