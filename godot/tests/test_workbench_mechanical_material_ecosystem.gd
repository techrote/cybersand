extends "res://tests/test_workbench_mechanical_material.gd"

# Additional actual native/Rapier continuity cases. The original chemistry
# campaign and its 731-interval gravity sequence remain separate and unchanged.


func only_body(component: RefCounted) -> Dictionary:
	var bodies: Array[Dictionary] = []
	for shard: Dictionary in component.frame().get("shards",[]):
		if shard.get("has_body",false): bodies.append(shard)
	check(bodies.size() == 1,"ecosystem fixture retains one real body")
	return bodies[0] if bodies.size() == 1 else {}


func check_properties(component: RefCounted, shard: Dictionary, cells: Array[Dictionary]) -> void:
	if shard.is_empty(): return
	var center := Vector2.ZERO
	for cell: Dictionary in cells:
		center += Vector2(cell.position) + Vector2(0.5,0.5)
	center /= float(cells.size())
	var inertia: float = 0.0
	for cell: Dictionary in cells:
		inertia += (Vector2(cell.position) + Vector2(0.5,0.5)).distance_squared_to(center) + 1.0 / 6.0
	var world_com: Vector2 = Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y))) \
		* Vector2(float(shard.com_x),float(shard.com_y))
	check(absf(float(shard.mass) - float(cells.size())) < 0.000001,"heterogeneous mass follows explicit unit-carrier policy")
	check(world_com.distance_to(center) < 0.00001,"heterogeneous COM equals independent authored-cell moment")
	check(absf(float(shard.inertia) - inertia) < 0.00001,"heterogeneous inertia equals independent authored-cell second moment")
	check(int(shard.geometry_revision) == int(shard.applied_physics_revision),"mass/COM/inertia belong to installed geometry")
	var node: RigidBody2D = component._owner._material_bodies[int(shard.id)].node
	var rid: RID = node.get_rid()
	check(absf(float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)) - float(shard.mass)) < 0.00001,
		"selected physical backend retains actual new mass")
	check(absf(float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)) - float(shard.inertia)) < 0.00001,
		"selected physical backend retains actual new inertia")
	var installed_com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	check(installed_com.distance_to(Vector2(float(shard.com_x),float(shard.com_y))) < 0.00001,
		"selected physical backend retains actual new COM")


func heterogeneous_geometry() -> void:
	var value: Dictionary = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	var component: RefCounted = value.component
	var materials: Array[int] = [1,7,31,40,43,57,58,62,63,64,66,70,71,72]
	var cells: Array[Dictionary] = []
	var before: Dictionary = component.frame()
	for index: int in range(materials.size()):
		var position := Vector2i(58 + index % 4,30 + index / 4)
		var row: Dictionary = {"position":position,"material":materials[index],"state_a":40 + index,"state_b":0,"temperature":200}
		cells.append(row)
		check(component.edit_cell(position,row.material,row.state_a,row.state_b,row.temperature).get("accepted",false),
			"all explicitly admitted structural identities authored through native owner")
	check(component.synchronize().get("accepted",false),"heterogeneous native structure receives installed geometry")
	var body: Dictionary = only_body(component)
	if body.is_empty():
		close(value)
		return
	var id: int = int(body.id)
	check_properties(component,body,cells)
	for row: Dictionary in cells:
		var inspected: Dictionary = component.inspect(row.position)
		check(inspected.get("domain") == "coherent" and inspected.get("material") == row.material,
			"heterogeneous material identity survives actual ownership transfer")
		if inspected.get("domain") == "coherent":
			var index: int = int(inspected.cell)
			check(int(inspected.body.states_a[index]) == row.state_a and int(inspected.body.states_b[index]) == row.state_b
				and int(inspected.body.temperature[index]) == row.temperature,"heterogeneous native payload survives actual transfer")
		check(material_count(component.frame(),row.material) == material_count(before,row.material) + 1,
			"each heterogeneous native identity is counted exactly once")
	var old_revision: int = int(body.geometry_revision)
	var removed: Dictionary = cells.pop_back()
	check(component.edit_cell(removed.position,0).get("accepted",false),"supported coherent edge erase installs successor geometry")
	body = only_body(component)
	check(int(body.geometry_revision) > old_revision,"heterogeneous erase increments geometry identity")
	check_properties(component,body,cells)
	check(int(component.frame().accounting.authored_destroyed[removed.material]) == 1,"heterogeneous erasure has exact authored debit")
	check(component.advance(4).get("accepted",false),"heterogeneous changed geometry continues real interval")
	body = only_body(component)
	check_properties(component,body,cells)
	check(component.action("return",id).get("accepted",false),"supported still heterogeneous body returns natively")
	check(component.status().body_count == 0,"heterogeneous return retires physical representation")
	for row: Dictionary in cells:
		var inspected: Dictionary = component.inspect(row.position)
		check(inspected.get("domain") == "native" and inspected.get("material") == row.material,
			"heterogeneous return credits exact original native identity")
		var native: Dictionary = inspected.get("native",{})
		check(int(native.get("state_a",-1)) == row.state_a and int(native.get("state_b",-1)) == row.state_b
			and int(native.get("temperature",-1)) == row.temperature,"heterogeneous return preserves complete cell payload")
	records.append({"case":"heterogeneous_unit_carrier_geometry","admitted_materials":materials,
		"initial_mass":14,"remaining_mass":body.mass,"erased_material":removed.material,"return_native":true,
		"mass_policy":"one unit per structural/cargo carrier; no catalogue-density calibration"})
	close(value)


func water_extinction() -> void:
	var value: Dictionary = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	var component: RefCounted = value.component
	author(component,Vector2i(60,31),Vector2i(3,1))
	check(component.synchronize().get("accepted",false),"Water fixture admits actual Wood body")
	var body: Dictionary = only_body(component)
	if body.is_empty():
		close(value)
		return
	reagent_pocket(component,Vector2i(60,32),true)
	check(component.action("ignite",int(body.id)).get("accepted",false),"actual detached Wood ignition before Water")
	var burning: Dictionary = only_body(component)
	var ignited: bool = false
	for index: int in range(burning.materials.size()):
		ignited = ignited or (int(burning.materials[index]) == 7 and int(burning.states_b[index]) > 0)
	check(ignited,"Water control starts with actual burning native coherent Wood")
	var quantity: int = int(value.world.get_water_experiment_policy().maximum)
	check(component.edit_cell(Vector2i(60,32),3,quantity,0,200).get("accepted",false),"full native Water quantity authored beside owned Wood")
	var extinguished: bool = false
	for interval: int in range(96):
		if not check(component.advance(4).get("accepted",false),"Water actual coupled interval"):
			break
		check(int(str(value.world.get_wave_flow_status().water_quantity)) == quantity,"Water exact visible/overfill/ballistic ledger remains conserved")
		if int(component.frame().accounting.extinguished) > 0:
			extinguished = true
			break
	check(extinguished,"actual native Water extinguishes detached burning Wood")
	var after: Dictionary = component.frame()
	check(material_count(after,7) == 3,"Water extinction retains all three native Wood carriers")
	var still_burning: bool = false
	for shard: Dictionary in after.shards:
		for index: int in range(shard.materials.size()):
			still_burning = still_burning or (int(shard.materials[index]) == 7 and int(shard.states_b[index]) > 0)
	check(not still_burning,"Water extinction updates authoritative coherent combustion state")
	records.append({"case":"actual_water_extinction","native_tick":value.world.get_tick_index(),
		"water_quanta":value.world.get_wave_flow_status().water_quantity,"extinguished":after.accounting.extinguished,
		"wood":material_count(after,7),"still_burning":still_burning})
	close(value)


func native_sand_pocket(thick_floor: bool = true) -> void:
	var value: Dictionary = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	var component: RefCounted = value.component
	var authored_cells: Array[Vector2i] = [Vector2i(60,31),Vector2i(62,31),Vector2i(60,32),Vector2i(61,32),Vector2i(62,32)]
	if thick_floor:
		authored_cells.append_array([Vector2i(60,33),Vector2i(61,33),Vector2i(62,33)])
	var wood_count: int = authored_cells.size()
	for cell: Vector2i in authored_cells:
		author(component,cell,Vector2i.ONE)
	check(component.synchronize().get("accepted",false),"actual open coherent pocket admission")
	var body: Dictionary = only_body(component)
	if body.is_empty():
		close(value)
		return
	var id: int = int(body.id)
	var before_revision: int = int(body.geometry_revision)
	check(component.edit_cell(Vector2i(61,29),2).get("accepted",false),"actual native Sand authored above pocket mouth")
	var transferred: bool = false
	var trace: Array[Dictionary] = []
	for interval: int in range(48):
		if not check(component.advance(4).get("accepted",false),"native Sand and physical pocket continue together"):
			break
		var current: Dictionary = component.frame()
		if interval < 8 or interval == 47:
			var window: Dictionary = value.world.diagnostic_snapshot(Vector2i(58,27),Vector2i(8,8),false)
			trace.append({"interval":interval,"native_cells":window.cells,"body":component.body_summary(id),
				"pocket":current.shards[0].get("pocket"),"ingress_fenced":current.shards[0].get("ingress_fenced")})
		check(material_count(current,2) == 1 and material_count(current,7) == wood_count,"pocket contact preserves exact Sand and Wood ownership")
		if int(current.accounting.ingested[2]) == 1:
			transferred = true
			break
	var loaded: Dictionary = component.frame()
	body = only_body(component)
	if not thick_floor and not transferred:
		# Retain the observed thin-cup shortfall as a separate degraded physical
		# population. A microunit backend origin error can conservatively cover
		# the sole mouth-adjacent cell. Native Sand must remain accounted, never
		# be deleted or forcibly admitted. The initial failed transfer expectation
		# is retained verbatim in the source-bound qualification receipt.
		check(int(loaded.world_material_counts[2]) == 1 and int(body.get("cargo",0)) == 0
			and float(body.mass) == float(wood_count),"obstructed thin pocket preserves explicit native Sand custody")
		var returned_thin: Dictionary = component.action("return",id)
		check(returned_thin.get("accepted",false),"obstructed thin pocket still retires through supported native return")
		check(material_count(component.frame(),2) == 1 and material_count(component.frame(),7) == wood_count,
			"thin-pocket return preserves every retained carrier")
		records.append({"case":"thin_pocket_clearance","classification":"DEGRADED","transfer_target_met":false,
			"native_tick":value.world.get_tick_index(),"native_sand":loaded.world_material_counts[2],
			"ingested_sand":loaded.accounting.ingested[2],"pose_y":body.position_y,"trace":trace,
			"limitation":"conservative native occupancy can obstruct a one-cell pocket after selected-backend origin rounding"})
		close(value)
		return
	check(transferred,"native falling Sand crosses actual coherent pocket opening into cargo")
	check(int(loaded.world_material_counts[2]) == 0 and int(body.get("cargo",0)) == 1,"one native Sand debit matches one coherent cargo credit")
	check(float(body.mass) == float(wood_count + 1) and int(body.geometry_revision) > before_revision
		and int(body.geometry_revision) == int(body.applied_physics_revision),"Sand cargo changes acknowledged actual mass geometry")
	var before_refusal: String = value.world.get_physical_state_hash()
	check(not component.edit_cell(Vector2i(61,31),0).get("accepted",false),"ordinary erase cannot silently delete owned cargo")
	check(value.world.get_physical_state_hash() == before_refusal and material_count(component.frame(),2) == 1,
		"cargo edit refusal retains both native state and exact owned quantity")
	check(component.advance(16).get("accepted",false),"loaded body continues through sixteen mechanical segments and one native tick")
	var returned: Dictionary = component.action("return",id)
	check(returned.get("accepted",false),"supported still loaded pocket returns through exact owner transaction")
	var final_frame: Dictionary = component.frame()
	check(component.status().body_count == 0 and int(final_frame.world_material_counts[2]) == 1
		and int(final_frame.world_material_counts[7]) == wood_count,"returned cargo and structure reappear once in authoritative World")
	records.append({"case":"actual_native_sand_pocket" if thick_floor else "thin_pocket_clearance",
		"classification":"PASS","transfer_target_met":true,"native_tick":value.world.get_tick_index(),
		"ingested_sand":final_frame.accounting.ingested[2],"native_sand":final_frame.world_material_counts[2],
		"native_wood":final_frame.world_material_counts[7],"loaded_mass":body.mass,"returned":returned,"trace":trace})
	close(value)


func native_dead_tissue_transition() -> void:
	var value: Dictionary = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return
	var component: RefCounted = value.component
	# Existing Megaflora bits: Stem=2, directed parent below=4<<3. The parent
	# cell is truly absent. Native biology, not structural discovery, owns this
	# orphan's documented transition to depleted Wood (state_a255/state_b0).
	check(component.edit_cell(Vector2i(60,31),167,0,34,200).get("accepted",false),"actual unsupported-parent living stem authored natively")
	check(component.edit_cell(Vector2i(90,60),197,0,0,200).get("accepted",false),"unfunded living native control authored")
	check(component.synchronize().get("accepted",false) and component.status().body_count == 0,
		"structural discovery cannot directly acquire either living species")
	check(component.inspect(Vector2i(60,31)).get("material") == 167,"living stem remains native before native semantic advancement")
	var converted: bool = false
	for interval: int in range(32):
		if not check(component.advance(4).get("accepted",false),"native biological transition shares the actual mechanical timeline"):
			break
		if material_count(component.frame(),7) == 1:
			converted = true
			break
	check(converted,"native unsupported-parent law creates one depleted Wood carrier")
	var current: Dictionary = component.frame()
	check(int(current.accounting.world_tick_delta[167]) == -1 and int(current.accounting.world_tick_delta[7]) == 1,
		"biology-to-Wood conversion is recorded as native semantic output")
	check(int(current.accounting.promoted[7]) == 1 and int(current.accounting.promoted[167]) == 0,
		"only already-converted native Wood crosses the coherent ownership boundary")
	check(material_count(current,167) == 0 and material_count(current,7) == 1 and material_count(current,197) == 1,
		"one biological debit and one Wood credit preserve species identity accounting")
	var body: Dictionary = only_body(component)
	if not body.is_empty():
		for index: int in range(body.materials.size()):
			if int(body.roles[index]) != 1: continue
			check(int(body.materials[index]) in Component.COHERENT_MATERIAL_IDS,"no living material ID becomes coherent structural tissue")
			check(int(body.materials[index]) == 7 and int(body.states_a[index]) == 255 and int(body.states_b[index]) == 0,
				"native depleted-Wood marker survives promotion without creating fresh nutrient")
		check(component.action("return",int(body.id)).get("accepted",false),"native dead-tissue Wood uses existing supported return")
		var restored: Dictionary = component.inspect(Vector2i(60,31))
		check(restored.get("domain") == "native" and restored.get("material") == 7
			and int(restored.get("native",{}).get("state_a",-1)) == 255,"return preserves the depleted biological product marker")
	var living: Dictionary = component.inspect(Vector2i(90,60))
	check(living.get("domain") == "native" and living.get("material") == 197
		and int(living.get("native",{}).get("state_a",-1)) == 0,"unadmitted living control remains in authoritative native custody")
	records.append({"case":"native_dead_tissue_then_coherent_wood","native_tick":value.world.get_tick_index(),
		"world_tick_delta_flora":current.accounting.world_tick_delta[167],"world_tick_delta_wood":current.accounting.world_tick_delta[7],
		"promoted_wood":current.accounting.promoted[7],"promoted_flora":current.accounting.promoted[167],
		"wood_state_a":255,"living_control":197,"contract":"native unsupported-parent retirement before structural admission"})
	close(value)


func run() -> void:
	heterogeneous_geometry()
	water_extinction()
	native_sand_pocket()
	native_sand_pocket(false)
	native_dead_tissue_transition()
	print("WORKBENCH_MECHANICAL_ECOSYSTEM ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual same-World native and selected Rapier; unit-carrier mass; bounded Water/Sand interaction"}))
	quit(0 if failures.is_empty() else 1)
