extends "res://tests/pixeltanks/test_mechanogenesis_locomotion.gd"
## Real native beds over a rigid foundation, selected controller and shared bridge.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")

func _run() -> void:
	var original_children: int = root.get_child_count()
	for fixture: Dictionary in [
		{"name": "thin_packed_earth", "material": 56, "depth": 2},
		{"name": "thin_raw_clay", "material": 103, "depth": 2},
		{"name": "packed_snow", "material": 105, "depth": 6},
		{"name": "thin_rammed_earth", "material": 109, "depth": 2},
		{"name": "loaded_sand", "material": 2, "depth": 12, "stock": 2.0, "settled_stop_expected": false},
		{"name": "rigid_ice", "material": 9, "depth": 8},
	]:
		await _bed(fixture)
	for height: int in [8, 12]: await _native_step(height)
	check(root.get_child_count() == original_children and evidence.size() == 8, "all native mobility fixtures complete and retire")
	var sources: Dictionary = {}
	for path: String in ["scripts/pixeltanks/pixeltanks_vehicle.gd", "scripts/pixeltanks/pixeltanks_runtime.gd", "scripts/pixeltanks/pixeltanks_terrain.gd", "scripts/pixeltanks/pixeltanks_vehicle_definition.gd", "track_lab/models/raycast_track.gd", "tests/pixeltanks/test_mechanogenesis_soil_mobility.gd"]:
		sources[path] = FileAccess.get_sha256("res://" + path)
	var report: Dictionary = {"schema_version": 1, "checks": checks, "failures": failures, "coupled_steps": ticks, "godot": Engine.get_version_info(), "source_files_sha256": sources, "observations": evidence, "physical_owner_acceptance": false}
	var output: String = OS.get_environment("CYBERSAND_MECHANOGENESIS_SOIL_MOBILITY_REPORT")
	if not output.is_empty():
		var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
		check(file != null, "native mobility receipt opens")
		if file != null:
			report.checks = checks
			file.store_string(JSON.stringify(report, "\t") + "\n")
			file.close()
	print("MECHANOGENESIS_SOIL_MOBILITY " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _runtime(stock: float = 0.0) -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	var definition: Dictionary = Definitions.entry("scout", "raycast_virtual")
	if stock > 0.0: definition["initial_ballast_mass"] = stock
	check(runtime.configure({"definition": definition, "environment": "open_sandbox", "extent": Vector2i(1024, 512), "workers": 1}), "ordinary native mobility runtime admits")
	if runtime.failed: return runtime
	# Constructor-only authoring; no cell or pose edits during physical progress.
	check(runtime.world.diagnostic_fill_rect(Vector2i.ZERO, Vector2i(1024, 512), 0), "fixture clears native constructor cells")
	check(runtime.world.diagnostic_fill_rect(Vector2i(0, 368), Vector2i(1024, 144), 58), "rigid native foundation owns all support")
	return runtime

func _phase_native(runtime: Node, command: Dictionary, count: int) -> Dictionary:
	var start: Vector2 = runtime.observation().position
	var previous: Vector2 = start
	var tail_speed: float = 0.0
	var valid: bool = true
	var moved: int = 0
	var fitted: int = 0
	var queries: int = 0
	var examined: int = 0
	var peak_pitch: float = 0.0
	var contacts: int = 0
	for index: int in range(count):
		var before: int = runtime.tick
		var physics_before: int = runtime.bridge.manual_step_count()
		var state: Dictionary = runtime.step(command, true)
		ticks += runtime.tick - before
		var soil: Dictionary = state.material.get("terramechanics", {})
		valid = valid and not runtime.failed and runtime.tick == before + 1 and int(state.native_tick) == runtime.tick and runtime.bridge.manual_step_count() == physics_before + 1 and bool(soil.get("ok", false))
		if not valid: break
		valid = valid and int(soil.tick) == before and int(soil.lost_cells) == 0 and int(soil.removed_cells) == int(soil.deposited_cells) and int(soil.removed_cells) <= 48 and int(soil.examined_cells) <= 24576
		valid = valid and Vector2(state.position).is_finite() and is_equal_approx(float(state.vehicle.effective_gravity_multiplier), 1.0)
		moved += int(soil.removed_cells)
		fitted += int(state.vehicle.surface_frame_samples)
		queries = maxi(queries, int(state.vehicle.native_contact_queries))
		examined = maxi(examined, int(soil.examined_cells))
		peak_pitch = maxf(peak_pitch, absf(state.vehicle.rotation))
		contacts += int(state.vehicle.contact_count)
		for row: Dictionary in runtime.vehicle.raycast_contact_rows():
			valid = valid and absf(float(row.traction_applied)) <= float(row.terrain_mu) * float(row.normal_load) + 0.0001
			if not bool(row.contact): valid = valid and is_zero_approx(float(row.normal_load)) and is_zero_approx(float(row.traction_applied))
		if index >= count - 60: tail_speed += Vector2(state.position).distance_to(previous) / DT
		previous = state.position
	return {"distance": previous.x - start.x, "finish": previous, "tail_speed": tail_speed / mini(count, 60), "valid": valid, "moves": moved, "fitted_frames": fitted, "maximum_queries": queries, "maximum_examined": examined, "peak_pitch": peak_pitch, "contacts": contacts, "steps": count}

func _retire(runtime: Node) -> void:
	var ids: Array[int] = []
	for body: RigidBody2D in runtime.vehicle.bodies(): ids.append(body.get_instance_id())
	runtime.close()
	check(not runtime.active() and runtime.fleet.is_empty(), "native mobility runtime closes")
	runtime.free()
	for identity: int in ids: check(not is_instance_id_valid(identity), "native mobility body retires")

func _bed(fixture: Dictionary) -> void:
	var runtime: Node = _runtime(float(fixture.get("stock", 0.0)))
	check(runtime.world.diagnostic_fill_rect(Vector2i(0, 368 - int(fixture.depth)), Vector2i(1024, int(fixture.depth)), int(fixture.material)), "actual existing material bed seeded")
	if int(fixture.material) in [56, 103, 105, 109]:
		check(runtime.world.diagnostic_fill_rect(Vector2i(800, 320), Vector2i(16, 48), int(fixture.material)), "actual hard-soil wall authored")
		check(runtime.world.diagnostic_fill_rect(Vector2i(900, 320), Vector2i(4, 48), int(fixture.material)), "actual narrow hard-soil ledge authored")
	check(runtime._sync_terrain(), "native bed geometry admitted")
	await process_frame
	if int(fixture.material) in [56, 103, 105, 109]: _native_edges(runtime, int(fixture.material))
	var phases: Dictionary = {}
	phases.settle = _phase_native(runtime, {"brake": true}, 180)
	phases.warmup = _phase_native(runtime, {"drive": 0.65}, 30)
	phases.drive = _phase_native(runtime, {"drive": 0.65}, 120)
	phases.stop = _phase_native(runtime, {"brake": true}, 300)
	for phase: Dictionary in phases.values(): check(bool(phase.valid) and int(phase.maximum_queries) <= 12, str(fixture.name) + " exact bounded conservative coupled turns")
	check(float(phases.drive.distance) > 20.0, str(fixture.name) + " actual sustained native-bed locomotion")
	var settled: bool = float(phases.stop.tail_speed) < 0.15
	if bool(fixture.get("settled_stop_expected", true)):
		check(settled, str(fixture.name) + " real completed-pose stopping window")
	else:
		check(not settled and float(phases.stop.tail_speed) < 1.0 and absf(phases.stop.distance) < 2.0, "retained loaded-Sand residual motion stays bounded but misses settled-stop criterion")
	if int(fixture.material) == 9:
		check(int(phases.settle.moves) + int(phases.warmup.moves) + int(phases.drive.moves) + int(phases.stop.moves) == 0, "rigid Ice does not excavate or recover")
	else:
		check(int(phases.settle.moves) + int(phases.warmup.moves) + int(phases.drive.moves) > 0, str(fixture.name) + " native soil actually relocates")
		check(int(phases.drive.fitted_frames) > 0, str(fixture.name) + " actual support frames participate")
	check(is_equal_approx(runtime.vehicle.chassis_body().mass, 3.0 + float(fixture.get("stock", 0.0))), str(fixture.name) + " actual authored load remains owned")
	evidence.append({"case": fixture, "phases": phases, "final_vehicle": runtime.observation().vehicle, "settled_stop_passed": settled})
	print("SOIL_MOBILITY_PROGRESS " + JSON.stringify({"fixture": fixture.name, "distance": phases.drive.distance, "stopped_speed": phases.stop.tail_speed, "failures": failures}))
	_retire(runtime)
	await process_frame

func _native_step(height: int) -> void:
	var runtime: Node = _runtime()
	check(runtime.world.diagnostic_fill_rect(Vector2i(240, 368 - height), Vector2i(96, height), 58), "actual hard native step seeded")
	check(runtime._sync_terrain(), "hard native step geometry admitted")
	await process_frame
	var settle: Dictionary = _phase_native(runtime, {"brake": true}, 180)
	var result: Dictionary = _phase_native(runtime, {"drive": 0.7}, 720)
	check(bool(settle.valid) and bool(result.valid), "native hard step keeps all authoritative steps")
	check(float(result.finish.x) > 360.0 if height == 8 else float(result.finish.x) < 340.0, "native hard step retains finite eight/twelve-cell traversal envelope")
	evidence.append({"case": "native_hard_step", "height": height, "result": result})
	print("SOIL_MOBILITY_PROGRESS " + JSON.stringify({"step": height, "finish": result.finish, "failures": failures}))
	_retire(runtime)
	await process_frame

func _native_edges(runtime: Node, material: int) -> void:
	var probe: Callable = Callable(runtime.terrain, "probe")
	var before: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i(780, 300), Vector2i(200, 70))
	var frame_count: int = runtime.vehicle._surface_frame_samples
	var raw_wall: Dictionary = probe.call(Vector2(790, 335), Vector2(810, 335))
	var wall: Dictionary = runtime.vehicle._contact(Vector2(790, 335), Vector2(810, 335), probe)
	check(bool(raw_wall.get("hit", false)) and bool(wall.get("hit", false)), "hard-soil wall has an actual support witness " + str(material))
	if not raw_wall.get("hit", false) or not wall.get("hit", false): return
	check(Vector2(wall.normal).dot(Vector2.UP) < 0.25 and Vector2(wall.normal).is_equal_approx(Vector2(raw_wall.normal).normalized()), "hard-soil wall cannot gain an upward pad normal " + str(material))
	var raw_ledge: Dictionary = probe.call(Vector2(901.5, 300), Vector2(901.5, 340))
	var ledge: Dictionary = runtime.vehicle._contact(Vector2(901.5, 300), Vector2(901.5, 340), probe)
	check(bool(raw_ledge.get("hit", false)) and bool(ledge.get("hit", false)), "narrow hard-soil ledge is actually witnessed " + str(material))
	if not raw_ledge.get("hit", false) or not ledge.get("hit", false): return
	check(Vector2(ledge.normal).is_equal_approx(Vector2(raw_ledge.normal).normalized()), "missing hard-soil shoulders retain primary orientation " + str(material))
	check(runtime.vehicle._contact(Vector2(960, 300), Vector2(960, 340), probe).is_empty(), "missing primary native support stays absent " + str(material))
	check(runtime.vehicle._surface_frame_samples == frame_count, "hard-soil edge observations invent no fitted frame " + str(material))
	var after: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i(780, 300), Vector2i(200, 70))
	check(before.cells == after.cells, "hard-soil frame observations are read-only " + str(material))
