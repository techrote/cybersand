extends "res://tests/test_object_shard_original_exact_full.gd"

func original_compact_case(spec: Dictionary) -> Dictionary:
	var record: Dictionary = {"case_id":spec.case_id,"fixture_sha256":spec.fixture_sha256,"representation":"compact",
		"scope":"ORIGINAL_TICK_ZERO_COMPACT_LANE","execution":"PREPARATION_REFUSED","rows":[]}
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
		record["snapshot"] = owner._find_material(id).duplicate(true)
		record["physical"] = paired_physical(rid)
		record["payload"] = full_payload(owner,id)
		record["project_default_gravity"] = float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
		record["source_id"] = str(id)
		var prepared: Dictionary = owner._m5_operation("original_compact_prepare",node,{"id":id,"generation":int(record.snapshot.generation)})
		record["compact_preparation"] = prepared
		record["execution"] = "COMPACT_ADMISSION_REFUSED"
		if prepared.get("accepted",false):
			owner._m5_enabled = true
			owner._m5_pending = true
			owner._m5_source_id = id
			owner._m5_transaction = int(prepared.transaction)
			owner._m5_micro_destination = preload("res://scripts/object_shard_microfragment_destination.gd").new()
			var bound: Dictionary = owner._m5_micro_destination.initialize(owner)
			record["compact_helper"] = bound
			var capture: Dictionary = prepared.capture
			var occupied := PackedInt32Array()
			var width: int = int(capture.bounds[2])
			for atom: Dictionary in capture.atoms:
				occupied.append(int(atom.local_index) % width)
				occupied.append(int(atom.local_index) / width)
			var pose: Array = capture.proposed_pose
			var mass: Array = capture.mass
			var destination: Dictionary = {"transaction":owner._m5_transaction,"native_compact_slot":true,
				"reservation_generation":int(prepared.destination_generation),"destination_generation":int(prepared.destination_generation),
				"geometry_revision":1,"material_revision":int(capture.material_revision),"completed_tick":0,
				"component_digest":str(capture.component_digest),"occupied":occupied,
				"position":Vector2(pose[0],pose[1]),"rotation":float(pose[2]),"velocity":Vector2(pose[3],pose[4]),
				"angular_velocity":float(pose[5]),"mass":float(mass[0]),"com":Vector2(mass[1],mass[2]),"inertia":float(mass[3])}
			var reserved: Dictionary = owner._m5_micro_destination.reserve_physics(destination) if bound.get("accepted",false) else {}
			record["compact_reserved"] = reserved
			if not reserved.get("accepted",false):
				record["cancel"] = owner.cancel_m5_preparation()
			else:
				var compact_rid: RID = owner._m5_micro_destination._slots[owner._m5_transaction].rid
				if spec.get("segment_probe",false):
					owner.observed_rid = compact_rid
				var verified: Dictionary = owner._m5_operation("micro_reserved",node,{"destination_resource":compact_rid})
				record["compact_reserved_readback"] = verified
				if not verified.get("ok",false):
					record["cancel"] = owner.cancel_m5_preparation()
				else:
					node.freeze = true
					node.collision_layer = 0
					node.collision_mask = 0
					owner._material_bodies[id].active = false
					var detached: Dictionary = owner._reconcile_material_members()
					record["detached"] = detached
					var installed: Dictionary = owner._m5_micro_destination.install_physics(owner._m5_transaction,int(prepared.destination_generation)) if detached.get("accepted",false) else {}
					record["compact_installed"] = installed
					var committed: Dictionary = owner._m5_operation("original_compact_commit",node) if installed.get("accepted",false) else {}
					record["compact_commit"] = committed
					if not committed.get("accepted",false):
						record["execution"] = "COMPACT_PARTIAL_OR_QUARANTINED"
						record["pending_custody"] = owner.m5_status()
						held_fixtures.append(value)
						return record
					record["source_retirement"] = owner._retire_material_body(id)
					owner._m5_pending = false
					record["compact_initial"] = {"status":owner.m5_status(),"inventory":complete_inventory(owner),
						"physical":paired_physical(compact_rid),"tick":world.get_tick_index(),"step":owner._manual_step_count,
						"full_count":owner._material_bodies.size(),"roster":owner.roster_status(),
						"terrain":paired_terrain(owner)}
					record["execution"] = "COMPACT_PREPARATION_OBSERVED"
					if spec.blocked_deposition_cell == null and record.source_retirement.get("accepted",false):
						record["execution"] = "COMPLETED"
						for interval: int in range(int(spec.native_intervals)):
							var started: int = Time.get_ticks_usec()
							var advanced: Dictionary = owner.run_material_interval(int(spec.segments_per_interval))
							var elapsed: int = Time.get_ticks_usec()-started
							if not advanced.get("accepted",false):
								record["execution"] = "PHYSICAL_REFUSAL"
								record["failure"] = {"interval":interval+1,"receipt":advanced,"status":owner.m5_status(),"actual_solver":paired_physical(compact_rid)}
								break
							record.rows.append({"interval":interval+1,"tick":world.get_tick_index(),"step":owner._manual_step_count,
								"elapsed_usec":elapsed,"inventory":complete_inventory(owner),"status":owner.m5_status(),
								"physical":paired_physical(compact_rid),"full_count":owner._material_bodies.size()})
					record["final_inventory"] = complete_inventory(owner)
					record["final_frontier"] = world.mechanical_interval_status()
		if not prepared.get("accepted",false):
			record["refusal_inventory"] = complete_inventory(owner)
			record["refusal_physical"] = paired_physical(rid)
			record["refusal_tick"] = world.get_tick_index()
			record["refusal_step"] = owner._manual_step_count

	if spec.get("segment_probe",false):
		record["segment_samples"] = owner.segment_samples
	owner.shutdown()
	record["retirement"] = owner._native_retirement_receipt.duplicate(true)
	view.free()
	return record


func run() -> void:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://m5_original_population_input.json"))
	var result: Dictionary = original_compact_case(spec)
	var full: Dictionary = {}
	if result.has("compact_initial") and spec.blocked_deposition_cell == null:
		full = original_full_case(spec)
	if result.execution != "COMPACT_PARTIAL_OR_QUARANTINED":
		check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"original compact and full owner leases retired")
	print("M5_ORIGINAL_COMPACT_RESULT ",JSON.stringify({"record":result,"full":full,"checks":checks,"failures":failures},"",true,true))
	quit(0 if failures.is_empty() else 1)
