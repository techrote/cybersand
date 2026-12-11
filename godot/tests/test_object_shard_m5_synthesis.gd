extends SceneTree

const MaterialOwner = preload("res://scripts/object_shard_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var held_fixtures: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func census(owner: RefCounted) -> int:
	var snapshot: Dictionary = owner.material_snapshot()
	if not snapshot.has("world_material_counts"):
		return -1
	var total: int = snapshot.world_material_counts[43]
	for shard: Dictionary in snapshot.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				if material == 43:
					total += 1
	for atom: Dictionary in owner.m5_status().get("held_inventory",[]):
		if int(atom.material) == 43:
			total += 1
	return total


func fixture(count: int, workers: int = 1, gravity: float = 156.0,
		native_motion_contract: String = "diagnostic_fixed60") -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var result: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,
		"valid":false,"physical":[],"count":count}
	if not check(world != null and world.has_method("object_shard_m5_action"),
		"source-matched new native M5 extension required"):
		return result
	if not check(world.diagnostic_reset({"extent":Vector2i(512,256),"workbench":true,
		"workers":workers}),"actual native World construction"):
		return result
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,220),Vector2i(512,4),1),"native supporting terrain")
	check(world.simulation_tick(),"initial completed native boundary")
	var admitted: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,512,256),gravity,native_motion_contract)
	if not check(admitted.get("accepted",false),"existing same-space material owner"):
		result["admission"] = admitted
		return result
	for index: int in range(count):
		var origin := Vector2i(20 + index * 28,40)
		for y: int in range(3):
			for x: int in [0,1,2,4,5,6]:
				check(world.object_shard_edit_cell(origin + Vector2i(x,y),43,0,0,200).get("ok",false),
					"native ambient RedBrick authored")
		check(world.object_shard_edit_cell(origin + Vector2i(3,1),43,0,0,200).get("ok",false),
			"actual structural bridge authored")
	var synchronized: Dictionary = owner.synchronize_population()
	if not check(synchronized.get("accepted",false),"actual full bodies admitted"):
		result["synchronization"] = synchronized
		return result
	var physical: Array[Dictionary] = []
	for id: Variant in owner._material_bodies:
		var node: RigidBody2D = owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		var installed: bool = (PhysicsServer2D.body_get_mode(rid) == PhysicsServer2D.BODY_MODE_RIGID
			and PhysicsServer2D.body_get_space(rid) == view.world_2d.space
			and PhysicsServer2D.body_get_shape_count(rid) > 0)
		check(installed,"independent actual full-body resource readback")
		physical.append({"id":int(id),"rid":str(rid.get_id()),
			"space":str(PhysicsServer2D.body_get_space(rid).get_id()),
			"shapes":PhysicsServer2D.body_get_shape_count(rid),"installed":installed})
	check(physical.size() == count and owner.roster_status().body_ids.size() == count,
		"exact actual full coherent roster")
	check(census(owner) == count * 19,"initial complete authored RedBrick census")
	result["physical"] = physical
	result["valid"] = true
	return result


func cut(value: Dictionary, index: int = 0) -> int:
	var owner: RefCounted = value.owner
	var position := Vector2i(23 + index * 28,41)
	for shard: Dictionary in owner.material_snapshot().shards:
		var local := position - Vector2i(int(shard.position_x),int(shard.position_y))
		if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height):
			continue
		var cell: int = local.y * int(shard.width) + local.x
		if int(shard.materials[cell]) != 43:
			continue
		var edited: Dictionary = owner.request_material_action(int(shard.id),cell,"erase")
		if not check(edited.get("ok",false),"actual coherent bridge debit"):
			return 0
		var synchronized: Dictionary = owner.synchronize_population(false)
		if not check(synchronized.get("accepted",false),"post-cut parent installed geometry"):
			return 0
		return int(shard.id)
	check(false,"coherent bridge located")
	return 0


func close(value: Dictionary) -> void:
	if value.world == null:
		value.view.free()
		return
	if value.owner.m5_status().get("pending",false):
		# Preserve actual pending custody until process disposal on failed tests.
		held_fixtures.append(value)
		return
	value.owner.shutdown()
	check(value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),
		"explicit replacement after completed transfer")
	value.view.free()


func specimen(count: int, dynamic: bool, interruption: String = "", workers: int = 1,
		segments: int = 4) -> void:
	var value: Dictionary = fixture(count,workers)
	var owner: RefCounted = value.owner
	var label: String = "full%d-%s-%s-w%d-s%d" % [count,"moving" if dynamic else "static",
		interruption if not interruption.is_empty() else "complete",workers,segments]
	if not value.valid:
		records.append({"case_id":label,"fixture":value.get("admission",value.get("synchronization",{}))})
		close(value)
		return
	var id: int = cut(value)
	if id == 0:
		close(value)
		return
	var ordinary: Dictionary = {}
	if count == 16:
		var before_probe: Dictionary = owner.material_snapshot()
		ordinary = value.world.object_shard_prepare_next()
		var after_probe: Dictionary = owner.material_snapshot()
		ordinary["fragment_refusal_delta"] = int(after_probe.metrics.fragment_refusals) - int(before_probe.metrics.fragment_refusals)
		ordinary["full_body_count"] = owner.roster_status().body_ids.size()
		for shard: Dictionary in before_probe.shards:
			if int(shard.id) == id:
				ordinary["source_payload_before"] = str(shard.payload_digest)
		for shard: Dictionary in after_probe.shards:
			if int(shard.id) == id:
				ordinary["parent_fragment_deferred"] = bool(shard.fragment_deferred)
				ordinary["parent_split_pending"] = bool(shard.split_pending)
				ordinary["source_payload_after"] = str(shard.payload_digest)
		# prepare_next may finish its later native discovery with Busy. The
		# actual split refusal is the per-parent deferred flag and counter.
		check(str(ordinary.get("outcome","")) in ["Busy","Capacity"]
			and ordinary.get("parent_fragment_deferred",false)
			and ordinary.get("parent_split_pending",false)
			and int(ordinary.fragment_refusal_delta) == 1
			and int(ordinary.full_body_count) == 16
			and ordinary.source_payload_before == ordinary.source_payload_after,
			"ordinary full-rigid split actually deferred at installed sixteen")
	var before_tick: int = value.world.get_tick_index()
	var before: int = census(owner)
	var transfer: Dictionary = owner.request_m5_transfer(id,dynamic,interruption)
	if not interruption.is_empty() and transfer.get("ok",false):
		check(census(owner) == before,"postcommit pending custody exact census")
		check(not owner.run_material_interval(segments).get("accepted",false),"pending custody fences physical time")
		check(value.world.get_tick_index() == before_tick,"pending interruption consumes no tick")
		check(not value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),
			"replacement refuses while actual transfer pending")
		var source: RigidBody2D = owner._material_bodies[id].node
		check(not owner._m5_operation("frozen",source).get("ok",false),"duplicate physical acknowledgement refused")
		check(not owner._m5_operation("geometry",source,{"transaction":owner._m5_transaction+1}).get("ok",false),
			"stale transaction acknowledgement refused")
		records.append({"case_id":"interrupted-"+label,"status":owner.m5_status().duplicate(true)})
		transfer = owner.continue_m5_transfer()
	if not check(transfer.get("accepted",false) and str(transfer.get("phase","")) == "Complete",
		label+":actual authoritative transfer completed"):
		records.append({"case_id":label,"failure":transfer,"status":owner.m5_status(),
			"physical_roster":value.physical,"ordinary_rigid_refusal":ordinary})
		close(value)
		return
	transfer = transfer.duplicate(true)
	check(value.world.get_tick_index() == before_tick,"transfer consumes no extra native interval")
	check(census(owner) == before,"exact once source debit and native credit")
	check(int(transfer.held_atoms) == 0,"acknowledged custody retired")
	check(int(transfer.full_body_count) == count and int(transfer.active_full_body_count) == count,
		"ordinary coherent roster remains unchanged")
	check(transfer.native_credit.size() == 9,"nine actual native destination credits")
	check(transfer.physical_before.verified and transfer.physical_after.verified,
		"actual parent geometry before and after")
	if dynamic:
		check(int(transfer.motion_admitted) == 9,"every credited cell receives an admitted motion claim")
	var interval_usec: Array[int] = []
	var completed: int = 0
	for interval: int in range(100 if dynamic else 12):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(segments)
		var elapsed: int = Time.get_ticks_usec() - started
		if not check(advanced.get("accepted",false),label+":actual continued native and mechanical interval"):
			records.append({"case_id":label+"-progression-failure","interval":interval,"result":advanced,
				"native":value.world.mechanical_interval_status(),"status":owner.m5_status()})
			break
		completed += 1
		interval_usec.append(elapsed)
		check(census(owner) == before,"continuing exact complete authored RedBrick census")
	var after: Dictionary = owner.m5_status()
	check(value.world.get_tick_index() == before_tick + completed,"one native tick per mechanical interval")
	if dynamic:
		check(int(after.debris.relocations) > 0,"actual material-preserving native relocation")
		check(int(after.debris.intervals) == completed,"one lane frontier per native interval")
	records.append({"case_id":label,"transfer":transfer,"after":after,"physical_roster":value.physical,
		"ordinary_rigid_refusal":ordinary,"initial_census":before,"final_census":census(owner),
		"completed_intervals":completed,"segments":segments,"interval_usec":interval_usec,
		"scope":"actual native and selected-backend same-space owner; stationary RedBrick release"})
	close(value)


func run() -> void:
	specimen(1,false)
	specimen(16,false)
	specimen(16,true)
	specimen(16,false,"CommittedHeld")
	specimen(16,true,"WorldCommitted")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all completed material mechanical leases retired")
	print("M5_SYNTHESIS_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,
		"scope":"stationary grid-aligned ambient RedBrick transfer; inherited release velocity zero; experimental Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
