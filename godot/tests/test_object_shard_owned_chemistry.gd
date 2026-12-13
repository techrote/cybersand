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


func chain_bodies(value: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for shard: Dictionary in value.owner.material_snapshot().shards:
		if shard.has_body and int(shard.structural) > 0:
			result.append(shard)
	return result


func chain_cells(shard: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
	for cell: int in range(shard.roles.size()):
		if int(shard.roles[cell]) == 1 and int(shard.materials[cell]) == 7:
			var local := Vector2(cell % int(shard.width),cell / int(shard.width)) + Vector2(0.5,0.5)
			result.append({"cell":cell,"point":Vector2i((pose * local).floor())})
	return result


func chain_advance(value: Dictionary, intervals: int, label: String) -> bool:
	for interval: int in range(intervals):
		var receipt: Dictionary = value.owner.run_material_interval(4)
		if not check(receipt.get("accepted",false),"physical_chain:" + label + ":completed actual interval"):
			records.append({"case":"physical_chain_refusal","stage":label,"interval":interval,
				"receipt":receipt,"snapshot":value.owner.material_snapshot()})
			return false
	return true


func chain_checkpoint(value: Dictionary, label: String, wood: int, destroyed: int) -> Dictionary:
	var frame: Dictionary = value.owner.material_snapshot()
	check(value.world.get_instance_id() == value.chain_world and value.owner.generation() == value.chain_generation,
		"physical_chain:" + label + ":same native World and mechanical generation")
	check(count_material(frame,7) == wood and int(frame.accounting.destroyed[7]) == destroyed
		and int(frame.accounting.authored_destroyed[7]) == 0,"physical_chain:" + label + ":exact chemical Wood ledger")
	var observed: Dictionary = value.owner.observe()
	check(observed.step == (value.world.get_tick_index() - value.chain_native_start) * 4,
		"physical_chain:" + label + ":native and mechanical elapsed-time accounting remain distinct and exact")
	var properties: Array[Dictionary] = []
	for shard: Dictionary in chain_bodies(value):
		var slot: int = observed.body_ids.find(int(shard.id))
		check(slot >= 0 and is_equal_approx(float(shard.mass),float(shard.structural))
			and int(shard.geometry_revision) == int(shard.applied_physics_revision),
			"physical_chain:" + label + ":native geometry acknowledgement and structural mass")
		if slot >= 0:
			check(absf(float(observed.states[slot * 10 + 6]) - float(shard.mass)) < 0.00001,
				"physical_chain:" + label + ":completed selected-backend mass agrees")
		var centers: Array[Vector2] = []
		var center := Vector2.ZERO
		for cell: Dictionary in chain_cells(shard):
			var local := Vector2(int(cell.cell) % int(shard.width),int(cell.cell) / int(shard.width)) + Vector2(0.5,0.5)
			centers.append(local)
			center += local
		center /= float(centers.size())
		var inertia: float = 0.0
		for local: Vector2 in centers:
			inertia += local.distance_squared_to(center) + 1.0 / 6.0
		check(center.distance_to(Vector2(float(shard.com_x),float(shard.com_y))) < 0.000001
			and absf(inertia - float(shard.inertia)) < 0.000001,
			"physical_chain:" + label + ":COM and inertia equal current surviving unit-cell geometry")
		properties.append({"id":shard.id,"mass":shard.mass,"structural":shard.structural,
			"geometry_revision":shard.geometry_revision,"applied_physics_revision":shard.applied_physics_revision,
			"x":shard.position_x,"y":shard.position_y,"vx":shard.vx,"vy":shard.vy,
			"rotation":shard.rotation,"sleeping":shard.sleeping,"inertia":shard.inertia,
			"com_x":shard.com_x,"com_y":shard.com_y})
	var checkpoint: Dictionary = {"stage":label,"native_tick":value.world.get_tick_index(),
		"mechanical_steps":observed.step,"wood":wood,"destroyed":destroyed,"bodies":properties}
	value.chain_rows.append(checkpoint)
	return frame


func chain_pocket(value: Dictionary, source: Vector2i) -> Array[Vector2i]:
	var original: Dictionary = {}
	for y: int in range(100):
		for x: int in range(128):
			if value.world.stored_material_at(x,y) == 1:
				original[Vector2i(x,y)] = true
	pocket(value,source,false)
	var authored: Array[Vector2i] = []
	for y: int in range(100):
		for x: int in range(128):
			var point := Vector2i(x,y)
			if value.world.stored_material_at(x,y) == 1 and not original.has(point):
				authored.append(point)
	check(not authored.is_empty(),"physical_chain:reagent holder is explicit new native Wall material")
	return authored


func chain_clear_pocket(value: Dictionary, authored: Array[Vector2i]) -> void:
	for point: Vector2i in authored:
		if check(point.y < 100 and value.world.stored_material_at(point.x,point.y) == 1,
			"physical_chain:erase only the authored reagent-holder Wall"):
			check(value.world.object_shard_edit_cell(point,0,0,0,200).get("ok",false),
				"physical_chain:actual reagent-holder Wall removal")
	check(value.owner.synchronize_population(false).get("accepted",false),
		"physical_chain:removed holder updates actual terrain representation")
	check(value.owner.material_snapshot().world_material_counts[1] == 512,
		"physical_chain:original 128 by 4 native floor remains exact")


func same_world_physical_chain() -> void:
	var value: Dictionary = fixture(156.0,Vector2i(59,80),5)
	if not value.admission.get("accepted",false):
		close(value)
		return
	value.chain_world = value.world.get_instance_id()
	value.chain_generation = value.owner.generation()
	value.chain_native_start = value.world.get_tick_index()
	value.chain_rows = []
	value.chain_moving_refusals = []
	chain_checkpoint(value,"constructed",5,0)
	if not chain_advance(value,180,"initial gravity and floor contact"):
		close(value)
		return
	var settled: Dictionary = chain_checkpoint(value,"first sleep",5,0)
	var bodies: Array[Dictionary] = chain_bodies(value)
	if not check(bodies.size() == 1 and bodies[0].sleeping and float(bodies[0].position_y) > 90.0,
		"physical_chain:original five Wood actually fall, contact native floor and sleep"):
		records.append({"case":"physical_chain_initial_sleep_failure","snapshot":settled})
		close(value)
		return
	var parent_id: int = bodies[0].id
	var original_revision: int = bodies[0].geometry_revision
	var source: Vector2i = chain_cells(bodies[0])[2].point + Vector2i(0,-1)
	var holder: Array[Vector2i] = chain_pocket(value,source)
	check(value.world.object_shard_edit_cell(source,12,24,0,200).get("ok",false),
		"physical_chain:first actual Acid dose at freshly observed neck")
	if not check(until_wood_count(value,4),"physical_chain:first actual corrosion consumes exactly one Wood"):
		records.append({"case":"physical_chain_first_acid_failure","source":source,"snapshot":value.owner.material_snapshot()})
		close(value)
		return
	var split: Dictionary = chain_checkpoint(value,"first Acid separation",4,1)
	bodies = chain_bodies(value)
	check(bodies.size() == 2 and bodies[0].structural == 2 and bodies[1].structural == 2,
		"physical_chain:actual chemistry separates two substantial two-cell bodies")
	check(count_material(split,12) == 0,"physical_chain:first reagent is consumed exactly once")
	for shard: Dictionary in bodies:
		if int(shard.id) == parent_id:
			check(int(shard.geometry_revision) > original_revision,"physical_chain:parent geometry revision changes after real corrosion")
	chain_clear_pocket(value,holder)
	if not chain_advance(value,180,"fragment contact and sleep"):
		close(value)
		return
	chain_checkpoint(value,"fragment sleep",4,1)
	bodies = chain_bodies(value)
	var commands: Array[Dictionary] = []
	var old_positions: Dictionary = {}
	for shard: Dictionary in bodies:
		check(shard.sleeping,"physical_chain:both corroded fragments sleep after holder release")
		old_positions[int(shard.id)] = Vector2(float(shard.position_x),float(shard.position_y))
		commands.append({"kind":"impulse","body_id":int(shard.id),
			"impulse":Vector2(0.0,-float(shard.mass) * 10.0),"torque":0.0})
	check(value.owner.run_material_interval(4,commands).get("accepted",false),
		"physical_chain:finite central impulses wake both actual fragments")
	for shard: Dictionary in chain_bodies(value):
		check(not shard.sleeping and float(shard.vy) < 0.0
			and Vector2(float(shard.position_x),float(shard.position_y)).distance_to(old_positions[int(shard.id)]) > 0.01,
			"physical_chain:completed fragment pose proves actual wake and motion")
		var refused: Dictionary = value.owner.request_material_action(int(shard.id),int(chain_cells(shard)[0].cell),"reabsorb")
		check(not refused.get("ok",false),"physical_chain:moving fragment reabsorption refuses")
		value.chain_moving_refusals.append(refused)
	chain_checkpoint(value,"awakened moving fragments",4,1)
	if not chain_advance(value,180,"post-wake gravity and floor contact"):
		close(value)
		return
	chain_checkpoint(value,"second settled boundary",4,1)
	bodies = chain_bodies(value)
	for shard: Dictionary in bodies:
		check(shard.sleeping,"physical_chain:fragments settle before second chemical dose")
	source = chain_cells(bodies[0])[0].point + Vector2i(0,-1)
	holder = chain_pocket(value,source)
	check(value.world.object_shard_edit_cell(source,12,24,0,200).get("ok",false),
		"physical_chain:second actual Acid dose uses current fragment pose")
	if not check(until_wood_count(value,3),"physical_chain:continuing post-motion corrosion consumes second Wood"):
		records.append({"case":"physical_chain_second_acid_failure","source":source,"snapshot":value.owner.material_snapshot()})
		close(value)
		return
	var second: Dictionary = chain_checkpoint(value,"second Acid geometry mutation",3,2)
	var surviving_sizes: Array[int] = []
	for shard: Dictionary in chain_bodies(value):
		surviving_sizes.append(int(shard.structural))
	surviving_sizes.sort()
	check(surviving_sizes == [1,2],"physical_chain:second corrosion leaves one-cell and two-cell continuing bodies")
	check(count_material(second,12) == 0 and second.accounting.destroyed[12] == 2,
		"physical_chain:two actual Acid doses each consumed exactly once")
	chain_clear_pocket(value,holder)
	if not chain_advance(value,180,"final fragment contact and sleep"):
		close(value)
		return
	chain_checkpoint(value,"settled survivors",3,2)
	for shard: Dictionary in chain_bodies(value):
		check(shard.sleeping,"physical_chain:each survivor sleeps before supported native return")
		var request: Dictionary = value.owner.request_material_action(int(shard.id),int(chain_cells(shard)[0].cell),"reabsorb")
		if check(request.get("ok",false),"physical_chain:actual settled survivor handoff admitted"):
			check(value.owner.synchronize_population(false).get("accepted",false),
				"physical_chain:freeze, World credit and collider retirement complete")
		else:
			records.append({"case":"physical_chain_return_refusal","receipt":request,"snapshot":value.owner.material_snapshot()})
	var final: Dictionary = chain_checkpoint(value,"all survivors returned",3,2)
	check(value.owner.roster_status().body_ids.is_empty() and final.world_material_counts[7] == 3,
		"physical_chain:exactly three surviving Wood return to native authority with no live body")
	check(final.accounting.destroyed[7] + final.world_material_counts[7] == 5
		and final.accounting.authored_destroyed[7] == 0,"physical_chain:original five equals two chemically destroyed plus three returned")
	check(value.owner.run_material_interval(4).get("accepted",false),"physical_chain:same World continues after complete retirement")
	records.append({"case":"same_world_gravity_acid_fragment_return","gravity":156.0,
		"initial_wood":5,"chemical_wood_destroyed":2,"returned_wood":final.world_material_counts[7],
		"checkpoints":value.chain_rows,"moving_reabsorption_refusals":value.chain_moving_refusals,
		"accounting":final.accounting,
		"native_tick":value.world.get_tick_index(),"mechanical_steps":value.owner.observe().step})
	close(value)


func run() -> void:
	repeated_acid()
	lava_ignition()
	sleep_wake_reabsorption()
	same_world_physical_chain()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all chemistry owner leases retired")
	print("OBJECT_SHARD_OWNED_CHEMISTRY ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,
		"scope":"original three actual native chemistry/return controls plus same-World gravity, Acid separation, wake, continued corrosion and exact native return"}))
	quit(0 if failures.is_empty() else 1)
