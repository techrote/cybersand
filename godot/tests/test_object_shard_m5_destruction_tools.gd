extends "res://tests/test_object_shard_m5_micro_roster.gd"

## Actual scene controls/input handlers; no OS gesture automation.
const Workshop = preload("res://object_shard_m5_destruction.tscn")
var workshop: Node2D
var tool_evidence: Dictionary = {}
var expected_tools: Array = []


func tool_snapshot() -> Dictionary:
	var owner: RefCounted = workshop._owner
	var full_physical: Array[Dictionary] = []
	for id: Variant in owner._material_bodies:
		var node: RigidBody2D = owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		var geometry: Array[Dictionary] = []
		for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
			var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
			var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
			var transform: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
			geometry.append({"resource":str(shape.get_id()),"type":PhysicsServer2D.shape_get_type(shape),
				"rectangle":[transform.origin.x-half.x,transform.origin.y-half.y,half.x*2.0,half.y*2.0],
				"basis":[transform.x.x,transform.x.y,transform.y.x,transform.y.y]})
		full_physical.append({"id":int(id),"rid":str(rid.get_id()),
			"space":str(PhysicsServer2D.body_get_space(rid).get_id()),
			"shapes":PhysicsServer2D.body_get_shape_count(rid),"geometry":geometry,
			"installed":PhysicsServer2D.body_get_mode(rid)==PhysicsServer2D.BODY_MODE_RIGID
				and PhysicsServer2D.body_get_space(rid)==owner._space and not geometry.is_empty()})
	return {"inventory":complete_inventory(owner),"m5":owner.m5_status().duplicate(true),
		"actual_physical":actual_roster(owner),"tick":workshop._world.get_tick_index(),
		"physics_step":owner._manual_step_count,"full_count":owner.roster_status().body_ids.size(),
		"full_snapshot":owner.material_snapshot().duplicate(true),"full_physical":full_physical,
		"space_id":str(owner._space.get_id())}


func exact_integral_counts(actual: Array, expected: Array) -> bool:
	if actual.size() != expected.size():
		return false
	for index: int in range(actual.size()):
		if not (actual[index] is int or actual[index] is float):
			return false
		if not is_finite(float(actual[index])) or float(actual[index]) != floor(float(actual[index])) or int(actual[index]) != int(expected[index]):
			return false
	return true


# tool_snapshot reads the coordinator twice (complete_inventory and
# material_snapshot). Each read revalidates the moving claims in this
# zero-origin fixture, once per occupied 64-cell terrain tile. No shape,
# payload or solver work may change. Keep the original evidence intact.
func unchanged_tool_authority(before: Dictionary, after: Dictionary) -> bool:
	var tiles := {}
	for claim: Dictionary in before.m5.get("motion",[]):
		tiles[Vector2i(int(claim.position[0]) >> 6,int(claim.position[1]) >> 6)] = true
	var observed := after.duplicate(true)
	var session_delta := {}
	for scope: String in ["metrics","lifetime_metrics"]:
		var prior: Dictionary = before.full_snapshot[scope]
		var current: Dictionary = observed.full_snapshot[scope]
		var delta := {}
		for field: String in ["snapshot_ns","terrain_tiles_checked","terrain_claim_ns","terrain_scan_ns","terrain_ns"]:
			if not (prior.get(field) is int and current.get(field) is int): return false
			if prior[field] < 0 or current[field] < prior[field]: return false
			delta[field] = current[field] - prior[field]
			current[field] = prior[field]
		if not session_delta.is_empty() and session_delta != delta: return false
		session_delta = delta
	# The coordinator derives scan time by subtracting claim and build
	# from total. Build is unchanged here. Coarse timers may report zero.
	return session_delta.terrain_tiles_checked == 2 * tiles.size() and \
		session_delta.terrain_ns == session_delta.terrain_claim_ns + session_delta.terrain_scan_ns and \
		session_delta.terrain_ns <= session_delta.snapshot_ns and before == observed


func tool_check_census(label: String) -> bool:
	return check(complete_inventory(workshop._owner).complete_material_counts == expected_tools,label+":complete material census")


func tool_cut(id: int, label: String) -> bool:
	workshop._selected = id
	var before: Dictionary = tool_snapshot()
	workshop._split_selected()
	var after: Dictionary = tool_snapshot()
	if not check(not workshop._stopped and int(after.inventory.complete_material_counts[43]) ==
		int(before.inventory.complete_material_counts[43])-1,label+":actual one-cell bridge cut"):
		return false
	expected_tools[43] -= 1
	tool_evidence.events.append({"kind":"cut","label":label,"source":str(id),"before":before,"after":after,
		"owner_events":workshop._diagnostic_events.duplicate(true)})
	return tool_check_census(label)


func tool_route(id: int, compact: bool, label: String) -> bool:
	workshop._selected = id
	workshop._batch_selection.clear()
	var before: Dictionary = tool_snapshot()
	var queued: Dictionary = workshop._queue_renaissance_route(compact)
	if not check(queued.get("accepted",false),label+":actual workshop route queue"):
		return false
	var same_world: int = workshop._world.get_instance_id()
	workshop._replace_world()
	check(workshop._world.get_instance_id()==same_world,label+":reset refuses queued owner work")
	var pumps: Array[Dictionary] = []
	for attempt: int in range(32):
		if not workshop._renaissance_queue.has_work():
			break
		workshop._pump_renaissance_work()
		pumps.append(workshop._renaissance_queue.status().duplicate(true))
	if not check(not workshop._renaissance_queue.has_work(),label+":bounded route completes"):
		return false
	var results: Array = workshop._renaissance_queue.results()
	if not check(results.size()==1 and results[0].accepted,label+":actual individually acknowledged transfer"):
		return false
	var after: Dictionary = tool_snapshot()
	tool_evidence.events.append({"kind":"transfer","label":label,"destination":"compact" if compact else "native",
		"before":before,"after":after,"queued":queued,"pumps":pumps,"receipt":results[0].receipt.duplicate(true)})
	return tool_check_census(label)


func tool_intervals(count: int) -> bool:
	for index: int in range(count):
		var before: int = workshop._world.get_tick_index()
		workshop._single_interval()
		if not check(not workshop._stopped and workshop._world.get_tick_index()==before+1,
			"actual single-step control advances one shared native interval"):
			return false
	tool_evidence.interval_blocks.append({"count":count,"tick":workshop._world.get_tick_index(),
		"physics_step":workshop._owner._manual_step_count,"segments":workshop._segments})
	return true


func tool_click(cell: Vector2i, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = workshop._world_sprite.to_global(Vector2(cell)+Vector2(0.5,0.5))
	workshop._unhandled_input(event)


func drain_authoring() -> bool:
	for attempt: int in range(64):
		if workshop._authoring_queue.is_empty():
			return check(not workshop._stopped,"bounded authoring pump completed")
		workshop._pump_renaissance_work()
	return check(false,"bounded authoring queue terminates")


func actual_authoring() -> Dictionary:
	var previous_owner: RefCounted = workshop._owner
	var previous_world_identity: String = str(workshop._owner.m5_status().world_identity)
	workshop._scenario = 3
	workshop._replace_world()
	var previous_retirement: Dictionary = previous_owner._native_retirement_receipt.duplicate(true)
	var before: Dictionary = tool_snapshot()
	check(before.full_count==0,"blank scenario has no synthetic coherent resources")
	workshop._tool = 6
	tool_click(Vector2i(40,60),true)
	tool_click(Vector2i(44,62),false)
	drain_authoring()
	for item: Dictionary in [{"tool":4,"origin":Vector2i(60,60)},{"tool":5,"origin":Vector2i(80,60)}]:
		workshop._tool = int(item.tool)
		for y: int in range(3):
			for x: int in range(3):
				tool_click(item.origin+Vector2i(x,y),true)
				tool_click(item.origin+Vector2i(x,y),false)
		drain_authoring()
	var native: Dictionary = tool_snapshot()
	var native_readback: Array[Dictionary] = []
	for rect: Rect2i in [Rect2i(40,60,5,3),Rect2i(60,60,3,3),Rect2i(80,60,3,3)]:
		for y: int in range(rect.position.y,rect.end.y):
			for x: int in range(rect.position.x,rect.end.x):
				native_readback.append({"x":x,"y":y,"actual":workshop._world.object_shard_inspect_cell(Vector2i(x,y)),
					"stored_material":workshop._world.stored_material_at(x,y),
					"mask":workshop._world.rigid_body_id_at(x,y)})
	check(native.inventory.complete_material_counts[43]==15 and native.inventory.complete_material_counts[7]==9
		and native.inventory.complete_material_counts[62]==9 and native.full_count==0,
		"actual rectangle and freehand tools author exact native materials")
	workshop._promote_renaissance_structures()
	var promoted: Dictionary = tool_snapshot()
	check(promoted.full_count==3 and promoted.inventory.complete_material_counts==native.inventory.complete_material_counts,
		"actual ordinary promotion preserves all painted structural material")
	workshop._tool = 1
	tool_click(Vector2i(42,61),true)
	tool_click(Vector2i(42,61),false)
	var cut: Dictionary = tool_snapshot()
	check(cut.inventory.complete_material_counts[43]==14 and cut.full_count==3,
		"actual coherent pixel input cuts only the selected structural cell")
	workshop._tool = 2
	tool_click(Vector2i(120,224),true)
	tool_click(Vector2i(120,224),false)
	drain_authoring()
	var support: Dictionary = tool_snapshot()
	var removed_support: Dictionary = workshop._world.object_shard_inspect_cell(Vector2i(120,224))
	check(support.inventory.complete_material_counts[1]==cut.inventory.complete_material_counts[1]-1,
		"actual native support erase records one explicit Wall sink")
	workshop._tool = 7
	tool_click(Vector2i(200,210),true)
	tool_click(Vector2i(200,210),false)
	drain_authoring()
	var acid: Dictionary = workshop._world.object_shard_inspect_cell(Vector2i(200,210))
	check(acid.get("owner","")=="World" and acid.get("material",0)==12 and acid.get("state_a",0)==24,
		"actual Acid placement uses admitted native identity and strength")
	workshop._export_renaissance_diagnostics()
	var exported: Dictionary = workshop._last_diagnostic_export.duplicate(true)
	var diagnostic_text: String = FileAccess.get_file_as_string(str(exported.get("path","")))
	var diagnostic: Variant = JSON.parse_string(diagnostic_text)
	check(diagnostic is Dictionary and diagnostic.get("schema","")=="cybersand.m5.renaissance.owner-diagnostic.v1"
		and exact_integral_counts(diagnostic.get("complete_material_counts",[]),complete_inventory(workshop._owner).complete_material_counts),
		"actual diagnostic file independently reopened with complete census")
	return {"before":before,"native":native,"native_readback":native_readback,"promoted":promoted,"cut":cut,"support":support,
		"removed_support":removed_support,"previous_world_identity":previous_world_identity,"previous_owner_retirement":previous_retirement,
		"acid":acid,"after":tool_snapshot(),"diagnostic_export":exported,
		"diagnostic_text":diagnostic_text,"diagnostic_sha256":diagnostic_text.sha256_text(),
		"events":workshop._diagnostic_events.duplicate(true)}


func actual_tools() -> void:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop._paused = true
	tool_evidence = {"case_id":"M5-R13-actual-destruction-controls-001","events":[],"interval_blocks":[],
		"scope":"actual scene controls and input handlers; no OS gesture or physical owner acceptance claim"}
	if not check(not workshop._stopped and workshop._owner != null,"actual destruction scene initialized"):
		return
	workshop._segments = 4
	expected_tools = complete_inventory(workshop._owner).complete_material_counts.duplicate()
	tool_evidence["initial"] = tool_snapshot()
	var ids: Array = workshop._owner._material_bodies.keys()
	ids.sort()
	if not tool_cut(int(ids[0]),"first-compact-cut") or not tool_route(int(ids[0]),true,"first-compact"):
		return
	if not tool_cut(int(ids[1]),"first-native-cut") or not tool_route(int(ids[1]),false,"first-native") or not tool_intervals(6):
		return
	var active: Dictionary = tool_snapshot()
	check(int(active.m5.motion_active)>0 and int(active.m5.microfragment_count)==1,
		"actual moving native and compact material before later UI cut")
	tool_evidence["active_before_later_cut"] = active
	if not tool_cut(int(ids[2]),"continuing-compact-cut") or not tool_route(int(ids[2]),true,"second-compact"):
		return
	if not tool_cut(int(ids[3]),"simultaneous-native-cut") or not tool_route(int(ids[3]),false,"second-native"):
		return
	tool_evidence["mixed"] = tool_snapshot()
	check(int(tool_evidence.mixed.m5.microfragment_count)==2 and int(tool_evidence.mixed.m5.motion_active)==50,
		"actual workshop contains two material-owning compacts and fifty simultaneous native claims")
	var promotion_before: Dictionary = tool_snapshot()
	workshop._promote_renaissance_structures()
	var promotion_after: Dictionary = tool_snapshot()
	var changed_keys: Array = []
	for key: Variant in promotion_before:
		if promotion_before[key] != promotion_after[key]: changed_keys.append(str(key))
	check(unchanged_tool_authority(promotion_before,promotion_after),
		"fresh coherent discovery refusal preserves authority through two snapshot claim checks")
	var changed: Dictionary = promotion_after.duplicate(true)
	changed.full_snapshot.metrics.terrain_rebuilt += 1
	check(not unchanged_tool_authority(promotion_before,changed),"a terrain rebuild cannot pass as a claim check")
	changed = promotion_after.duplicate(true)
	for scope: String in ["metrics","lifetime_metrics"]:
		changed.full_snapshot[scope].terrain_tiles_checked += 1
	check(not unchanged_tool_authority(promotion_before,changed),"an extra terrain scan is not observation work")
	tool_evidence["promotion_observations"] = {"before":promotion_before,"after":promotion_after,"changed_snapshot_keys":changed_keys}
	tool_evidence["promotion_refusal"] = workshop._diagnostic_events[-1].duplicate(true)
	var prepared: Dictionary = {}
	var refusals: Array[Dictionary] = []
	for block: int in range(50):
		if not tool_intervals(12):
			return
		if block<9:
			continue
		workshop._compact_slot = 0
		workshop._retire_renaissance_compact()
		if workshop._retirement_pumping:
			prepared = workshop._owner.m5_status().duplicate(true)
			break
		refusals.append(workshop._diagnostic_events[-1].duplicate(true))
	if not check(not prepared.is_empty(),"actual retirement control admits naturally resting compact"):
		tool_evidence["retirement_refusals"] = refusals
		return
	tool_evidence["retirement_prepared"] = prepared
	for attempt: int in range(12):
		if not workshop._retirement_pumping:
			break
		workshop._pump_renaissance_work()
	if not check(not workshop._owner._m5_pending and not workshop._retirement_pumping,
		"actual UI completes native credit and acknowledged physical retirement"):
		return
	tool_evidence["retired"] = tool_snapshot()
	if not tool_cut(int(ids[4]),"reuse-cut") or not tool_route(int(ids[4]),true,"reused-compact") or not tool_intervals(12):
		return
	tool_evidence["reused"] = tool_snapshot()
	tool_evidence["authoring"] = actual_authoring()
	var final_owner: RefCounted = workshop._owner
	tool_evidence["owner_retired"] = workshop._retire_world()
	tool_evidence["final_owner_retirement"] = final_owner._native_retirement_receipt.duplicate(true)
	workshop.queue_free()


func run() -> void:
	actual_tools()
	if is_instance_valid(workshop) and workshop._owner != null:
		tool_evidence["failure_status"] = workshop._owner.m5_status().duplicate(true)
		tool_evidence["failure_notice"] = workshop._notice.text
		workshop._retire_world()
		workshop.queue_free()
	records.append(tool_evidence)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"actual controls leave no selected mechanical-space lease")
	print("M5_RENAISSANCE_TOOLS_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records},"",true,true))
	quit(0 if failures.is_empty() else 1)
