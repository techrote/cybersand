extends "res://tests/pixeltanks/test_mechanogenesis_locomotion.gd"
## Full native World + selected Rapier, bounded surface queries and matched route.
## The first-bank failure remains an executable negative under identical controls.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
func _initialize()->void: call_deferred("_run")
func _run()->void:
	var original_children:int=root.get_child_count()
	await _native_frame_admission()
	var cases:Array=[{"name":"cell_corner_negative","footprint":false,"drive":1.0,"precision":true,"steps":2490},{"name":"finite_footprint","footprint":true,"drive":1.0,"precision":true,"steps":2490},{"name":"full_drive_departure_observation","footprint":true,"drive":1.0,"precision":false,"steps":1890}]
	for trial:Dictionary in cases:
		var runtime:Node=Runtime.new()
		root.add_child(runtime)
		var definition:Dictionary=Definitions.entry("scout","raycast_virtual")
		definition["footprint_normals"]=trial.footprint
		if not runtime.configure({"definition":definition,"environment":"expedition","extent":Vector2i(8192,1024),"workers":1}):
			print("CONTROL_FAIL "+runtime.last_error)
			quit(1)
			return
		var valid:bool=true
		var fitted:int=0
		var maximum_queries:int=0
		var maximum_examined:int=0
		var peak:float=0.0
		var moved:int=0
		var max_x:float=0.0
		for i:int in range(int(trial.steps)):
			var cmd:Dictionary=trial.duplicate()
			cmd.drive=trial.drive if i>=90 else 0.0
			cmd.brake=i<90
			var position:Vector2=runtime.observation().position
			if bool(trial.precision) and position.x<300.0: cmd.drive*=0.25
			cmd["pump"]=position.x>=320.0 and position.x<500.0
			var previous_tick:int=runtime.tick
			var state:Dictionary=runtime.step(cmd,true)
			ticks+=runtime.tick-previous_tick
			var receipt:Dictionary=state.material.get("terramechanics",{})
			valid=valid and runtime.tick==previous_tick+1 and bool(receipt.get("ok",false)) and int(receipt.get("tick",-1))==previous_tick
			if runtime.failed or not valid:
				print("CONTROL_FAIL "+runtime.last_error)
				break
			valid=valid and int(receipt.lost_cells)==0 and int(receipt.removed_cells)==int(receipt.deposited_cells) and int(receipt.removed_cells)<=48 and int(receipt.examined_cells)<=24576 and is_equal_approx(float(state.vehicle.effective_gravity_multiplier),1.0)
			fitted+=int(state.vehicle.surface_frame_samples)
			maximum_queries=maxi(maximum_queries,int(state.vehicle.native_contact_queries))
			maximum_examined=maxi(maximum_examined,int(receipt.examined_cells))
			peak=maxf(peak,absf(state.vehicle.rotation))
			max_x=maxf(max_x,state.position.x)
			moved+=int(state.material.terramechanics.removed_cells)
			if i%300==0:
				print("CONTROL_PROGRESS "+JSON.stringify({"case":trial.name,"tick":runtime.tick,"position":state.position,"rotation":state.vehicle.rotation}))
				await process_frame
		var finish:Vector2=runtime.observation().position
		check(valid and not runtime.failed and runtime.tick==int(trial.steps),"complete conserved bounded native/Rapier route with constant gravity")
		check(maximum_queries<=int(definition.wheel_count)*5 and moved>0,"bounded geometry queries and actual material displacement")
		var original_envelope:bool=finish.x>1150.0 and peak<0.9 and fitted>0
		if bool(trial.precision):
			check(original_envelope if trial.footprint else (finish.x<480.0 and fitted==0),"matched actual controlled route outcome "+str(trial.name))
		# Preserve the full-drive result without requiring a historical failure
		# to recur; its original envelope pass/fail remains explicit evidence.
		evidence.append({"case":trial.name,"finish":finish,"ticks":runtime.tick,"peak_pitch":peak,"maximum_x":max_x,"moved":moved,"conservative":valid,"maximum_queries":maximum_queries,"maximum_examined":maximum_examined,"fitted_frames":fitted,"original_full_drive_envelope_passed":original_envelope,"controls":"90 braked turns;25% Precision through x300 then full drive; Pump x320..500" if bool(trial.precision) else "90 braked turns;full drive;Pump x320..500; retained departure observation"})
		var identities:Array[int]=[]
		for body:RigidBody2D in runtime.vehicle.bodies(): identities.append(body.get_instance_id())
		runtime.close()
		check(not runtime.active() and runtime.fleet.is_empty(),"runtime closes completely")
		runtime.free()
		for identity:int in identities: check(not is_instance_id_valid(identity),"actual route body retires")
		await process_frame
	check(evidence.size()==4 and root.get_child_count()==original_children,"all surface specimens complete and retire")
	var sources:Dictionary={}
	for path:String in ["scripts/pixeltanks/pixeltanks_vehicle.gd","scripts/pixeltanks/pixeltanks_runtime.gd","scripts/pixeltanks/pixeltanks_expedition.gd","scripts/pixeltanks/pixeltanks_terrain.gd","scripts/pixeltanks/pixeltanks_vehicle_definition.gd","scripts/pixeltanks/pixeltanks_articulated_vehicle.gd","scripts/machinery_lab/machinery_runtime.gd","track_lab/models/raycast_track.gd","tests/pixeltanks/test_mechanogenesis_surface_frames.gd"]: sources[path]=FileAccess.get_sha256("res://"+path)
	var binaries:Dictionary={}
	var runtime_paths:Array[String]=[]
	if OS.get_name()=="Windows":
		runtime_paths=["addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll","addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"]
	elif OS.get_name()=="Linux":
		runtime_paths=["addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so","addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"]
	for path:String in runtime_paths:
		binaries[path]=FileAccess.get_sha256("res://"+path)
		check(str(binaries[path]).length()==64,"actual platform runtime binary hash "+path)
	var report:Dictionary={"schema_version":1,"checks":checks,"failures":failures,"semantic_steps":ticks,"godot":Engine.get_version_info(),"platform":OS.get_name(),"runtime_binaries_sha256":binaries,"source_files_sha256":sources,"observations":evidence,"physical_owner_acceptance":false}
	var output:String=OS.get_environment("CYBERSAND_MECHANOGENESIS_SURFACE_REPORT")
	if not output.is_empty():
		var file:FileAccess=FileAccess.open(output,FileAccess.WRITE)
		check(file!=null,"surface receipt opens")
		if file!=null:
			report.checks=checks
			file.store_string(JSON.stringify(report,"\t")+"\n")
			file.close()
	print("MECHANOGENESIS_SURFACE_FRAMES "+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _native_frame_admission() -> void:
	var world: Object = ClassDB.instantiate("CyberNativeCellWorld")
	check(world != null, "native World exists for actual support geometry")
	if world == null: return
	check(world.diagnostic_reset({"mechanical_world": true, "workbench": true, "extent": Vector2i(256, 128), "workers": 1, "telemetry": false, "wave_flow": false}), "native geometry World admits")
	check(world.diagnostic_fill_rect(Vector2i(0, 96), Vector2i(256, 32), 1), "native foundation seeded")
	for x: int in range(64, 96):
		var y: int = 80 - int(floor((x - 64) * 0.4))
		check(world.diagnostic_fill_rect(Vector2i(x, y), Vector2i(1, 96 - y), 2), "actual cellular ramp column")
	check(world.diagnostic_fill_rect(Vector2i(112, 48), Vector2i(16, 48), 2), "vertical soft-material wall seeded")
	check(world.diagnostic_fill_rect(Vector2i(148, 64), Vector2i(4, 32), 2), "isolated shoulderless pillar seeded")
	check(world.diagnostic_fill_rect(Vector2i(176, 90), Vector2i(16, 6), 2) and world.diagnostic_fill_rect(Vector2i(184, 89), Vector2i(8, 7), 2), "one-cell native support transition authored")
	check(world.diagnostic_fill_rect(Vector2i(208, 90), Vector2i(16, 6), 56) and world.diagnostic_fill_rect(Vector2i(216, 87), Vector2i(8, 9), 56), "larger native step remains a separate obstruction")
	var before: Dictionary = world.mechanical_terrain_snapshot(Vector2i.ZERO, Vector2i(256, 128))
	var f: Dictionary = _vehicle_fixture(false)
	await process_frame
	var probe: Callable = Callable(world, "mechanical_terrain_probe")
	var raw: Dictionary = probe.call(Vector2(80, 40), Vector2(80, 90))
	var framed: Dictionary = f.vehicle._contact(Vector2(80, 40), Vector2(80, 90), probe)
	check(bool(raw.get("hit", false)) and bool(framed.get("hit", false)), "actual native finite footprint hits")
	check(raw.position == framed.position and raw.material_id == framed.material_id and raw.friction == framed.friction and raw.support == framed.support, "frame fit preserves primary hit and material capacity")
	check(f.vehicle._surface_frame_samples == 1 and framed.normal.y < -0.85 and absf(framed.normal.x) > 0.25, "two real shoulders recover finite-pad ramp orientation")
	var wall_raw: Dictionary = probe.call(Vector2(104, 64), Vector2(120, 64))
	var wall: Dictionary = f.vehicle._contact(Vector2(104, 64), Vector2(120, 64), probe)
	check(bool(wall.get("hit", false)) and Vector2(wall.normal).is_equal_approx(wall_raw.normal) and Vector2(wall.normal).dot(Vector2.UP) < 0.25, "vertical wall retains rejected gravity-frame normal")
	var ledge_raw: Dictionary = probe.call(Vector2(149.5, 50), Vector2(149.5, 85))
	var ledge: Dictionary = f.vehicle._contact(Vector2(149.5, 50), Vector2(149.5, 85), probe)
	check(bool(ledge.get("hit", false)) and Vector2(ledge.normal).is_equal_approx(ledge_raw.normal), "missing shoulders retain original narrow ledge normal")
	var missing: Dictionary = f.vehicle._contact(Vector2(200, 30), Vector2(200, 70), probe)
	check(missing.is_empty() and f.vehicle._surface_frame_samples == 1, "missing support cannot manufacture a fitted contact")
	check(not wall.has("support_distance_offset") and not ledge.has("support_distance_offset"), "walls and missing pad shoulders receive no support-height estimate")
	var heights: Array[float] = []
	var offsets: Array[float] = []
	for x: float in [183.999, 184.001]:
		var origin := Vector2(x, 70)
		var end := Vector2(x, 94)
		var primary: Dictionary = probe.call(origin, end)
		var queries_before: int = f.vehicle._native_queries
		var finite: Dictionary = f.vehicle._contact(origin, end, probe)
		check(finite.has("support_distance_offset") and finite.position == primary.position and finite.material_id == primary.material_id and finite.friction == primary.friction, "subcell spring distance preserves actual primary force/material witness")
		check(f.vehicle._native_queries - queries_before <= 5, "primary, two pad shoulders and two adjacent centers bound each station query")
		offsets.append(float(finite.get("support_distance_offset", 0)))
		heights.append(origin.y + origin.distance_to(finite.position) + offsets[-1])
	check(absf(heights[0] - heights[1]) < 0.01 and absf(offsets[0]) <= 0.75 and absf(offsets[1]) <= 0.75, "one-cell edge has continuous bounded spring distance across the actual raster boundary")
	var lower_column: Dictionary = probe.call(Vector2(215.5, 70), Vector2(215.5, 94))
	var upper_column: Dictionary = probe.call(Vector2(216.5, 70), Vector2(216.5, 94))
	check(bool(lower_column.get("hit", false)) and bool(upper_column.get("hit", false)) and absf(lower_column.position.y - upper_column.position.y) > 1.001, "negative control has genuinely more than one native support cell of rise")
	var larger: Dictionary = f.vehicle._contact(Vector2(216, 70), Vector2(216, 94), probe)
	check(bool(larger.get("hit", false)) and not larger.has("support_distance_offset"), "larger witnessed step is not flattened by one-cell support interpolation")
	var after: Dictionary = world.mechanical_terrain_snapshot(Vector2i.ZERO, Vector2i(256, 128))
	check(before.cells == after.cells, "all contact observations leave native cells unchanged")
	evidence.append({"case": "native_surface_frame_admission", "raw_ramp": raw, "finite_footprint": framed, "wall": wall, "ledge": ledge, "native_queries": f.vehicle._native_queries, "refined_frames": f.vehicle._surface_frame_samples})
	_destroy_vehicle(f)
	world = null
	await process_frame
