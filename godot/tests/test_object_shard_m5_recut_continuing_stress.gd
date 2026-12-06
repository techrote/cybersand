extends "res://tests/test_object_shard_m5_recut_retirement_reuse.gd"

## Three predeclared natural compact lifecycles in one World. Earlier native
## debris remains live in a separate fall channel. No compact pose, velocity,
## sleeping flag, rest tolerance or production capacity is changed.
const STRESS_CYCLES: int = 3
const STRESS_REST_LIMIT: int = 60


func stress_snapshot(value: Dictionary) -> Dictionary:
	var state: Dictionary = chain_snapshot(value)
	# Exact sparse carrier for the occupied material arrays; the complete material
	# inventory and independent actual backend geometry remain separately recorded.
	# Repeated historical transfer captures are retained in their own receipts.
	for full: Dictionary in state.full_physical:
		full.erase("payload")
	var sparse: Array[Dictionary] = []
	for source: Dictionary in state.native_shards:
		var reduced: Dictionary = {}
		for key: String in ["id","generation","width","height","owns_inventory","has_body","geometry_pending"]:
			reduced[key] = source[key]
		reduced["occupied"] = []
		for index: int in range(source.materials.size()):
			if int(source.materials[index])!=0:
				reduced.occupied.append([index,int(source.materials[index]),int(source.states_a[index]),
					int(source.states_b[index]),int(source.temperature[index]),int(source.roles[index]),int(source.incarnations[index])])
		sparse.append(reduced)
	state["native_shards"] = sparse
	var status: Dictionary = {}
	for key: String in ["schema","ok","accepted","reason","enabled","phase","pending","tick","world_identity",
		"world_incarnation","owner_generation","native_instance_id","ordinary_full_body_limit",
		"microfragment_capacity_slots","microfragment_capacity_atoms","microfragment_capacity_shapes","microfragment_count",
		"microfragments","motion","motion_held","motion_active","motion_frontier","motion_lane_generation","debris"]:
		if state.m5.has(key):
			status[key] = state.m5[key]
	state["m5"] = status
	state["native_readback"] = []
	for claim: Dictionary in state.m5.get("motion",[]):
		var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
		state.native_readback.append({"serial":claim.serial,"x":point.x,"y":point.y,
			"actual":value.world.object_shard_inspect_cell(point),
			"stored_material":value.world.stored_material_at(point.x,point.y),
			"mask":value.world.rigid_body_id_at(point.x,point.y)})
	return state


func stress_fixture() -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var value: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,"valid":false,
		"parents":[],"preparation":{"cuts":[]}}
	if not check(world.diagnostic_reset({"extent":Vector2i(512,1024),"workbench":true,"workers":2}),"stress actual native World"):
		return value
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,220),Vector2i(350,4),1),"stress compact native support")
	check(world.diagnostic_fill_rect(Vector2i(350,1020),Vector2i(162,4),1),"stress separate native fall channel")
	check(world.simulation_tick(),"stress initial completed native tick")
	if not check(owner.initialize_material_owner(host,world,Rect2i(0,0,512,1024),156.0,"diagnostic_fixed60").get("accepted",false),"stress selected mechanical owner"):
		return value
	var origins: Array[Vector2i] = [Vector2i(30,204),Vector2i(140,204),Vector2i(250,204),Vector2i(430,20)]
	for origin: Vector2i in origins:
		for rect: Rect2i in [Rect2i(origin,Vector2i(10,8)),Rect2i(origin+Vector2i(10,0),Vector2i(30,1))]:
			for y: int in range(rect.position.y,rect.end.y):
				for x: int in range(rect.position.x,rect.end.x):
					check(world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"stress exact authored structure")
	for index: int in range(12):
		for y: int in range(3):
			for x: int in range(3):
				check(world.object_shard_edit_cell(Vector2i(350+index*5+x,180+y),43,0,0,200).get("ok",false),"stress full roster member")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size()==16,"stress sixteen full bodies"):
		return value
	# Authored full-body reserves remain in place until their ordinary impulse.
	# Every released compact retains the existing owner gravity of 156 cells/s².
	for body: Dictionary in owner._material_bodies.values():
		body.node.gravity_scale = 0.0
		body.node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.node.linear_damp = 0.0
		body.node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.node.angular_damp = 0.0
	value.preparation["authored"] = stress_snapshot(value)
	for origin: Vector2i in origins:
		var point := origin+Vector2i(24,0)
		var found: int = 0
		for source: Dictionary in owner.material_snapshot().shards:
			var local := point-Vector2i(int(source.origin_x),int(source.origin_y))
			if local.x<0 or local.y<0 or local.x>=int(source.width) or local.y>=int(source.height):
				continue
			var cell: int = local.y*int(source.width)+local.x
			if int(source.materials[cell])!=43:
				continue
			found = int(source.id)
			var erased: Dictionary = owner.request_material_action(found,cell,"erase")
			var installed: Dictionary = owner.synchronize_population(false)
			value.preparation.cuts.append({"point":point,"source":source.duplicate(true),
				"receipt":erased.duplicate(true),"installed":installed.duplicate(true)})
			if not check(erased.get("ok",false) and installed.get("accepted",false),"stress authored bridge removal"):
				return value
			break
		if not check(found>0,"stress original source located"):
			return value
		value.parents.append(found)
	value["source_id"] = value.parents[0]
	value.preparation["native_before"] = stress_snapshot(value)
	value.preparation["native_transfer"] = owner.request_m5_transfer(value.parents[3],true).duplicate(true)
	if not check(value.preparation.native_transfer.get("accepted",false)
		and int(value.preparation.native_transfer.motion_admitted)==15,"stress earlier native cohort admitted"):
		return value
	value.preparation["native_after"] = stress_snapshot(value)
	value.valid = true
	return value


func stress_cycle(value: Dictionary, index: int, record: Dictionary) -> bool:
	var owner: RefCounted = value.owner
	var cycle: Dictionary = {"index":index,"separation":[],"waits":[],"retirements":[],"attempts":[]}
	record.cycles.append(cycle)
	cycle["before"] = stress_snapshot(value)
	cycle["transfer"] = owner.request_m5_microfragment(value.parents[index]).duplicate(true)
	if not check(cycle.transfer.get("accepted",false) and int(cycle.transfer.microfragment_atoms)==15,"stress fifteen-cell source transfer"):
		return false
	cycle["transferred"] = stress_snapshot(value)
	var parent: int = value.parents[index]
	var mass: float = float(paired_physical(owner._material_bodies[parent].node.get_rid()).mass)
	for interval: int in range(13):
		var commands: Array[Dictionary] = []
		if interval in [0,12]:
			commands.append({"kind":"impulse","body_id":parent,
				"impulse":Vector2(-60 if interval==0 else 60,0)*mass,"torque":0.0})
		var receipt: Dictionary = owner.run_material_interval(4,commands)
		cycle.separation.append({"receipt":receipt.duplicate(true),"commands":commands.duplicate(true),"after":stress_snapshot(value)})
		if not check(receipt.get("accepted",false),"stress bounded real parent separation"):
			return false
	var slot: int = int(cycle.transfer.micro_slot)
	cycle["recut_before"] = stress_snapshot(value)
	var compact: Dictionary = cycle.recut_before.m5.microfragments[slot]
	cycle["recut"] = owner.request_m5_micro_split(slot,int(compact.inventory[7].local_index),"",
		compact.observation,compact.inventory[7]).duplicate(true)
	if not check(cycle.recut.get("accepted",false),"stress authoritative moving compact recut"):
		return false
	cycle["recut_after"] = stress_snapshot(value)
	var remaining: Array[int] = []
	for child: Dictionary in cycle.recut.compact_split.children:
		remaining.append(int(child.slot))
	for interval: int in range(STRESS_REST_LIMIT+1):
		for child_slot: int in remaining.duplicate():
			var before: Dictionary = stress_snapshot(value)
			var prepared: Dictionary = owner.request_m5_micro_retirement(child_slot,"Prepared")
			var attempt: Dictionary = {"slot":child_slot,"waited_intervals":interval,"before":before,
				"receipt":prepared.duplicate(true),"after":stress_snapshot(value)}
			cycle.attempts.append(attempt)
			if not prepared.get("accepted",false):
				if not check(not owner._m5_pending,"stress refused natural rest retains no pending work"):
					return false
				continue
			var retired: Dictionary = owner.continue_m5_micro_retirement()
			cycle.retirements.append({"slot":child_slot,"waited_intervals":interval,"before":before,
				"prepared":prepared.duplicate(true),"complete":retired.duplicate(true),
				"after":stress_snapshot(value),"native_cells":chain_native_cells(value,retired.get("retirement",{}).get("native_credit",[]))})
			if not check(retired.get("accepted",false),"stress exact material deposition and physical retirement"):
				return false
			remaining.erase(child_slot)
		if remaining.is_empty():
			break
		if interval<STRESS_REST_LIMIT:
			var receipt: Dictionary = owner.run_material_interval(4)
			cycle.waits.append({"receipt":receipt.duplicate(true),"after":stress_snapshot(value)})
			if not check(receipt.get("accepted",false),"stress unforced natural fall/rest interval"):
				return false
	if not check(remaining.is_empty(),"stress both compact children naturally retire within declared interval bound"):
		return false
	cycle["after"] = stress_snapshot(value)
	check(cycle.after.m5.microfragment_count==0,"stress actual compact capacity reusable after acknowledgement")
	check(cycle.after.m5.motion.size()==15,"stress all earlier native debris remains active")
	return true


func run() -> void:
	var value: Dictionary = stress_fixture()
	var record: Dictionary = {"case_id":"M5-R3-same-world-recut-natural-reuse-003","extent":[512,1024],
		"cycle_count":STRESS_CYCLES,"rest_interval_limit":STRESS_REST_LIMIT,"segments":4,"workers_configured":2,
		"preparation":value.preparation,"cycles":[]}
	if value.valid:
		for index: int in range(STRESS_CYCLES):
			if not stress_cycle(value,index,record):
				break
		record["final"] = stress_snapshot(value)
		var deposited: Array = []
		for cycle: Dictionary in record.cycles:
			for retirement: Dictionary in cycle.retirements:
				deposited.append_array(retirement.complete.get("retirement",{}).get("native_credit",[]))
		record["final_deposited_native_cells"] = chain_native_cells(value,deposited)
	var owner: RefCounted = value.owner
	var helper: RefCounted = owner._m5_micro_destination
	if owner._m5_pending:
		record["pending_failure_custody"] = owner.m5_status().duplicate(true)
		held_fixtures.append(value)
	else:
		close(value)
		record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
		record["helper_empty"] = helper!=null and helper._slots.is_empty() and helper._shapes.is_empty()
		check(record.helper_empty,"stress all actual helper resources retired")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"stress actual owner lease retired")
	print("M5_RECUT_CONTINUING_STRESS_RESULT ",JSON.stringify({"schema":"cybersand.m5.recut-continuing-stress.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":[record],
		"scope":"three same-World recut/natural-deposition/resource-reuse cycles with earlier native motion; separate bounded qualification, original405 unchanged"},"",true,true))
	quit(0 if failures.is_empty() else 1)
