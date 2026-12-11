extends "res://tests/test_object_shard_m5_dynamic_destruction.gd"

## Complete existing authoritative compact envelope: four real material owners,
## each with 64 exact atoms and16 exact rectangle shapes in the selected space.

func envelope_fixture(workers: int) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var value: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,"valid":false,"parents":[]}
	if not check(world.diagnostic_reset({"extent":Vector2i(512,256),"workbench":true,"workers":workers}),"envelope actual native World"):
		return value
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,220),Vector2i(512,4),1),"envelope actual supporting terrain")
	check(world.simulation_tick(),"envelope initial native boundary")
	if not check(owner.initialize_material_owner(host,world,Rect2i(0,0,512,256),0.0,"diagnostic_fixed60").get("accepted",false),"envelope one selected owner"):
		return value
	for index: int in range(5):
		var origin := Vector2i(20+index*90,40)
		for y: int in range(8):
			for x: int in range(9):
				check(world.object_shard_edit_cell(origin+Vector2i(x,y),43,0,0,200).get("ok",false),"envelope retained72-cell parent")
		for x: int in [9,10]:
			check(world.object_shard_edit_cell(origin+Vector2i(x,0),43,0,0,200).get("ok",false),"envelope authored bridge")
		for x: int in range(29):
			check(world.object_shard_edit_cell(origin+Vector2i(11+x,0),43,0,0,200).get("ok",false),"envelope29-cell spine")
		for tooth: int in range(15):
			for y: int in range(1,4 if tooth<5 else 3):
				check(world.object_shard_edit_cell(origin+Vector2i(11+tooth*2,y),43,0,0,200).get("ok",false),"envelope separated tooth")
	for index: int in range(11):
		for y: int in range(3):
			for x: int in range(3):
				check(world.object_shard_edit_cell(Vector2i(20+index*28+x,100+y),43,0,0,200).get("ok",false),"envelope full-roster material")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size()==16,"envelope sixteen actual full bodies"):
		return value
	check(complete_inventory(owner).complete_material_counts[43]==789,"envelope exact authored789-cell population")
	for body: Dictionary in owner._material_bodies.values():
		body.node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.node.linear_damp = 0.0
		body.node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.node.angular_damp = 0.0
	for index: int in range(5):
		var at := Vector2i(30+index*90,40)
		var parent: int = 0
		for source: Dictionary in owner.material_snapshot().shards:
			var local := at-Vector2i(int(source.position_x),int(source.position_y))
			if local.x<0 or local.y<0 or local.x>=int(source.width) or local.y>=int(source.height):
				continue
			var cell: int = local.y*int(source.width)+local.x
			if int(source.materials[cell])!=43:
				continue
			parent = int(source.id)
			check(owner.request_material_action(parent,cell,"erase").get("ok",false),"envelope actual bridge cut")
			check(owner.synchronize_population(false).get("accepted",false),"envelope actual changed geometry installation")
			break
		if not check(parent>0,"envelope source located by authored cell"):
			return value
		value.parents.append(parent)
	check(complete_inventory(owner).complete_material_counts[43]==784,"envelope five exact authored sinks")
	var commands: Array[Dictionary] = []
	for index: int in range(4):
		var id: int = int(value.parents[index])
		var physical: Dictionary = paired_physical(owner._material_bodies[id].node.get_rid())
		commands.append({"kind":"impulse","body_id":id,"impulse":Vector2(6.0,-1.0)*float(physical.mass),
			"torque":0.1*float(physical.inertia)})
	if not check(owner.run_material_interval(4,commands).get("accepted",false),"envelope actual moving-source launch"):
		return value
	value.valid = true
	return value


func envelope_snapshot(value: Dictionary) -> Dictionary:
	var owner: RefCounted = value.owner
	return {"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
		"full_count":owner._material_bodies.size(),"full_resources":full_resource_observations(owner),"inventory":complete_inventory(owner),
		"actual":actual_roster(owner),"m5":owner.m5_status().duplicate(true),
		"helper":owner._m5_micro_destination.diagnostics().duplicate(true) if owner._m5_micro_destination!=null else {}}


func envelope_specimen(workers: int) -> void:
	var value: Dictionary = envelope_fixture(workers)
	var owner: RefCounted = value.owner
	var label := "M5-R2-compact256-rect64-w%d-001" % workers
	var record: Dictionary = {"case_id":label,"workers_configured":workers,"segments":4,"transfers":[],"rows":[]}
	if not value.valid:
		records.append(record)
		close(value)
		return
	record["initial"] = envelope_snapshot(value)
	for index: int in range(4):
		var receipt: Dictionary = owner.request_m5_microfragment(int(value.parents[index]))
		var transfer: Dictionary = {"receipt":receipt.duplicate(true),"after":envelope_snapshot(value)}
		record.transfers.append(transfer)
		if not check(receipt.get("accepted",false),label+":actual full-envelope compact admission"):
			records.append(record)
			close(value)
			return
		exact_source_partition(receipt,label+"-slot%d" % index)
		check(receipt.capture.atoms.size()==64,label+":exact64 authoritative atoms per slot")
		check(transfer.after.inventory.complete_material_counts==record.initial.inventory.complete_material_counts,label+":individual transfer conserves complete material")
	record["installed"] = envelope_snapshot(value)
	var atom_count: int = 0
	var rectangle_count: int = 0
	var resources: Dictionary = {}
	for actual: Dictionary in record.installed.actual:
		atom_count += int(actual.mass)
		rectangle_count += actual.shapes.size()
		resources[str(actual.resource_id)] = true
		check(int(actual.mass)==64 and actual.shapes.size()==16,label+":actual64-cell16-rectangle resource")
	check(resources.size()==4 and atom_count==256 and rectangle_count==64,label+":simultaneous full declared aggregate envelope")
	check(int(record.installed.helper.pooled_shapes)==3 and int(record.installed.helper.pooled_shape_references)==64,
		label+":three immutable rectangle resources serve64 exact shape references")
	record["capacity_refusal"] = owner.request_m5_microfragment(int(value.parents[4])).duplicate(true)
	check(not record.capacity_refusal.get("accepted",false),label+":fifth material slot refuses")
	record["after_refusal"] = envelope_snapshot(value)
	check(record.after_refusal.inventory==record.installed.inventory and record.after_refusal.actual==record.installed.actual,
		label+":saturation refusal retains every material tuple and resource")
	for interval: int in range(64):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(4)
		if not check(advanced.get("accepted",false),label+":complete maximum-envelope interval"):
			record["failure"] = advanced.duplicate(true)
			break
		var row: Dictionary = envelope_snapshot(value)
		row["owner_usec"] = Time.get_ticks_usec()-started
		check(row.inventory.complete_material_counts==record.initial.inventory.complete_material_counts,label+":continuing aggregate material census")
		check(row.full_count==16 and row.actual.size()==4,label+":full and compact capacities retained")
		record.rows.append(row)
	record["final"] = envelope_snapshot(value)
	check(record.rows.size()==64,label+":every registered envelope interval executed")
	for index: int in range(record.final.actual.size()):
		var before: Array = record.installed.actual[index].pose
		var after: Array = record.final.actual[index].pose
		check(Vector2(float(after[0])-float(before[0]),float(after[1])-float(before[1])).length()>0.5,
			label+":each maximum-size compact actually translates")
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_resources_retired"] = helper._slots.is_empty() and helper._shapes.is_empty()
	check(record.helper_resources_retired,label+":all maximum-envelope resources actually disposed")
	records.append(record)


func run() -> void:
	envelope_specimen(2)
	envelope_specimen(6)
	check(records.size()==2,"both configured aggregate specimens executed")
	for record: Dictionary in records:
		check(record.has("final") and record.get("helper_resources_retired",false),"aggregate specimen reached completed disposal")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"aggregate owner leases retired")
	print("M5_COMPACT_ENVELOPE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual four-by64-atom four-by16-rectangle authoritative compact population; no broad trajectory equivalence or natural-retirement claim"}))
	quit(0 if failures.is_empty() else 1)
