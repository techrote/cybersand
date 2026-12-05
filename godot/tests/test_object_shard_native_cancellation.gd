extends SceneTree

const MaterialOwner = preload("res://scripts/object_shard_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func fixture() -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,"workers":1}),"native cancellation:actual World")
	world.set_simulation_window_enabled(false)
	check(world.simulation_tick(),"native cancellation:initial completed native boundary")
	var owner: RefCounted = MaterialOwner.new()
	check(owner.initialize_material_owner(host,world,Rect2i(0,0,128,128),0.0).get("accepted",false),
		"native cancellation:actual empty leased material owner")
	return {"view":view,"world":world,"owner":owner}


func author(value: Dictionary, width: int = 3) -> void:
	for x: int in range(width):
		check(value.world.object_shard_edit_cell(Vector2i(60 + x,31),7,71,0,900).get("ok",false),
			"native cancellation:actual native Wood authoring")


func wood(frame: Dictionary) -> int:
	var total: int = int(frame.world_material_counts[7])
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				total += 1 if material == 7 else 0
	return total


func close(value: Dictionary) -> void:
	value.owner.shutdown()
	check(value.owner._material_world_custody == null,"native cancellation:resource custody retired")
	value.view.free()


func unchanged_and_reversible_preparation() -> void:
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	check(owner.begin_interval(4).get("accepted",false),"reversible:empty interval begins")
	check(owner.prepare_segment().get("accepted",false),"reversible:actual native segment preparation")
	var cancelled: Dictionary = owner.cancel_interval()
	check(cancelled.get("accepted",false) and not cancelled.get("partial",false),
		"reversible:zero time and zero effects cancel successfully")
	check(not value.world.mechanical_interval_status().material_effects_committed,"reversible:no material effects invented")
	author(value)
	check(owner.begin_interval(4).get("accepted",false),"reversible:pre-existing native material is interval baseline")
	var prepared: Dictionary = {}
	for attempt: int in range(64):
		prepared = value.world.object_shard_prepare_next()
		if prepared.get("ok",false):
			break
	if check(prepared.get("ok",false),"reversible:actual material preparation creates only a reservation"):
		check(not value.world.mechanical_interval_status().material_effects_committed,
			"reversible:non-authoritative Prepared domain does not count as committed material")
		var receipt: Dictionary = value.world.object_shard_cancel_precommit({"native_instance_id":value.world.get_instance_id(),
			"shard_session":owner._material_session,"world_incarnation":owner._material_incarnation,
			"generation":owner._generation,"transaction":int(prepared.transaction)})
		check(receipt.get("accepted",false),"reversible:actual precommit native reservation cancelled")
		var after: Dictionary = owner.material_snapshot()
		check(int(after.world_material_counts[7]) == 3 and wood(after) == 3,"reversible:reservation cancellation leaves native material untouched")
		cancelled = owner.cancel_interval()
		check(cancelled.get("accepted",false) and not cancelled.get("partial",false),
			"reversible:interval remains cancellable after reversible preparation cancellation")
		check(not value.world.mechanical_interval_status().material_effects_committed,
			"reversible:no material commitment inferred from transaction counters")
		check(owner.run_material_interval(4).get("accepted",false),"reversible:material admits and continues on the next supported interval")
	records.append({"case":"unchanged_and_reversible_preparation","cancellation":cancelled,
		"native_status":value.world.mechanical_interval_status()})
	close(value)


func require_partial(value: Dictionary, label: String, expected_wood: int) -> void:
	var owner: RefCounted = value.owner
	var before: Dictionary = owner.material_snapshot()
	var physics_before: int = owner.manual_step_count()
	var native_before: int = value.world.get_tick_index()
	var status_before: Dictionary = value.world.mechanical_interval_status()
	check(status_before.material_effects_committed,"%s:actual native effect visible before cancellation" % label)
	var cancelled: Dictionary = owner.cancel_interval()
	var native: Dictionary = value.world.mechanical_interval_status()
	check(not cancelled.get("accepted",true) and cancelled.get("partial",false),
		"%s:material commitment requires explicit partial HOLD at zero mechanical time" % label)
	check(native.phase == "partial_retired" and native.material_effects_committed and native.consumed_delta == 0.0,
		"%s:native receipt distinguishes material progress from consumed time" % label)
	check(owner.manual_step_count() == physics_before and physics_before == 0 and value.world.get_tick_index() == native_before,
		"%s:cancellation manufactures neither solver nor native semantic time" % label)
	check(wood(owner.material_snapshot()) == expected_wood and wood(before) == expected_wood,
		"%s:committed material remains exactly accounted without rollback" % label)
	check(not owner.begin_interval(4).get("accepted",false) and not value.world.simulation_tick(),
		"%s:partial native progress cannot silently begin another interval" % label)
	records.append({"case":label,"cancellation":cancelled,"native_status":native,
		"owned_bodies":owner.roster_status().body_ids.size(),"wood_cells":expected_wood})


func native_authoring_and_body_admission() -> void:
	var value: Dictionary = fixture()
	check(value.owner.begin_interval(4).get("accepted",false),"admission:interval begins with empty population")
	author(value)
	check(value.owner.synchronize_population().get("accepted",false),"admission:actual native World debit and mechanical body installation at Ready boundary")
	check(value.owner.roster_status().body_ids.size() == 1 and int(value.owner.material_snapshot().world_material_counts[7]) == 0,
		"admission:material authority actually moved from World to owned body")
	require_partial(value,"author_admit_before_first_segment",3)
	close(value)


func owned_ignition_without_world_cell_write() -> void:
	var value: Dictionary = fixture()
	author(value)
	check(value.owner.synchronize_population().get("accepted",false),"ignition:existing material admitted before interval")
	var shard: Dictionary = value.owner.material_snapshot().shards[0]
	check(value.owner.begin_interval(4).get("accepted",false),"ignition:owned material captured as interval baseline")
	var before: Dictionary = value.world.mechanical_interval_status().readback
	var action: Dictionary = value.owner.request_material_action(int(shard.id),int(shard.width) + 1,"ignite")
	check(action.get("ok",false),"ignition:actual supported Wood ignition committed")
	var after: Dictionary = value.world.mechanical_interval_status().readback
	check(int(after.revision) == int(before.revision) and int(after.material_revision) == int(before.material_revision),
		"ignition:control changes owned material without changing the World-cell revision")
	var changed: Dictionary = value.owner.material_snapshot().shards[0]
	check(int(changed.material_revision) > int(shard.material_revision) and int(changed.states_b[int(shard.width) + 1]) > 0,
		"ignition:actual owned material revision and burning state changed")
	require_partial(value,"owned_ignition_before_first_segment",3)
	close(value)


func owned_fragment_without_world_cell_write() -> void:
	var value: Dictionary = fixture()
	author(value,5)
	check(value.owner.synchronize_population().get("accepted",false),"fragment:existing material admitted before interval")
	var shard: Dictionary = value.owner.material_snapshot().shards[0]
	check(value.owner.begin_interval(4).get("accepted",false),"fragment:owned population captured as baseline")
	var before: Dictionary = value.world.mechanical_interval_status().readback
	check(value.owner.request_material_action(int(shard.id),int(shard.width) + 3,"erase").get("ok",false),
		"fragment:actual native structural separation committed")
	check(value.owner.synchronize_population().get("accepted",false),"fragment:changed native roster installed before mechanical advancement")
	check(value.owner.roster_status().body_ids.size() == 2,"fragment:actual second body admitted inside bounded interval")
	var after: Dictionary = value.world.mechanical_interval_status().readback
	check(int(after.revision) == int(before.revision) and int(after.material_revision) == int(before.material_revision),
		"fragment:owned transfer is independent of World-cell revision")
	require_partial(value,"owned_fragment_before_first_segment",4)
	close(value)


func run() -> void:
	unchanged_and_reversible_preparation()
	native_authoring_and_body_admission()
	owned_ignition_without_world_cell_write()
	owned_fragment_without_world_cell_write()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"native cancellation:all leases retired")
	print("OBJECT_SHARD_NATIVE_CANCELLATION ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual native authoring, ownership transfer, ignition and fragmentation before first solver segment"}))
	quit(0 if failures.is_empty() else 1)
