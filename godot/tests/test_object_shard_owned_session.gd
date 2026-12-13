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


func fixture(workers: int = 1) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(256,256),"workbench":true,
		"workers":workers}), "actual same native World constructed")
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,200),Vector2i(256,8),1), "native supporting terrain authored")
	check(world.simulation_tick(), "actual initial native completed boundary")
	var owner: RefCounted = MaterialOwner.new()
	var admitted: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,256,256))
	check(admitted.get("accepted",false), "one scene-backed owner bound to actual native World")
	return {"view":view,"host":host,"world":world,"owner":owner,"admission":admitted}


func close(value: Dictionary) -> void:
	value.owner.shutdown()
	check(not value.world.simulation_tick(), "mechanical retirement fences live native continuation")
	check(value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),
		"ordinary World replacement retires native material generation")
	value.view.free()


func author(value: Dictionary, origin: Vector2i, size: Vector2i = Vector2i(3,3)) -> void:
	# Complete physical sequence begins with supported native material and an
	# actual cut of its wall support, before admission debits the World cells.
	for y: int in range(size.y):
		for x: int in range(size.x):
			check(value.world.object_shard_edit_cell(origin + Vector2i(x,y),7,170,0,400).get("ok",false),
				"native coherent Wood cell authored")
	for x: int in range(size.x):
		check(value.world.object_shard_edit_cell(origin + Vector2i(x,size.y),1,0,0,0).get("ok",false),
			"native structural support authored")
	for x: int in range(size.x):
		check(value.world.object_shard_edit_cell(origin + Vector2i(x,size.y),0,0,0,0).get("ok",false),
			"native structural support severed")


func wood_census(snapshot: Dictionary) -> int:
	var total: int = snapshot.world_material_counts[7]
	for shard: Dictionary in snapshot.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				if material == 7:
					total += 1
	return total


func population(count: int, workers: int) -> void:
	var value: Dictionary = fixture(workers)
	var owner: RefCounted = value.owner
	var label: String = "population%d/workers%d" % [count,workers]
	if not value.admission.get("accepted",false):
		records.append({"case":label,"admission":value.admission})
		close(value)
		return
	for index: int in range(count):
		author(value,Vector2i(20 + index * 18,30))
	var before: int = value.world.get_tick_index()
	var synced: Dictionary = owner.synchronize_population()
	if not check(synced.get("accepted",false),label + ":native dynamic cohort synchronized"):
		records.append({"case":label,"synchronization":synced,"diagnostics":owner.material_diagnostics()})
		close(value)
		return
	check(owner.roster_status().body_ids.size() == count,label + ":exact active owner roster")
	check(value.world.get_tick_index() == before,label + ":admission consumes no semantic time")
	var initial: Dictionary = owner.material_snapshot()
	check(wood_census(initial) == count * 9,label + ":exact Wood census after World debit")
	check(initial.world_material_counts[7] == 0,label + ":detached Wood is owned once")
	var first_y: float = 0.0
	if count > 0:
		first_y = float(initial.shards[0].position_y)
	var started: int = Time.get_ticks_usec()
	var completed: int = 0
	for interval: int in range(20):
		var result: Dictionary = owner.run_material_interval(4)
		if not check(result.get("accepted",false),label + ":actual four-segment owner/native continuation"):
			records.append({"case":label,"interval":interval,"failure":result,
				"native_status":value.world.mechanical_interval_status(),"diagnostics":owner.material_diagnostics()})
			break
		completed += 1
	var elapsed: int = Time.get_ticks_usec() - started
	var final: Dictionary = owner.material_snapshot()
	check(wood_census(final) == count * 9,label + ":material survives continuing motion")
	check(value.world.get_tick_index() == before + completed,label + ":one native tick per interval")
	check(owner.observe().step == completed * 4,label + ":all solver segments have one owner")
	if count > 0 and completed > 0:
		check(float(final.shards[0].position_y) > first_y + 0.1,label + ":gravity changes actual completed pose")
		check(final.shards[0].pose_serial > 0,label + ":native World publishes applied pose serial")
	records.append({"case":label,"completed_intervals":completed,"solver_segments":completed * 4,
		"native_ticks":value.world.get_tick_index() - before,"elapsed_usec":elapsed,
		"semantic_ticks_per_second":completed * 1000000.0 / maxf(1.0,float(elapsed)),
		"wood_cells":wood_census(final),"roster":owner.roster_status(),"diagnostics":owner.material_diagnostics()})
	close(value)


func contact_and_geometry() -> void:
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	if not value.admission.get("accepted",false):
		records.append({"case":"contact","admission":value.admission})
		close(value)
		return
	author(value,Vector2i(50,160),Vector2i(9,3))
	var synced: Dictionary = owner.synchronize_population()
	if not check(synced.get("accepted",false),"contact:detached compound admitted"):
		records.append({"case":"contact","failure":synced})
		close(value)
		return
	var initial: Dictionary = owner.material_snapshot()
	var id: int = initial.shards[0].id
	var completed: int = 0
	for interval: int in range(180):
		var result: Dictionary = owner.run_material_interval(4)
		if not check(result.get("accepted",false),"contact:complete gravity/contact/chemistry sequence"):
			records.append({"case":"contact","interval":interval,"failure":result,
				"native_status":value.world.mechanical_interval_status()})
			break
		completed += 1
	var settled: Dictionary = owner.material_snapshot()
	if completed == 180:
		var shard: Dictionary = settled.shards[0]
		check(float(shard.position_y) > 190.0 and float(shard.position_y) < 200.0,
			"contact:body rests on native-authoritative terrain")
		check(absf(float(shard.vy)) < 1.0,"contact:terrain reaction removes downward velocity")
		check(wood_census(settled) == 27,"contact:terrain collision preserves exact material")
		var original_rid: int = owner._material_bodies[id].node.get_rid().get_id()
		var erased: int = 0
		for local_y: int in range(int(shard.height)):
			var cell: int = local_y * int(shard.width) + 5
			var fresh: Dictionary = owner.material_snapshot().shards[0]
			if cell < fresh.roles.size() and fresh.roles[cell] == 1:
				var request: Dictionary = owner.request_material_action(id,cell,"erase")
				check(request.get("ok",false),"mutation:exact native cell witness erased")
				if not request.get("ok",false):
					records.append({"case":"mutation_refusal","cell":cell,"receipt":request})
				erased += 1 if request.get("ok",false) else 0
				if request.get("ok",false):
					check(owner.synchronize_population(false).get("accepted",false),
						"mutation:geometry receipt precedes subsequent exact cell edit")
		var rebuilt: Dictionary = owner.synchronize_population()
		check(rebuilt.get("accepted",false),"mutation:changed geometry and structural child synchronized")
		var split: Dictionary = owner.material_snapshot()
		check(wood_census(split) == 27 - erased,"mutation:physical separation preserves remaining material")
		check(owner.roster_status().body_ids.size() == 2,"mutation:separated component joins active roster")
		check(owner._material_bodies[id].node.get_rid().get_id() == original_rid,
			"mutation:parent collider replacement preserves body identity")
		for interval: int in range(12):
			var result: Dictionary = owner.run_material_interval(4)
			if not check(result.get("accepted",false),"mutation:both fragments continue after separation"):
				records.append({"case":"fragment_continuation","failure":result,
					"native_status":value.world.mechanical_interval_status()})
				break
		records.append({"case":"geometry_after_contact","erased_cells":erased,
			"wood_cells":wood_census(owner.material_snapshot()),"roster":owner.roster_status(),
			"diagnostics":owner.material_diagnostics()})
	records.append({"case":"contact_sequence","completed_intervals":completed,
		"wood_cells":wood_census(settled),"diagnostics":owner.material_diagnostics()})
	close(value)


func run() -> void:
	for count: int in [0,1,2,4,6,8,12]:
		population(count,1)
	population(4,4)
	contact_and_geometry()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all native/material mechanical leases retired")
	print("OBJECT_SHARD_OWNED_SESSION ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual selected solver and same native World"}))
	quit(0 if failures.is_empty() else 1)
