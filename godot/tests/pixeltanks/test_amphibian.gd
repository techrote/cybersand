extends SceneTree
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Worlds = preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
const Course = preload("res://scripts/pixeltanks/pixeltanks_amphibious_course.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
var checks: int = 0
var failures: Array[String] = []
var semantic_ticks: int = 0
var samples: Array = []

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("AMPHIBIAN: " + label)

func step(runtime: Node, input: Dictionary) -> bool:
	var before: int = runtime.tick
	runtime.step(input, true)
	semantic_ticks += runtime.tick - before
	if runtime.failed or runtime.tick != before + 1:
		check(false, "admitted native/Rapier step: " + runtime.last_error)
		return false
	return true

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	var extent := Vector2i(1024, 512)
	check(runtime.configure({"vehicle": "amphibian", "architecture": "sampled",
		"environment": "amphibious", "extent": extent, "workers": 1}), "experimental amphibian runtime constructs")
	if not runtime.active() or runtime.failed:
		_finish(runtime, started, {})
		return
	var course: Dictionary = Course.definition(extent)
	check(str(runtime.environment.id) == "amphibious", "product and qualification use the same native course")
	var initial_water: Dictionary = runtime.world.water_experiment_observation(Vector2i.ZERO, extent)
	check(int(initial_water.get("water_integer", 0)) > 0, "native fixture has conserved water inventory")
	for index: int in range(180):
		if not step(runtime, {}): break
	var dry: Dictionary = runtime.observation()
	var water: Dictionary = dry.vehicle.get("water", {})
	check(bool(water.get("accepted", false)), "native hydromechanical response is actually admitted")
	check(absf(float(water.get("thrust_force", 0.0))) < 0.0001 and float(water.get("wet_area", 0.0)) < 0.001, "dry departure receives no fluid thrust or buoyancy")

	var floating_ticks: int = 0
	var partial_ticks: int = 0
	var thrust_ticks: int = 0
	var returned_ticks: int = 0
	var first_wet: int = -1
	var first_floating: int = -1
	var first_return: int = -1
	var dry_thrust_peak: float = 0.0
	var floating_y_sum: float = 0.0
	var largest_angle: float = 0.0
	var finite: bool = true
	var input_phase: int = 0
	var phase_ticks: int = 0
	var mass_unchanged: bool = true
	var fluid_gravity_fixed: bool = true
	var final: Dictionary = dry
	for index: int in range(6000):
		var control: Dictionary = {"drive": 1.0}
		if input_phase == 0 and floating_ticks >= 120:
			input_phase = 1
			phase_ticks = 0
		if input_phase == 1: control["pump"] = true
		if input_phase == 2: control["unweight"] = true
		if not step(runtime, control): break
		final = runtime.observation()
		var vehicle: Dictionary = final.vehicle
		water = vehicle.get("water", {})
		var position: Vector2 = vehicle.position
		var wet_area: float = float(water.get("wet_area", 0.0))
		var area: float = float(water.get("area", 1.0))
		var thrust: float = float(water.get("thrust_force", 0.0))
		var wetness: float = float(water.get("propulsor_wetness", 0.0))
		var contacts: int = int(vehicle.contact_count)
		largest_angle = maxf(largest_angle, absf(float(vehicle.rotation)))
		finite = finite and position.is_finite() and Vector2(vehicle.linear_velocity).is_finite() and is_finite(float(vehicle.angular_velocity))
		if not finite: break
		mass_unchanged = mass_unchanged and is_equal_approx(float(vehicle.chassis_mass), float(dry.vehicle.chassis_mass))
		fluid_gravity_fixed = fluid_gravity_fixed and is_equal_approx(float(water.get("fluid_gravity", 0.0)), 156.0)
		if wetness <= 0.0: dry_thrust_peak = maxf(dry_thrust_peak, absf(thrust))
		if absf(thrust) > 0.001: thrust_ticks += 1
		if wet_area > 0.01 and wet_area < area - 0.01: partial_ticks += 1
		if wet_area > 0.01 and first_wet < 0: first_wet = runtime.tick
		if contacts == 0 and wet_area > 0.01 and Vector2(water.get("buoyancy_impulse", Vector2.ZERO)).y < 0.0 and absf(Vector2(vehicle.linear_velocity).y) < 5.0 and position.y < float(course.course.water_surface) + 10.0:
			floating_ticks += 1
			floating_y_sum += position.y
			if first_floating < 0: first_floating = runtime.tick
		if position.x > float(course.course.dry_return) + 30.0 and wet_area < 0.001 and contacts >= 2:
			returned_ticks += 1
			if first_return < 0: first_return = runtime.tick
		if index % 100 == 0 and samples.size() < 64:
			samples.append([runtime.tick, position.x, position.y, wet_area, contacts, thrust, vehicle.linear_velocity.y])
		if input_phase in [1, 2]:
			phase_ticks += 1
			if phase_ticks >= 30:
				input_phase += 1
				phase_ticks = 0
		if returned_ticks >= 30: break

	var final_water: Dictionary = runtime.world.water_experiment_observation(Vector2i.ZERO, extent)
	check(not runtime.failed and finite, "all native-coupled vehicle states remain finite")
	check(partial_ticks >= 60, "progressive partial immersion is observed")
	check(floating_ticks >= 120, "actual buoyancy sustains at least two seconds without terrain support near water surface")
	check(thrust_ticks >= 60, "actual native wet probe enables sustained water propulsion")
	check(dry_thrust_peak < 0.0001, "dry native probe never produces water thrust")
	check(returned_ticks >= 30, "vehicle leaves water and regains dry tracked support")
	check(mass_unchanged and input_phase == 3, "Pump and Unweight execute afloat without changing inertial mass")
	check(fluid_gravity_fixed, "effective vehicle loading does not alter fluid gravity")
	check(int(initial_water.water_integer) == int(final_water.get("water_integer", -1)), "complete native water inventory conserved across entry, flotation and exit")
	check(int(runtime.world.get_tick_index()) == runtime.tick, "native and Rapier semantic boundary stays aligned")

	var lifecycle: Dictionary = _hydro_lifecycle(runtime, course) if not runtime.failed else {}

	_finish(runtime, started, {"initial_water_integer": initial_water.water_integer,
		"final_water_integer": final_water.get("water_integer", -1), "partial_immersion_ticks": partial_ticks,
		"supported_floating_ticks": floating_ticks, "wet_thrust_ticks": thrust_ticks,
		"dry_return_ticks": returned_ticks, "dry_thrust_peak": dry_thrust_peak,
		"first_wet_tick": first_wet, "first_floating_tick": first_floating, "first_return_tick": first_return,
		"mean_supported_y": floating_y_sum / float(maxi(1, floating_ticks)),
		"water_surface_y": course.course.water_surface, "bottom_y": course.course.bottom,
		"maximum_pitch_radians": largest_angle, "final_position": str(final.get("position", Vector2.ZERO)),
		"course": course.course, "last_error": runtime.last_error, "input_phase": input_phase,
		"lifecycle": lifecycle,
		"scope": "actual native World and Rapier; ordinary product course/runtime; no transform driving"})

func _finish(runtime: Node, started: int, result: Dictionary) -> void:
	if is_instance_valid(runtime):
		runtime.close()
		runtime.free()
	var report: Dictionary = {"schema": 1, "checks": checks, "failures": failures,
		"semantic_ticks": semantic_ticks, "wall_seconds": float(Time.get_ticks_usec() - started) / 1000000.0,
		"result": result, "sample_columns": ["tick", "x", "y", "wet_area", "ground_contacts", "water_thrust", "vertical_speed"],
		"samples": samples, "backend": ProjectSettings.get_setting("physics/2d/physics_engine", ""),
		"physical_owner_qualified": false}
	print("PIXELTANKS_AMPHIBIAN_RESULT " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _hydro_lifecycle(runtime: Node, course: Dictionary) -> Dictionary:
	# Actual native receipts are retired through the ordinary product pathways.
	var saved_water: int = int(runtime.world.water_experiment_observation(Vector2i.ZERO, runtime.config.extent).water_integer)
	var packet: Dictionary = runtime.world.workbench_coupling_results().duplicate(true)
	var first_receipt: Dictionary = runtime.bridge.hydromechanics_receipt(0)
	var first_session: int = int(first_receipt.get("session", -1))
	var velocity: Vector2 = runtime.observation().velocity
	check(not runtime.vehicle.apply_water_drive({"drive": 1.0}, Runtime.DT, first_receipt), "already consumed native hydro receipt cannot repeat propulsion")
	check(Vector2(runtime.observation().velocity) == velocity, "receipt replay gives no second impulse")
	var last_snapshot: int = int(runtime.bridge.last_application.get("snapshot", 0))
	runtime.bridge.apply_packet(last_snapshot, packet)
	check(not bool(runtime.bridge.last_application.get("accepted", false)) and runtime.bridge.hydromechanics_receipt(0).is_empty(), "duplicate native packet retires visible hydro authority")
	if not step(runtime, {}): return {}
	var old_bridge: RefCounted = runtime.bridge
	var before_bodies: int = int(runtime.observation().body_count)
	check(runtime.vehicle.set_ballast(2.0), "hydro vehicle accepts actual ballast for release witness")
	if not step(runtime, {"drop_weight": true}): return {}
	var after_release: Dictionary = runtime.observation()
	var released_session: int = int(after_release.vehicle.water.get("session", -1))
	check(int(after_release.body_count) == before_bodies + 1 and released_session > first_session, "Drop Weight rebuilds hydro owner map under a new session")
	old_bridge.apply_packet(last_snapshot + 1, packet)
	check(not bool(old_bridge.last_application.get("accepted", false)) and old_bridge.hydromechanics_receipt(0).is_empty(), "retired bridge cannot resurrect its fluid receipt")
	runtime.bridge.apply_packet(999999, packet)
	check(not bool(runtime.bridge.last_application.get("accepted", false)) and runtime.bridge.hydromechanics_receipt(0).is_empty(), "new Drop Weight bridge refuses old-session fluid packet")
	if not step(runtime, {}): return {}
	check(runtime.spawn_vehicle(Definitions.entry("amphibian"), Vector2(course.spawn)), "second amphibian spawns through bounded fleet")
	if runtime.failed or runtime.fleet.size() < 2: return {}
	if not step(runtime, {}): return {}
	var fleet_water: Array[Dictionary] = []
	for member: Dictionary in runtime.fleet:
		fleet_water.append(member.vehicle.refresh_observation().get("water", {}))
	check(bool(fleet_water[0].get("accepted", false)) and bool(fleet_water[1].get("accepted", false)), "both current lead-body indices receive their native hydro receipts")
	check(Vector2(fleet_water[0].propulsor_world).distance_to(Vector2(fleet_water[1].propulsor_world)) > 50.0, "fleet water receipts drive their own physical propulsor mounts")
	check(int(fleet_water[0].session) == int(fleet_water[1].session) and int(fleet_water[0].session) > released_session, "fleet construction creates one fresh shared response session")
	runtime.select_vehicle(0)
	var capture: Dictionary = runtime.capture_state()
	check(bool(capture.get("ok", false)), "amphibian fleet and released payload save native continuation")
	if not bool(capture.get("ok", false)): return {}
	packet = runtime.world.workbench_coupling_results().duplicate(true)
	var saved_session: int = int(fleet_water[0].session)
	check(runtime.restore_state(capture), "fresh native owner reopens amphibian fleet continuation")
	if runtime.failed or not runtime.active(): return {}
	check(runtime.bridge.hydromechanics_receipt(0).is_empty(), "save/reopen does not persist transient fluid authority")
	runtime.bridge.apply_packet(999999, packet)
	check(not bool(runtime.bridge.last_application.get("accepted", false)), "reopened bridge refuses pre-save fluid packet")
	if not step(runtime, {}): return {}
	var restored: Dictionary = runtime.observation()
	var restored_session: int = int(restored.vehicle.water.get("session", -1))
	check(restored_session > saved_session and bool(restored.vehicle.water.get("accepted", false)), "fresh native hydro response resumes after reopen")
	check(is_equal_approx(float(restored.vehicle.effective_gravity_multiplier), 1.0), "reopen leaves Pump and Unweight released")
	var final_water: int = int(runtime.world.water_experiment_observation(Vector2i.ZERO, runtime.config.extent).water_integer)
	check(final_water == saved_water, "native water conserved through release, fleet creation and reopen")
	return {"first_session": first_session, "released_session": released_session,
		"fleet_session": saved_session, "restored_session": restored_session,
		"bodies_before_release": before_bodies, "bodies_after_release": after_release.body_count,
		"fleet_count": runtime.fleet.size(), "water_integer_before": saved_water,
		"water_integer_after": final_water, "last_error": runtime.last_error}
