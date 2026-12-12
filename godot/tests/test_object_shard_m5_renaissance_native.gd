extends "res://tests/test_object_shard_m5_native_population.gd"

# Successor behavior has separate specimen IDs. Historical H tests/evidence keep
# their original sequential-release domain and are not relabelled by this file.
func material_readback(owner: RefCounted) -> Dictionary:
	var snapshot: Dictionary = owner.material_snapshot()
	var coherent: Array[Dictionary] = []
	for shard: Dictionary in snapshot.shards:
		if shard.owns_inventory:
			coherent.append({"id":shard.id,"generation":shard.generation,"owns_inventory":shard.owns_inventory,
				"materials":shard.materials,"material_revision":shard.material_revision})
	return {"native_material_counts":snapshot.world_material_counts,"coherent":coherent,
		"held_inventory":owner.m5_status().get("held_inventory",[])}


func lifecycle_step(value: Dictionary, expected: Array[int], segments: int = 4) -> Dictionary:
	var before_tick: int = value.world.get_tick_index()
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = value.owner.run_material_interval(segments)
	var elapsed: int = Time.get_ticks_usec()-started
	if not check(result.get("accepted",false),"Renaissance actual native and selected-mechanical interval"):
		records.append({"case_id":"renaissance-native-interval-failure","result":result,
			"native":value.world.mechanical_interval_status(),"status":value.owner.m5_status()})
		return {"ok":false,"result":result}
	check(value.world.get_tick_index() == before_tick+1,"Renaissance exactly one completed native interval")
	if not expected.is_empty():
		check(complete_material_counts(value.owner) == expected,"Renaissance exact complete per-material inventory")
	var status: Dictionary = value.owner.m5_status()
	if int(status.get("motion_active",0)) > 0:
		check(status.get("debris",{}).get("gravity_law","") == "original_60_ballistic",
			"gameplay release and wake use the selected per-particle ballistic law")
	motion_balance(status,"Renaissance native interval")
	var observations: Array[Dictionary] = []
	for claim: Dictionary in status.get("motion",[]):
		var at := Vector2i(int(claim.position[0]),int(claim.position[1]))
		var actual: Dictionary = value.world.object_shard_inspect_cell(at)
		native_motion_readbacks += 1
		check(actual.get("ok",false) and actual.get("owner","") == "World"
			and int(actual.get("material",-1)) == int(claim.material) and int(claim.material) in [7,43,62]
			and int(actual.get("state_a",-1)) == 0 and int(actual.get("state_b",-1)) == 0
			and int(actual.get("temperature",-1)) == 200,"actual admitted native structural material payload")
		check(value.world.stored_material_at(at.x,at.y) == int(claim.material)
			and value.world.rigid_body_id_at(at.x,at.y) == 0,"actual native claims remain outside protected coherent occupancy")
		observations.append({"serial":claim.serial,"x":at.x,"y":at.y,"material":int(actual.get("material",-1)),
			"state_a":int(actual.get("state_a",-1)),"state_b":int(actual.get("state_b",-1)),
			"temperature":int(actual.get("temperature",-1)),"mask":value.world.rigid_body_id_at(at.x,at.y)})
	return {"ok":true,"status":status,"interval_usec":elapsed,"native_readback":observations,
		"material_counts":complete_material_counts(value.owner),"tick":value.world.get_tick_index(),
		"material_readback":material_readback(value.owner),"segments":segments,
		"full_body_count":value.owner.roster_status().body_ids.size(),
		"workers_observed":int(value.world.get_wave_flow_status().get("workers_observed",-1))}


func claim_map(status: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for claim: Dictionary in status.get("motion",[]):
		check(not result.has(str(claim.serial)),"unique actual native motion identity")
		result[str(claim.serial)] = claim.duplicate(true)
	return result


func preserved(before: Dictionary, after: Dictionary, label: String) -> bool:
	var old: Dictionary = claim_map(before)
	var current: Dictionary = claim_map(after)
	var result: bool = true
	for id: String in old:
		result = check(current.has(id) and current.get(id,{}) == old[id],label+": exact prior motion retained") and result
	if before.has("debris"):
		result = check(int(after.debris.revoked) == int(before.debris.revoked),label+": no unaffected claim revoked") and result
	return result


func material_fixture(workers: int) -> Dictionary:
	var value: Dictionary = fixture(0,workers,0.0)
	if not value.valid:
		return value
	var material_ids: Array[int] = [43,7,62]
	while material_ids.size() < 16:
		material_ids.append(43)
	for index: int in range(16):
		var origin := Vector2i(20+index*28,40)
		for y: int in range(3):
			for x: int in [0,1,2,4,5,6]:
				check(value.world.object_shard_edit_cell(origin+Vector2i(x,y),material_ids[index],0,0,200).get("ok",false),
					"actual native structural material authored")
		check(value.world.object_shard_edit_cell(origin+Vector2i(3,1),material_ids[index],0,0,200).get("ok",false),
			"actual material-specific bridge authored")
	var admitted: Dictionary = value.owner.synchronize_population()
	if not check(admitted.get("accepted",false),"sixteen mixed-material full coherent sources admitted"):
		value.valid = false
		value["source_admission"] = admitted
		return value
	value.physical = []
	for id: Variant in value.owner._material_bodies:
		var node: RigidBody2D = value.owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		var installed: bool = PhysicsServer2D.body_get_space(rid) == value.view.world_2d.space and PhysicsServer2D.body_get_shape_count(rid) > 0
		check(installed,"material-specific source actual selected-backend resource")
		value.physical.append({"id":int(id),"rid":str(rid.get_id()),"space":str(value.view.world_2d.space.get_id()),
			"shapes":PhysicsServer2D.body_get_shape_count(rid),"installed":installed})
	check(value.owner.roster_status().body_ids.size() == 16,"ordinary full coherent cap remains sixteen")
	value["material_ids"] = material_ids
	return value


func cut_material(value: Dictionary, index: int, material: int) -> Dictionary:
	var position := Vector2i(23+index*28,41)
	for shard: Dictionary in value.owner.material_snapshot().shards:
		var local := position-Vector2i(int(shard.position_x),int(shard.position_y))
		if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height):
			continue
		var cell: int = local.y*int(shard.width)+local.x
		if int(shard.materials[cell]) != material:
			continue
		var prior: Dictionary = value.owner.m5_status().duplicate(true)
		var before: Array[int] = complete_material_counts(value.owner)
		var inventory_before: Dictionary = material_readback(value.owner)
		var edited: Dictionary = value.owner.request_material_action(int(shard.id),cell,"erase")
		if not check(edited.get("ok",false),"further actual coherent cut while prior native debris remains active"):
			print("M5_NATIVE_CUT_REFUSAL ",JSON.stringify({"source_id":int(shard.id),"material":material,
				"native_tick":value.world.get_tick_index(),"active_claims":int(prior.get("motion_active",0)),"receipt":edited}))
			return {"ok":false,"receipt":edited}
		var synced: Dictionary = value.owner.synchronize_population(false)
		if not check(synced.get("accepted",false),"further cut installs actual retained-parent geometry"):
			print("M5_NATIVE_GEOMETRY_REFUSAL ",JSON.stringify({"source_id":int(shard.id),"material":material,
				"native_tick":value.world.get_tick_index(),"active_claims":int(prior.get("motion_active",0)),"receipt":synced,
				"owner_fault":value.owner._material_fault,"events":value.owner._material_events}))
			return {"ok":false,"receipt":synced}
		var after: Array[int] = complete_material_counts(value.owner)
		var expected: Array[int] = before.duplicate()
		expected[material] -= 1
		check(after == expected,"only the explicit structural erase changes complete inventory")
		preserved(prior,value.owner.m5_status(),"further structural cut")
		return {"ok":true,"id":int(shard.id),"source_before":shard.duplicate(true),"source_after":value.owner._find_material(int(shard.id)).duplicate(true),
			"material":material,"index":cell,"native_tick":value.world.get_tick_index(),"counts_before":before,"counts_after":after,
			"inventory_before":inventory_before,"inventory_after":material_readback(value.owner),
			"motion_before":prior,"motion_after":value.owner.m5_status().duplicate(true)}
	check(false,"material-specific coherent bridge found")
	return {"ok":false}


func continuing_material_releases(workers: int) -> void:
	var value: Dictionary = material_fixture(workers)
	if not value.valid:
		records.append({"case_id":"renaissance-native-material-fixture-failed","detail":value.get("source_admission",{})})
		close(value)
		return
	var initial: Array[int] = complete_material_counts(value.owner)
	var initial_readback: Dictionary = material_readback(value.owner)
	var transitions: Array[Dictionary] = []
	var samples: Array[Dictionary] = []
	var expected: Array[int] = initial.duplicate()
	for index: int in range(3):
		var material: int = value.material_ids[index]
		var cut_record: Dictionary = cut_material(value,index,material)
		if not cut_record.ok:
			records.append({"case_id":"renaissance-native-material-cut-failed","detail":cut_record})
			close(value)
			return
		expected[material] -= 1
		var prior: Dictionary = value.owner.m5_status().duplicate(true)
		var started: int = Time.get_ticks_usec()
		var transfer: Dictionary = value.owner.request_m5_transfer(int(cut_record.id),true)
		var duration: int = Time.get_ticks_usec()-started
		remember_transfer("renaissance-native-material-%d-workers-%d" % [material,workers],transfer)
		if not transfer.get("accepted",false):
			close(value)
			return
		check(int(transfer.motion_admitted) == 9 and int(transfer.motion_active) == (index+1)*9,
			"each exact source transfer increases simultaneous active native population")
		preserved(prior,transfer,"further actual native release")
		check(complete_material_counts(value.owner) == expected,"actual source debit and native material credit close exactly")
		transitions.append({"cut":cut_record,"prior_motion":prior,"transfer":transfer.duplicate(true),"admission_usec":duration})
		for step: int in range(6):
			var advanced: Dictionary = lifecycle_step(value,expected,4)
			if not advanced.ok:
				close(value)
				return
			samples.append(advanced)
	check(int(value.owner.m5_status().motion_active) == 27,"all three materials simultaneously move in actual World")
	for step: int in range(240):
		if int(value.owner.m5_status().motion_active) == 0:
			break
		var advanced: Dictionary = lifecycle_step(value,expected,4)
		if not advanced.ok:
			close(value)
			return
		samples.append(advanced)
	var final_status: Dictionary = value.owner.m5_status()
	check(int(final_status.motion_active) == 0 and int(final_status.debris.deposited) == 27
		and int(final_status.debris.revoked) == 0,"three admitted materials naturally retire without unrelated revocation")
	records.append({"case_id":"renaissance-native-continuing-materials-w%d" % workers,"workers_requested":workers,
		"initial_material_counts":initial,"final_material_counts":complete_material_counts(value.owner),
		"initial_material_readback":initial_readback,"final_material_readback":material_readback(value.owner),
		"physical_full_roster":value.physical,"transitions":transitions,"samples":samples,"final_status":final_status,
		"chemical_transformations":"NOT_RUN_IN_THIS_SPECIMEN","timing_scope":"direct owner calls; diagnostics excluded"})
	close(value)


func continuing_same_parent() -> void:
	var value: Dictionary = population_fixture(3,3,16,4)
	if not value.valid:
		close(value)
		return
	var expected: Array[int] = complete_material_counts(value.owner)
	var initial_readback: Dictionary = material_readback(value.owner)
	var first: Dictionary = value.owner.request_m5_transfer(int(value.source_id),true)
	remember_transfer("renaissance-native-same-parent-first",first)
	if not first.get("accepted",false):
		close(value)
		return
	var earlier: Dictionary = value.owner.m5_status().duplicate(true)
	var second: Dictionary = value.owner.request_m5_transfer(int(value.source_id),true)
	remember_transfer("renaissance-native-same-parent-second",second)
	if not second.get("accepted",false):
		close(value)
		return
	preserved(earlier,second,"same-parent subsequent exact capture")
	check(int(second.motion_active) == 18 and int(second.motion_admitted) == 9,"same source supplies simultaneous independent native components")
	check(str(first.transaction) != str(second.transaction) and str(first.capture.material_revision) != str(second.capture.material_revision),
		"changed source recaptured with fresh material revision and transaction")
	var samples: Array[Dictionary] = []
	for step: int in range(240):
		if int(value.owner.m5_status().motion_active) == 0:
			break
		var advanced: Dictionary = lifecycle_step(value,expected,4)
		if not advanced.ok:
			close(value)
			return
		samples.append(advanced)
	var final_status: Dictionary = value.owner.m5_status()
	check(int(final_status.motion_active) == 0 and int(final_status.debris.deposited) == 18
		and int(final_status.debris.revoked) == 0,"same-parent repeated native deposits all retain custody")
	records.append({"case_id":"renaissance-native-continuing-same-parent","initial_material_counts":expected,
		"final_material_counts":complete_material_counts(value.owner),"physical_full_roster":value.physical,
		"initial_material_readback":initial_readback,"final_material_readback":material_readback(value.owner),
		"first_transfer":first,"second_transfer":second,"samples":samples,"final_status":final_status})
	close(value)


func simultaneous_large_cohort() -> void:
	var value: Dictionary = fixture(12,4,0.0)
	if not value.valid:
		close(value)
		return
	for group: int in range(4):
		var origin := Vector2i(20+group*80,100)
		for island: int in range(2):
			for y: int in range(16):
				for x: int in range(16):
					check(value.world.object_shard_edit_cell(origin+Vector2i(island*17+x,y),43,0,0,200).get("ok",false),
						"large simultaneous actual native structure authored")
		check(value.world.object_shard_edit_cell(origin+Vector2i(16,8),43,0,0,200).get("ok",false),
			"large simultaneous real structural bridge")
	var admitted: Dictionary = value.owner.synchronize_population()
	if not check(admitted.get("accepted",false),"four large parents complete actual sixteen-body roster"):
		records.append({"case_id":"renaissance-native-large-admission-failed","detail":admitted})
		close(value)
		return
	var sources: Array[int] = []
	for group: int in range(4):
		var found: int = 0
		for shard: Dictionary in value.owner.material_snapshot().shards:
			if int(shard.position_x) == 19+group*80 and int(shard.position_y) == 99 and int(shard.structural) == 513:
				found = int(shard.id)
				var at: int = 9*int(shard.width)+17
				check(int(shard.materials[at]) == 43,"large cohort selects exact body-local bridge")
				var erased: Dictionary = value.owner.request_material_action(found,at,"erase")
				if not check(erased.get("ok",false),"large cohort actual structural cut"):
					close(value)
					return
				break
		if not check(found > 0,"large cohort actual source identified"):
			close(value)
			return
		sources.append(found)
		if not check(value.owner.synchronize_population(false).get("accepted",false),"large cohort actual post-cut geometry"):
			close(value)
			return
	value.physical = []
	for id: Variant in value.owner._material_bodies:
		var node: RigidBody2D = value.owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		var installed: bool = PhysicsServer2D.body_get_space(rid) == value.view.world_2d.space and PhysicsServer2D.body_get_shape_count(rid) > 0
		check(installed,"large cohort independently installed selected-backend source")
		value.physical.append({"id":int(id),"rid":str(rid.get_id()),"space":str(value.view.world_2d.space.get_id()),
			"shapes":PhysicsServer2D.body_get_shape_count(rid),"installed":installed})
	var expected: Array[int] = complete_material_counts(value.owner)
	var initial_readback: Dictionary = material_readback(value.owner)
	var transitions: Array[Dictionary] = []
	for group: int in range(4):
		var previous: Dictionary = value.owner.m5_status().duplicate(true)
		var started: int = Time.get_ticks_usec()
		var transfer: Dictionary = value.owner.request_m5_transfer(sources[group],true)
		var elapsed: int = Time.get_ticks_usec()-started
		remember_transfer("renaissance-native-population-1024-part-%d" % group,transfer)
		if not transfer.get("accepted",false):
			close(value)
			return
		preserved(previous,transfer,"large cohort later source admission")
		check(int(transfer.motion_admitted) == 256 and int(transfer.motion_active) == (group+1)*256,
			"large actual native population grows without revoking prior claims")
		check(complete_material_counts(value.owner) == expected,"large cohort exact authoritative material partition")
		transitions.append({"prior_motion":previous,"transfer":transfer.duplicate(true),"admission_usec":elapsed})
	var samples: Array[Dictionary] = []
	for step: int in range(400):
		if int(value.owner.m5_status().motion_active) == 0:
			break
		var advanced: Dictionary = lifecycle_step(value,expected,4)
		if not advanced.ok:
			close(value)
			return
		samples.append(advanced)
	var final_status: Dictionary = value.owner.m5_status()
	check(int(final_status.motion_active) == 0 and int(final_status.debris.deposited) == 1024
		and int(final_status.debris.revoked) == 0,"all 1,024 actual native cells naturally deposit")
	records.append({"case_id":"renaissance-native-simultaneous-population-1024","workers_requested":4,
		"initial_material_counts":expected,"final_material_counts":complete_material_counts(value.owner),
		"initial_material_readback":initial_readback,"final_material_readback":material_readback(value.owner),
		"physical_full_roster":value.physical,"transitions":transitions,"samples":samples,"final_status":final_status,
		"experimental_claim_limit":4096,"atoms_per_transfer":256,"peak_native_claims":1024})
	close(value)


func run() -> void:
	continuing_material_releases(1)
	continuing_material_releases(4)
	continuing_same_parent()
	simultaneous_large_cohort()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"native Renaissance fixtures close actual mechanical leases")
	print("M5_RENAISSANCE_NATIVE ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"completed_transfers":lifecycle_transfers,"independent_native_motion_readbacks":native_motion_readbacks,
		"scope":"actual Registry debit and selected-backend geometry; simultaneous native materials and continuing structural cuts",
		"canonical_405_matched_cases":"NOT_RUN","disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
