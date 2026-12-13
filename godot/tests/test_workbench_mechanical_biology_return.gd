extends "res://tests/test_workbench_mechanical_biology_capacity.gd"

# Optional continuation of the strict mature-tree fixture. Its retained crown
# failure remains a failure. This additional case follows naturally retired
# biological Wood through a capacity release, coherent admission, physical
# movement, another structural cut and actual owned combustion.
func run_continuation(component: RefCounted, world: Object, census: Dictionary) -> void:
	await super.run_continuation(component,world,census)
	if not component._boundary(): return
	await native_wood_reentry(component,world)


func native_wood_reentry(component: RefCounted, world: Object) -> void:
	var initial: Dictionary = component.frame()
	var tick_before: int = world.get_tick_index()
	var wood_before: int = material_count(initial,7)
	var steel_before: int = material_count(initial,STEEL)
	var ids: Array[int] = []
	if not component.body_summary(17).is_empty(): ids.append(17)
	for shard: Dictionary in initial.shards:
		if shard.has_body and int(shard.id) != 17: ids.append(int(shard.id))
	var returns: Array[Dictionary] = []
	var returned: bool = false
	var returned_cells: int = 0
	for id: int in ids:
		var source: Dictionary = component._shard(id)
		if source.is_empty(): continue
		var payload: String = str(source.payload_digest)
		var receipt: Dictionary = component.action("return",id)
		returns.append({"id":id,"receipt":receipt,"source":{
			"structural":source.structural,"rotation":source.rotation,"vx":source.vx,"vy":source.vy,
			"position_x":source.position_x,"position_y":source.position_y}})
		check(int(world.get_tick_index()) == tick_before,"bounded native return never advances hidden native time")
		check(material_count(component.frame(),STEEL) == steel_before,"accepted or refused return preserves all Steel carriers")
		if receipt.get("accepted",false):
			returned = true
			returned_cells = int(source.structural)
			check(component.body_summary(id).is_empty(),"supported native return retires the original physical identity")
			break
		if receipt.get("requires_world_replacement",false): return
		check(str(component._shard(id).get("payload_digest","")) == payload,
			"unsupported return preserves its exact coherent payload")
	if not check(returned,"at least one actual settled body satisfies the existing native-return contract"):
		observations.append({"case":"natural_wood_reentry_refused","returns":returns})
		return
	var after_return: Dictionary = component.frame()
	check(component.status().body_count == 15,"successful return frees one native and mechanical slot")
	check(int(after_return.world_material_counts[STEEL]) == int(initial.world_material_counts[STEEL])+returned_cells,
		"returned Steel is credited once in the same native World")
	check(component.synchronize(true).get("accepted",false),"released slot services the native dead-Wood discovery queue")
	var admitted: Dictionary = component.frame()
	var wood: Dictionary = {}
	for shard: Dictionary in admitted.shards:
		if not shard.has_body: continue
		var wood_cells: int = 0
		for index: int in range(shard.materials.size()):
			if int(shard.roles[index]) == 1 and int(shard.materials[index]) == 7: wood_cells += 1
		if wood_cells > 0:
			wood = shard
			break
	if not check(not wood.is_empty(),"actual native biological retirement product becomes a coherent body only after a free slot exists"): return
	var id: int = int(wood.id)
	var admitted_count: int = int(wood.structural)
	check(component.status().body_count == 16,"dead-Wood admission restores the existing capacity without raising its ceiling")
	check(int(admitted.accounting.promoted[OAK]) == 0,"naturally grown living tissue never transfers directly")
	check(int(admitted.accounting.promoted[7]) == admitted_count,"only witnessed already-native Wood debits into the new owner")
	check(material_count(admitted,7) == wood_before,"natural Wood admission preserves the complete native/coherent quantity")
	check(is_equal_approx(float(wood.mass),float(admitted_count)),"naturally generated Wood retains the established unit-carrier mass law")
	for index: int in range(wood.materials.size()):
		if int(wood.roles[index]) != 1: continue
		check(int(wood.materials[index]) == 7 and int(wood.states_a[index]) == 255 and int(wood.states_b[index]) == 0,
			"native depleted biological Wood payload survives actual coherent promotion")
	population_balance(admitted)
	var admitted_properties: Dictionary = physical_properties(component,id)
	observations.append({"case":"natural_dead_wood_reentry","returns":returns,"returned_steel":returned_cells,
		"native_tick":world.get_tick_index(),"body":component.body_summary(id),"wood_carriers":admitted_count,
		"physical_properties":admitted_properties,
		"all_wood":wood_before,"native_wood":admitted.world_material_counts[7],"native_living":admitted.world_material_counts[OAK]})
	var initial_position := Vector2(float(wood.position_x),float(wood.position_y))
	var motion: float = 0.0
	for interval: int in range(64):
		if not check(component.advance(4).get("accepted",false),"naturally retired Wood continues actual physical and native steps"): return
		population_balance(component.frame())
		var current: Dictionary = component.body_summary(id)
		if not current.is_empty():
			motion = maxf(motion,Vector2(float(current.position_x),float(current.position_y)).distance_to(initial_position))
		if interval%32==31: await process_frame
	observations.append({"case":"natural_wood_initial_contact_rest","maximum_motion":motion,
		"intervals":64,"body":component.body_summary(id),
		"scope":"Native dead Wood can be interlocked with surrounding native terrain; free fall is not presumed."})
	var clearance: Dictionary = clear_native_wood(component,world,id)
	observations.append({"case":"native_wood_clearance_receipt","receipt":clearance})
	if not check(clearance.get("accepted",false),"ordinary authoring releases surrounding native dead Wood without changing coherent inventory"): return
	var release_position: Dictionary = component.body_summary(id)
	var release_origin := Vector2(float(release_position.position_x),float(release_position.position_y))
	var pulse: Dictionary = component.action("pulse",id,-1,4)
	if not check(pulse.get("accepted",false),"ordinary finite impulse wakes the released naturally generated Wood body"): return
	var released_motion: float = 0.0
	for interval: int in range(64):
		if not check(component.advance(4).get("accepted",false),"released naturally generated Wood completes native and physical steps"): return
		population_balance(component.frame())
		var current: Dictionary = component.body_summary(id)
		if not current.is_empty():
			released_motion = maxf(released_motion,Vector2(float(current.position_x),float(current.position_y)).distance_to(release_origin))
		if interval%32==31: await process_frame
	check(released_motion > 0.1,"ordinary surrounding edits and finite impulse produce actual native dead-Wood body movement")
	var before_cut: Dictionary = component.frame()
	var cut: Dictionary = component.action("split",id)
	if not check(cut.get("accepted",false) and int(cut.get("committed_cells",0)) > 0,
		"continuing natural Wood admits an exact further structural cut"): return
	var cut_cells: int = int(cut.committed_cells)
	check(material_count(component.frame(),7) == material_count(before_cut,7)-cut_cells,
		"further cut debits exactly its acknowledged naturally generated Wood cells")
	check(int(component.frame().accounting.authored_destroyed[7]) == int(before_cut.accounting.authored_destroyed[7])+cut_cells,
		"further structural authoring is distinct from native biological and chemical transitions")
	var cut_properties: Dictionary = physical_properties(component,id)
	var before_burn: Dictionary = component.frame()
	var ignition: Dictionary = component.action("ignite",id)
	if not check(ignition.get("accepted",false),"native depleted Wood admits the established continuing ignition contract"): return
	var chemically_destroyed: int = 0
	var owned_fire: int = 0
	var burn_intervals: int = 0
	var burn_samples: Array[Dictionary] = []
	for interval: int in range(2048):
		if not check(component.advance(4).get("accepted",false),"naturally generated coherent Wood completes continued chemistry and mechanics"): return
		var frame: Dictionary = component.frame()
		population_balance(frame)
		chemically_destroyed = int(frame.accounting.destroyed[7])-int(before_burn.accounting.destroyed[7])
		owned_fire = int(frame.accounting.created[6])-int(before_burn.accounting.created[6])
		burn_intervals += 1
		if interval%64==63:
			burn_samples.append(burn_observation(frame,id,burn_intervals))
			await process_frame
		# The shared two-tick combustion lane can be renewed by actual Fire
		# opportunities. Retain the original 512-interval observation, then
		# continue separately rather than declaring that short horizon complete.
		if burn_intervals >= 512 and chemically_destroyed > 0 and owned_fire > 0: break
	check(chemically_destroyed > 0 and owned_fire > 0,"continued natural Wood combusts into actual accounted owned Fire products")
	var burned_properties: Dictionary = physical_properties(component,id)
	observations.append({"case":"natural_dead_wood_continuation","id":id,"motion_distance":motion,
		"clearance":clearance,"pulse":pulse,"released_motion":released_motion,
		"cut_cells":cut_cells,"ignition":ignition,"coherent_wood_destroyed":chemically_destroyed,
		"owned_fire_created":owned_fire,"native_tick":world.get_tick_index(),
		"burn_intervals":burn_intervals,"burn_samples":burn_samples,
		"after_cut_properties":cut_properties,"after_burn_properties":burned_properties,
		"body_count":component.status().body_count,"admission":component.frame().admission,
		"scope":"same naturally grown World, existing supported native transition before coherent admission; original masked-crown failure retained"})


func clear_native_wood(component: RefCounted, world: Object, id: int) -> Dictionary:
	var shard: Dictionary = component._shard(id)
	var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
	var low := Vector2(INF,INF)
	var high := Vector2(-INF,-INF)
	for corner: Vector2 in [Vector2.ZERO,Vector2(float(shard.width),0),
			Vector2(0,float(shard.height)),Vector2(float(shard.width),float(shard.height))]:
		var point: Vector2 = pose*corner
		low = low.min(point)
		high = high.max(point)
	var bounds := Rect2i(Vector2i(low.floor())-Vector2i(8,8),Vector2i((high-low).ceil())+Vector2i(17,17))
	bounds = bounds.intersection(Rect2i(Vector2i.ZERO,EXTENT))
	var before: Dictionary = component.frame()
	var payload: String = str(shard.payload_digest)
	var tick: int = int(world.get_tick_index())
	var erased: int = 0
	var protected_cells: Array[Dictionary] = []
	for y: int in range(bounds.position.y,bounds.end.y):
		for x: int in range(bounds.position.x,bounds.end.x):
			if int(world.stored_material_at(x,y)) != 7: continue
			var target: Dictionary = component.inspect(Vector2i(x,y))
			if target.get("domain","") != "native": continue
			var admitted: Dictionary = component.brush_admission(Vector2i(x,y),0)
			if not admitted.get("accepted",false):
				protected_cells.append({"position":Vector2i(x,y),"receipt":admitted})
				continue
			var edit: Dictionary = component.edit_cell(Vector2i(x,y),0)
			if not edit.get("accepted",false):
				# Current native edit protection includes the accepted physical
				# projection, beyond the UI's rigid-ID brush preflight. Retain
				# that protective refusal without pretending the cell was erased.
				if edit.get("outcome","")=="DestinationUnavailable":
					check(int(world.stored_material_at(x,y))==7 and str(component._shard(id).payload_digest)==payload,
						"protected physical projection refuses native Wood edit without changing either inventory")
					protected_cells.append({"position":Vector2i(x,y),"receipt":edit})
					continue
				return {"accepted":false,"erased":erased,"receipt":edit,"protected_cells":protected_cells}
			erased += 1
	check(str(component._shard(id).payload_digest) == payload,"surrounding native authoring preserves exact owned payload")
	check(material_count(component.frame(),7) == material_count(before,7)-erased,"ordinary surrounding authoring debits exactly the erased native Wood")
	check(int(world.get_tick_index()) == tick,"surrounding native authoring has no hidden native tick")
	check(erased > 0,"native dead-Wood clearance is a real ordinary authoring operation")
	var installed: Dictionary = component.synchronize(false)
	return {"accepted":installed.get("accepted",false),"bounds":bounds,"erased":erased,
		"protected_cells":protected_cells,"installation":installed}


func burn_observation(frame: Dictionary, id: int, intervals: int) -> Dictionary:
	var minimum: int = 255
	var maximum: int = 0
	var burning: int = 0
	var wood: int = 0
	for shard: Dictionary in frame.shards:
		if int(shard.id) != id or not shard.owns_inventory: continue
		for index: int in range(shard.materials.size()):
			if int(shard.materials[index]) != 7 or int(shard.roles[index]) == 0: continue
			wood += 1
			var countdown: int = int(shard.states_b[index])
			if countdown == 0: continue
			burning += 1
			minimum = mini(minimum,countdown)
			maximum = maxi(maximum,countdown)
	return {"intervals":intervals,"tick":frame.tick,"wood":wood,"burning":burning,
		"minimum_countdown":minimum if burning > 0 else 0,"maximum_countdown":maximum,
		"accounting":frame.accounting}


func physical_properties(component: RefCounted, id: int) -> Dictionary:
	var shard: Dictionary = component._shard(id)
	if not check(not shard.is_empty(),"continued native Wood retains an observed physical identity"): return {}
	var carriers: Array[Vector2] = []
	var center := Vector2.ZERO
	for index: int in range(shard.roles.size()):
		if int(shard.roles[index]) not in [1,3]: continue
		var point := Vector2(index%int(shard.width),index/int(shard.width))+Vector2(0.5,0.5)
		carriers.append(point)
		center += point
	center /= float(carriers.size())
	var moment: float = 0.0
	for point: Vector2 in carriers: moment += point.distance_squared_to(center)+1.0/6.0
	var body: RigidBody2D = component._owner._material_bodies[id].node
	var rid: RID = body.get_rid()
	var installed_mass: float = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)
	var installed_inertia: float = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)
	var installed_center: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	check(float(shard.mass) == float(carriers.size()) and installed_mass == float(carriers.size()),
		"actual native and mechanical mass track continuing structural carriers; Fire products have zero rigid mass")
	check(Vector2(float(shard.com_x),float(shard.com_y)).distance_to(center) < 0.00001,
		"continuing native Wood center follows the surviving carrier moments")
	check(absf(float(shard.inertia)-moment) <= maxf(1.0,moment)*0.000001,
		"continuing native Wood inertia follows surviving square-cell moments")
	check(installed_center.distance_to(Vector2(float(shard.com_x),float(shard.com_y))) < 0.00001,
		"selected physical backend uses the changed native center")
	check(absf(installed_inertia-float(shard.inertia)) <= maxf(1.0,float(shard.inertia))*0.000001,
		"selected physical backend uses changed native inertia within its float precision")
	check(int(shard.geometry_revision) == int(shard.applied_physics_revision),
		"continuing material loss is represented by acknowledged current geometry")
	return {"body":component.body_summary(id),"carriers":carriers.size(),"computed_center":center,
		"computed_inertia":moment,"physical_mass":installed_mass,"physical_center":installed_center,
		"physical_inertia":installed_inertia,"products":int(shard.products),"cargo":int(shard.cargo)}
