extends "res://tests/test_object_shard_m5_matched_contacts.gd"

## Real completed motion, local-cell cuts and repeated component transfer.
## The native projection/retirement domain is deliberately not expanded here.

func full_resource_observations(owner: RefCounted) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var ids: Array = owner._material_bodies.keys()
	ids.sort()
	for id: int in ids:
		var rid: RID = owner._material_bodies[id].node.get_rid()
		rows.append({"id":str(id),"resource_id":str(rid.get_id()),
			"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
			"mode":PhysicsServer2D.body_get_mode(rid),"shape_count":PhysicsServer2D.body_get_shape_count(rid)})
	return rows


func dynamic_snapshot(value: Dictionary, id: int) -> Dictionary:
	var owner: RefCounted = value.owner
	return {"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
		"full_count":owner._material_bodies.size(),"full_resources":full_resource_observations(owner),"inventory":complete_inventory(owner),
		"source":full_payload(owner,id),"physical":paired_physical(owner._material_bodies[id].node.get_rid()),
		"compact_physical":actual_roster(owner),"m5":owner.m5_status().duplicate(true)}


func dynamic_cut(value: Dictionary, id: int, cell: int, label: String, events: Array) -> bool:
	var owner: RefCounted = value.owner
	var before: Dictionary = dynamic_snapshot(value,id)
	var source: Dictionary = owner._find_material(id)
	var refused: Dictionary = owner._m5_operation("cut",owner._material_bodies[id].node,
		{"id":id,"generation":int(source.generation)+1,"cell":cell,"target":{}})
	check(not refused.get("ok",false),label+":stale parent generation refuses before debit")
	check(complete_inventory(owner)==before.inventory,label+":stale refusal leaves all material custody unchanged")
	var cut_receipt: Dictionary = owner.request_material_action(id,cell,"erase")
	var event: Dictionary = {"kind":"cut","label":label,"cell":cell,"before":before,
		"stale_generation_refusal":refused.duplicate(true),"receipt":cut_receipt.duplicate(true)}
	if not check(cut_receipt.get("ok",false),label+":actual moving parent cut accepted"):
		events.append(event)
		return false
	check(owner.m5_status().get("continuing_geometry_pending",false),label+":changed geometry is explicitly pending")
	var installed: Dictionary = owner.synchronize_population(false)
	event["installation"] = installed.duplicate(true)
	if not check(installed.get("accepted",false),label+":actual same-resource geometry acknowledged"):
		events.append(event)
		return false
	event["after"] = dynamic_snapshot(value,id)
	var expected: Array = before.inventory.complete_material_counts.duplicate()
	expected[43] -= 1
	check(event.after.inventory.complete_material_counts==expected,label+":one exact authored RedBrick sink")
	check(event.after.tick==before.tick and event.after.physics_step==before.physics_step,label+":cut consumes no native or mechanical time")
	check(event.after.compact_physical==before.compact_physical,label+":earlier actual compact resources unchanged")
	check(event.after.m5.motion==before.m5.motion,label+":earlier native claims unchanged")
	check(event.after.physical.resource_id==before.physical.resource_id,label+":surviving actual parent RID retained")
	events.append(event)
	return true


func dynamic_transfer(value: Dictionary, id: int, expected_atoms: int, label: String,
		events: Array) -> bool:
	var owner: RefCounted = value.owner
	var before: Dictionary = dynamic_snapshot(value,id)
	var receipt: Dictionary = owner.request_m5_microfragment(id)
	var event: Dictionary = {"kind":"transfer","label":label,"before":before,"receipt":receipt.duplicate(true)}
	if not check(receipt.get("accepted",false),label+":actual repeated compact component transfer"):
		events.append(event)
		return false
	event["after"] = dynamic_snapshot(value,id)
	exact_source_partition(receipt,label)
	check(receipt.capture.atoms.size()==expected_atoms,label+":exact intended component mass")
	check(event.after.inventory.complete_material_counts==before.inventory.complete_material_counts,label+":transfer preserves complete material census")
	check(event.after.tick==before.tick and event.after.physics_step==before.physics_step,label+":transfer consumes no time")
	check(event.after.m5.motion==before.m5.motion,label+":new compact preserves earlier native claims")
	events.append(event)
	return true


func dynamic_advance(value: Dictionary, id: int, count: int, rows: Array,
		commands: Array[Dictionary] = []) -> bool:
	for interval: int in range(count):
		var started: int = Time.get_ticks_usec()
		var interval_commands: Array[Dictionary] = []
		if interval==0:
			interval_commands = commands
		var receipt: Dictionary = value.owner.run_material_interval(4,interval_commands)
		if not check(receipt.get("accepted",false),"dynamic actual shared interval completes"):
			rows.append({"failure":receipt.duplicate(true),"status":value.owner.m5_status().duplicate(true)})
			return false
		var row: Dictionary = dynamic_snapshot(value,id)
		row["owner_usec"] = Time.get_ticks_usec()-started
		rows.append(row)
	return true


func dynamic_specimen(workers: int) -> void:
	var label := "M5-R2-dynamic-recursive-w%d-001" % workers
	var value: Dictionary = fixture(16,workers,0.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	for body: Dictionary in owner._material_bodies.values():
		body.node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.node.linear_damp = 0.0
		body.node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.node.angular_damp = 0.0
	var native_parent: int = cut(value,1)
	var compact_parent: int = cut(value,0)
	var native: Dictionary = owner.request_m5_transfer(native_parent,true)
	var compact: Dictionary = owner.request_m5_microfragment(compact_parent)
	var record: Dictionary = {"case_id":label,"workers_configured":workers,"segments":4,
		"initial_native_transfer":native.duplicate(true),"initial_compact_transfer":compact.duplicate(true),
		"events":[],"launch_rows":[],"separation_rows":[],"continuation_rows":[]}
	if not check(native.get("accepted",false) and compact.get("accepted",false),label+":earlier native and compact material active"):
		records.append(record)
		close(value)
		return
	var id: int = 0
	var bridge: int = -1
	for source: Dictionary in owner.material_snapshot().shards:
		var local := Vector2i(191-int(source.position_x),41-int(source.position_y))
		if local.x>=0 and local.y>=0 and local.x<int(source.width) and local.y<int(source.height):
			var at: int = local.y*int(source.width)+local.x
			if int(source.materials[at])==43:
				id = int(source.id)
				bridge = at
	if not check(id>0,label+":actual authored target parent located"):
		records.append(record)
		close(value)
		return
	var initial: Dictionary = dynamic_snapshot(value,id)
	record["source_id"] = str(id)
	record["initial"] = initial
	var commands: Array[Dictionary] = [{"kind":"impulse","body_id":id,
		"impulse":Vector2(12.0,-3.0)*float(initial.physical.mass),"torque":float(initial.physical.inertia)*0.75}]
	if not dynamic_advance(value,id,4,record.launch_rows,commands):
		records.append(record)
		close(value)
		return
	var moving: Dictionary = dynamic_snapshot(value,id)
	check(absf(float(moving.physical.pose[2]))>0.01 and absf(float(moving.physical.velocity[2]))>0.5,
		label+":actual rotated and spinning completed parent")
	check(absf(float(moving.physical.pose[0])-roundf(float(moving.physical.pose[0])))>0.01,
		label+":actual non-grid-aligned completed origin")
	check(not moving.m5.motion.is_empty() and moving.compact_physical.size()==1,label+":earlier debris and compact remain active at cut")
	if not dynamic_cut(value,id,bridge,label+"-moving-bridge",record.events) or not dynamic_transfer(value,id,9,label+"-first-child",record.events):
		records.append(record)
		close(value)
		return
	# Separate the retained parent by an ordinary owner impulse. The cut gate
	# continues to refuse close compact contact; no resource is teleported.
	var separated: Dictionary = dynamic_snapshot(value,id)
	commands = [{"kind":"impulse","body_id":id,"impulse":Vector2(0.0,-30.0)*float(separated.physical.mass),"torque":0.0}]
	if not dynamic_advance(value,id,22,record.separation_rows,commands):
		records.append(record)
		close(value)
		return
	var payload: Dictionary = full_payload(owner,id)
	var xs: Array[int] = []
	for atom: Dictionary in payload.source.atoms:
		xs.append(int(atom.local_index)%int(payload.bounds[2]))
	xs.sort()
	var middle: int = int(xs[xs.size()/2])
	var cuts: Array[int] = []
	for atom: Dictionary in payload.source.atoms:
		if int(atom.local_index)%int(payload.bounds[2])==middle:
			cuts.append(int(atom.local_index))
	cuts.sort()
	check(cuts.size()==3,label+":three-cell retained-parent severance planned from actual inventory")
	for cell: int in cuts:
		if not dynamic_cut(value,id,cell,label+"-recursive-%d" % cell,record.events):
			records.append(record)
			close(value)
			return
		if not dynamic_advance(value,id,1,record.continuation_rows):
			records.append(record)
			close(value)
			return
	if not dynamic_transfer(value,id,3,label+"-second-child",record.events) or not dynamic_advance(value,id,24,record.continuation_rows):
		records.append(record)
		close(value)
		return
	record["final"] = dynamic_snapshot(value,id)
	check(record.final.full_count==16 and record.final.compact_physical.size()==3,label+":sixteen full plus three compact resources continue")
	check(record.final.inventory.complete_material_counts[43]==298,label+":complete census includes exactly four later cut sinks")
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_resources_retired"] = helper._slots.is_empty() and helper._shapes.is_empty()
	check(record.helper_resources_retired,label+":actual resources retire after completed ownership")
	records.append(record)


func run() -> void:
	dynamic_specimen(1)
	dynamic_specimen(4)
	check(records.size()==2,"both configured dynamic specimens executed")
	for record: Dictionary in records:
		check(record.has("final") and record.get("helper_resources_retired",false),"dynamic specimen reached actual completed disposal")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"dynamic destruction leaves no mechanical lease")
	print("M5_DYNAMIC_DESTRUCTION_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual moving rotated full-parent repeated destruction with earlier compact and native matter; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
