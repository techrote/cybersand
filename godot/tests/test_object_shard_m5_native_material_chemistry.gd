extends "res://tests/test_object_shard_m5_renaissance_native.gd"

# Supplementary integrated material-law witness. Existing native kernels and the
# historical closed-inventory oracle are unchanged by this fixture.
const CHEMICAL_MATERIALS: Array[int] = [43,7,62]
const CHEMICAL_WELL_LEFT: Array[int] = [24,52,80]


func chemistry_status(owner: RefCounted) -> Dictionary:
	var actual: Dictionary = owner.m5_status()
	var detached: Dictionary = {}
	for key: String in ["world_identity","world_incarnation","owner_generation","native_instance_id",
			"motion_lane_generation","tick","motion_frontier","motion_held","pending","motion_active","motion","debris"]:
		if actual.has(key):
			detached[key] = actual[key]
	return detached.duplicate(true)


func chemical_cells(value: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for well: int in range(3):
		for y: int in range(39,47):
			for x: int in range(CHEMICAL_WELL_LEFT[well]-1,CHEMICAL_WELL_LEFT[well]+4):
				var actual: Dictionary = value.world.object_shard_inspect_cell(Vector2i(x,y))
				var material: int = value.world.stored_material_at(x,y)
				check(actual.get("ok",false) and actual.get("owner","") == "World"
					and int(actual.get("material",-1)) == material,"complete chemical-well direct native material readback")
				result.append({"well":well,"x":x,"y":y,"material":material,
					"state_a":int(actual.get("state_a",-1)),"state_b":int(actual.get("state_b",-1)),
					"temperature":int(actual.get("temperature",-1)),"mask":value.world.rigid_body_id_at(x,y)})
	return result


func chemical_terrain(owner: RefCounted) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: Variant in owner._material_terrain:
		var record: Dictionary = owner._material_terrain[id]
		var rid: RID = record.node.get_rid()
		var shapes: Array[Dictionary] = []
		for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
			var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
			var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
			var pose: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
			shapes.append({"shape_rid":str(shape.get_id()),"rectangle":[pose.origin.x-half.x,
				pose.origin.y-half.y,half.x*2.0,half.y*2.0]})
		result.append({"id":int(id),"revision":int(record.revision),"digest":str(record.digest),
			"resource_id":str(rid.get_id()),"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
			"layer":PhysicsServer2D.body_get_collision_layer(rid),"mask":PhysicsServer2D.body_get_collision_mask(rid),
			"shapes":shapes})
	return result


func chemical_observation(value: Dictionary) -> Dictionary:
	var snapshot: Dictionary = value.owner.material_snapshot()
	var coherent: Array[Dictionary] = []
	for shard: Dictionary in snapshot.shards:
		if shard.owns_inventory:
			coherent.append(shard.duplicate(true))
	return {"tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count,
		"status":chemistry_status(value.owner),"material_counts":complete_material_counts(value.owner),
		"material_readback":material_readback(value.owner),"coherent_payloads":coherent,
		"cells":chemical_cells(value),"full_body_count":value.owner.roster_status().body_ids.size(),
		"workers_observed":int(value.world.get_wave_flow_status().get("workers_observed",-1)),
		"mechanical":value.world.mechanical_interval_status()}


func chemical_author(value: Dictionary, point: Vector2i, material: int, state_a: int) -> Dictionary:
	var before: Dictionary = value.world.object_shard_inspect_cell(point)
	var mask: int = value.world.rigid_body_id_at(point.x,point.y)
	if not check(int(before.get("material",-1)) == 0 and mask == 0,"registered chemical fixture input occupies exact empty native destination"):
		return {"x":point.x,"y":point.y,"before":before,"before_mask":mask,
			"receipt":{"ok":false,"reason":"chemical_input_preflight"}}
	var receipt: Dictionary = value.world.object_shard_edit_cell(point,material,state_a,0,200)
	var after: Dictionary = value.world.object_shard_inspect_cell(point)
	check(receipt.get("ok",false) and int(after.get("material",-1)) == material
		and int(after.get("state_a",-1)) == state_a and int(after.get("state_b",-1)) == 0
		and int(after.get("temperature",-1)) == 200,"registered chemical fixture input has exact actual native payload")
	return {"x":point.x,"y":point.y,"before":before,"before_mask":mask,"after":after,"receipt":receipt,
		"material":material,"state_a":state_a,"state_b":0,"temperature":200}


func material_acid_wells() -> void:
	var value: Dictionary = material_fixture(4)
	if not value.valid:
		close(value)
		return
	var support_before: Array[int] = complete_material_counts(value.owner)
	var support_inputs: Array[Dictionary] = []
	for left: int in CHEMICAL_WELL_LEFT:
		for x: int in range(left,left+3):
			support_inputs.append(chemical_author(value,Vector2i(x,46),1,0))
	if not check(value.owner.synchronize_population(false).get("accepted",false),"actual elevated supports installed in selected backend"):
		close(value)
		return
	var initial: Array[int] = complete_material_counts(value.owner)
	var initial_inventory: Dictionary = material_readback(value.owner)
	var expected: Array[int] = support_before.duplicate()
	expected[1] += 9
	check(initial == expected,"nine exact inert support inputs close complete inventory")
	var transitions: Array[Dictionary] = []
	for index: int in range(3):
		var material: int = CHEMICAL_MATERIALS[index]
		var cut_record: Dictionary = cut_material(value,index,material)
		if not cut_record.get("ok",false):
			close(value)
			return
		expected[material] -= 1
		var previous: Dictionary = value.owner.m5_status().duplicate(true)
		var started: int = Time.get_ticks_usec()
		var transferred: Dictionary = value.owner.request_m5_transfer(int(cut_record.id),true)
		var elapsed: int = Time.get_ticks_usec()-started
		remember_transfer("renaissance-native-chemical-material-%d" % material,transferred)
		if not check(transferred.get("accepted",false),"actual material-preserving chemical witness release accepted"):
			close(value)
			return
		preserved(previous,transferred,"chemical witness simultaneous native release")
		check(int(transferred.motion_active) == 9*(index+1),"all three actual structural materials share one native lane")
		transitions.append({"cut":cut_record,"prior_motion":previous,"transfer":transferred.duplicate(true),"admission_usec":elapsed})
	var release_samples: Array[Dictionary] = []
	for interval: int in range(120):
		if int(value.owner.m5_status().motion_active) == 0:
			break
		var sample: Dictionary = lifecycle_step(value,expected,4)
		if not sample.ok:
			close(value)
			return
		release_samples.append(sample)
	if not check(int(value.owner.m5_status().motion_active) == 0 and int(value.owner.m5_status().debris.deposited) == 27,
		"all material-preserving native claims retire through actual elevated deposition"):
		close(value)
		return
	var settled_status: Dictionary = value.owner.m5_status().duplicate(true)
	var settled: Dictionary = chemical_observation(value)
	for well: int in range(3):
		var found: int = 0
		for cell: Dictionary in settled.cells:
			if int(cell.well) == well and int(cell.material) == CHEMICAL_MATERIALS[well]:
				found += 1
		check(found == 9,"each material has nine real deposited cells in its own inert well")
	if not check(value.owner._m5_operation("edit_barrier",null).get("ok",false),"completed settled boundary admits explicit chemistry inputs"):
		close(value)
		return
	var chemical_inputs: Array[Dictionary] = []
	for left: int in CHEMICAL_WELL_LEFT:
		for y: int in range(39,47):
			chemical_inputs.append(chemical_author(value,Vector2i(left-1,y),1,0))
			chemical_inputs.append(chemical_author(value,Vector2i(left+3,y),1,0))
		for x: int in range(left,left+3):
			chemical_inputs.append(chemical_author(value,Vector2i(x,39),1,0))
			chemical_inputs.append(chemical_author(value,Vector2i(x,42),12,255))
	if not check(value.owner.synchronize_population(false).get("accepted",false),"actual enclosed well terrain installed and acknowledged"):
		close(value)
		return
	check(value.owner._m5_operation("edit_barrier",null).get("ok",false),
		"completed chemistry authoring refreshes exact native mutation witnesses without advancing time")
	expected[1] += 57
	expected[12] += 9
	check(complete_material_counts(value.owner) == expected,"57 Wall and nine Acid inputs close exact global inventory")
	var chemical_initial: Dictionary = chemical_observation(value)
	var initial_terrain: Array[Dictionary] = chemical_terrain(value.owner)
	var chemical_samples: Array[Dictionary] = []
	var losses: Dictionary = {7:0,43:0,62:0}
	# Independent costs in the order of the three sealed wells. Brick and steel
	# take a bite in two stages: a mark, then the cell, each at half the cost.
	# A final bite can consume a partial charge, removing that Acid cell from
	# the census. Spent on steel, it can leave a wisp of Smoke in its place.
	const COST := {7:24,43:22,62:64}
	const STAGES := {7:1,43:2,62:2}
	const MARKED := 192
	for interval: int in range(180):
		var before_tick: int = value.world.get_tick_index()
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = value.owner.run_material_interval(4)
		var elapsed: int = Time.get_ticks_usec()-started
		if not check(advanced.get("accepted",false),"actual native Acid and shared selected mechanics complete one interval"):
			print("M5_NATIVE_CHEMISTRY_REFUSAL ",JSON.stringify({"interval":interval,"receipt":advanced}))
			close(value)
			return
		var observed: Dictionary = chemical_observation(value)
		observed["owner_interval_usec"] = elapsed
		check(int(observed.tick) == before_tick+1 and int(observed.status.motion_active) == 0,
			"ordinary chemistry advances exactly one interval without recreating debris claims")
		var actual_expected: Array[int] = expected.duplicate()
		var live := [0,0,0]
		var spent_bites := [0,0,0]
		var marked := [0,0,0]
		for cell: Dictionary in observed.cells:
			var well := int(cell.well)
			if int(cell.material) == CHEMICAL_MATERIALS[well] and int(cell.state_a) != 0:
				check(STAGES[CHEMICAL_MATERIALS[well]] == 2 and int(cell.state_a) == MARKED,"only brick and steel stand marked")
				marked[well] += 1
			if int(cell.material) != 12: continue
			var cost := int(COST[CHEMICAL_MATERIALS[well]])
			var spent := 255-int(cell.state_a)
			check(spent>=0 and spent<255 and spent%cost==0,"surviving Acid paid whole bites in its own well")
			live[well] += 1
			spent_bites[well] += spent/cost
		for well: int in CHEMICAL_MATERIALS.size():
			var material := CHEMICAL_MATERIALS[well]
			var loss: int = 9-int(observed.material_readback.native_material_counts[material])
			check(loss >= int(losses[material]) and loss <= 9,"ordinary Acid target loss is bounded and monotonic")
			losses[material] = loss
			actual_expected[material] -= loss
			var exhausted := 3-int(live[well])
			var charge_bites := ceili(255.0/float(COST[material]))
			check(exhausted>=0 and loss*int(STAGES[material])+int(marked[well])==int(spent_bites[well])+exhausted*charge_bites,
				"each native loss debits the exact substrate cost including the final partial charge")
			actual_expected[12] -= exhausted
		var wisps := int(observed.material_counts[4])
		check(wisps <= 3-int(live[2]),"only Acid spent on steel leaves Smoke")
		actual_expected[4] += wisps
		check(observed.material_counts == actual_expected,"registered exact Acid sinks account for complete World and coherent inventory")
		chemical_samples.append(observed)
	for material: int in CHEMICAL_MATERIALS:
		check(int(losses[material]) > 0,"actual deposited material independently undergoes the existing native Acid law")
	records.append({"case_id":"renaissance-native-material-acid-wells-v1","law_id":"int.kernel.acid.corrosion.v1",
		"law_scope":"native Acid cost per cell on Wood 24, Red Brick 44 and Steel Plate 128, the last two in two half-cost stages, capped by remaining charge",
		"support_before_counts":support_before,"support_inputs":support_inputs,
		"initial_material_counts":initial,"initial_material_readback":initial_inventory,
		"physical_full_roster":value.physical,"transitions":transitions,"release_samples":release_samples,
		"settled_status":settled_status,"settled":settled,"chemical_inputs":chemical_inputs,
		"chemical_initial":chemical_initial,"initial_terrain":initial_terrain,"chemical_samples":chemical_samples,
		"final":chemical_observation(value),"final_terrain":chemical_terrain(value.owner),
		"losses":losses,"source_inputs":"explicit native Wall and Acid authoring; one explicit source bridge erase per material",
		"automatic_wake":false,"deposition_count_semantics":"lifetime motion retirements, not current remaining material",
		"workers_requested":4,"mechanical_segments":4})
	close(value)


func run() -> void:
	material_acid_wells()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"chemical wells close actual selected owner lease")
	print("M5_RENAISSANCE_NATIVE_CHEMISTRY ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"completed_transfers":lifecycle_transfers,"canonical_405_matched_cases":"NOT_RUN",
		"transformation_register":"cybersand.m5.native-material-acid-wells.v1","disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
