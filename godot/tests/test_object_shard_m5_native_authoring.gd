extends "res://tests/test_object_shard_m5_cut_geometry_boundaries.gd"

## Actual owner operations with independent material and physical observations.
const EDIT_POINTS: Array[Vector2i] = [Vector2i(200,150),Vector2i(201,150),Vector2i(202,150),
	Vector2i(200,152),Vector2i(201,152),Vector2i(440,222)]


func authoring_cell(world: Object, at: Vector2i) -> Dictionary:
	return {"position":[at.x,at.y],"actual":world.object_shard_inspect_cell(at),
		"stored_material":world.stored_material_at(at.x,at.y),"mask":world.rigid_body_id_at(at.x,at.y)}


func authoring_terrain(owner: RefCounted) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ids: Array = owner._material_terrain.keys()
	ids.sort()
	for id: int in ids:
		var retained: Dictionary = owner._material_terrain[id]
		var node: StaticBody2D = retained.node
		var rid: RID = node.get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var geometry: Array[Dictionary] = []
		for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
			var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
			var transform: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
			var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
			geometry.append({"shape_rid":str(shape.get_id()),"type":PhysicsServer2D.shape_get_type(shape),
				"rectangle":[transform.origin.x-half.x,transform.origin.y-half.y,half.x*2.0,half.y*2.0],
				"basis":[transform.x.x,transform.x.y,transform.y.x,transform.y.y]})
		result.append({"id":id,"revision":str(retained.revision),"digest":str(retained.digest),
			"resource_id":str(rid.get_id()),"instance_id":str(node.get_instance_id()),
			"inside_tree":node.is_inside_tree(),"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
			"mode":PhysicsServer2D.body_get_mode(rid),"layer":PhysicsServer2D.body_get_collision_layer(rid),
			"mask":PhysicsServer2D.body_get_collision_mask(rid),"shapes":geometry,
			"transform":[pose.x.x,pose.x.y,pose.y.x,pose.y.y,pose.origin.x,pose.origin.y]})
	return result


func authoring_snapshot(value: Dictionary) -> Dictionary:
	var owner: RefCounted = value.owner
	var full: Array[Dictionary] = []
	var ids: Array = owner._material_bodies.keys()
	ids.sort()
	for id: int in ids:
		var actual: Dictionary = full_physical(owner,id)
		var rid: RID = owner._material_bodies[id].node.get_rid()
		for index: int in range(actual.shapes.size()):
			var transform: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
			actual.shapes[index]["basis"] = [transform.x.x,transform.x.y,transform.y.x,transform.y.y]
			actual.shapes[index]["type"] = PhysicsServer2D.shape_get_type(PhysicsServer2D.body_get_shape(rid,index))
		full.append(actual)
	var sites: Array[Dictionary] = []
	for at: Vector2i in EDIT_POINTS:
		sites.append(authoring_cell(value.world,at))
	return {"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
		"space_id":str(value.view.world_2d.space.get_id()),"inventory":complete_inventory(owner),
		"status":owner.m5_status().duplicate(true),"full_snapshot":owner.material_snapshot().duplicate(true),
		"full_physical":full,"actual_compact":actual_roster(owner),"terrain":authoring_terrain(owner),
		"live_native":native_claim_readback(value),"sites":sites,"owner_pending":owner._m5_pending,
		"full_count":owner.roster_status().body_ids.size()}


func authoring_refusal(value: Dictionary, record: Dictionary, name: String, request: Array) -> void:
	var before: Dictionary = authoring_snapshot(value)
	var targets_before: Array[Dictionary] = []
	for target: Dictionary in request:
		targets_before.append(authoring_cell(value.world,target.position))
	var response: Dictionary = value.owner.request_m5_native_edit(request)
	var after: Dictionary = authoring_snapshot(value)
	var targets_after: Array[Dictionary] = []
	for target: Dictionary in request:
		var observed: Dictionary = authoring_cell(value.world,target.position)
		var neighbours: Array[Dictionary] = []
		for dy: int in range(-2,3):
			for dx: int in range(-2,3):
				var at: Vector2i = target.position + Vector2i(dx,dy)
				neighbours.append({"position":[at.x,at.y],"mask":value.world.rigid_body_id_at(at.x,at.y)})
		observed["mask_neighbours"] = neighbours
		targets_after.append(observed)
	check(not response.get("accepted",response.get("ok",false)),record.case_id+":"+name+" refuses")
	check(before.inventory.complete_material_counts==after.inventory.complete_material_counts,
		record.case_id+":"+name+" preserves complete material")
	record.refusals.append({"name":name,"request":request.duplicate(true),"receipt":response.duplicate(true),
		"before":before,"after":after,"targets_before":targets_before,"targets_after":targets_after})


func direct_authoring_refusal(value: Dictionary, record: Dictionary, name: String,
		response: Dictionary, before: Dictionary) -> void:
	check(not response.get("accepted",response.get("ok",false)),record.case_id+":"+name+" refuses")
	record.refusals.append({"name":name,"receipt":response.duplicate(true),"before":before,
		"after":authoring_snapshot(value)})


func native_authoring_specimen() -> void:
	var label := "M5-R13-native-authoring-active-mixed-001"
	var value: Dictionary = fixture(16,1,156.0)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	if not check(owner.has_method("request_m5_native_edit") and owner.has_method("continue_m5_native_edit"),
		label+":source-matched native authoring owner API"):
		close(value)
		return
	for body: Dictionary in owner._material_bodies.values():
		body.node.gravity_scale = 0.0
	var parents: Array[int] = [cut(value,0),cut(value,1),cut(value,2)]
	var record: Dictionary = {"case_id":label,"transfers":[],"refusals":[],"edits":[],"intervals":[]}
	if parents.has(0):
		record["failure"] = {"reason":"initial_actual_source_cut"}
		records.append(record)
		close(value)
		return
	record["before_transfers"] = complete_inventory(owner)
	for index: int in range(3):
		var admitted: Dictionary = owner.request_m5_microfragment(parents[index]) if index<2 else owner.request_m5_transfer(parents[index],true)
		if not check(admitted.get("accepted",false),label+":two compact and one native source transfer"):
			record["failure"] = admitted
			records.append(record)
			close(value)
			return
		record.transfers.append({"destination":"compact" if index<2 else "native","receipt":admitted.duplicate(true),
			"actual_compact":actual_roster(owner)})
	for interval: int in range(2):
		if not check(owner.run_material_interval(4).get("accepted",false),label+":earlier actual mixed interval"):
			record["failure"] = owner.m5_status()
			records.append(record)
			close(value)
			return
	record["initial"] = authoring_snapshot(value)
	var state: Dictionary = owner.m5_status()
	if not check(state.motion.size()==9 and int(state.microfragment_count)==2,label+":earlier active representations"):
		records.append(record)
		close(value)
		return
	var claim: Dictionary = state.motion[0]
	var claimed := Vector2i(int(claim.position[0]),int(claim.position[1]))
	authoring_refusal(value,record,"active_native_claim",[{"position":claimed,"material":0}])
	authoring_refusal(value,record,"protected_compact_occupancy",[{"position":Vector2i(25,41),"material":1}])
	authoring_refusal(value,record,"protected_full_occupancy",[{"position":Vector2i(105,41),"material":1}])
	authoring_refusal(value,record,"near_protected_occupancy",[{"position":Vector2i(103,41),"material":1}])
	authoring_refusal(value,record,"hot_payload",[{"position":Vector2i(250,150),"material":43,"temperature":201}])
	authoring_refusal(value,record,"unsupported_wood",[{"position":Vector2i(251,150),"material":7}])
	authoring_refusal(value,record,"duplicate_target",[{"position":Vector2i(252,150),"material":43},
		{"position":Vector2i(252,150),"material":1}])
	var before: Dictionary = authoring_snapshot(value)
	var noop: Dictionary = owner.request_m5_native_edit([{"position":Vector2i(253,150),"material":0}])
	record["noop"] = {"receipt":noop.duplicate(true),"before":before,"after":authoring_snapshot(value)}
	check(noop.get("accepted",false) and noop.get("noop",false),label+":unchanged native payload remains an explicit no-op")
	var old_capture: Dictionary = owner._m5_operation("native_edit_inspect",null,
		{"changes":[{"position":Vector2i(250,150),"material":43,"state_a":0,"state_b":0,"temperature":200}]})
	record["stale_capture_prepared"] = old_capture.duplicate(true)
	check(old_capture.get("accepted",old_capture.get("ok",false)),label+":actual value capture before changed World")
	var changes: Array[Dictionary] = []
	for index: int in range(EDIT_POINTS.size()):
		changes.append({"position":EDIT_POINTS[index],"material":43 if index<3 else (1 if index<5 else 0)})
	before = authoring_snapshot(value)
	var committed: Dictionary = owner.request_m5_native_edit(changes,"Committed")
	if not check(committed.get("accepted",false),label+":actual remote native changes commit while mixed matter remains live"):
		record["failure"] = committed
		records.append(record)
		close(value)
		return
	var entry: Dictionary = {"kind":"paint_and_support_erase","changes":changes.duplicate(true),
		"before":before,"committed":committed.duplicate(true),"pending":authoring_snapshot(value)}
	check(owner._m5_pending,label+":terrain acknowledgement remains pending after actual material commitment")
	before = authoring_snapshot(value)
	direct_authoring_refusal(value,record,"pending_interval",owner.run_material_interval(4),before)
	before = authoring_snapshot(value)
	direct_authoring_refusal(value,record,"wrong_transfer_continuation",owner.continue_m5_transfer("",1),before)
	before = authoring_snapshot(value)
	var reset: bool = value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true})
	direct_authoring_refusal(value,record,"pending_world_reset",{"accepted":reset,"ok":reset},before)
	authoring_refusal(value,record,"pending_fresh_edit",[{"position":Vector2i(260,150),"material":43}])
	# Install actual terrain first, then remove one real node from its space to
	# exercise acknowledgement refusal without forging an installed receipt.
	check(owner._read_material_frame(),label+":post-write actual native terrain snapshot")
	var terrain_install: Dictionary = owner._install_material_terrain()
	entry["terrain_install"] = terrain_install.duplicate(true)
	entry["installed_before_ack"] = authoring_snapshot(value)
	check(terrain_install.get("accepted",false),label+":actual changed terrain resources installed")
	var reservation: Dictionary = owner.m5_status().native_edit.reservation.duplicate(true)
	var stale: Dictionary = reservation.duplicate(true)
	stale.transaction = str(int(stale.transaction)+1)
	before = authoring_snapshot(value)
	direct_authoring_refusal(value,record,"stale_terrain_reservation",
		owner._m5_operation("native_edit_terrain",null,{"reservation":stale}),before)
	var missing_id: int = -1
	for tile: Dictionary in owner.material_snapshot().terrain_chunks:
		var rectangles: PackedInt32Array = tile.rectangles
		for offset: int in range(0,rectangles.size(),4):
			if Rect2i(rectangles[offset],rectangles[offset+1],rectangles[offset+2],rectangles[offset+3]).has_point(EDIT_POINTS[0]):
				missing_id = int(tile.id)
	if check(missing_id>=0 and owner._material_terrain.has(missing_id),label+":actual painted terrain tile located"):
		var missing: StaticBody2D = owner._material_terrain[missing_id].node
		var parent: Node = missing.get_parent()
		entry["controlled_removed_terrain"] = {"id":missing_id,"resource_id":str(missing.get_rid().get_id())}
		parent.remove_child(missing)
		before = authoring_snapshot(value)
		direct_authoring_refusal(value,record,"actual_missing_terrain_node",
			owner._m5_operation("native_edit_terrain",null,{"reservation":reservation}),before)
		parent.add_child(missing)
		entry["restored_before_ack"] = authoring_snapshot(value)
	var completed: Dictionary = owner.continue_m5_native_edit()
	entry["completed"] = completed.duplicate(true)
	entry["after"] = authoring_snapshot(value)
	record.edits.append(entry)
	if not check(completed.get("accepted",false) and not owner._m5_pending,label+":actual terrain acknowledgement resumes owner"):
		record["failure"] = completed
		records.append(record)
		close(value)
		return
	before = authoring_snapshot(value)
	direct_authoring_refusal(value,record,"stale_actual_capture",
		owner._m5_operation("native_edit_commit",null,{"capture":old_capture.get("capture",{})}),before)
	for interval: int in range(8):
		var started: int = Time.get_ticks_usec()
		var continued: Dictionary = owner.run_material_interval(4)
		var duration: int = Time.get_ticks_usec()-started
		if not check(continued.get("accepted",false),label+":all earlier representations continue after native editing"):
			record["failure"] = continued
			break
		var sample: Dictionary = authoring_snapshot(value)
		sample["owner_usec"] = duration
		record.intervals.append(sample)
	changes.clear()
	for index: int in range(5):
		changes.append({"position":EDIT_POINTS[index],"material":0})
	before = authoring_snapshot(value)
	var erased: Dictionary = owner.request_m5_native_edit(changes,"Committed")
	entry = {"kind":"erase_painted_cells","changes":changes.duplicate(true),"before":before,
		"committed":erased.duplicate(true),"pending":authoring_snapshot(value)}
	if check(erased.get("accepted",false),label+":later exact native material erasure"):
		completed = owner.continue_m5_native_edit()
		entry["completed"] = completed.duplicate(true)
		entry["after"] = authoring_snapshot(value)
		check(completed.get("accepted",false),label+":actual zero-shape changed terrain acknowledged")
	else:
		record["failure"] = erased
	record.edits.append(entry)
	record["final"] = authoring_snapshot(value)
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_resources_retired"] = helper._slots.is_empty() and helper._shapes.is_empty()
	record["scope"] = "bounded ambient native editing with actual compact/full/native custody and terrain acknowledgement; no automatic support wake"
	records.append(record)


func run() -> void:
	native_authoring_specimen()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all native-authoring qualification resources retired")
	print("M5_RENAISSANCE_NATIVE_AUTHORING_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records},"",true,true))
	quit(0 if failures.is_empty() else 1)
