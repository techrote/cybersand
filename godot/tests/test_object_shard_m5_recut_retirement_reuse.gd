extends "res://tests/test_object_shard_m5_compact_recut.gd"

## One admitted chain across recut, actual natural rest, native deposition and
## recut slot reuse. No pose, velocity, sleeping flag or rest limit is forced.


func chain_snapshot(value: Dictionary) -> Dictionary:
	if value.owner._m5_micro_destination != null:
		var complete: Dictionary = recut_snapshot(value)
		complete["full_count"] = value.owner._material_bodies.size()
		complete["actual"] = actual_roster(value.owner)
		return complete
	var owner: RefCounted = value.owner
	var full: Array[Dictionary] = []
	for id: int in owner._material_bodies:
		var payload: Dictionary = full_payload(owner,id)
		payload.erase("owner_operation_usec")
		full.append({"id":str(id),"physical":paired_physical(owner._material_bodies[id].node.get_rid()),"payload":payload})
	var snapshot: Dictionary = owner.material_snapshot()
	return {"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,"full_count":owner._material_bodies.size(),
		"inventory":complete_inventory(owner),"full_resources":full_resource_observations(owner),
		"native_shards":snapshot.shards.duplicate(true),"full_physical":full,"raw_resources":[],
		"m5":owner.m5_status().duplicate(true),"accounting":snapshot.accounting.duplicate(true),"helper":{},"actual":[]}


func chain_fixture() -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var value: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,"valid":false,
		"parents":[],"preparation":{"cuts":[],"separation":[]}}
	if not check(world.diagnostic_reset({"extent":Vector2i(512,256),"workbench":true,"workers":2}),"chain actual native World"):
		return value
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,220),Vector2i(512,4),1),"chain flat native support")
	check(world.simulation_tick(),"chain initial completed native tick")
	if not check(owner.initialize_material_owner(host,world,Rect2i(0,0,512,256),156.0,"diagnostic_fixed60").get("accepted",false),"chain selected mechanical owner"):
		return value
	for origin: Vector2i in [Vector2i(30,160),Vector2i(230,40)]:
		for rect: Rect2i in [Rect2i(origin,Vector2i(10,8)),Rect2i(origin+Vector2i(10,0),Vector2i(30,1))]:
			for y: int in range(rect.position.y,rect.end.y):
				for x: int in range(rect.position.x,rect.end.x):
					check(world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"chain exact authored structure")
	for index: int in range(14):
		for y: int in range(3):
			for x: int in range(3):
				check(world.object_shard_edit_cell(Vector2i(100+index*24+x,180+y),43,0,0,200).get("ok",false),"chain full roster member")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size()==16,"chain sixteen full bodies"):
		return value
	value.preparation["authored"] = chain_snapshot(value)
	for point: Vector2i in [Vector2i(54,160),Vector2i(254,40)]:
		var found: int = 0
		for source: Dictionary in owner.material_snapshot().shards:
			var local := point-Vector2i(int(source.origin_x),int(source.origin_y))
			if local.x<0 or local.y<0 or local.x>=int(source.width) or local.y>=int(source.height):
				continue
			var cell: int = local.y*int(source.width)+local.x
			if int(source.materials[cell])!=43:
				continue
			found = int(source.id)
			var node: RigidBody2D = owner._material_bodies[found].node
			node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
			node.linear_damp = 0.0
			node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
			node.angular_damp = 0.0
			if point.y==40:
				# Authored reserve, as in the existing maximum-population reuse
				# fixture. Its later compact uses the admitted owner gravity.
				node.gravity_scale = 0.0
			var cut_receipt: Dictionary = owner.request_material_action(found,cell,"erase")
			var installed: Dictionary = owner.synchronize_population(false)
			value.preparation.cuts.append({"point":point,"source":source.duplicate(true),
				"receipt":cut_receipt.duplicate(true),"installed":installed.duplicate(true)})
			if not check(cut_receipt.get("ok",false) and installed.get("accepted",false),"chain exact bridge sink and geometry"):
				return value
			break
		if not check(found>0,"chain current authored source located"):
			return value
		value.parents.append(found)
	value["source_id"] = value.parents[0]
	var source_physical: Dictionary = paired_physical(owner._material_bodies[value.parents[0]].node.get_rid())
	var commands: Array[Dictionary] = [{"kind":"impulse","body_id":value.parents[0],
		"impulse":Vector2(0,8)*float(source_physical.mass),"torque":0.0}]
	value.preparation["launch"] = owner.run_material_interval(4,commands).duplicate(true)
	if not check(value.preparation.launch.get("accepted",false),"chain real vertical launch"):
		return value
	value.preparation["transfer_before"] = chain_snapshot(value)
	var transfer: Dictionary = owner.request_m5_microfragment(value.parents[0])
	value.preparation["transfer"] = transfer.duplicate(true)
	if not check(transfer.get("accepted",false) and int(transfer.microfragment_atoms)==15,"chain moving fifteen-cell compact"):
		return value
	value.preparation["transfer_after"] = chain_snapshot(value)
	if not chain_separate(value,value.parents[0],value.preparation.separation):
		return value
	value.valid = true
	return value


func chain_separate(value: Dictionary, id: int, rows: Array) -> bool:
	var owner: RefCounted = value.owner
	var physical: Dictionary = paired_physical(owner._material_bodies[id].node.get_rid())
	for interval: int in range(13):
		var commands: Array[Dictionary] = []
		if interval in [0,12]:
			commands.append({"kind":"impulse","body_id":id,
				"impulse":Vector2(-60 if interval==0 else 60,0)*float(physical.mass),"torque":0.0})
		var receipt: Dictionary = owner.run_material_interval(4,commands)
		rows.append({"receipt":receipt.duplicate(true),"commands":commands.duplicate(true),"after":chain_snapshot(value)})
		if not check(receipt.get("accepted",false),"chain bounded actual parent separation interval"):
			return false
	return true


func chain_recut(value: Dictionary, slot: int) -> Dictionary:
	var before: Dictionary = chain_snapshot(value)
	var compact: Dictionary = before.m5.microfragments[slot]
	var receipt: Dictionary = value.owner.request_m5_micro_split(slot,int(compact.inventory[7].local_index),"",
		compact.observation,compact.inventory[7])
	return {"before":before,"receipt":receipt.duplicate(true),"after":chain_snapshot(value)}


func chain_native_cells(value: Dictionary, credits: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for cell: Dictionary in credits:
		var point := Vector2i(int(cell.x),int(cell.y))
		rows.append({"x":point.x,"y":point.y,"actual":value.world.object_shard_inspect_cell(point),
			"stored_material":value.world.stored_material_at(point.x,point.y),"mask":value.world.rigid_body_id_at(point.x,point.y)})
	return rows


func chain_run(value: Dictionary, record: Dictionary) -> void:
	var owner: RefCounted = value.owner
	record["first_recut"] = chain_recut(value,0)
	if not check(record.first_recut.receipt.get("accepted",false),"chain moving compact recut"):
		return
	var first_slot: int = int(record.first_recut.receipt.compact_split.children[0].slot)
	record["falling_retirement_refusal"] = owner.request_m5_micro_retirement(first_slot,"Prepared").duplicate(true)
	if not check(not record.falling_retirement_refusal.get("accepted",false),"chain moving unsupported retirement explicitly refuses"):
		return
	for interval: int in range(120):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(4)
		record.fall_intervals.append({"accepted":advanced.get("accepted",false),"owner_usec":Time.get_ticks_usec()-started,
			"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count})
		if not check(advanced.get("accepted",false),"chain unforced falling and natural resting interval"):
			record["fall_failure"] = advanced.duplicate(true)
			return
		if interval%6==0 or interval==119:
			record.fall_rows.append(chain_snapshot(value))
	record["second_transfer_before"] = chain_snapshot(value)
	var second: Dictionary = owner.request_m5_microfragment(value.parents[1])
	record["second_transfer"] = second.duplicate(true)
	if not check(second.get("accepted",false) and int(second.micro_slot)==0,"chain second independent parent uses source-freed slot"):
		return
	record["second_transfer_after"] = chain_snapshot(value)
	if not chain_separate(value,value.parents[1],record.second_separation):
		return
	record["capacity"] = chain_recut(value,0)
	if not check(not record.capacity.receipt.get("accepted",false) and str(record.capacity.receipt.get("reason",""))=="Capacity",
		"chain three active compacts refuse another two-child recut"):
		return
	var prepared: Dictionary = {}
	for attempt: int in range(31):
		var before: Dictionary = chain_snapshot(value)
		prepared = owner.request_m5_micro_retirement(first_slot,"Prepared")
		record.rest_attempts.append({"before":before,"receipt":prepared.duplicate(true),"after":chain_snapshot(value)})
		if prepared.get("accepted",false):
			break
		if attempt<30:
			for interval: int in range(4):
				var advanced: Dictionary = owner.run_material_interval(4)
				record.extra_rest_intervals.append({"receipt":advanced.duplicate(true),"after":chain_snapshot(value)})
				if not check(advanced.get("accepted",false),"chain extra natural rest wait"):
					return
	if not check(prepared.get("accepted",false),"chain original rest/contact/projection predicates eventually admit"):
		return
	var retirement: Dictionary = {"prepared":prepared.duplicate(true),"before":chain_snapshot(value)}
	record["retirement"] = retirement
	var transaction: int = int(prepared.retirement.transaction)
	retirement["early_helper_refusal"] = owner._m5_micro_destination.release_acknowledged(
		int(prepared.retirement.original_transaction),int(prepared.retirement.destination_generation))
	retirement["frozen"] = owner.continue_m5_micro_retirement("Frozen").duplicate(true)
	if not check(retirement.frozen.get("accepted",false),"chain naturally rested child actually frozen"):
		return
	retirement["prefix"] = owner._m5_operation("micro_retire_credit",null,
		{"retirement_transaction":transaction,"expected_credited":0,"max_additional":1}).duplicate(true)
	retirement["prefix_after"] = chain_snapshot(value)
	if not check(retirement.prefix.get("accepted",false) and int(retirement.prefix.retirement.world_credited_atoms)==1,"chain one exact native prefix atom"):
		return
	retirement["stale_cursor_refusal"] = owner._m5_operation("micro_retire_credit",null,
		{"retirement_transaction":transaction,"expected_credited":0,"max_additional":1}).duplicate(true)
	retirement["pending_interval_refusal"] = owner.run_material_interval(4)
	var retired: Dictionary = owner.continue_m5_micro_retirement()
	retirement["complete"] = retired.duplicate(true)
	if not check(retired.get("accepted",false),"chain exact native material and actual RID retirement"):
		return
	retirement["after"] = chain_snapshot(value)
	retirement["native_cells"] = chain_native_cells(value,retired.retirement.native_credit)
	retirement["late_ack_refusal"] = owner._m5_operation("micro_retire_resource",null,{"retirement_transaction":transaction}).duplicate(true)
	check(not retirement.early_helper_refusal.get("accepted",false) and not retirement.stale_cursor_refusal.get("accepted",false)
		and not retirement.pending_interval_refusal.get("accepted",false) and not retirement.late_ack_refusal.get("accepted",false),
		"chain premature resource release, stale prefix, pending time and duplicate free refuse")
	record["reused_recut"] = chain_recut(value,0)
	if not check(record.reused_recut.receipt.get("accepted",false),"chain naturally released slot admits next moving recut"):
		return
	var reused: Dictionary = record.reused_recut.after.m5.microfragments[first_slot]
	check(reused.active and int(reused.observation.destination_generation)>int(prepared.retirement.destination_generation),
		"chain exact naturally retired slot advances generation")
	for interval: int in range(24):
		var advanced: Dictionary = owner.run_material_interval(4)
		record.continuing.append({"receipt":advanced.duplicate(true),"after":chain_snapshot(value)})
		if not check(advanced.get("accepted",false),"chain deposited native and reused compact generations continue"):
			return
	record["final_native_cells"] = chain_native_cells(value,retired.retirement.native_credit)


func run() -> void:
	var value: Dictionary = chain_fixture()
	var record: Dictionary = {"case_id":"M5-R2-recut-natural-retirement-recut-reuse-001","preparation":value.preparation,
		"fall_rows":[],"fall_intervals":[],"second_separation":[],"rest_attempts":[],"extra_rest_intervals":[],"continuing":[]}
	if value.valid:
		chain_run(value,record)
		record["final"] = chain_snapshot(value)
	var owner: RefCounted = value.owner
	var helper: RefCounted = owner._m5_micro_destination
	if owner._m5_pending:
		record["pending_failure_custody"] = owner.m5_status().duplicate(true)
		held_fixtures.append(value)
	else:
		close(value)
		record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
		record["helper_empty"] = helper!=null and helper._slots.is_empty() and helper._shapes.is_empty()
		check(record.helper_empty,"chain final physical helper closes remaining resources")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"chain final owner lease retirement")
	print("M5_RECUT_RETIREMENT_REUSE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":[record],"scope":"actual unforced RedBrick recut, bounded natural retirement and recut slot reuse; Experimental Draft HOLD"},"",true,true))
	quit(0 if failures.is_empty() else 1)
