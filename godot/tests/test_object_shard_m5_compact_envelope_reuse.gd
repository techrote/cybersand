extends "res://tests/test_object_shard_m5_compact_envelope.gd"

## Separate maximum-capacity rest fixture. Every64-cell component is an
## inverted comb:16 exact rectangles and a flat native-supported lower edge.
## No pose, velocity, sleeping flag or retirement residual is forced.

func reuse_fixture() -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var value: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,"valid":false,"parents":[]}
	if not check(world.diagnostic_reset({"extent":Vector2i(1024,256),"workbench":true,"workers":2}),"maximum-reuse actual World"):
		return value
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,220),Vector2i(1024,4),1),"maximum-reuse actual flat native support")
	check(world.simulation_tick(),"maximum-reuse initial completed native tick")
	if not check(owner.initialize_material_owner(host,world,Rect2i(0,0,1024,256),156.0,"diagnostic_fixed60").get("accepted",false),"maximum-reuse selected owner"):
		return value
	for index: int in range(8):
		var origin := Vector2i(20+index*100,40)
		for y: int in range(8):
			for x: int in range(9):
				check(world.object_shard_edit_cell(origin+Vector2i(x,y),43,0,0,200).get("ok",false),"maximum-reuse retained72 cells")
		for x: int in [9,10]:
			check(world.object_shard_edit_cell(origin+Vector2i(x,0),43,0,0,200).get("ok",false),"maximum-reuse authored bridge")
		for x: int in range(29):
			check(world.object_shard_edit_cell(origin+Vector2i(11+x,3),43,0,0,200).get("ok",false),"maximum-reuse flat29-cell base")
		for tooth: int in range(15):
			var height: int = 3 if tooth in [0,3,7,11,14] else 2
			for y: int in range(3-height,3):
				check(world.object_shard_edit_cell(origin+Vector2i(11+tooth*2,y),43,0,0,200).get("ok",false),"maximum-reuse inverted comb tooth")
	for index: int in range(8):
		for y: int in range(3):
			for x: int in range(3):
				check(world.object_shard_edit_cell(Vector2i(900+index*10+x,40+y),43,0,0,200).get("ok",false),"maximum-reuse full-roster member")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size()==16,"maximum-reuse sixteen actual full bodies"):
		return value
	check(complete_inventory(owner).complete_material_counts[43]==1176,"maximum-reuse exact original authored census")
	for index: int in range(8):
		var at := Vector2i(30+index*100,40)
		var parent: int = 0
		for source: Dictionary in owner.material_snapshot().shards:
			var local := at-Vector2i(int(source.position_x),int(source.position_y))
			if local.x<0 or local.y<0 or local.x>=int(source.width) or local.y>=int(source.height):
				continue
			var cell: int = local.y*int(source.width)+local.x
			if int(source.materials[cell])!=43:
				continue
			parent = int(source.id)
			check(owner.request_material_action(parent,cell,"erase").get("ok",false),"maximum-reuse actual bridge cut")
			check(owner.synchronize_population(false).get("accepted",false),"maximum-reuse acknowledged full geometry")
			break
		if not check(parent>0,"maximum-reuse parent located by actual authored cell"):
			return value
		value.parents.append(parent)
		if index>=4:
			# A separate authored no-gravity reserve remains above the later,
			# disjoint receiving columns. Fresh compact children use the admitted
			# owner gravity and fall normally after their actual source transfer.
			owner._material_bodies[parent].node.gravity_scale = 0.0
	check(complete_inventory(owner).complete_material_counts[43]==1168,"maximum-reuse eight exact bridge sinks")
	value.valid = true
	return value


func native_credit_cells(value: Dictionary, credits: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for credit: Dictionary in credits:
		var at := Vector2i(int(credit.x),int(credit.y))
		result.append({"x":at.x,"y":at.y,"actual":value.world.object_shard_inspect_cell(at),
			"stored_material":value.world.stored_material_at(at.x,at.y),"mask":value.world.rigid_body_id_at(at.x,at.y)})
	return result


func settle_envelope(value: Dictionary, slot: int, minimum_intervals: int = 120) -> Dictionary:
	var record: Dictionary = {"slot":slot,"before":envelope_snapshot(value),"rows":[],"refusals":[],"interval_usec":[],"completed":0}
	for interval: int in range(480):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = value.owner.run_material_interval(4)
		record.interval_usec.append(Time.get_ticks_usec()-started)
		if not check(advanced.get("accepted",false),"maximum-reuse actual natural fall interval"):
			record["failure"] = advanced.duplicate(true)
			return record
		record.completed += 1
		if interval%12==0:
			record.rows.append(envelope_snapshot(value))
		if interval>=minimum_intervals and interval%12==0:
			var prepared: Dictionary = value.owner.request_m5_micro_retirement(slot,"Prepared")
			if prepared.get("accepted",false):
				record["prepared"] = prepared.duplicate(true)
				record["after"] = envelope_snapshot(value)
				return record
			record.refusals.append({"interval":record.completed,"receipt":prepared.duplicate(true)})
	record["after"] = envelope_snapshot(value)
	check(false,"maximum-reuse exact resting preparation remained unadmitted")
	return record


func retire_envelope_slot(value: Dictionary, slot: int, prepared: Dictionary, prefix: bool) -> Dictionary:
	var owner: RefCounted = value.owner
	var record: Dictionary = {"slot":slot,"before":envelope_snapshot(value),"prepared":prepared.duplicate(true)}
	if not check(prepared.get("accepted",false),"maximum-reuse real resting resource prepared"):
		return record
	var tx: int = int(prepared.retirement.transaction)
	var old_tx: int = int(prepared.retirement.original_transaction)
	var generation: int = int(prepared.retirement.destination_generation)
	var old_rid: String = str(prepared.retirement.source_observation.resource_id)
	record["early_helper_refusal"] = owner._m5_micro_destination.release_acknowledged(old_tx,generation)
	check(not record.early_helper_refusal.get("accepted",false),"maximum-reuse actual resource retained before native acknowledgement")
	if prefix:
		record["frozen"] = owner.continue_m5_micro_retirement("Frozen").duplicate(true)
		if not check(record.frozen.get("accepted",false),"maximum-reuse actual raw body frozen and detached"):
			return record
		record["prefix"] = owner._m5_operation("micro_retire_credit",null,
			{"retirement_transaction":tx,"expected_credited":0,"max_additional":17}).duplicate(true)
		record["prefix_inventory"] = complete_inventory(owner)
		if not check(record.prefix.get("accepted",false) and int(record.prefix.retirement.world_credited_atoms)==17,
			"maximum-reuse known17-cell native prefix"):
			return record
		record["stale_cursor_refusal"] = owner._m5_operation("micro_retire_credit",null,
			{"retirement_transaction":tx,"expected_credited":0,"max_additional":17}).duplicate(true)
		record["pending_interval_refusal"] = owner.run_material_interval(4)
		check(not record.stale_cursor_refusal.get("accepted",false) and not record.pending_interval_refusal.get("accepted",false),
			"maximum-reuse stale cursor and pending native time refuse")
	var retired: Dictionary = owner.continue_m5_micro_retirement()
	record["retired"] = retired.duplicate(true)
	if not check(retired.get("accepted",false),"maximum-reuse actual native terrain and resource retirement"):
		return record
	record["after"] = envelope_snapshot(value)
	record["native_cells"] = native_credit_cells(value,retired.retirement.native_credit)
	record["late_ack_refusal"] = owner._m5_operation("micro_retire_resource",null,{"retirement_transaction":tx}).duplicate(true)
	var old_present: bool = false
	for actual: Dictionary in record.after.actual:
		old_present = old_present or str(actual.resource_id)==old_rid
	for resource: Dictionary in owner._m5_micro_destination._slots.values():
		old_present = old_present or str(resource.rid.get_id())==old_rid
	record["retired_resource_present"] = old_present
	check(not old_present and not record.late_ack_refusal.get("accepted",false),"maximum-reuse old actual resource absent and duplicate free refused")
	return record


func run() -> void:
	var value: Dictionary = reuse_fixture()
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":"M5-R2-compact256-rect64-two-generation-retirement-001",
		"transfers":[],"retirements":[],"reuses":[],"between_rows":[],"second_retirements":[],"additional_settling":[]}
	if value.valid:
		record["initial"] = envelope_snapshot(value)
		for index: int in range(4):
			var receipt: Dictionary = owner.request_m5_microfragment(int(value.parents[index]))
			record.transfers.append({"receipt":receipt.duplicate(true),"after":envelope_snapshot(value)})
			if not check(receipt.get("accepted",false),"maximum-reuse initial64-cell material owner"):
				break
		if record.transfers.size()==4 and record.transfers[3].receipt.get("accepted",false):
			record["installed"] = envelope_snapshot(value)
			record["capacity_refusal"] = owner.request_m5_microfragment(int(value.parents[4])).duplicate(true)
			check(not record.capacity_refusal.get("accepted",false),"maximum-reuse saturated fifth transfer refuses")
			record["first_settling"] = settle_envelope(value,0)
			if record.first_settling.has("prepared"):
				for slot: int in range(4):
					var prepared: Dictionary = record.first_settling.prepared if slot==0 else owner.request_m5_micro_retirement(slot,"Prepared")
					if not prepared.get("accepted",false):
						var settling: Dictionary = settle_envelope(value,slot,0)
						record.additional_settling.append({"generation":1,"slot":slot,"initial_refusal":prepared.duplicate(true),"settling":settling})
						prepared = settling.get("prepared",{})
					var retired: Dictionary = retire_envelope_slot(value,slot,prepared,slot==0)
					record.retirements.append(retired)
					if not retired.has("after"):
						break
					var reused: Dictionary = owner.request_m5_microfragment(int(value.parents[slot+4]))
					record.reuses.append({"receipt":reused.duplicate(true),"after":envelope_snapshot(value)})
					if not check(reused.get("accepted",false) and int(reused.micro_slot)==slot,"maximum-reuse fresh64-cell component reuses exact released slot"):
						break
					var rows: Array[Dictionary] = []
					for interval: int in range(12):
						if not check(owner.run_material_interval(4).get("accepted",false),"maximum-reuse continuing mixed generations"):
							break
						rows.append(envelope_snapshot(value))
					record.between_rows.append(rows)
				if record.reuses.size()==4 and record.reuses[3].receipt.get("accepted",false):
					record["second_settling"] = settle_envelope(value,3)
					if record.second_settling.has("prepared"):
						for slot: int in [3,0,1,2]:
							var prepared: Dictionary = record.second_settling.prepared if slot==3 else owner.request_m5_micro_retirement(slot,"Prepared")
							if not prepared.get("accepted",false):
								var settling: Dictionary = settle_envelope(value,slot,0)
								record.additional_settling.append({"generation":2,"slot":slot,"initial_refusal":prepared.duplicate(true),"settling":settling})
								prepared = settling.get("prepared",{})
							var retired: Dictionary = retire_envelope_slot(value,slot,prepared,false)
							record.second_retirements.append(retired)
							if not retired.has("after"):
								break
			record["final"] = envelope_snapshot(value)
	var all_credits: Array = []
	for retired: Dictionary in record.retirements+record.second_retirements:
		if retired.has("after"):
			all_credits.append_array(retired.retired.retirement.native_credit)
	record["final_native_cells"] = native_credit_cells(value,all_credits)
	var helper: RefCounted = owner._m5_micro_destination
	record["empty_before_shutdown"] = helper!=null and helper._slots.is_empty() and helper._shapes.is_empty()
	check(record.second_retirements.size()==4 and record.empty_before_shutdown,"maximum-reuse both full-capacity generations naturally retire")
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"maximum-reuse final owner lease retired")
	print("M5_COMPACT_ENVELOPE_REUSE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":[record],"scope":"actual64-cell16-rectangle compact natural retirement and complete slot-generation reuse; unchanged capacities and resting projection"},"",true,true))
	quit(0 if failures.is_empty() else 1)
