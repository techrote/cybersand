extends "res://tests/test_object_shard_m5_micro_roster.gd"

## One continuing actual World, with authored sinks and complete inventories.
var mixed_evidence: Dictionary = {}
var mixed_expected: Array = []


func mixed_checkpoint(value: Dictionary, label: String) -> void:
	var owner: RefCounted = value.owner
	var status: Dictionary = owner.m5_status()
	var inventory: Dictionary = complete_inventory(owner)
	var actual: Array[Dictionary] = actual_roster(owner)
	var resource_ids: Array[String] = []
	for resource: Dictionary in actual:
		resource_ids.append(str(resource.resource_id))
	var native: Array[Dictionary] = []
	for claim: Dictionary in status.get("motion",[]):
		var at := Vector2i(int(claim.position[0]),int(claim.position[1]))
		var cell: Dictionary = value.world.object_shard_inspect_cell(at)
		native.append({"serial":str(claim.serial),"x":at.x,"y":at.y,"actual":cell,
			"mask":value.world.rigid_body_id_at(at.x,at.y),"stored_material":value.world.stored_material_at(at.x,at.y)})
		check(cell.get("ok",false) and str(cell.get("owner","")) == "World"
			and int(cell.get("material",0)) == int(claim.material),label + ":actual moving native payload")
	check(inventory.complete_material_counts == mixed_expected,label + ":complete per-material custody")
	check(owner.roster_status().body_ids.size() == 16,label + ":ordinary full roster remains sixteen")
	mixed_evidence.checkpoints.append({"label":label,"native_tick":value.world.get_tick_index(),
		"inventory":inventory,"full_snapshot":owner.material_snapshot().duplicate(true),
		"m5_status":status.duplicate(true),"actual_physical":actual,"resource_ids":resource_ids,
		"native_readback":native})
	var deposited: Array[Dictionary] = []
	for credited: Dictionary in status.get("retirement",{}).get("native_credit",[]):
		var at := Vector2i(int(credited.x),int(credited.y))
		deposited.append({"x":at.x,"y":at.y,"actual":value.world.object_shard_inspect_cell(at),
			"mask":value.world.rigid_body_id_at(at.x,at.y),"stored_material":value.world.stored_material_at(at.x,at.y)})
	mixed_evidence.checkpoints[-1]["retirement_native_readback"] = deposited


func mixed_cut(value: Dictionary, index: int, label: String) -> int:
	var owner: RefCounted = value.owner
	var position := Vector2i(23 + index * 28,41)
	for shard: Dictionary in owner.material_snapshot().shards:
		var local := position - Vector2i(int(shard.position_x),int(shard.position_y))
		if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height):
			continue
		var cell: int = local.y * int(shard.width) + local.x
		if int(shard.materials[cell]) != 43:
			continue
		var status_before: Dictionary = owner.m5_status().duplicate(true)
		var actual_before: Array[Dictionary] = actual_roster(owner)
		var receipt: Dictionary = owner.request_material_action(int(shard.id),cell,"erase")
		if not check(receipt.get("ok",false),label + ":actual continued structural cut"):
			mixed_evidence["failure"] = receipt
			return 0
		mixed_expected[43] -= 1
		var installed: Dictionary = owner.synchronize_population(false)
		if not check(installed.get("accepted",false),label + ":actual changed parent geometry acknowledged"):
			mixed_evidence["failure"] = installed
			return 0
		check(actual_roster(owner) == actual_before,label + ":unrelated compact resources unchanged by cut")
		var after: Dictionary = owner.m5_status()
		check(after.get("motion",[]) == status_before.get("motion",[]),label + ":prior native motion identities and values preserved")
		mixed_evidence.events.append({"kind":"cut","after_label":label,"material":43,"count":1,
			"source_before":shard.duplicate(true),"source_after":owner._find_material(int(shard.id)).duplicate(true),
			"receipt":receipt.duplicate(true),"installed":installed.duplicate(true),
			"compact_before":actual_before,"status_before":status_before,"status_after":after.duplicate(true)})
		mixed_checkpoint(value,label)
		return int(shard.id)
	check(false,label + ":current full parent bridge found")
	return 0


func mixed_transfer(value: Dictionary, parent: int, compact: bool, label: String) -> bool:
	var owner: RefCounted = value.owner
	var before: Dictionary = owner.m5_status().duplicate(true)
	var started: int = Time.get_ticks_usec()
	var receipt: Dictionary = owner.request_m5_microfragment(parent) if compact else owner.request_m5_transfer(parent,true)
	var elapsed: int = Time.get_ticks_usec() - started
	if not check(receipt.get("accepted",false),label + ":attributable actual material transfer"):
		mixed_evidence["failure"] = receipt
		return false
	exact_source_partition(receipt,label)
	var after: Dictionary = owner.m5_status()
	var existing: Dictionary = {}
	for claim: Dictionary in after.get("motion",[]):
		existing[str(claim.serial)] = claim
	for claim: Dictionary in before.get("motion",[]):
		check(existing.get(str(claim.serial),{}) == claim,label + ":simultaneous release preserves earlier motion")
	mixed_evidence.events.append({"kind":"transfer","after_label":label,"destination":"compact" if compact else "native",
		"receipt":receipt.duplicate(true),"status_before":before,"status_after":after.duplicate(true),"admission_usec":elapsed})
	mixed_checkpoint(value,label)
	return true


func continuing_mixed_specimen() -> void:
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	mixed_evidence = {"case_id":"M5-R6-continuing-mixed-lifecycle-001","checkpoints":[],"events":[],"intervals":[],
		"retirement_refusals":[],"projection_max_corner_residual_cells":0.05,"physical_full_roster":value.physical,
		"scope":"actual continuing World; stationary full sources and freely falling compact fragments; no physical-equivalence claim"}
	if not value.valid:
		mixed_evidence["failure"] = value.get("synchronization",value.get("admission",{}))
		records.append(mixed_evidence)
		close(value)
		return
	# Full sources stay in the exact-grid continued-cut domain. Compact resources
	# use the owner's admitted gravity and move in that same mechanical space.
	for row: Dictionary in owner._material_bodies.values():
		row.node.gravity_scale = 0.0
	mixed_evidence["full_source_gravity_scale"] = 0.0
	mixed_evidence["compact_gravity"] = 156.0
	mixed_expected = complete_inventory(owner).complete_material_counts.duplicate()
	mixed_checkpoint(value,"initial")
	var first: int = mixed_cut(value,0,"cut-first-compact")
	if first == 0 or not mixed_transfer(value,first,true,"first-compact"):
		_finish_mixed(value)
		return
	var native_parent: int = mixed_cut(value,4,"cut-first-native")
	if native_parent == 0 or not mixed_transfer(value,native_parent,false,"first-native") or not mixed_advance(value,6):
		_finish_mixed(value)
		return
	mixed_checkpoint(value,"both-representations-moving")
	check(int(owner.m5_status().motion_active) > 0 and int(owner.m5_status().microfragment_count) > 0,
		"mixed:prior native and compact material active before continuing destruction")
	var second: int = mixed_cut(value,1,"cut-during-mixed-motion")
	if second == 0 or not mixed_transfer(value,second,true,"second-compact") or not mixed_advance(value,6):
		_finish_mixed(value)
		return
	var simultaneous: int = mixed_cut(value,5,"cut-during-earlier-native-motion")
	if simultaneous == 0 or not mixed_transfer(value,simultaneous,false,"simultaneous-native"):
		_finish_mixed(value)
		return
	check(int(owner.m5_status().motion_active) == 18,"mixed:two simultaneous exact native releases")
	_mixed_retire_and_reuse(value)


func _mixed_retire_and_reuse(value: Dictionary) -> void:
	var owner: RefCounted = value.owner
	var prepared: Dictionary = {}
	for block: int in range(50):
		if not mixed_advance(value,12):
			_finish_mixed(value)
			return
		if block < 9:
			continue
		prepared = owner.request_m5_micro_retirement(0,"Prepared")
		if prepared.get("accepted",false):
			break
		mixed_evidence.retirement_refusals.append({"native_tick":value.world.get_tick_index(),"receipt":prepared.duplicate(true)})
	if not check(prepared.get("accepted",false),"mixed:actual settled compact eligible for conservative native retirement"):
		mixed_evidence["failure"] = prepared
		_finish_mixed(value)
		return
	var old_generation: String = str(prepared.retirement.destination_generation)
	var old_resource: String = str(prepared.retirement.source_observation.resource_id)
	mixed_checkpoint(value,"retirement-prepared")
	var retired: Dictionary = owner.continue_m5_micro_retirement()
	if not check(retired.get("accepted",false),"mixed:native credit terrain ack actual physical retirement and slot release"):
		mixed_evidence["failure"] = retired
		_finish_mixed(value)
		return
	mixed_evidence.events.append({"kind":"retirement","after_label":"compact-retired","receipt":retired.retirement.duplicate(true),
		"full_receipt":retired.duplicate(true)})
	mixed_checkpoint(value,"compact-retired")
	var reuse: int = mixed_cut(value,2,"cut-after-acknowledged-retirement")
	if reuse == 0 or not mixed_transfer(value,reuse,true,"compact-slot-reused"):
		_finish_mixed(value)
		return
	var reused: Dictionary = owner.m5_status().microfragments[0]
	check(reused.active and str(reused.observation.destination_generation) != old_generation
		and str(reused.observation.resource_id) != old_resource,"mixed:acknowledged slot reused with fresh generation and raw resource")
	var later: int = mixed_cut(value,6,"further-cut-after-live-reuse")
	if later == 0 or not mixed_transfer(value,later,false,"further-native-after-live-reuse") or not mixed_advance(value,36):
		_finish_mixed(value)
		return
	mixed_checkpoint(value,"continuing-after-live-reuse")
	check(int(owner.m5_status().debris.deposited) > 0,"mixed:earlier native rubble remains after later destruction")
	_finish_mixed(value)


func _finish_mixed(value: Dictionary) -> void:
	mixed_evidence["final_inventory"] = complete_inventory(value.owner)
	mixed_evidence["final_status"] = value.owner.m5_status().duplicate(true)
	var helper: RefCounted = value.owner._m5_micro_destination
	close(value)
	mixed_evidence["shutdown_pending_custody"] = value.owner._m5_pending
	mixed_evidence["resources_retired_on_shutdown"] = helper == null or helper._slots.is_empty()
	records.append(mixed_evidence)


func run() -> void:
	continuing_mixed_specimen()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"mixed:all selected-space leases retired")
	print("M5_RENAISSANCE_MIXED_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"scope":"actual continuing mixed destruction and reusable material lifecycle; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)


func mixed_advance(value: Dictionary, count: int, segments: int = 4) -> bool:
	var owner: RefCounted = value.owner
	for interval: int in range(count):
		var before: int = value.world.get_tick_index()
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(segments)
		var duration: int = Time.get_ticks_usec() - started
		if not check(advanced.get("accepted",false),"mixed:shared selected/native interval"):
			mixed_evidence["failure"] = advanced
			return false
		var status: Dictionary = owner.m5_status()
		var inventory: Dictionary = complete_inventory(owner)
		check(value.world.get_tick_index() == before + 1,"mixed:one completed native interval")
		check(inventory.complete_material_counts == mixed_expected,"mixed:continuing exact material ledger")
		check(owner.roster_status().body_ids.size() == 16,"mixed:unchanged ordinary full roster")
		var observations: Array[Dictionary] = []
		for compact: Dictionary in status.get("microfragments",[]):
			if compact.active:
				check(int(compact.completed_native_tick) == value.world.get_tick_index()
					and int(compact.observation.physics_step) == owner._manual_step_count,"mixed:one complete compact cohort")
				observations.append(compact.observation.duplicate(true))
		mixed_evidence.intervals.append({"native_tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
			"segments":segments,"owner_usec":duration,"active_native":int(status.get("motion_active",0)),
			"active_compact":int(status.get("microfragment_count",0)),"material_counts":inventory.complete_material_counts,
			"compact_observations":observations,"debris":status.get("debris",{}).duplicate(true)})
	return true
