extends "res://tests/test_object_shard_m5_matched_contacts.gd"

# Direct original authoring: no artificial parent, no warm-up tick, no
# independent solver pose writes. Capture rejected preparations as evidence.
func field_readback(world: Object, spec: Dictionary, include_source: bool) -> Dictionary:
	var region: Array = spec.world_region
	var extent := Vector2i(int(region[2]),int(region[3]))
	var expected := PackedByteArray()
	expected.resize(extent.x*extent.y)
	for terrain: Dictionary in spec.terrain_regions:
		var rect: Array = terrain.rect
		for y: int in range(int(rect[1]),int(rect[1])+int(rect[3])):
			for x: int in range(int(rect[0]),int(rect[0])+int(rect[2])):
				expected[y*extent.x+x] = int(terrain.material)
	if include_source:
		for atom: Dictionary in spec.cells:
			var x: int = int(spec.storage_origin[0])+int(atom.x)
			var y: int = int(spec.storage_origin[1])+int(atom.y)
			expected[y*extent.x+x] = int(atom.material)
	var differences: Array[Dictionary] = []
	for y: int in range(extent.y):
		for x: int in range(extent.x):
			var actual: int = world.stored_material_at(x,y)
			var wanted: int = expected[y*extent.x+x]
			if actual != wanted:
				differences.append({"x":x,"y":y,"actual":actual,"expected":wanted})
	return {"cells_checked":expected.size(),"differences":differences}

func original_full_case(spec: Dictionary) -> Dictionary:
	var record: Dictionary = {"case_id":spec.case_id,"fixture_sha256":spec.fixture_sha256,"representation":"full",
		"scope":"ORIGINAL_TICK_ZERO_FULL_LANE","execution":"PREPARATION_REFUSED","rows":[]}
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = preload("res://tests/support/object_shard_segment_observer.gd").new() if spec.get("segment_probe",false) else MaterialOwner.new()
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
	record["admission"] = owner.synchronize_population()
	record["body_count"] = owner._material_bodies.size()
	record["initial_status"] = owner.m5_status()
	record["initial_inventory"] = complete_inventory(owner)
	record["initial_frontier"] = {"tick":world.get_tick_index(),"step":owner._manual_step_count,
		"mechanical":world.mechanical_interval_status()}
	record["terrain_after"] = field_readback(world,spec,false)
	record["installed_terrain"] = paired_terrain(owner)
	if record.admission.get("accepted",false) and owner._material_bodies.size()==1:
		var id: int = int(owner._material_bodies.keys()[0])
		var node: RigidBody2D = owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		if spec.get("segment_probe",false):
			owner.observed_rid = rid
		record["snapshot"] = owner._find_material(id).duplicate(true)
		record["physical"] = paired_physical(rid)
		record["payload"] = full_payload(owner,id)
		record["project_default_gravity"] = float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
		record["source_id"] = str(id)
		var wanted_com := Vector2(float(spec.initial_com_world[0]),float(spec.initial_com_world[1]))
		var wanted_velocity := Vector2(float(spec.velocity_cells_s[0]),float(spec.velocity_cells_s[1]))
		var phys: Dictionary = record.physical
		# Only proceed when the actual admitted mechanical state agrees with
		# the original motion. Never adjust the solver without native custody.
		var motion_matches: bool = Vector2(float(phys.world_com[0]),float(phys.world_com[1])).distance_to(wanted_com)<0.00001 \
			and Vector2(float(phys.velocity[0]),float(phys.velocity[1])).distance_to(wanted_velocity)<0.00001 \
			and absf(float(phys.velocity[2])-float(spec.omega_rad_s))<0.00001 \
			and absf(float(phys.pose[2])-float(spec.angle_rad))<0.00001
		record["motion_matches"] = motion_matches
		record["execution"] = "DIRECT_PREPARATION_OBSERVED"
		if motion_matches and record.payload.get("accepted",false) and spec.blocked_deposition_cell == null and record.terrain_before.differences.is_empty() \
			and record.authored.differences.is_empty() and record.terrain_after.differences.is_empty():
			record["execution"] = "COMPLETED"
			for interval: int in range(int(spec.native_intervals)):
				var started: int = Time.get_ticks_usec()
				var receipt: Dictionary = owner.run_material_interval(int(spec.segments_per_interval))
				var elapsed: int = Time.get_ticks_usec()-started
				if not receipt.get("accepted",false):
					record["execution"] = "PHYSICAL_REFUSAL"
					record["failure"] = {"interval":interval+1,"receipt":receipt,"status":owner.m5_status(),
						"actual_solver":paired_physical(rid) if owner._material_bodies.has(id) else {}}
					break
				var sample: Dictionary = {"interval":interval+1,"tick":world.get_tick_index(),
					"step":owner._manual_step_count,"elapsed_usec":elapsed,"inventory":complete_inventory(owner),
					"body_count":owner._material_bodies.size(),"status":owner.m5_status(),
					"native_parallel_phases":world.get_scheduler_parallel_phases_last_tick(),
					"workers_observed":int(world.get_wave_flow_status().get("workers_observed",-1))}
				if owner._material_bodies.has(id):
					sample["physical"] = paired_physical(rid)
					sample["snapshot"] = owner._find_material(id).duplicate(true)
				record.rows.append(sample)
			record["final_inventory"] = complete_inventory(owner)
			record["final_frontier"] = world.mechanical_interval_status()
			if owner._material_bodies.has(id):
				record["final_payload"] = full_payload(owner,id)
	if spec.get("segment_probe",false):
		record["segment_samples"] = owner.segment_samples
	owner.shutdown()
	record["retirement"] = owner._native_retirement_receipt.duplicate(true)
	view.free()
	return record

func original_input() -> Dictionary:
	# Dedicated historical campaigns retain their project overlay. Broad suites
	# supply an isolated immutable input file for each original population member.
	var path := OS.get_environment("CYBERSAND_M5_ORIGINAL_INPUT")
	if path.is_empty(): path = "res://m5_original_population_input.json"
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func run() -> void:
	var spec: Dictionary = original_input()
	var result: Dictionary = original_full_case(spec)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"direct original owner lease retired")
	print("M5_ORIGINAL_POPULATION_RESULT ",JSON.stringify({"record":result,"checks":checks,"failures":failures},"",true,true))
	quit(0 if failures.is_empty() else 1)
