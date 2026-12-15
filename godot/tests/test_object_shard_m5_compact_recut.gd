extends "res://tests/test_object_shard_m5_dynamic_destruction.gd"


func recut_fixture(protected_neighbour: bool = false) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var value: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,"valid":false,"preparation":{}}
	if not check(world.diagnostic_reset({"extent":Vector2i(512,256),"workbench":true,"workers":4}),"recut actual native World"):
		return value
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,220),Vector2i(512,4),1),"recut native supporting terrain")
	check(world.simulation_tick(),"recut completed initial native frontier")
	if not check(owner.initialize_material_owner(host,world,Rect2i(0,0,512,256),0.0,"diagnostic_fixed60").get("accepted",false),"recut selected owner"):
		return value
	for rect: Rect2i in [Rect2i(30,40,10,8),Rect2i(40,40,15,1),Rect2i(55,40,15,1)]:
		for y: int in range(rect.position.y,rect.end.y):
			for x: int in range(rect.position.x,rect.end.x):
				check(world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"recut exact connected material")
	for index: int in range(15):
		for y: int in range(3):
			for x: int in range(3):
				check(world.object_shard_edit_cell(Vector2i(100+index*24+x,180+y),43,0,0,200).get("ok",false),"recut unchanged full roster")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size()==16,"recut sixteen full coherent resources"):
		return value
	var source: Dictionary = {}
	for shard: Dictionary in owner.material_snapshot().shards:
		if shard.owns_inventory and int(shard.width)>20 and int(shard.origin_y)<80:
			source = shard.duplicate(true)
	var id: int = int(source.id)
	var index: int = (40-int(source.origin_y))*int(source.width)+54-int(source.origin_x)
	var node: RigidBody2D = owner._material_bodies[id].node
	node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.linear_damp = 0.0
	node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.angular_damp = 0.0
	var physical: Dictionary = paired_physical(node.get_rid())
	var launch_commands: Array[Dictionary] = [{"kind":"impulse","body_id":id,
		"impulse":Vector2(3,-2)*float(physical.mass),"torque":float(physical.inertia)}]
	var launch: Dictionary = owner.run_material_interval(4,launch_commands)
	check(launch.get("accepted",false),"recut real translating rotating source launch")
	var cut: Dictionary = owner.request_material_action(id,index,"erase")
	if not check(cut.get("ok",false) and owner.synchronize_population(false).get("accepted",false),"recut source bridge and geometry acknowledgement"):
		return value
	var admitted: Dictionary = owner.request_m5_microfragment(id)
	if not check(admitted.get("accepted",false) and int(admitted.microfragment_atoms)==15,"recut actual fifteen-cell compact admission"):
		value.preparation["failure"] = admitted
		return value
	value["source_id"] = id
	value.preparation = {"initial_source":source,"initial_physical":physical,"launch":launch,"cut":cut,"admission":admitted.duplicate(true),"separation":[]}
	if protected_neighbour:
		var changes: Array[Dictionary] = [{"position":Vector2i(74,46),"material":1,"state_a":0,"state_b":0,"temperature":200}]
		var native_edit: Dictionary = owner.request_m5_native_edit(changes)
		value.preparation["native_neighbour"] = native_edit.duplicate(true)
		if not check(native_edit.get("accepted",false),"recut pre-existing protected native neighbour"):
			return value
	var current: Dictionary = paired_physical(node.get_rid())
	for interval: int in range(12):
		var commands: Array[Dictionary] = []
		if interval==0:
			commands.append({"kind":"impulse","body_id":id,"impulse":Vector2(-60,0)*float(current.mass),"torque":0.0})
		var advanced: Dictionary = owner.run_material_interval(4,commands)
		if not check(advanced.get("accepted",false),"recut actual separating parent interval"):
			value.preparation["failure"] = advanced
			return value
		value.preparation.separation.append({"tick":world.get_tick_index(),"physics_step":owner._manual_step_count,
			"full":paired_physical(node.get_rid()),"compact":owner.m5_status().microfragments[0].duplicate(true)})
	var restore_commands: Array[Dictionary] = [{"kind":"impulse","body_id":id,"impulse":Vector2(60,0)*float(current.mass),"torque":0.0}]
	check(owner.run_material_interval(4,restore_commands).get("accepted",false),
		"recut actual parent velocity restoration impulse")
	value.valid = true
	return value


func recut_snapshot(value: Dictionary) -> Dictionary:
	var owner: RefCounted = value.owner
	var full: Array[Dictionary] = []
	for id: int in owner._material_bodies:
		var payload: Dictionary = full_payload(owner,id)
		payload.erase("owner_operation_usec")
		full.append({"id":str(id),"physical":paired_physical(owner._material_bodies[id].node.get_rid()),
			"payload":payload})
	var raw: Array[Dictionary] = []
	var status: Dictionary = owner.m5_status()
	var freed: Dictionary = {}
	for compact: Dictionary in status.get("microfragments",[]):
		var receipt: Dictionary = compact.get("resource_retirement",{})
		if receipt.get("body_freed",false):
			freed[str(receipt.resource_id)] = receipt
	for transaction: int in owner._m5_micro_destination._slots:
		var resource: Dictionary = owner._m5_micro_destination._slots[transaction]
		var row: Dictionary = {"transaction":str(transaction),"resource_id":str(resource.rid.get_id()),
			"destination_generation":str(resource.destination_generation),"installed":resource.installed,
			"rectangles":Array(resource.rectangles),"occupied":Array(resource.occupied)}
		if freed.has(str(resource.rid.get_id())):
			row["actual_retirement"] = freed[str(resource.rid.get_id())].duplicate(true)
		else:
			row["physical"] = paired_physical(resource.rid)
		raw.append(row)
	return {"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
		"inventory":complete_inventory(owner),"full_resources":full_resource_observations(owner),
		"native_shards":owner.material_snapshot().shards.duplicate(true),
		"full_physical":full,"raw_resources":raw,"m5":status.duplicate(true),
		"accounting":owner.material_snapshot().accounting.duplicate(true),
		"helper":owner._m5_micro_destination.diagnostics().duplicate(true)}


func recut_barrier(value: Dictionary, phase: String) -> Dictionary:
	var owner: RefCounted = value.owner
	var before: Dictionary = recut_snapshot(value)
	var foreign := Thread.new()
	var native_world: Object = value.world
	var owner_generation: int = owner.generation()
	check(foreign.start(func() -> Dictionary:
		return native_world.mechanical_owner_retire({"generation":owner_generation}))==OK,
		phase+": foreign-thread retirement probe starts")
	var foreign_receipt: Dictionary = foreign.wait_to_finish()
	var receipts: Dictionary = {"direct_native_tick":value.world.simulation_tick(),
		"foreign_thread_retirement":foreign_receipt,
		"owner_interval":owner.run_material_interval(4),"population":owner.synchronize_population(),
		"promotion":value.world.object_shard_prepare_next(),
		"native_edit":value.world.object_shard_edit_cell(Vector2i(5,5),43,0,0,200),
		"other_m5_transfer":owner.request_m5_microfragment(int(value.source_id)),
		"prior_transfer_continue":owner.continue_m5_transfer(),
		"native_interval":value.world.mechanical_interval_begin({}),
		"other_m5_operation":owner._m5_operation("inspect",null,{})}
	check(not receipts.direct_native_tick,phase+": direct native step fenced")
	for name: String in receipts:
		if name != "direct_native_tick":
			check(not receipts[name].get("accepted",receipts[name].get("ok",false)),phase+": "+name+" fenced")
	var after: Dictionary = recut_snapshot(value)
	check(after.tick==before.tick and after.physics_step==before.physics_step,phase+": no native/solver time crosses barrier")
	check(after.inventory.complete_material_counts==before.inventory.complete_material_counts,phase+": barrier keeps exact material census")
	check(after.full_physical==before.full_physical and after.raw_resources==before.raw_resources,phase+": barrier keeps every actual resource unchanged")
	return {"phase":phase,"before":before,"receipts":receipts,"after":after}


func recut_stage_case() -> void:
	var value: Dictionary = recut_fixture()
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":"M5-R2-compact-recut-moving-two-generations-001","preparation":value.preparation,"stages":[],"rows":[],"barriers":[]}
	if not value.valid:
		records.append(record)
		close(value)
		return
	record["initial"] = recut_snapshot(value)
	var compact: Dictionary = record.initial.m5.microfragments[0]
	var cut_index: int = int(compact.inventory[7].local_index)
	var prepared: Dictionary = owner.request_m5_micro_split(0,cut_index,"Prepared",compact.observation,compact.inventory[7])
	check(prepared.get("accepted",false),"moving compact recut native reservation")
	record["prepared"] = prepared
	if not prepared.get("accepted",false):
		records.append(record)
		close(value)
		return
	record.barriers.append(recut_barrier(value,"Prepared"))
	for phase: String in ["Child0Reserved","Reserved","Frozen","Child0Installed","Installed","Credited","ResourceRetired","Complete"]:
		var receipt: Dictionary = owner.continue_m5_micro_split(phase)
		var step: Dictionary = {"phase":phase,"receipt":receipt.duplicate(true),"after":recut_snapshot(value)}
		record.stages.append(step)
		if not check(receipt.get("accepted",false),"compact recut actual frontier "+phase):
			record["disposal"] = owner.dispose_m5_micro_split_owner()
			records.append(record)
			value.world = null
			value.view.free()
			return
		if phase != "Complete":
			record.barriers.append(recut_barrier(value,phase))
		if phase in ["Credited","ResourceRetired","Complete"]:
			var operation: String = {"Credited":"micro_split_credit","ResourceRetired":"micro_split_retire","Complete":"micro_split_complete"}[phase]
			var before_retry: Dictionary = recut_snapshot(value)
			var retried: Dictionary = owner._m5_split_operation(operation)
			var after_retry: Dictionary = recut_snapshot(value)
			check(retried.get("accepted",false) and before_retry.inventory==after_retry.inventory,
				phase+": exact successful retry cannot debit matter twice")
			step["idempotent_retry"] = {"before":before_retry,"receipt":retried.duplicate(true),"after":after_retry}
	check(owner.continue_m5_micro_split().get("accepted",false),"compact recut resumes only after final resource acknowledgement")
	record["first_final"] = recut_snapshot(value)
	for interval: int in range(120):
		var advanced: Dictionary = owner.run_material_interval(4)
		if not check(advanced.get("accepted",false),"recut children continue actual shared simulation"):
			record["continuation_failure"] = advanced
			break
		record.rows.append(recut_snapshot(value))
	var second_before: Dictionary = recut_snapshot(value)
	var second_source: Dictionary = second_before.m5.microfragments[1]
	var second: Dictionary = owner.request_m5_micro_split(1,int(second_source.inventory[3].local_index),"",
		second_source.observation,second_source.inventory[3])
	record["second"] = {"before":second_before,"receipt":second.duplicate(true),"after":recut_snapshot(value)}
	check(second.get("accepted",false),"previously detached compact undergoes a second actual recut")
	if second.get("accepted",false):
		var third_source: Dictionary = record.second.after.m5.microfragments[0]
		var refused: Dictionary = owner.request_m5_micro_split(0,int(third_source.inventory[1].local_index),"",
			third_source.observation,third_source.inventory[1])
		record["capacity"] = {"before":recut_snapshot(value),"receipt":refused.duplicate(true),"after":recut_snapshot(value)}
		check(not refused.get("accepted",false) and str(refused.get("reason",""))=="Capacity",
			"three active compact owners explicitly refuse recut requiring two free slots")
	record["final"] = recut_snapshot(value)
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_empty"] = helper._slots.is_empty() and helper._shapes.is_empty()
	records.append(record)


func recut_cancel_case(phase: String, unregistered: bool = false, release_retry: bool = false) -> void:
	var value: Dictionary = recut_fixture()
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":"M5-R2-compact-recut-cancel-"+phase+("-unregistered" if unregistered else "")+("-release-retry" if release_retry else ""),
		"preparation":value.preparation,"kind":"cancel","requested_phase":phase,"unregistered":unregistered,"release_retry":release_retry}
	if not value.valid:
		records.append(record)
		close(value)
		return
	record["before"] = recut_snapshot(value)
	var source: Dictionary = record.before.m5.microfragments[0]
	var prepared: Dictionary = owner.request_m5_micro_split(0,int(source.inventory[7].local_index),phase,
		source.observation,source.inventory[7])
	check(prepared.get("accepted",false),"cancel fixture reached "+phase)
	record["prepared"] = prepared.duplicate(true)
	if unregistered:
		var child: Dictionary = prepared.compact_split.children[0]
		var physical: Dictionary = owner._reserve_m5_split_child(child)
		check(physical.get("accepted",false),"one actual child allocated before native registration")
		var old: RID = owner._m5_micro_destination._slots[int(source.observation.transaction)].rid
		var refused: Dictionary = owner._m5_split_operation("micro_split_reserved",{"child":0,"destination_resource":old})
		check(not refused.get("accepted",false),"duplicate source RID refused while one detached allocation survives")
		record["unregistered_resource"] = str(physical.get("rid",RID()).get_id())
		record["registration_refusal"] = refused
	record["held"] = recut_snapshot(value)
	if release_retry:
		var native_cancelled: Dictionary = owner._m5_split_operation("micro_split_cancel")
		check(native_cancelled.get("accepted",false),"native cancellation frees actual children before derived release")
		var helper: RefCounted = owner._m5_micro_destination
		var bound: WeakRef = helper._owner
		helper._owner = null
		var first_release: Dictionary = owner.cancel_m5_micro_split()
		check(not first_release.get("accepted",false) and owner._m5_pending and owner._m5_split_pending,
			"refused helper release preserves explicit cancellation retry")
		record["release_failure"] = {"native":native_cancelled.duplicate(true),"receipt":first_release.duplicate(true),
			"after":recut_snapshot(value),"owner_pending":owner._m5_pending,"split_pending":owner._m5_split_pending,
			"interval_refusal":owner.run_material_interval(4)}
		var dispose_refusal: Dictionary = owner.dispose_m5_micro_split_owner()
		check(not dispose_refusal.get("accepted",false) and dispose_refusal.get("reason","")=="micro_split_cancelled_helper_release_retry_required"
			and not owner._m5_split_disposal_pending,"cancelled split requires exact helper cleanup retry, not disposal")
		record.release_failure["disposal_refusal"] = dispose_refusal.duplicate(true)
		helper._owner = bound
	var cancelled: Dictionary = owner.cancel_m5_micro_split()
	check(cancelled.get("accepted",false),"pre-freeze cancellation releases actual detached children")
	record["cancelled"] = cancelled.duplicate(true)
	record["after"] = recut_snapshot(value)
	check(record.after.inventory.complete_material_counts==record.before.inventory.complete_material_counts,"cancel never debits source matter")
	check(record.after.raw_resources==record.before.raw_resources and record.after.full_physical==record.before.full_physical,
		"cancel closes exactly new resources and preserves original actual cohort")
	for key: String in ["slots_cells_shapes","pooled_shapes","pooled_shape_references"]:
		check(record.after.helper.get(key)==record.before.helper.get(key),"cancel closes exact pooled reference population "+key)
	var old_transaction: int = int(prepared.compact_split.transaction)
	var stale: Dictionary = owner._m5_split_operation("micro_split_freeze",{"split_transaction":old_transaction})
	check(not stale.get("accepted",false),"cancelled split transaction cannot freeze later resources")
	record["stale_after_cancel"] = stale
	var retry: Dictionary = owner.request_m5_micro_split(0,int(source.inventory[7].local_index),"",source.observation,source.inventory[7])
	check(retry.get("accepted",false) and int(retry.compact_split.transaction)>old_transaction,"cancelled slots and shapes are reusable through fresh generation")
	record["reuse"] = {"receipt":retry.duplicate(true),"after":recut_snapshot(value)}
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_empty"] = helper._slots.is_empty() and helper._shapes.is_empty()
	records.append(record)


func recut_refusal_case(protected_neighbour: bool) -> void:
	var value: Dictionary = recut_fixture(protected_neighbour)
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":"M5-R2-compact-recut-precommit-refusals-"+("terrain" if protected_neighbour else "identity"),
		"kind":"precommit-refusals","protected_neighbour":protected_neighbour,"preparation":value.preparation,"refusals":[]}
	if not value.valid:
		records.append(record)
		close(value)
		return
	record["before"] = recut_snapshot(value)
	var source: Dictionary = record.before.m5.microfragments[0]
	var index: int = int(source.inventory[7].local_index)
	if protected_neighbour:
		# A neighbouring World cell no longer forbids monotone source geometry
		# removal. Missing actual terrain evidence must still refuse precommit.
		var terrain: Dictionary = owner._material_terrain
		owner._material_terrain = {}
		var refused: Dictionary = owner.request_m5_micro_split(0,index,"",source.observation,source.inventory[7])
		owner._material_terrain = terrain
		record.refusals.append({"kind":"unverified_native_terrain","receipt":refused})
	else:
		var stale: Dictionary = source.observation.duplicate(true)
		stale.destination_generation = str(int(stale.destination_generation)+1)
		record.refusals.append({"kind":"stale_generation","receipt":owner.request_m5_micro_split(0,index,"",stale,source.inventory[7])})
		var atom: Dictionary = source.inventory[7].duplicate(true)
		atom.incarnation += 1
		record.refusals.append({"kind":"stale_atom","receipt":owner.request_m5_micro_split(0,index,"",source.observation,atom)})
		record.refusals.append({"kind":"nonsevering_end_cell","receipt":owner.request_m5_micro_split(0,int(source.inventory[0].local_index),"",source.observation,source.inventory[0])})
		record.refusals.append({"kind":"missing_full_cohort","receipt":owner._m5_split_operation("micro_split_prepare",{
			"micro_slot":0,"local_index":index,"source":source.observation,"atom":source.inventory[7],"full_bodies":[]})})
		record.refusals.append({"kind":"missing_actual_helper","receipt":owner._m5_split_operation("micro_split_prepare",{
			"micro_slot":0,"local_index":index,"source":source.observation,"atom":source.inventory[7],"physics_helper":null})})
	for row: Dictionary in record.refusals:
		check(not row.receipt.get("accepted",false),"precommit recut refusal "+row.kind)
	record["after"] = recut_snapshot(value)
	check(record.before.inventory.complete_material_counts==record.after.inventory.complete_material_counts and
		record.before.raw_resources==record.after.raw_resources and record.before.full_physical==record.after.full_physical,
		"precommit recut refusal preserves all material and actual resources")
	check(not owner._m5_pending,"precommit refusal leaves normal completed owner available")
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_empty"] = helper._slots.is_empty() and helper._shapes.is_empty()
	records.append(record)


func recut_explicit_disposal(value: Dictionary, record: Dictionary) -> void:
	var owner: RefCounted = value.owner
	var helper: RefCounted = owner._m5_micro_destination
	var old_transaction: int = owner._m5_split_transaction
	if owner._native_world != null:
		record["before_disposal"] = recut_snapshot(value)
	var disposed: Dictionary = owner.dispose_m5_micro_split_owner()
	record["disposal"] = disposed.duplicate(true)
	check(disposed.get("accepted",false),"explicit split-only whole-owner disposal completes actual resources")
	record["helper_empty"] = helper._slots.is_empty() and helper._shapes.is_empty()
	check(record.helper_empty,"explicit disposal closes every pooled shape reference")
	record["held_after_disposal"] = value.world.object_shard_m5_status().duplicate(true)
	record["held_native_snapshot"] = value.world.object_shard_snapshot(true).duplicate(true)
	var blocked_tick: bool = value.world.simulation_tick()
	check(not blocked_tick,"resource disposal retains held native World until explicit replacement")
	record["native_tick_after_disposal_refusal"] = blocked_tick
	var reset: bool = value.world.diagnostic_reset({"extent":Vector2i(512,256),"workbench":true,"workers":4})
	check(reset,"explicit fresh World replacement releases held material custody")
	record["world_replacement"] = {"accepted":reset,"tick":value.world.get_tick_index(),"snapshot":value.world.object_shard_snapshot(false)}
	check(not owner.continue_m5_micro_split().get("accepted",false),"retired old owner cannot resume its split")
	check(value.world.simulation_tick(),"fresh World native tick resumes only after explicit replacement")
	var fresh: RefCounted = MaterialOwner.new()
	var initialized: Dictionary = fresh.initialize_material_owner(value.host,value.world,Rect2i(0,0,512,256),0.0,"diagnostic_fixed60")
	check(initialized.get("accepted",false),"fresh material owner is distinct")
	record["fresh_owner"] = {"initialization":initialized.duplicate(true),"snapshot":fresh.material_snapshot(true).duplicate(true),
		"native":value.world.object_shard_m5_status().duplicate(true)}
	var stale: Dictionary = fresh._m5_operation("micro_split_credit",null,{"split_transaction":old_transaction})
	check(not stale.get("accepted",false),"new World refuses stale old split credit")
	record["stale_old_split_new_world"] = stale
	fresh.shutdown()
	value.world = null
	value.view.free()


func recut_fault_case(phase: String) -> void:
	var value: Dictionary = recut_fixture()
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":"M5-R2-compact-recut-held-disposal-"+phase,"kind":"held-disposal",
		"requested_phase":phase,"preparation":value.preparation}
	if not value.valid:
		records.append(record)
		close(value)
		return
	record["before"] = recut_snapshot(value)
	var source: Dictionary = record.before.m5.microfragments[0]
	var prepared: Dictionary = owner.request_m5_micro_split(0,int(source.inventory[7].local_index),phase,
		source.observation,source.inventory[7])
	check(prepared.get("accepted",false),"fault fixture reached actual phase "+phase)
	record["prepared"] = prepared.duplicate(true)
	var split: Dictionary = prepared.compact_split
	var child: Dictionary = split.children[0]
	var raw: Dictionary = owner._m5_micro_destination._slots[int(child.transaction)]
	record["before_fault"] = recut_snapshot(value)
	PhysicsServer2D.body_set_param(raw.rid,PhysicsServer2D.BODY_PARAM_MASS,float(child.mass[0])+1.0)
	record["fault"] = {"kind":"actual_child_mass","resource_id":str(raw.rid.get_id()),"expected":float(child.mass[0]),"injected":float(child.mass[0])+1.0}
	var refused: Dictionary = owner.continue_m5_micro_split()
	check(not refused.get("accepted",false),"actual child mismatch conservatively retains split at "+phase)
	record["refused"] = refused.duplicate(true)
	check(owner._m5_pending and owner._m5_split_pending,"failure retains paused owner and explicit custody")
	var cancelled: Dictionary = owner.cancel_m5_micro_split()
	check(not cancelled.get("accepted",false),"corrupt or post-freeze actual resources cannot cancel implicitly")
	record["cancel_refusal"] = cancelled
	record["barrier_after_failure"] = recut_barrier(value,phase+"-fault")
	recut_explicit_disposal(value,record)
	records.append(record)


func recut_disposal_retry_case(post_native: bool) -> void:
	var value: Dictionary = recut_fixture()
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":"M5-R2-compact-recut-disposal-retry-"+("derived" if post_native else "native"),
		"kind":"disposal-retry","post_native":post_native,"preparation":value.preparation}
	if not value.valid:
		records.append(record)
		close(value)
		return
	record["before"] = recut_snapshot(value)
	var source: Dictionary = record.before.m5.microfragments[0]
	var prepared: Dictionary = owner.request_m5_micro_split(0,int(source.inventory[7].local_index),"Reserved",source.observation,source.inventory[7])
	check(prepared.get("accepted",false),"disposal retry reserves both exact children")
	record["prepared"] = prepared.duplicate(true)
	record["before_fault"] = recut_snapshot(value)
	record["before_disposal"] = record.before_fault.duplicate(true)
	var helper: RefCounted = owner._m5_micro_destination
	var bound: WeakRef = helper._owner
	var child: Dictionary = helper._slots[int(prepared.compact_split.children[0].transaction)]
	if post_native:
		helper._owner = null
	else:
		PhysicsServer2D.body_attach_object_instance_id(child.rid,value.host.get_instance_id())
	var refused: Dictionary = owner.dispose_m5_micro_split_owner()
	check(not refused.get("accepted",false) and owner._m5_split_disposal_pending and owner._m5_pending and owner._m5_split_pending,
		"failed disposal retains explicit pending recovery entry")
	record["disposal_refusal"] = refused.duplicate(true)
	record["refused_owner"] = {"initialized":owner._initialized,"native_reference_held":owner._native_world != null,
		"disposal_world_held":owner._m5_split_disposal_world == value.world,"disposal_pending":owner._m5_split_disposal_pending,
		"owner_pending":owner._m5_pending,"split_pending":owner._m5_split_pending,"helper":helper.diagnostics(),
		"native":value.world.object_shard_m5_status().duplicate(true),"world":value.world.object_shard_snapshot(false).duplicate(true)}
	record["interval_refusal"] = owner.run_material_interval(4)
	check(not record.interval_refusal.get("accepted",false),"pending disposal cannot resume simulation")
	check(value.world.get_tick_index()==int(record.before_fault.tick),"refused disposal neither steps nor resets World")
	var reset_before: Dictionary = value.world.object_shard_snapshot(true).duplicate(true)
	var blocked_reset: bool = value.world.diagnostic_reset({"extent":Vector2i(512,256),"workbench":true,"workers":4})
	var reset_after: Dictionary = value.world.object_shard_snapshot(true).duplicate(true)
	check(not blocked_reset,"direct native reset refuses until actual helper and full-body disposal acknowledgement")
	var semantic_before: Dictionary = reset_before.duplicate(true)
	var semantic_after: Dictionary = reset_after.duplicate(true)
	# The two independent readback calls measure their own wall-clock cost.
	# Retain both raw values, comparing every non-timing field exactly.
	for scope: String in ["metrics","lifetime_metrics"]:
		semantic_before[scope].erase("snapshot_ns")
		semantic_after[scope].erase("snapshot_ns")
	check(semantic_before==semantic_after,"refused direct reset preserves incarnation, time and complete native custody")
	record["direct_reset_refusal"] = {"accepted":blocked_reset,"before":reset_before,"after":reset_after}
	var premature: Dictionary = value.world.object_shard_m5_action("micro_split_disposal_complete",{
		"native_instance_id":owner._native_instance,"owner_generation":owner._generation,
		"world_incarnation":owner._material_incarnation,"split_transaction":owner._m5_split_transaction,
		"physics_helper":helper},null,[],true)
	check(not premature.get("accepted",false),"native disposal acknowledgement refuses before actual derived closure")
	record["premature_disposal_acknowledgement"] = premature.duplicate(true)
	if post_native:
		helper._owner = bound
	else:
		PhysicsServer2D.body_attach_object_instance_id(child.rid,0)
	recut_explicit_disposal(value,record)
	records.append(record)


func run() -> void:
	recut_stage_case()
	recut_refusal_case(false)
	recut_refusal_case(true)
	for phase: String in ["Prepared","Child0Reserved","Reserved"]:
		recut_cancel_case(phase)
	recut_cancel_case("Prepared",true)
	for phase: String in ["Child0Reserved","Reserved","Frozen","Child0Installed","Installed","Credited","ResourceRetired"]:
		recut_fault_case(phase)
	recut_cancel_case("Reserved",false,true)
	recut_disposal_retry_case(false)
	recut_disposal_retry_case(true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"recut all owner leases retired")
	print("M5_COMPACT_RECUT_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"scope":"actual compact recut, existing four slots; Experimental Draft HOLD"},"",true,true))
	quit(0 if failures.is_empty() else 1)
