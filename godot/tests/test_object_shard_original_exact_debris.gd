extends "res://tests/test_object_shard_original_exact_full.gd"

func original_debris_case(spec: Dictionary) -> Dictionary:
	var record: Dictionary = {"case_id":spec.case_id,"fixture_sha256":spec.fixture_sha256,"representation":"native_debris",
		"scope":"ORIGINAL_AUTHORED_WORLD_NATIVE_DEBRIS_DISTINCT_LAW","execution":"PREPARATION_REFUSED","rows":[]}
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var region: Array = spec.world_region
	var value: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,"valid":false}
	record["reset"] = world.diagnostic_reset({"extent":Vector2i(int(region[2]),int(region[3])),
		"workbench":true,"workers":int(spec.native_workers)})
	if not record.reset:
		view.free()
		return record
	world.set_simulation_window_enabled(false)
	var fills: Array[Dictionary] = []
	for terrain: Dictionary in spec.terrain_regions:
		var rect: Array = terrain.rect
		fills.append({"region":terrain,"ok":world.diagnostic_fill_rect(Vector2i(int(rect[0]),int(rect[1])),
			Vector2i(int(rect[2]),int(rect[3])),int(terrain.material))})
	record["fills"] = fills
	record["terrain_before"] = field_readback(world,spec,false)
	record["initial_tick"] = world.get_tick_index()
	var bounds := Rect2i(int(region[0]),int(region[1]),int(region[2]),int(region[3]))
	var origin := Vector2i(int(spec.storage_origin[0]),int(spec.storage_origin[1]))
	var local_cells: Array[Vector2i] = []
	for atom: Dictionary in spec.cells:
		local_cells.append(Vector2i(int(atom.x),int(atom.y)))
	record["ordinary_zero_tick_attachment"] = world.object_shard_attach(bounds)
	if record.ordinary_zero_tick_attachment.get("ok",false):
		record["execution"] = "ORDINARY_ZERO_TICK_GUARD_FAILED"
		view.free()
		return record
	record["original_fixture_attach"] = world.object_shard_attach_original_fixture(bounds,origin,local_cells,
		int(spec.material_id),float(spec.angle_rad),float(spec.velocity_cells_s[0]),float(spec.velocity_cells_s[1]),float(spec.omega_rad_s))
	if not record.original_fixture_attach.get("ok",false):
		view.free()
		return record
	record["owner_admission"] = owner.initialize_material_owner(host,world,
		Rect2i(int(region[0]),int(region[1]),int(region[2]),int(region[3])),float(spec.gravity_cells_s2[1]))
	if not record.owner_admission.get("accepted",false):
		owner.shutdown()
		view.free()
		return record
	var edits: Array[Dictionary] = []
	for atom: Dictionary in spec.cells:
		var pos := Vector2i(int(spec.storage_origin[0])+int(atom.x),int(spec.storage_origin[1])+int(atom.y))
		var receipt: Dictionary = world.object_shard_edit_cell(pos,int(atom.material),int(atom.state_a),int(atom.state_b),int(atom.temperature))
		edits.append({"x":pos.x,"y":pos.y,"receipt":receipt,"actual":world.object_shard_inspect_cell(pos)})
	record["edits"] = edits
	record["authored"] = field_readback(world,spec,true)
	record["admission"] = owner.synchronize_population(false)
	record["initial_inventory"] = complete_inventory(owner)
	record["initial_tick"] = world.get_tick_index()
	record["initial_step"] = owner._manual_step_count
	record["initial_full_count"] = owner._material_bodies.size()
	record["installed_terrain"] = paired_terrain(owner)
	record["initial"] = native_state(value,spec)
	var ballistic: bool = spec.get("diagnostic_motion_law","") == "original_60_ballistic"
	var prepared: Dictionary = owner._m5_operation("original_debris_prepare_ballistic" if ballistic else "original_debris_prepare_corrected",null)
	record["debris_admission"] = prepared
	record["execution"] = "NATIVE_ADMISSION_REFUSED"
	if prepared.get("accepted",false):
		owner._m5_enabled = true
		record["initial"] = native_state(value,spec)
		record["execution"] = "NATIVE_PREPARATION_OBSERVED"
		if spec.blocked_deposition_cell == null and record.authored.differences.is_empty():
			record["execution"] = "COMPLETED_CORRECTED_NATIVE_LAW"
			for interval: int in range(int(spec.native_intervals)):
				var started: int = Time.get_ticks_usec()
				var advanced: Dictionary = owner.run_material_interval(int(spec.segments_per_interval))
				var elapsed: int = Time.get_ticks_usec()-started
				if not advanced.get("accepted",false):
					record["execution"] = "PHYSICAL_REFUSAL"
					record["failure"] = {"interval":interval+1,"receipt":advanced,"actual":native_state(value,spec)}
					break
				var observation: Dictionary = native_state(value,spec)
				observation["interval"] = interval+1
				observation["elapsed_usec"] = elapsed
				record.rows.append(observation)
	record["final"] = native_state(value,spec)
	owner.shutdown()
	record["retirement"] = owner._native_retirement_receipt.duplicate(true)
	view.free()
	return record

func native_state(value: Dictionary,spec: Dictionary) -> Dictionary:
	var owner: RefCounted = value.owner
	var snapshot: Dictionary = owner.material_snapshot(true)
	var materials: PackedByteArray = snapshot.world_materials
	var cells: Array[Dictionary] = []
	var cursor: int = materials.find(int(spec.material_id))
	while cursor >= 0:
		var point := Vector2i(cursor % int(snapshot.width),cursor / int(snapshot.width))
		var actual: Dictionary = value.world.object_shard_inspect_cell(point)
		cells.append({"x":point.x,"y":point.y,"material":int(actual.get("material",-1)),
			"state_a":int(actual.get("state_a",-1)),"state_b":int(actual.get("state_b",-1)),
			"temperature":int(actual.get("temperature",-1)),"mask":value.world.rigid_body_id_at(point.x,point.y)})
		cursor = materials.find(int(spec.material_id),cursor+1)
	return {"tick":value.world.get_tick_index(),"step":owner._manual_step_count,"full_count":owner._material_bodies.size(),
		"inventory":complete_inventory(owner),"status":owner.m5_status(),"cells":cells,
		"native_parallel_phases":value.world.get_scheduler_parallel_phases_last_tick()}

func run() -> void:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://m5_original_population_input.json"))
	var result: Dictionary = original_debris_case(spec)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"original native debris owner lease retired")
	print("M5_ORIGINAL_DEBRIS_RESULT ",JSON.stringify({"record":result,"checks":checks,"failures":failures},"",true,true))
	quit(0 if failures.is_empty() else 1)
