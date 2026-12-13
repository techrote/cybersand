extends "res://tests/test_object_shard_m5_partial_native_credit.gd"

# Payload is authored through the existing managed native edit route BEFORE
# promotion. No hidden body-local mutation or replacement manufactures a case.
func payload_fixture(payload: Dictionary) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var value: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,
		"valid":false,"physical":[],"count":1}
	if not check(world != null and world.has_method("object_shard_m5_action"),"actual M5 native runtime"):
		return value
	if not check(world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,"workers":1}),
		"actual payload-domain World"):
		return value
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,100),Vector2i(128,4),1),"native payload-control floor")
	check(world.simulation_tick(),"completed initial payload frontier")
	var admitted: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,128,128),0.0,"diagnostic_fixed60")
	if not check(admitted.get("accepted",false),"actual same-space payload owner"):
		value["failure"] = admitted
		return value
	for y: int in range(3):
		for x: int in [0,1,2,4,5,6]:
			check(world.object_shard_edit_cell(Vector2i(20+x,40+y),43,
				int(payload.state_a),int(payload.state_b),int(payload.temperature)).get("ok",false),
				"exact native payload authored before promotion")
	check(world.object_shard_edit_cell(Vector2i(23,41),43,int(payload.state_a),
		int(payload.state_b),int(payload.temperature)).get("ok",false),"actual payload bridge authored")
	var synchronized: Dictionary = owner.synchronize_population()
	if not check(synchronized.get("accepted",false) and owner._material_bodies.size() == 1,
		"stateful coherent parent actually promoted"):
		value["failure"] = synchronized
		return value
	var node: RigidBody2D = owner._material_bodies.values()[0].node
	var physical: Dictionary = source_resource(node)
	check(physical.mode == PhysicsServer2D.BODY_MODE_RIGID
		and physical.space_id == str(view.world_2d.space.get_id()) and not physical.shapes.is_empty(),
		"actual installed full-body payload resource")
	value["physical"] = [physical]
	value["valid"] = true
	return value


func eligibility_observation(value: Dictionary, source: RigidBody2D, id: int) -> Dictionary:
	var snapshot: Dictionary = value.owner.material_snapshot()
	var source_snapshot: Dictionary = {}
	for shard: Dictionary in snapshot.shards:
		if int(shard.id) == id:
			source_snapshot = shard.duplicate(true)
	return {"inventory":complete_inventory(value.owner),"status":value.owner.m5_status().duplicate(true),
		"source_snapshot":source_snapshot,"source_resource":source_resource(source),
		"terrain_resources":actual_terrain(value.owner),"world_hash":value.world.get_physical_state_hash(),
		"tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count,
		"full_body_count":value.owner._material_bodies.size(),
		"active_full_body_count":value.owner.roster_status().body_ids.size()}


func payload_case(route: String, name: String, payload: Dictionary, admitted: bool) -> void:
	var label: String = "M5-supp-material-eligibility-"+route+"-"+name+"-001"
	var value: Dictionary = payload_fixture(payload)
	var owner: RefCounted = value.owner
	if not value.valid:
		records.append({"case_id":label,"failure":value.get("failure",{})})
		close(value)
		return
	var id: int = cut(value)
	if id == 0:
		close(value)
		return
	var source: RigidBody2D = owner._material_bodies[id].node
	var source_frame: Dictionary = owner._find_material(id)
	var inspection: Dictionary = owner._m5_operation("inspect",source,
		{"id":id,"generation":int(source_frame.generation)})
	if not check(inspection.get("ok",false),label+":actual exact captured component"):
		records.append({"case_id":label,"failure":inspection})
		close(value)
		return
	check(inspection.capture.atoms.size() == 9,label+":nine actual candidate atoms")
	for atom: Dictionary in inspection.capture.atoms:
		check(int(atom.material) == 43 and int(atom.state_a) == int(payload.state_a)
			and int(atom.state_b) == int(payload.state_b) and int(atom.temperature) == int(payload.temperature),
			label+":authored payload reaches exact Registry capture")
	var before: Dictionary = eligibility_observation(value,source,id)
	var result: Dictionary = (owner.request_m5_microfragment(id) if route == "micro"
		else owner.request_m5_transfer(id,route == "dynamic"))
	var after: Dictionary = eligibility_observation(value,source,id)
	var compact: Dictionary = {}
	if admitted:
		check(result.get("accepted",false) and result.get("phase","") == "Complete",label+":ambient control admitted")
		if result.get("accepted",false):
			exact_source_partition(result,label)
			if route == "micro":
				compact = numeric_actual(actual_micro(owner))
	else:
		var refused: bool = not result.get("ok",false) and not result.get("accepted",false)
		check(refused,label+":unsupported payload refuses before debit")
		if refused:
			for key: String in ["inventory","source_snapshot","source_resource","terrain_resources",
				"world_hash","tick","physics_step","full_body_count","active_full_body_count"]:
				check(before[key] == after[key],label+":refusal preserves "+key)
			check(after.status.get("held_inventory",[]).is_empty() and not after.status.get("pending",false)
				and after.status.get("microfragment",{}).get("inventory",[]).is_empty(),
				label+":refusal creates no committed custody")
	check(before.inventory.complete_material_counts == after.inventory.complete_material_counts
		and before.tick == after.tick and before.physics_step == after.physics_step,
		label+":no material loss or extra time")
	records.append({"case_id":label,"route":route,"payload_case":name,"payload":payload,
		"expected_admission":admitted,"inspection":inspection,"before":before,"after":after,
		"result":result,"actual_micro":compact,
		"scope":"managed native payload authoring before ordinary coherent promotion; actual detached capture and owner admission"})
	close(value)


func run() -> void:
	for route: String in ["static","dynamic","micro"]:
		payload_case(route,"state-a",{"state_a":1,"state_b":0,"temperature":200},false)
		payload_case(route,"state-b",{"state_a":0,"state_b":1,"temperature":200},false)
		payload_case(route,"temperature",{"state_a":0,"state_b":0,"temperature":201},false)
		payload_case(route,"ambient",{"state_a":0,"state_b":0,"temperature":200},true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all payload eligibility fixture leases retired")
	print("M5_MATERIAL_ELIGIBILITY_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,
		"scope":"actual static/dynamic/compact ambient RedBrick admission and stateful predebit refusal; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
