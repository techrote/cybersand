extends SceneTree

const Component = preload("res://scripts/workbench_mechanical_material.gd")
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


func fixture(extent: Vector2i = Vector2i(128,128), gravity: float = 0.0) -> Dictionary:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":extent,"workbench":true,"workers":1}),"existing native World creation")
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,extent.y - 20),Vector2i(extent.x,4),1),"authored native floor")
	check(world.simulation_tick(),"native completed boundary before lease")
	var host := Node.new()
	root.add_child(host)
	var component: RefCounted = Component.new()
	var before: int = world.get_tick_index()
	var admitted: Dictionary = component.initialize(host,world,Rect2i(Vector2i.ZERO,extent),gravity)
	check(admitted.get("accepted",false),"same World component admission")
	check(int(world.get_tick_index()) == before,"admission never advances native time")
	check(component.status().native_instance_id == world.get_instance_id(),"component binds actual existing native identity")
	return {"world":world,"host":host,"component":component,"admitted":admitted}


func close(value: Dictionary) -> void:
	var retired: Dictionary = value.component.stop()
	check(retired.get("accepted",false),"natural component retirement")
	check(retired.get("requires_world_replacement",false),"retired native lease requires explicit session replacement")
	check(not value.world.simulation_tick(),"retirement fences old native World")
	value.host.free()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"retired physical lease released")


func material_count(frame: Dictionary, material: int) -> int:
	var result: int = int(frame.world_material_counts[material])
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			for entry: int in shard.materials:
				if entry == material:
					result += 1
	return result


func author(component: RefCounted, origin: Vector2i, size: Vector2i, material: int = 7) -> void:
	for y: int in range(size.y):
		for x: int in range(size.x):
			check(component.edit_cell(origin + Vector2i(x,y),material,71 if material == 7 else 0,0,200).get("accepted",false),
				"owner-accounted ordinary material edit")


func preflight_refusal() -> void:
	var host := Node.new()
	root.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,"workers":1}),"unstepped native fixture")
	var component: RefCounted = Component.new()
	check(not component.initialize(host,world,Rect2i(0,0,128,128)).get("accepted",false),"uncompleted native frontier refuses")
	check(int(world.get_tick_index()) == 0,"refusal creates no hidden native tick")
	check(not world.object_shard_status().get("attached",false),"refusal creates no material attachment")
	check(not component.initialize(host,world,Rect2i(0,0,2048,128)).get("accepted",false),"oversized region explicitly refuses")
	check(host.get_child_count() == 0,"preflight refusal creates no physical resources")
	host.free()


func physical_authoring() -> void:
	var value: Dictionary = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	var component: RefCounted = value.component
	author(component,Vector2i(59,31),Vector2i(5,1))
	check(component.status().body_count == 0,"brush authoring stays native until discovery boundary")
	check(component.synchronize().get("accepted",false),"ordinary authored timber becomes coherent")
	var initial: Dictionary = component.frame()
	check(component.status().body_count == 1 and material_count(initial,7) == 5,"exact five-cell initial ownership")
	var original_id: int = int(initial.shards[0].id)
	var summary: Dictionary = component.body_summary(original_id)
	check(summary.get("id") == original_id and summary.get("mass") == initial.shards[0].mass,
		"scalar inspector preserves completed material identity and mass")
	check(not summary.has("materials") and not summary.has("rgba") and not summary.has("terrain_chunks"),
		"scalar inspector omits unrelated material arrays")
	summary["mass"] = -1.0
	check(float(component.body_summary(original_id).mass) > 0.0,"scalar inspector values are detached")
	check(component.body_summary(0).is_empty() and component.body_summary(999999).is_empty(),
		"missing inspector selection does not guess a body")
	var brush_hash: String = value.world.get_physical_state_hash()
	check(component.brush_admission(Vector2i(40,31),2).get("accepted",false),"live surrounding native brush remains admitted")
	check(not component.brush_admission(Vector2i(61,31),0).get("accepted",false),"live brush over owned center explicitly refuses")
	check(not component.brush_admission(Vector2i(61,29),2).get("accepted",false),"live brush edge touching coherent occupancy explicitly refuses")
	check(component.brush_admission(Vector2i(57,29),2).get("accepted",false),"circular brush does not refuse untouched diagonal corner")
	check(not component.brush_admission(Vector2i(40,31),25).get("accepted",false),"live brush preflight respects ordinary bounded radius")
	check(brush_hash == value.world.get_physical_state_hash(),"brush admission and refusal are read-only")
	var presentation: Array[Dictionary] = component.presentation_bodies()
	check(presentation.size() == 1,"ordinary overlay receives admitted body")
	if not presentation.is_empty():
		presentation[0].rgba[0] = 0
		check(component.presentation_bodies()[0].rgba[0] != 0,"presentation bytes are detached")
	var target: Dictionary = component.inspect(Vector2i(61,31))
	check(target.get("domain") == "coherent" and target.get("body_id") == original_id,"ordinary cell inspector resolves native owned pose")
	var refused: Dictionary = component.edit_cell(Vector2i(61,31),3,255,0,200)
	check(not refused.get("accepted",false),"paint cannot overwrite coherent inventory")
	check(material_count(component.frame(),7) == 5,"refused paint retains exact Wood")
	var saved_hash: String = value.world.get_physical_state_hash()
	check(not component.capture().get("accepted",false),"native material capture explicitly refuses")
	check(saved_hash == value.world.get_physical_state_hash(),"capture refusal changes no native state")
	for segments: int in [1,2,4,8,16]:
		var stepped: Dictionary = component.advance(segments)
		check(stepped.get("accepted",false),"admitted segmentation continues actual material")
		check(int(stepped.get("native_ticks_advanced",0)) == 1,"each complete interval advances native chemistry once")
		check(int(stepped.get("completed_segments",0)) == segments,"actual mechanical segments complete")
	var before_invalid: int = value.world.get_tick_index()
	check(not component.advance(17).get("accepted",false),"excess segmentation refuses before advancement")
	check(int(value.world.get_tick_index()) == before_invalid,"invalid segmentation retains semantic time")
	var split: Dictionary = component.action("split",original_id)
	check(split.get("accepted",false) and int(split.get("committed_cells",0)) == 1,"ordinary split erases witnessed central cell")
	var after_split: Dictionary = component.frame()
	check(component.status().body_count == 2 and material_count(after_split,7) == 4,"separated material remains in continuing native bodies")
	check(int(after_split.accounting.authored_destroyed[7]) == 1,"explicit cut is not relabelled as chemistry")
	check(component.action("pulse",original_id).get("accepted",false),"ordinary pulse delivered by sole mechanical owner")
	check(component.advance(4).get("accepted",false),"post-separation mechanical/native continuation")
	var after_motion: Dictionary = component.frame()
	var moving: bool = false
	for shard: Dictionary in after_motion.shards:
		if shard.has_body and int(shard.id) == original_id:
			moving = float(shard.vy) < 0.0
	check(moving,"completed native pose records actual upward mechanical motion")
	check(not component.action("return",original_id).get("accepted",false),"moving fragment cannot claim settled native return")
	records.append({"case":"ordinary_material_component","native_tick":value.world.get_tick_index(),
		"body_count":component.status().body_count,"wood":material_count(after_motion,7),
		"authored_destroyed":after_motion.accounting.authored_destroyed[7]})
	close(value)


func capacity_and_native_materials() -> void:
	var value: Dictionary = fixture(Vector2i(256,256))
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	var component: RefCounted = value.component
	for index: int in range(17):
		author(component,Vector2i(20 + (index % 5) * 40,20 + (index / 5) * 40),Vector2i(3,1))
		if index + 1 in [1,4,8,12]:
			check(component.synchronize().get("accepted",false),"registered population admits actual coherent material")
			check(component.status().body_count == index + 1,"registered population is exact")
			check(component.advance(4).get("accepted",false),"registered population continues actual native/mechanical interval")
			check(material_count(component.frame(),7) == (index + 1) * 3,"registered population preserves exact material")
	check(component.synchronize().get("accepted",false),"capacity defers excess native component without deletion")
	var admitted: Dictionary = component.frame()
	check(component.status().body_count == 16,"exact material body capacity preserved")
	check(material_count(admitted,7) == 51,"capacity refusal preserves all authored material")
	check(int(admitted.world_material_counts[7]) == 3,"seventeenth component remains native")
	check(component.advance(4).get("accepted",false),"near-capacity material population continues")
	check(material_count(component.frame(),7) == 51,"near-capacity continuation preserves inventory")
	records.append({"case":"capacity_material_continuity","body_count":component.status().body_count,
		"native_wood":component.frame().world_material_counts[7],"all_wood":material_count(component.frame(),7)})
	close(value)


func terrain_rectangle_capacity() -> void:
	var extent := Vector2i(256,260)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":extent,"workbench":true,"workers":1}),"terrain capacity actual World")
	world.set_simulation_window_enabled(false)
	check(world.simulation_tick(),"terrain capacity completed native boundary")
	var authored: bool = true
	for y: int in range(extent.y):
		for x: int in range(y % 2,extent.x,2):
			authored = world.diagnostic_fill_rect(Vector2i(x,y),Vector2i.ONE,1) and authored
	check(authored,"actual 33280 separated native terrain rectangles")
	var hash_before: String = world.get_physical_state_hash()
	var host := Node.new()
	root.add_child(host)
	var component: RefCounted = Component.new()
	var admitted: Dictionary = component.initialize(host,world,Rect2i(Vector2i.ZERO,extent))
	check(not admitted.get("accepted",false) and admitted.get("reason") == "material_terrain_global_capacity",
		"global 32768 terrain ceiling refuses before partial installation")
	check(world.get_physical_state_hash() == hash_before,"oversized terrain refusal preserves all native material")
	check(host.get_child_count() == 0,"oversized terrain refusal retires physical resources")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"oversized terrain refusal releases exclusive space lease")
	records.append({"case":"terrain_capacity","rectangles":33280,"capacity":32768,
		"reason":admitted.get("reason"),"preserved_hash":world.get_physical_state_hash() == hash_before})
	host.free()


func reagent_pocket(component: RefCounted, source: Vector2i, target_above: bool) -> void:
	for dx: int in [-1,1]:
		check(component.edit_cell(source + Vector2i(dx,0),1).get("accepted",false),"native reagent side wall")
	var closed_y: int = source.y + (1 if target_above else -1)
	for x: int in range(source.x + 2):
		check(component.edit_cell(Vector2i(x,closed_y),1).get("accepted",false),"reagent pocket stays rooted native terrain")
	for dx: int in [-1,1]:
		var diagonal: Vector2i = source + Vector2i(dx,-1 if target_above else 1)
		if component.inspect(diagonal).get("domain") == "native":
			check(component.edit_cell(diagonal,1).get("accepted",false),"empty native reagent diagonal contained")
	check(component.synchronize(false).get("accepted",false),"reagent terrain installed before chemistry")


func until_material(component: RefCounted, material: int, expected: int, maximum: int = 512) -> bool:
	for interval: int in range(maximum):
		var advanced: Dictionary = component.advance(4)
		if not check(advanced.get("accepted",false),"component chemistry continues real native/mechanical interval"):
			records.append({"case":"chemistry_continuation_refused","receipt":advanced})
			return false
		if material_count(component.frame(),material) == expected:
			return true
	return false


func chemistry_and_return() -> void:
	var value: Dictionary = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	var component: RefCounted = value.component
	author(component,Vector2i(59,31),Vector2i(5,1))
	check(component.synchronize().get("accepted",false),"chemistry actual coherent Wood admission")
	reagent_pocket(component,Vector2i(61,32),true)
	check(component.edit_cell(Vector2i(61,32),12,24,0,200).get("accepted",false),"native Acid reaches detached Wood")
	if check(until_material(component,7,4),"actual Acid severs original coherent structure"):
		check(component.status().body_count == 2,"native chemistry creates continuing mechanical fragments")
		var current: Dictionary = component.frame()
		var selected: Dictionary = {}
		for shard: Dictionary in current.shards:
			if shard.has_body:
				selected = shard
				break
		var cell: int = -1
		for index: int in range(selected.get("roles",PackedByteArray()).size()):
			if int(selected.roles[index]) == 1:
				cell = index
				break
		if check(cell >= 0,"continuing fragment supplies actual structural target"):
			var pose := Transform2D(float(selected.rotation),Vector2(float(selected.position_x),float(selected.position_y)))
			var local := Vector2(cell % int(selected.width),cell / int(selected.width)) + Vector2(0.5,0.5)
			var source := Vector2i((pose * local).floor()) + Vector2i(0,-1)
			reagent_pocket(component,source,false)
			check(component.edit_cell(source,12,24,0,200).get("accepted",false),"second Acid delivery uses continuing completed pose")
			if check(until_material(component,7,3),"subsequent Acid corrodes detached fragment"):
				var before_return: Dictionary = component.frame()
				check(int(before_return.accounting.destroyed[7]) == 2
					and int(before_return.accounting.authored_destroyed[7]) == 0,"two chemical Wood losses retain distinct ledger")
				check(material_count(before_return,12) == 0,"two reagent doses consumed exactly")
				var ids: Array[int] = []
				for shard: Dictionary in before_return.shards:
					if shard.has_body:
						ids.append(int(shard.id))
				for id: int in ids:
					check(component.action("return",id).get("accepted",false),"supported still grid-aligned fragment returns through owner")
				var returned: Dictionary = component.frame()
				check(component.status().body_count == 0 and int(returned.world_material_counts[7]) == 3,
					"five Wood equals two chemically destroyed plus three native returned")
				check(material_count(returned,7) + int(returned.accounting.destroyed[7]) == 5,"same-World final quantity identity")
				records.append({"case":"component_acid_return_same_world","native_instance":value.world.get_instance_id(),
					"native_tick":value.world.get_tick_index(),"destroyed_wood":returned.accounting.destroyed[7],
					"world_wood":returned.world_material_counts[7],"body_count":component.status().body_count})
	close(value)
	value = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	component = value.component
	author(component,Vector2i(60,31),Vector2i(3,1))
	check(component.synchronize().get("accepted",false),"Lava actual coherent Wood admission")
	reagent_pocket(component,Vector2i(61,32),true)
	check(component.edit_cell(Vector2i(61,32),8,0,0,1200).get("accepted",false),"native hot Lava reagent")
	var ignited: bool = false
	for interval: int in range(128):
		if not check(component.advance(4).get("accepted",false),"component Lava native/mechanical continuation"):
			break
		for shard: Dictionary in component.frame().shards:
			for index: int in range(shard.materials.size()):
				if int(shard.materials[index]) == 7 and int(shard.states_b[index]) > 0:
					ignited = true
		if ignited:
			break
	check(ignited,"Lava ignites actual continuing detached Wood")
	check(material_count(component.frame(),8) == 1,"ignition retains exact native Lava quantity")
	records.append({"case":"component_lava_ignition","native_tick":value.world.get_tick_index(),
		"ignited":ignited,"lava":material_count(component.frame(),8)})
	close(value)


func botanical_refusal() -> void:
	var value: Dictionary = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	var component: RefCounted = value.component
	# Ordinary Plant is retained on the original runtime. The cumulative mode
	# additionally requires exact append-only Megaflora identities and payloads.
	var materials: Array[int] = [11]
	if OS.get_cmdline_user_args().has("--cumulative-materials"):
		materials.append_array([167,186,197])
	var expected: Array[Dictionary] = []
	for index: int in range(materials.size()):
		var position := Vector2i(30 + index * 12,60)
		var result: Dictionary = component.edit_cell(position,materials[index],77,3,200)
		check(result.get("accepted",false),"expanded botanical state authored only into native World")
		expected.append({"position":position,"material":materials[index],"state_a":77,"state_b":3})
	check(component.synchronize().get("accepted",false),"non-admitted living cells do not create faulty coherent population")
	check(component.status().body_count == 0,"living tissue is never guessed to be coherent Wood")
	for row: Dictionary in expected:
		var inspected: Dictionary = component.inspect(row.position)
		check(inspected.get("domain") == "native" and inspected.get("material") == row.material,
			"unsupported coherent material stays in authoritative native cells")
		var payload: Dictionary = inspected.get("native",{})
		check(payload.get("state_a") == row.state_a and payload.get("state_b") == row.state_b,
			"refused biological promotion preserves native tissue state")
	records.append({"case":"botanical_native_only","materials":materials,"body_count":component.status().body_count})
	close(value)


func lay_witnesses() -> void:
	var value := fixture()
	var component: RefCounted = value.component
	author(component,Vector2i(59,31),Vector2i(5,1))
	check(component.synchronize().accepted,"wood strip admitted")
	var row: Dictionary = component.frame().shards[0]
	var id: int = row.id
	var cell: int = component._first_structural_cell(row)
	# Native has removed the cell, but the workbench still displays the previous pose.
	check(component._owner.request_material_action(id,cell,"erase").ok,"erase original target before refresh")
	for operation: String in ["lay","crumble"]:
		var stale: Dictionary = component._owner.request_material_action(id,cell,operation)
		check(stale.get("reason","") == "structural_cell_required","reject stale " + operation + " target")
	check(component.synchronize().accepted,"install changed strip")
	row.roles.fill(0)
	row.materials.fill(0)
	var lay: Dictionary = component.lay(id)
	check(not lay.accepted and lay.reason == "DestinationUnavailable","fresh unsupported lay reaches native refusal")
	check(component.lay(id,true).accepted and component.status().body_count == 0,"fresh crumble retires the strip")
	close(value)


func run() -> void:
	lay_witnesses()
	preflight_refusal()
	physical_authoring()
	capacity_and_native_materials()
	terrain_rectangle_capacity()
	chemistry_and_return()
	botanical_refusal()
	print("WORKBENCH_MECHANICAL_MATERIAL ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"cumulative_materials":OS.get_cmdline_user_args().has("--cumulative-materials")}))
	quit(0 if failures.is_empty() else 1)
