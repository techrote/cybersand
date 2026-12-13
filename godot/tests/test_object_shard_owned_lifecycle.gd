extends SceneTree

const MaterialOwner = preload("res://scripts/object_shard_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var callback: Dictionary = {}


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func fixture(extent: Vector2i = Vector2i(128,128), gravity: float = 156.0) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":extent,"workbench":true,"workers":1}),"lifetime:actual native World")
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,extent.y - 28),Vector2i(extent.x,4),1),"lifetime:native terrain")
	check(world.simulation_tick(),"lifetime:completed initial native boundary")
	var owner: RefCounted = MaterialOwner.new()
	var admitted: Dictionary = owner.initialize_material_owner(host,world,Rect2i(Vector2i.ZERO,extent),gravity)
	check(admitted.get("accepted",false),"lifetime:one actual leased material owner")
	return {"view":view,"host":host,"world":world,"owner":owner,"extent":extent,"admission":admitted}


func author(value: Dictionary, origin: Vector2i, width: int = 3) -> void:
	for x: int in range(width):
		check(value.world.object_shard_edit_cell(origin + Vector2i(x,0),7,71,0,900).get("ok",false),
			"lifetime:coherent native Wood authored")
	check(value.owner.synchronize_population().get("accepted",false),"lifetime:material actually admitted")


func close(value: Dictionary) -> void:
	value.owner.shutdown()
	check(value.owner._material_bodies.is_empty() and value.owner._material_terrain.is_empty(),
		"lifetime:all owned scene resources retired")
	check(value.owner._material_world_custody == null,"lifetime:dependent World2D released after resources")
	value.view.free()


func from_contact(_other: Node, value: Dictionary, node: RigidBody2D) -> void:
	if not callback.is_empty():
		return
	callback["stepping"] = value.owner._stepping
	callback["native_bound_before"] = value.world.mechanical_interval_status().owner_bound
	value.owner.shutdown()
	callback["node_retained_during_query"] = is_instance_valid(node)
	callback["world_retained_during_query"] = value.owner._material_world_custody != null
	callback["native_retained_during_query"] = value.owner._native_world != null
	callback["material_retirement_pending"] = value.owner._material_retirement_pending
	callback["nested_advance"] = value.owner.advance_segment()


func callback_retirement() -> void:
	var value: Dictionary = fixture()
	author(value,Vector2i(60,96))
	var owner: RefCounted = value.owner
	var node: RigidBody2D = owner._material_bodies[owner.roster_status().body_ids[0]].node
	var retained: WeakRef = weakref(node)
	node.contact_monitor = true
	node.body_entered.connect(from_contact.bind(value,node))
	var result: Dictionary = {}
	for interval: int in range(90):
		result = owner.run_material_interval(4)
		if not callback.is_empty() or not result.get("accepted",false):
			break
	check(not callback.is_empty(),"callback:real selected-backend contact query invokes retirement")
	check(callback.get("stepping",false),"callback:retirement occurs inside authoritative solver/query interval")
	check(callback.get("node_retained_during_query",false) and callback.get("world_retained_during_query",false)
		and callback.get("native_retained_during_query",false),"callback:scene bodies, native World and World2D remain alive during query")
	check(callback.get("material_retirement_pending",false),"callback:deferred material retirement explicit")
	check(not owner._initialized and owner._native_world == null and retained.get_ref() == null,
		"callback:retirement completes after selected solver returns")
	check(owner._material_world_custody == null and owner._material_bodies.is_empty(),
		"callback:material resource custody ends after owner accounting")
	check(owner.interval_status().consumed_delta > 0.0 and result.get("partial",false),
		"callback:irreversible mechanical time retained as explicit partial interval")
	check(not value.world.simulation_tick(),"callback:retired native generation cannot silently continue")
	var fresh: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(fresh.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),"reuse:fresh actual native World")
	fresh.set_simulation_window_enabled(false)
	check(fresh.simulation_tick(),"reuse:fresh initial boundary")
	var refused: Dictionary = owner.initialize_material_owner(value.host,fresh,Rect2i(0,0,128,128))
	check(not refused.get("accepted",false) and refused.get("reason","") == "material_owner_single_lifetime",
		"reuse:retired material owner refuses before binding another World")
	check(not fresh.mechanical_interval_status().owner_bound,"reuse:refusal cannot strand a fresh native binding")
	records.append({"case":"query_callback_retirement","callback":callback,"result":result,
		"status":owner.interval_status(),"reuse":refused})
	close(value)


func terrain_obstruction_release() -> void:
	var value: Dictionary = fixture()
	author(value,Vector2i(60,90))
	var owner: RefCounted = value.owner
	for interval: int in range(180):
		if not check(owner.run_material_interval(4).get("accepted",false),"terrain:actual body settles on native ground"):
			break
	var id: int = owner.roster_status().body_ids[0]
	var before: Dictionary = owner.material_snapshot().shards[0]
	check(before.sleeping,"terrain:body slept after actual support contact")
	var old_nodes: Array[WeakRef] = []
	for chunk_id: int in [2,3]:
		old_nodes.append(weakref(owner._material_terrain[chunk_id].node))
	var protected_edit: Dictionary = value.world.object_shard_edit_cell(Vector2i(60,100),0,0,0,0)
	check(not protected_edit.get("ok",false) and protected_edit.get("outcome","") == "DestinationUnavailable",
		"terrain:projected material ownership refuses overlapping terrain edit")
	# The established native edit contract protects projected body cells,
	# including the contact slop row. Preserve that refusal and physically lift
	# the body before removing the remaining terrain through the ordinary API.
	var impulse: Array[Dictionary] = [{"kind":"impulse","body_id":id,
		"impulse":Vector2(0,-36.0 * float(before.mass)),"torque":0.0}]
	for interval: int in range(8):
		var commands: Array[Dictionary] = []
		if interval == 0:
			commands.assign(impulse)
		check(owner.run_material_interval(4,commands).get("accepted",false),
			"terrain:owner command separates contact without bypassing native material protection")
	for y: int in range(100,104):
		for x: int in range(128):
			check(value.world.object_shard_edit_cell(Vector2i(x,y),0,0,0,0).get("ok",false),
				"terrain:actual ground removed after physical separation")
	check(owner.synchronize_population(false).get("accepted",false),"terrain:actual empty terrain chunks installed")
	var frame: Dictionary = owner.material_snapshot()
	check(frame.terrain_chunks.size() == 4,"terrain:native snapshot includes full fixed chunk grid")
	for chunk: Dictionary in frame.terrain_chunks:
		check(chunk.rectangles.is_empty(),"terrain:empty native chunk publishes no stale shape")
		check(PhysicsServer2D.body_get_shape_count(owner._material_terrain[int(chunk.id)].node.get_rid()) == 0,
			"terrain:mechanical terrain shape set matches actual empty native chunk")
	for previous: WeakRef in old_nodes:
		check(previous.get_ref() == null,"terrain:previous contact-carrying terrain node retired")
	# With the actual obstacle removed, the released body falls through its old
	# support plane. No extra commands or external solver steps are delivered.
	for interval: int in range(36):
		if not check(owner.run_material_interval(4).get("accepted",false),"terrain:ordinary continuation after obstruction release"):
			break
	var after: Dictionary = owner.material_snapshot().shards[0]
	check(float(after.position_y) > float(before.position_y) + 1.0 and float(after.vy) > 1.0,
		"terrain:removed native obstruction cannot retain the falling body")
	var query := PhysicsRayQueryParameters2D.create(Vector2(10,95),Vector2(10,106),1)
	check(PhysicsServer2D.space_get_direct_state(value.view.world_2d.space).intersect_ray(query).is_empty(),
		"terrain:completed query has no phantom collider at removed terrain")
	records.append({"case":"terrain_obstruction_release","body_id":id,"before_y":before.position_y,
		"after_y":after.position_y,"after_vy":after.vy,"native_tick":frame.tick,
		"protected_contact_edit":protected_edit})
	close(value)


func shape_capacity_precommit() -> void:
	var value: Dictionary = fixture(Vector2i(128,512),0.0)
	var owner: RefCounted = value.owner
	var authored: int = 0
	for column: int in range(3):
		for y: int in range(360):
			for x: int in range(6 if y % 2 == 0 else 1):
				check(value.world.object_shard_edit_cell(Vector2i(10 + column * 35 + x,30 + y),7,71,0,900).get("ok",false),
					"capacity:actual connected native comb cell authored")
				authored += 1
	var result: Dictionary = owner.synchronize_population()
	check(result.get("accepted",false),"capacity:existing cohort remains usable after admission refusal")
	var deferred: Dictionary = result.get("deferred_admission",{})
	check(deferred.get("deferred",false) and deferred.get("native_receipt",{}).get("accepted",false),
		"capacity:aggregate shape preflight cancels actual reversible native preparation")
	check(owner._material_shape_count() <= 1024 and owner.roster_status().body_ids.size() == 2,
		"capacity:two 360-shape bodies admitted within common owner capacity")
	var frame: Dictionary = owner.material_snapshot()
	var owned: int = 0
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			owned += int(shard.structural)
	check(owned + int(frame.world_material_counts[7]) == authored and int(frame.world_material_counts[7]) == 1260,
		"capacity:refused third body retains exact World material before any debit")
	check(not frame.promotion.present and not frame.quarantined,"capacity:native cancellation leaves no pending or quarantined transaction")
	check(owner.run_material_interval(4).get("accepted",false),"capacity:actual native/mechanical interval continues with deferred admission")
	var active: Dictionary = owner.material_snapshot().shards[0]
	var bad_cancel: Dictionary = value.world.object_shard_cancel_precommit({"native_instance_id":value.world.get_instance_id(),
		"shard_session":frame.session,"world_incarnation":frame.world_incarnation,"generation":owner._generation,
		"transaction":int(active.transaction)})
	check(not bad_cancel.get("accepted",false) and bad_cancel.get("reason","") == "precommit_only",
		"capacity:committed material cannot be cancelled or silently rolled back")
	check(not owner.material_snapshot().quarantined,"capacity:refused postcommit cancellation preserves healthy owned material")
	var wrong_generation: Dictionary = value.world.object_shard_cancel_precommit({"native_instance_id":value.world.get_instance_id(),
		"shard_session":frame.session,"world_incarnation":frame.world_incarnation,"generation":owner._generation + 1,
		"transaction":int(active.transaction)})
	check(not wrong_generation.get("accepted",false) and wrong_generation.get("reason","") == "precommit_identity",
		"capacity:foreign mechanical generation cannot cancel native material preparation")
	records.append({"case":"aggregate_shape_capacity","authored_wood":authored,"active_shapes":owner._material_shape_count(),
		"active_bodies":owner.roster_status().body_ids.size(),"native_world_wood":frame.world_material_counts[7],
		"deferred":deferred,"postcommit_cancel":bad_cancel})
	close(value)


func run() -> void:
	callback_retirement()
	terrain_obstruction_release()
	shape_capacity_precommit()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"lifetime:all owner leases retired")
	print("OBJECT_SHARD_OWNED_LIFECYCLE ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual solver query callback, native terrain removal and precommit capacity"}))
	quit(0 if failures.is_empty() else 1)
