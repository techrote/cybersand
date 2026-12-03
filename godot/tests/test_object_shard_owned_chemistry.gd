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


func fixture(gravity: float = 0.0, origin: Vector2i = Vector2i(60,31), width: int = 3) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,"workers":1}),"chemistry:actual World")
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,100),Vector2i(128,4),1),"chemistry:native floor")
	check(world.simulation_tick(),"chemistry:native initial completed boundary")
	var owner: RefCounted = MaterialOwner.new()
	var admitted: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,128,128),gravity)
	check(admitted.get("accepted",false),"chemistry:actual leased mechanical owner")
	var value: Dictionary = {"view":view,"world":world,"owner":owner,"admission":admitted}
	if not admitted.get("accepted",false):
		return value
	for x: int in range(width):
		check(world.object_shard_edit_cell(origin + Vector2i(x,0),7,71,0,900).get("ok",false),
			"chemistry:actual native Wood construction")
	check(owner.synchronize_population().get("accepted",false),"chemistry:actual material debit and body admission")
	return value


func close(value: Dictionary) -> void:
	value.owner.shutdown()
	check(not value.world.simulation_tick(),"chemistry:retirement fences native continuation")
	value.view.free()


func count_material(snapshot: Dictionary, material: int) -> int:
	var result: int = snapshot.world_material_counts[material]
	for shard: Dictionary in snapshot.shards:
		if shard.owns_inventory:
			for cell: int in shard.materials:
				if cell == material:
					result += 1
	return result


func wall(value: Dictionary, point: Vector2i) -> void:
	check(value.world.object_shard_edit_cell(point,1,0,0,200).get("ok",false),
		"chemistry:real native wall contains reagent transport")


func pocket(value: Dictionary, point: Vector2i, target_above: bool) -> void:
	wall(value,point + Vector2i(-1,0))
	wall(value,point + Vector2i(1,0))
	for x: int in range(-1,2):
		wall(value,point + Vector2i(x,1 if target_above else -1))
	# M4 correctly admits free Wall pockets as coherent material too. Keep
	# this reagent holder connected to the native boundary so the control
	# measures external native chemistry rather than another moving cup.
	for x: int in range(point.x + 2):
		wall(value,Vector2i(x,point.y + (1 if target_above else -1)))
	# An eroded neighbour opens a legitimate diagonal escape. Close only
	# currently empty native diagonals; never overwrite another owned cell.
	for dx: int in [-1,1]:
		var diagonal: Vector2i = point + Vector2i(dx,-1 if target_above else 1)
		if value.world.rigid_body_id_at(diagonal.x,diagonal.y) == 0:
			wall(value,diagonal)
	check(value.owner.synchronize_population(false).get("accepted",false),
		"chemistry:actual terrain representation updated before reagent")


func until_wood_count(value: Dictionary, expected: int, maximum: int = 512) -> bool:
	for interval: int in range(maximum):
		var result: Dictionary = value.owner.run_material_interval(4)
		if not check(result.get("accepted",false),"chemistry:real mechanical/native continuation"):
			records.append({"case":"chemistry_continuation_refusal","receipt":result,
				"native_status":value.world.mechanical_interval_status()})
			return false
		var frame: Dictionary = value.owner.material_snapshot()
		if count_material(frame,7) == expected:
			return true
	return false


func repeated_acid() -> void:
	# Zero gravity isolates chemistry and precise contact geometry. Every step
	# still runs the selected solver; ordinary-gravity contact is qualified by
	# the population/contact campaign and the return sequence below.
	var value: Dictionary = fixture(0.0,Vector2i(59,31),5)
	if not value.admission.get("accepted",false):
		close(value)
		return
	pocket(value,Vector2i(61,32),true)
	check(value.world.object_shard_edit_cell(Vector2i(61,32),12,24,0,200).get("ok",false),
		"Acid:actual native reagent below structural neck")
	if not check(until_wood_count(value,4),"Acid:real native kernel severs substantial component"):
		records.append({"case":"acid_no_cut","snapshot":value.owner.material_snapshot()})
		close(value)
		return
	var split: Dictionary = value.owner.material_snapshot()
	check(value.owner.roster_status().body_ids.size() == 2,"Acid:native structural separation creates real second body")
	check(split.accounting.destroyed[7] == 1 and split.accounting.authored_destroyed[7] == 0,
		"Acid:chemical destruction is distinguished from authored erasure")
	check(count_material(split,12) == 0,"Acid:exact reagent strength consumed once")
	for expected: int in [3,2,1,0]:
		var current: Dictionary = value.owner.material_snapshot()
		var target := Vector2i(-1,-1)
		for shard: Dictionary in current.shards:
			if not shard.owns_inventory:
				continue
			var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
			for cell: int in range(shard.roles.size()):
				if shard.roles[cell] == 1 and shard.materials[cell] == 7:
					var local := Vector2(cell % int(shard.width),cell / int(shard.width)) + Vector2(0.5,0.5)
					target = Vector2i((pose * local).floor())
					break
			if target.x >= 0:
				break
		check(target.x >= 0,"Acid:next source uses actual continuing fragment pose")
		var source: Vector2i = target + Vector2i(0,-1)
		pocket(value,source,false)
		check(value.world.object_shard_edit_cell(source,12,24,0,200).get("ok",false),
			"Acid:reagent delivered to separated mechanical fragment")
		if not check(until_wood_count(value,expected),"Acid:continuing chemistry consumes separated fragment"):
			var held_frame: Dictionary = value.owner.material_snapshot()
			var states: Array = []
			for held: Dictionary in held_frame.shards:
				states.append({"id":held.id,"x":held.position_x,"y":held.position_y,"rotation":held.rotation,
					"wood":held.structural,"rectangles":held.rectangles,"material_revision":held.material_revision})
			var neighbourhood: Array = []
			for y: int in range(source.y - 3,source.y + 5):
				for x: int in range(source.x - 4,source.x + 5):
					var material: int = value.world.stored_material_at(x,y)
					if material == 12:
						neighbourhood.append(Vector2i(x,y))
			records.append({"case":"acid_continuation_source","source":source,"bodies":states,
				"remaining_acid_positions":neighbourhood,"metrics":held_frame.metrics})
			break
	var final: Dictionary = value.owner.material_snapshot()
	check(count_material(final,7) == 0 and count_material(final,12) == 0,
		"Acid:complete exact material sequence")
	check(value.owner.roster_status().body_ids.is_empty(),"Acid:zero geometry retires actual mechanical roster")
	check(final.accounting.destroyed[7] == 5 and final.accounting.destroyed[12] == 5,
		"Acid:native ledger records five structural cells and five reagents")
	check(value.owner.run_material_interval(4).get("accepted",false),
		"Acid:empty material owner continues actual native time")
	records.append({"case":"repeated_acid_fragment_chain","native_tick":value.world.get_tick_index(),
		"mechanical_steps":value.owner.observe().step,"accounting":final.accounting,
		"metrics":final.metrics,"diagnostics":value.owner.material_diagnostics(),"gravity":0.0})
	close(value)


func lava_ignition() -> void:
	var value: Dictionary = fixture()
	if not value.admission.get("accepted",false):
		close(value)
		return
	pocket(value,Vector2i(61,32),true)
	check(value.world.object_shard_edit_cell(Vector2i(61,32),8,0,0,1200).get("ok",false),
		"Lava:actual native hot reagent")
	var ignited: bool = false
	for interval: int in range(128):
		var result: Dictionary = value.owner.run_material_interval(4)
		if not check(result.get("accepted",false),"Lava:actual selected solver/native continuation"):
			records.append({"case":"lava_refusal","receipt":result,
				"native_status":value.world.mechanical_interval_status()})
			break
		var frame: Dictionary = value.owner.material_snapshot()
		for shard: Dictionary in frame.shards:
			for index: int in range(shard.materials.size()):
				if shard.materials[index] == 7 and shard.states_b[index] > 0:
					ignited = true
		if ignited:
			break
	var final: Dictionary = value.owner.material_snapshot()
	check(ignited,"Lava:real native Lava contact ignites detached Wood")
	check(count_material(final,8) == 1,"Lava:ignition does not invent source consumption")
	check(final.accounting.external_ignitions > 0,"Lava:external native ignition is separately accounted")
	records.append({"case":"lava_detached_ignition","native_tick":value.world.get_tick_index(),
		"ignited":ignited,"accounting":final.accounting,"gravity":0.0})
	close(value)


func sleep_wake_reabsorption() -> void:
	var value: Dictionary = fixture(156.0,Vector2i(60,80))
	if not value.admission.get("accepted",false):
		close(value)
		return
	for interval: int in range(180):
		if not check(value.owner.run_material_interval(4).get("accepted",false),
			"return:actual gravity and contact settling"):
			close(value)
			return
	var settled: Dictionary = value.owner.material_snapshot()
	var shard: Dictionary = settled.shards[0]
	check(shard.sleeping,"return:body actually sleeps after sustained terrain contact")
	var id: int = shard.id
	var commands: Array[Dictionary] = [{"kind":"impulse","body_id":id,
		"impulse":Vector2(0.0,-float(shard.mass) * 10.0),"torque":0.0}]
	check(value.owner.run_material_interval(4,commands).get("accepted",false),
		"return:owner-fenced impulse wakes sleeping coherent material")
	var awakened: Dictionary = value.owner.material_snapshot().shards[0]
	check(not awakened.sleeping and float(awakened.vy) < 0.0,
		"return:completed native readback reports actual wake and motion")
	var first_cell: int = -1
	for index: int in range(awakened.roles.size()):
		if awakened.roles[index] == 1:
			first_cell = index
			break
	var moving: Dictionary = value.owner.request_material_action(id,first_cell,"reabsorb")
	check(not moving.get("ok",false),"return:moving material cannot claim supported settled reabsorption")
	for interval: int in range(120):
		if not check(value.owner.run_material_interval(4).get("accepted",false),
			"return:post-wake gravity and contact continue"):
			close(value)
			return
	var requested: Dictionary = value.owner.request_material_action(id,first_cell,"reabsorb")
	if check(requested.get("ok",false),"return:actual settled native handoff staged"):
		var completed: Dictionary = value.owner.synchronize_population(false)
		check(completed.get("accepted",false),"return:actual frozen body/World credit/terrain receipt complete")
		var returned: Dictionary = value.owner.material_snapshot()
		check(value.owner.roster_status().body_ids.is_empty(),"return:mechanical body retired after native credit")
		check(returned.world_material_counts[7] == 3 and count_material(returned,7) == 3,
			"return:exact moving inventory restored to native terrain once")
		check(value.owner.run_material_interval(4).get("accepted",false),
			"return:native continuation after reabsorption")
		records.append({"case":"sleep_wake_reabsorption","receipt":requested,"completed":completed,
			"accounting":returned.accounting,"native_tick":value.world.get_tick_index()})
	else:
		records.append({"case":"reabsorption_refusal","receipt":requested,
			"snapshot":value.owner.material_snapshot()})
	close(value)


func run() -> void:
	repeated_acid()
	lava_ignition()
	sleep_wake_reabsorption()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all chemistry owner leases retired")
	print("OBJECT_SHARD_OWNED_CHEMISTRY ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,
		"scope":"actual selected solver/native chemistry; zero-gravity contact controls plus ordinary-gravity return"}))
	quit(0 if failures.is_empty() else 1)
