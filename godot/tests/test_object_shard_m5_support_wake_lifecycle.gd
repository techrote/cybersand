extends "res://tests/test_object_shard_m5_contact_erasure.gd"

## These adversaries change only detached receipts or explicitly identified
## derived resource configuration. Corrected resources must complete the same
## native transaction; no material rollback or mechanical step is permitted.
func cut_ack(shard: Dictionary, kind: String) -> Dictionary:
	var result: Dictionary = {"kind":kind}
	for key: String in ["session","id","generation","transaction","body_generation",
		"geometry_revision","payload_digest","mask_digest","shape_digest"]:
		result[key] = shard[key]
	return result


func retained_cut(value: Dictionary, id: int, expected_census: int, tick: int, step: int, atoms: Array) -> bool:
	return (value.owner._native_world==value.world and value.owner._initialized
		and value.world.get_tick_index()==tick and value.owner._manual_step_count==step
		and census(value.owner)==expected_census and value.owner.m5_status().get("continuing_geometry_pending",false)
		and contact_full_snapshot(value.owner,id).get("geometry_pending",false)
		and value.owner.m5_status().microfragment.inventory==atoms)


func stale_cut_receipts(value: Dictionary, id: int, node: RigidBody2D, ack: Dictionary, out: Dictionary) -> void:
	var owner: RefCounted = value.owner
	var tick: int = value.world.get_tick_index()
	var step: int = owner._manual_step_count
	var count: int = census(owner)
	var atoms: Array = owner.m5_status().microfragment.inventory.duplicate(true)
	for key: String in ["transaction","body_generation","geometry_revision","payload_digest","mask_digest","shape_digest"]:
		var wrong: Dictionary = ack.duplicate(true)
		wrong[key] = str(wrong[key])+"0" if key.ends_with("digest") else int(wrong[key])+1
		var refused: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":wrong})
		check(not refused.get("accepted",false) and retained_cut(value,id,count,tick,step,atoms),
			"stale cut "+key+" cannot acknowledge or consume custody")
		out.refusals.append({"adversary":key,"receipt":refused})
	var stale_owner: Dictionary = owner._m5_operation("cut_geometry",node,
		{"receipt":ack,"owner_generation":owner._generation+1})
	check(not stale_owner.get("accepted",false) and retained_cut(value,id,count,tick,step,atoms),
		"stale owner generation preserves the pending cut")
	out.refusals.append({"adversary":"owner_generation","receipt":stale_owner})
	var fake := RigidBody2D.new()
	var wrong_resource: Dictionary = owner._m5_operation("cut_geometry",fake,{"receipt":ack})
	check(not wrong_resource.get("accepted",false) and retained_cut(value,id,count,tick,step,atoms),
		"another actual object cannot acknowledge the captured source RID")
	fake.free()
	out.refusals.append({"adversary":"source_resource","receipt":wrong_resource})


func retirement_lifecycle() -> void:
	var value: Dictionary = fixture(1,1,0.0)
	var out: Dictionary = {"case_id":"M5-support-cut-retirement-lifecycle-v1","refusals":[]}
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var id: int = cut(value)
	var transfer: Dictionary = owner.request_m5_microfragment(id)
	if not check(id>0 and transfer.get("accepted",false),"retirement adversary has actual full and compact custody"):
		close(value)
		return
	var cells: Array[int] = contact_cells(contact_full_snapshot(owner,id))
	var total: int = census(owner)
	var atoms: Array = owner.m5_status().microfragment.inventory.duplicate(true)
	var tick: int = value.world.get_tick_index()
	var step: int = owner._manual_step_count
	var node: RigidBody2D = owner._material_bodies[id].node
	var rid: RID = node.get_rid()
	check(owner.request_material_action(id,cells[0],"erase").get("accepted",false),"actual cut commits one authorized debit")
	var shard: Dictionary = contact_full_snapshot(owner,id)
	var ack: Dictionary = cut_ack(shard,"GeometryInstalled")
	stale_cut_receipts(value,id,node,ack,out)
	var incomplete: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":ack})
	check(not incomplete.get("accepted",false) and retained_cut(value,id,total-1,tick,step,atoms),
		"uninstalled source geometry cannot complete a cut")
	out.refusals.append({"adversary":"geometry_not_installed","receipt":incomplete})
	var generation: int = value.world.get_liquid_policy_session_generation()
	var physical_hash: String = value.world.get_physical_state_hash()
	var reset: bool = value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true})
	check(not reset and value.world.get_liquid_policy_session_generation()==generation
		and value.world.get_physical_state_hash()==physical_hash,"World replacement refuses an unacknowledged cut without mutation")
	var native_retire: Dictionary = value.world.mechanical_owner_retire({"generation":owner._generation})
	check(not native_retire.get("accepted",false),"native retirement retains the pending cut")
	owner.shutdown()
	var retained: bool = (retained_cut(value,id,total-1,tick,step,atoms) and is_instance_valid(node)
		and node.get_rid()==rid and node.is_inside_tree() and owner._lease_space_id!=0)
	out["shutdown_retained_live_owner"] = retained
	out["native_retirement_refusal"] = native_retire
	if not check(retained,"shutdown preserves the actual native binding, lease and source for cut completion"):
		out["failure"] = "pending_shutdown_lost_live_owner"
		records.append(out)
		held_fixtures.append(value)
		return
	check(owner._install_material_geometry(shard).get("accepted",false) and owner._ack_material(shard,"GeometryInstalled"),
		"same cut completes forward after stale receipts and refused shutdown")
	var replay: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":ack})
	check(not replay.get("accepted",false) and census(owner)==total-1,"completed geometry acknowledgement cannot debit twice")
	out.refusals.append({"adversary":"replayed_geometry_ack","receipt":replay})
	for index: int in range(1,cells.size()-1):
		if not check(owner.request_material_action(id,cells[index],"erase").get("accepted",false)
			and owner.synchronize_population(false).get("accepted",false),"retirement preparation erases actual cells forward"):
			out["failure"] = "retirement_preparation"
			records.append(out)
			close(value)
			return
	check(owner.request_material_action(id,cells[-1],"erase").get("accepted",false),"last material cell reaches a pending actual retirement")
	shard = contact_full_snapshot(owner,id)
	ack = cut_ack(shard,"BodyRetired")
	var active: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":ack})
	check(not active.get("accepted",false) and retained_cut(value,id,total-cells.size(),tick,step,atoms),
		"last-cell retirement rejects a still-installed source collider")
	out.refusals.append({"adversary":"source_still_active","receipt":active})
	check(owner._install_material_geometry(shard).get("accepted",false) and is_instance_valid(node)
		and not node.is_inside_tree() and not PhysicsServer2D.body_get_space(rid).is_valid(),
		"retirement detaches the same actual resource without freeing its witness")
	var wrong_kind: Dictionary = ack.duplicate(true)
	wrong_kind.kind = "GeometryInstalled"
	var kind_refusal: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":wrong_kind})
	check(not kind_refusal.get("accepted",false),"last-cell acknowledgement requires the retirement kind")
	out.refusals.append({"adversary":"wrong_retirement_kind","receipt":kind_refusal})
	value.host.add_child(node)
	var attached: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":ack})
	check(not attached.get("accepted",false),"an externally reattached retiring RID cannot acknowledge")
	value.host.remove_child(node)
	out.refusals.append({"adversary":"reattached_source","receipt":attached})
	var shape: RID = PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape,Vector2.ONE)
	PhysicsServer2D.body_add_shape(rid,shape)
	var shaped: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":ack})
	check(not shaped.get("accepted",false),"a detached resource retaining a collider cannot acknowledge retirement")
	PhysicsServer2D.body_remove_shape(rid,0)
	PhysicsServer2D.free_rid(shape)
	out.refusals.append({"adversary":"retained_collider","receipt":shaped})
	check(owner._ack_material(shard,"BodyRetired") and not is_instance_valid(node)
		and not owner._material_bodies.has(id),"restored retirement witness frees the same resource exactly once")
	var retired_replay: Dictionary = owner._m5_operation("cut_geometry",null,{"receipt":ack})
	check(not retired_replay.get("accepted",false) and census(owner)==total-cells.size()
		and owner.m5_status().microfragment.inventory==atoms,"replayed retirement cannot consume surviving compact custody")
	check(value.world.get_tick_index()==tick and owner._manual_step_count==step,"all lifecycle operations consume no solver or native time")
	out.refusals.append({"adversary":"replayed_retirement_ack","receipt":retired_replay})
	var old_request: Dictionary = {"native_instance_id":owner._native_instance,"owner_generation":owner._generation,
		"world_incarnation":owner._material_incarnation,"receipt":ack}
	owner.shutdown()
	check(owner._native_world==null and owner._lease_space_id==0,"completed owner retires its native binding and space lease")
	check(value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true})
		and value.world.get_liquid_policy_session_generation()!=generation,"explicit completed World replacement advances generation")
	check(value.world.simulation_tick(),"replacement World reaches its own completed native boundary")
	var replacement: RefCounted = MaterialOwner.new()
	var initialized: Dictionary = replacement.initialize_material_owner(value.host,value.world,Rect2i(0,0,128,128),0.0)
	out["replacement_initialization"] = initialized
	check(initialized.get("accepted",false),"replacement owner acquires the retired actual space")
	var before_new: String = value.world.get_physical_state_hash()
	var obsolete: Dictionary = value.world.object_shard_m5_action("cut_geometry",old_request,null,[],true)
	check(not obsolete.get("accepted",false) and value.world.get_physical_state_hash()==before_new,
		"old cut identity cannot act in the replacement owner")
	out["replacement_refusal"] = obsolete
	out["final_tick"] = tick
	out["final_physics_step"] = step
	out["erased_cells"] = cells.size()
	value.owner = replacement
	records.append(out)
	close(value)


func support_peer_retry() -> void:
	var value: Dictionary = contact_support_fixture()
	var out: Dictionary = {"case_id":"M5-support-wake-stale-peer-forward-retry-v1","refusals":[]}
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var id: int = int(value.support_id)
	var node: RigidBody2D = owner._material_bodies[id].node
	var sleeping: bool = false
	for interval: int in range(120):
		if not check(owner.run_material_interval(4).get("accepted",false),"stale-peer fixture settles using actual mechanics"):
			break
		if actual_micro(owner).sleeping and bool(PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING)):
			sleeping = true
			break
	if not check(sleeping,"stale-peer witness starts with actual sleeping support"):
		close(value)
		return
	var count: int = census(owner)
	var tick: int = value.world.get_tick_index()
	var step: int = owner._manual_step_count
	var atoms: Array = owner.m5_status().microfragment.inventory.duplicate(true)
	var cell: int = contact_cells(contact_full_snapshot(owner,id))[0]
	check(owner.request_material_action(id,cell,"erase").get("accepted",false),"stale-peer source debit is actual")
	var shard: Dictionary = contact_full_snapshot(owner,id)
	var ack: Dictionary = cut_ack(shard,"GeometryInstalled")
	check(owner._install_material_geometry(shard).get("accepted",false),"stale-peer source geometry is actually installed")
	var peer: RigidBody2D
	for peer_id: Variant in owner._material_bodies:
		if int(peer_id)!=id:
			peer = owner._material_bodies[peer_id].node
			break
	var layer: int = peer.collision_layer
	peer.collision_layer = 0
	var changed_peer: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":ack})
	var source_still_pending: bool = retained_cut(value,id,count-1,tick,step,atoms)
	peer.collision_layer = layer
	check(not changed_peer.get("accepted",false) and source_still_pending,
		"stale support peer refuses before irreversible source acknowledgement")
	out["stale_peer_receipt"] = changed_peer
	out["native_source_ack_retained"] = source_still_pending
	var restored: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":ack})
	check(restored.get("accepted",false),"restoring only the derived peer completes the same cut forward")
	out["forward_retry"] = restored
	check(census(owner)==count-1 and value.world.get_tick_index()==tick and owner._manual_step_count==step
		and owner.m5_status().microfragment.inventory==atoms,"stale peer recovery preserves exact custody and consumed time")
	if restored.get("accepted",false):
		var actual: Dictionary = actual_micro(owner)
		var observation: Dictionary = owner.m5_status().microfragment.observation
		var completed_sleep_readback: bool = false
		for physical: Dictionary in restored.get("compact_physical_cohort",[]):
			if str(physical.get("resource_id","0")) == str(actual.get("resource_id",0)):
				completed_sleep_readback = (physical.has("sleeping") and not bool(physical.sleeping)
					and not bool(actual.sleeping) and not bool(observation.sleeping))
		check(completed_sleep_readback,"completed cut receipt reflects actual and native post-wake sleeping state")
		check(owner.synchronize_population(false).get("accepted",false)
			and owner.run_material_interval(4).get("accepted",false),"recovered support wake continues in the same owner")
	records.append(out)
	close(value)


func run() -> void:
	retirement_lifecycle()
	if not "--support-shutdown-only" in OS.get_cmdline_user_args():
		support_peer_retry()
	check(held_fixtures.is_empty() and (get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"completed support lifecycle releases every actual owner")
	print("M5_SUPPORT_WAKE_LIFECYCLE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"held_fixtures":held_fixtures.size(),
		"scope":"actual selected-engine stale cut, peer retry, retirement and owner replacement","original_405_identity":"NOT_AN_ORIGINAL_CASE"},"",true,true))
	quit(0 if failures.is_empty() else 1)
