extends "res://tests/test_workbench_mechanical_material.gd"

# Additional actual-World/Rapier continuation. The original 8192-tick botanical
# contract is sampled literally and remains separate from the bounded hazard
# preflight used by test_megaflora_woody.cpp. No authored mature silhouette or
# admitted living coherent material substitutes for native seed growth.
const EXTENT := Vector2i(256,768)
const GROWTH_TICKS: int = 8192
const MAX_SETTLING_TICKS: int = 32768
const CONTINUATION_INTERVALS: int = 2048
const OAK: int = 167
const STEEL: int = 62
var interval_samples: Array[float] = []
var observations: Array[Dictionary] = []
var contact_observations: int = 0
var living_contact_observations: int = 0
var first_living_contact: Dictionary = {}
var largest_scanned: int = 0
var completed_segments: int = 0
var sleeping_ids: Dictionary = {}
var woken_ids: Dictionary = {}
var moved_ids: Dictionary = {}
var authored_flora_cuts: int = 0
var mature_checkpoint := PackedByteArray()


func native_stats(world: Object) -> Dictionary:
	return {"tick":int(world.get_tick_index()),"scanned":int(world.get_scanned_last_tick()),
		"jobs":int(world.get_scheduler_jobs_last_tick()),"eligible":int(world.get_eligible_blocks_last_tick()),
		"moves":int(world.get_moves_last_tick())}


func is_rest(world: Object) -> bool:
	return world.get_scanned_last_tick() == 0 and world.get_scheduler_jobs_last_tick() == 0 \
		and world.get_eligible_blocks_last_tick() == 0 and world.get_moves_last_tick() == 0


func population_balance(frame: Dictionary) -> bool:
	var counts: Array = Array(frame.world_material_counts)
	var identities_supported: bool = true
	var geometry_current: bool = true
	for shard: Dictionary in frame.shards:
		if not shard.owns_inventory: continue
		for index: int in range(shard.materials.size()):
			if int(shard.roles[index]) == 0: continue
			var material: int = int(shard.materials[index])
			counts[material] += 1
			if int(shard.roles[index]) == 1:
				identities_supported = identities_supported and material in Component.COHERENT_MATERIAL_IDS
				if material == 7:
					# This recipe authors no Wood. Its only possible source is the
					# native dead-tissue transition and that depleted state survives.
					identities_supported = identities_supported and int(shard.states_a[index]) == 255
		if shard.has_body:
			geometry_current = geometry_current and not shard.geometry_pending \
				and int(shard.geometry_revision) == int(shard.applied_physics_revision)
	var accounting: Dictionary = frame.accounting
	var balanced: bool = true
	for material: int in range(1,counts.size()):
		var expected: int = int(accounting.setup_created[material]) + int(accounting.authored_created[material]) \
			- int(accounting.authored_destroyed[material]) + int(accounting.world_tick_delta[material]) \
			+ int(accounting.created[material]) - int(accounting.destroyed[material]) \
			- int(accounting.expired[material]) - int(accounting.reset_disposed[material])
		if int(counts[material]) != expected:
			balanced = false
			observations.append({"failure":"population_balance","material":material,
				"actual":int(counts[material]),"accounted":expected,"tick":frame.tick})
	check(identities_supported,"every continuing coherent cell has supported identity and native dead-Wood state")
	check(geometry_current,"every continuing body has acknowledged current geometry")
	return check(balanced,"every material balances exact native and coherent custody")


func tissue_census(world: Object) -> Dictionary:
	var cells: PackedByteArray = world.diagnostic_snapshot(Vector2i.ZERO,EXTENT).cells
	var roles: Array[int] = [0,0,0,0,0,0,0,0]
	var first: Dictionary = {}
	var minimum_y: int = EXTENT.y
	for index: int in range(cells.size()):
		if int(cells[index]) != OAK: continue
		var position := Vector2i(index % EXTENT.x,index / EXTENT.x)
		var cell: Dictionary = world.object_shard_inspect_cell(position)
		var role: int = int(cell.state_b) & 7
		roles[role] += 1
		minimum_y = mini(minimum_y,position.y)
		if not first.has(role): first[role] = {"position":position,"payload":cell}
	return {"roles":roles,"first":first,"minimum_y":minimum_y,"total":roles.reduce(func(a: int,b: int) -> int: return a+b,0)}


func record_contacts(component: RefCounted, world: Object) -> void:
	var terrain_rids: Dictionary = {}
	for terrain: Dictionary in component._owner._material_terrain.values():
		if is_instance_valid(terrain.node): terrain_rids[terrain.node.get_rid()] = true
	for body: Dictionary in component._owner._material_bodies.values():
		if not body.active or not is_instance_valid(body.node): continue
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.node.get_rid())
		if state == null: continue
		for contact: int in range(state.get_contact_count()):
			if not terrain_rids.has(state.get_contact_collider(contact)): continue
			contact_observations += 1
			# Terrain nodes retain the identity transform. Their completed
			# collider contact coordinate is therefore a native World position.
			var point: Vector2 = state.get_contact_collider_position(contact)
			var cell := Vector2i(point.floor())
			var living: bool = false
			for dy: int in [-1,0,1]:
				for dx: int in [-1,0,1]:
					living = living or int(world.stored_material_at(cell.x+dx,cell.y+dy)) == OAK
			if living:
				living_contact_observations += 1
				if first_living_contact.is_empty():
					first_living_contact = {"tick":world.get_tick_index(),"point":point,
						"impulse":state.get_contact_impulse(contact),"native_neighbourhood":cell}


func body_cell(shard: Dictionary) -> Vector2i:
	for index: int in range(shard.roles.size()):
		if int(shard.roles[index]) != 1: continue
		var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
		var local := Vector2(index % int(shard.width),index / int(shard.width)) + Vector2(0.5,0.5)
		return Vector2i((pose * local).floor())
	return Vector2i(-1,-1)


func erase_body(component: RefCounted, id: int) -> void:
	var erased: int = 0
	for attempt: int in range(32):
		var shard: Dictionary = component._shard(id)
		if shard.is_empty() or not shard.has_body: break
		var cell: int = -1
		for index: int in range(shard.roles.size()):
			if int(shard.roles[index]) == 1:
				cell = index
				break
		if not check(cell >= 0,"retiring body supplies an exact structural target"): break
		if not check(component.action("erase",id,cell).get("accepted",false),"explicit retirement erases one accounted cell"): break
		erased += 1
	check(erased == 15,"explicit capacity release debits exactly one authored fifteen-cell body")
	check(component.body_summary(id).is_empty(),"retired mechanical identity no longer resolves")
	check(not component.action("pulse",id).get("accepted",false),"retired ID cannot receive a later command")


func cut_native_tissue(component: RefCounted, census: Dictionary) -> void:
	var changes: Array[Dictionary] = []
	for role: int in [1,3]:
		var target: Vector2i = census.first[role].position
		var before: Dictionary = component.inspect(target)
		if not check(before.get("domain") == "native" and int(before.get("material",0)) == OAK,
			"qualified root or branch cut remains native-owned"): continue
		check(component.brush_admission(target,0).get("accepted",false),"native tissue cut passes actual occupancy preflight")
		var receipt: Dictionary = component.edit_cell(target,0)
		check(receipt.get("accepted",false),"actual root or branch erasure uses same-World coordinator")
		if receipt.get("accepted",false): authored_flora_cuts += 1
		changes.append({"role":role,"position":target,"before":before.native,"receipt":receipt})
	check(component.synchronize(false).get("accepted",false),"changed biological terrain installed at completed boundary")
	observations.append({"case":"native_root_and_branch_damage","changes":changes})


func severe_native_cut(component: RefCounted, world: Object) -> void:
	# The independent woody hazard fixture uses this complete, rooted blocker
	# to prevent a new shoot from hiding retirement of the disconnected crown.
	# It follows, rather than replaces, the separate two-cell regrowth control.
	var removed_living: int = 0
	var completed: int = 0
	for y: int in range(616,618):
		for x: int in range(1,255):
			var position := Vector2i(x,y)
			var before: int = world.stored_material_at(x,y)
			var receipt: Dictionary = component.edit_cell(position,1)
			if check(receipt.get("accepted",false),"qualified complete trunk blocker is an explicit native edit"):
				completed += 1
				removed_living += 1 if before == OAK else 0
	authored_flora_cuts += removed_living
	check(completed == 508 and removed_living > 0,"complete two-row native barrier actually severs living trunk")
	check(component.synchronize(false).get("accepted",false),"trunk-cut terrain revision installed before physical continuation")
	observations.append({"case":"separate_complete_trunk_cut","completed_cells":completed,
		"living_erased":removed_living,"tick":world.get_tick_index(),"native_recipe":"woody hazard, ground minus24, two rooted Wall rows"})


func surviving_crown(world: Object) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var cells: PackedByteArray = world.diagnostic_snapshot(Vector2i.ZERO,EXTENT).cells
	for index: int in range(616*EXTENT.x):
		if int(cells[index]) != OAK: continue
		var position := Vector2i(index%EXTENT.x,index/EXTENT.x)
		var native: Dictionary = world.object_shard_inspect_cell(position)
		var direction: int = (int(native.state_b)>>3)&7
		var parent := position+Vector2i([0,1,1,1,0,-1,-1,-1][direction],[-1,-1,0,1,1,1,0,-1][direction])
		result.append({"position":position,"native":native,"source_mask":world.rigid_body_id_at(position.x,position.y),
			"parent":parent,"parent_native":world.object_shard_inspect_cell(parent),"parent_mask":world.rigid_body_id_at(parent.x,parent.y)})
	return result


func physical_unmask_control(component: RefCounted, world: Object) -> void:
	var survivors: Array[Dictionary] = surviving_crown(world)
	var rows: Array[Dictionary] = []
	for shard: Dictionary in component.frame().shards:
		if shard.has_body: rows.append(component.body_summary(int(shard.id)))
	observations.append({"case":"strict_crown_retirement_failure_diagnosis","survivors":survivors,
		"body_states":rows,"metrics":component.frame().metrics,"native":native_stats(world)})
	var commands: Array[Dictionary] = []
	for shard: Dictionary in component.frame().shards:
		if shard.has_body:
			commands.append({"kind":"impulse","body_id":int(shard.id),
				"impulse":Vector2(0.0,-18.0*float(shard.mass)),"torque":0.0})
	var before: int = world.get_tick_index()
	var minimum_remaining: int = survivors.size()
	for interval: int in range(128):
		var step_commands: Array[Dictionary] = []
		if interval==0: step_commands.append_array(commands)
		var advanced: Dictionary = component.advance(8,step_commands)
		if not check(advanced.get("accepted",false),"separate physical lift control completes through owner commands"): break
		population_balance(component.frame())
		minimum_remaining = mini(minimum_remaining,surviving_crown(world).size())
		if interval%32==31: await process_frame
	observations.append({"case":"separate_physical_lift_control","native_intervals":int(world.get_tick_index())-before,
		"minimum_living_above":minimum_remaining,"remaining":surviving_crown(world),
		"impulse_per_mass":18.0,
		"scope":"ordinary Pulse-sized finite owner-delivered impulse to each admitted body; original stationary-contact failure remains retained"})


func native_hazard_control(census: Dictionary) -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":EXTENT,"workbench":true,"workers":1,"telemetry":false}),"native-only hazard comparison World")
	if not check(bridge.import_physical_state(world,mature_checkpoint),"independent native control restores the actual pre-mechanical mature checkpoint"): return
	var initial: int = world.get_tick_index()
	for interval: int in range(CONTINUATION_INTERVALS):
		if interval==64:
			check(world.diagnostic_fill_rect(Vector2i(8,300),Vector2i(8,1),2),"native-only same finite Sand edit")
			check(world.diagnostic_fill_rect(Vector2i(12,299),Vector2i.ONE,3),"native-only same finite Water edit")
		if interval==192:
			for role: int in [1,3]:
				check(world.diagnostic_fill_rect(census.first[role].position,Vector2i.ONE,0),"native-only same local root or branch cut")
		if interval==1024:
			check(world.diagnostic_fill_rect(Vector2i(1,616),Vector2i(254,2),1),"native-only exact complete trunk blocker")
		check(world.simulation_tick(),"actual native-only hazard interval")
		if interval%256==255: await process_frame
	var cells: PackedByteArray = world.diagnostic_snapshot(Vector2i.ZERO,EXTENT).cells
	var above: int = 0
	for index: int in range(616*EXTENT.x): above += 1 if int(cells[index])==OAK else 0
	check(above == 0,"matched native botanical edits retire the entire crown without mechanical masking")
	observations.append({"case":"separate_native_hazard_control","living_above_blocker":above,
		"initial_tick":initial,"final_tick":world.get_tick_index(),"native":native_stats(world),
		"scope":"same real matured checkpoint and botanical/Water/Sand edits; no mechanical objects or masks"})


func run_continuation(component: RefCounted, world: Object, census: Dictionary) -> void:
	var original: Dictionary = component.frame()
	var initial_poses: Dictionary = {}
	var ids: Array[int] = []
	for shard: Dictionary in original.shards:
		if shard.has_body:
			ids.append(int(shard.id))
			initial_poses[int(shard.id)] = Vector2(float(shard.position_x),float(shard.position_y))
	ids.sort()
	var split_id: int = ids[0]
	var retired_id: int = ids.back()
	var native_start: int = world.get_tick_index()
	var pulse_id: int = 0
	var split_seen: bool = false
	var fragment_seen: bool = false
	for interval: int in range(CONTINUATION_INTERVALS):
		if interval == 12:
			var split: Dictionary = component.action("split",split_id)
			check(split.get("accepted",false) and int(split.get("committed_cells",0)) == 3,
				"capacity split removes exactly the three-cell authored centre column")
			var parent: Dictionary = component._shard(split_id)
			split_seen = parent.get("fragment_deferred",false) and parent.get("split_pending",false) \
				and int(parent.get("islands",0)) == 2
			check(split_seen and component.status().body_count == 16,
				"full roster retains both disconnected islands in one continuing compound body")
			check(material_count(component.frame(),STEEL) == 252,"capacity refusal never deletes the deferred steel island")
			observations.append({"case":"deferred_split","parent":component.body_summary(split_id),
				"fragment_deferred":parent.get("fragment_deferred"),"native_steel":component.frame().world_material_counts[STEEL]})
		if interval == 24:
			erase_body(component,retired_id)
			check(component.synchronize(true).get("accepted",false),"physical retirement retains the explicit native draining frontier")
			check(component.status().body_count == 15 and int(component.frame().admission.slots_used) == 16,
				"empty Draining native slot remains fenced until the next native exchange step")
			check(material_count(component.frame(),STEEL) == 237,"split and retirement preserve the complete steel ledger")
		if interval == 64:
			for offset: int in range(8):
				check(component.edit_cell(Vector2i(8+offset,300),2).get("accepted",false),"live native Sand authoring around moving bodies")
			check(component.edit_cell(Vector2i(12,299),3,255).get("accepted",false),"live native Water authoring preserves explicit quantity")
		if interval == 192: cut_native_tissue(component,census)
		if interval == 512:
			var restored: Array[Dictionary] = []
			for role: int in [1,3]:
				var target: Vector2i = census.first[role].position
				var native: Dictionary = world.object_shard_inspect_cell(target)
				check(int(native.material) == OAK,"native small-cut response recolonises the actual erased root or branch coordinate")
				restored.append(native)
			check(int(component.frame().accounting.world_tick_delta[OAK]) == 2,
				"small-cut native regrowth credits exactly the two removed living cells")
			observations.append({"case":"native_local_regrowth","cells":restored,"tick":world.get_tick_index()})
		if interval == 1024: severe_native_cut(component,world)
		var commands: Array[Dictionary] = []
		if interval >= 256 and pulse_id == 0:
			for shard: Dictionary in component.frame().shards:
				if shard.has_body and shard.sleeping:
					pulse_id = int(shard.id)
					commands.append({"kind":"impulse","body_id":pulse_id,
						"impulse":Vector2(0.0,-18.0*float(shard.mass)),"torque":0.0})
					break
		var segments: int = [1,2,4,8,16][interval] if interval < 5 else 4
		var began: int = Time.get_ticks_usec()
		var advanced: Dictionary = component.advance(segments,commands)
		interval_samples.append(float(Time.get_ticks_usec()-began)/1000.0)
		if not check(advanced.get("accepted",false),"sustained native and mechanical interval completes"):
			observations.append({"case":"continuation_refused","interval":interval,"receipt":advanced})
			break
		check(int(advanced.native_ticks_advanced) == 1 and int(advanced.completed_segments) == segments,
			"mechanical segmentation never repeats native growth or chemistry")
		completed_segments += int(advanced.completed_segments)
		var frame: Dictionary = component.frame()
		if interval == 24:
			for shard: Dictionary in frame.shards:
				fragment_seen = fragment_seen or (shard.has_body and int(shard.get("source_parent_id",0)) == split_id)
			check(fragment_seen and component.status().body_count == 16,
				"next completed native exchange retires the empty slot and admits the retained child fragment")
			check(int(frame.world_material_counts[STEEL]) == 15 and int(frame.accounting.promoted[STEEL]) == 240,
				"fragment transfer has no extra World debit and excess native steel remains deferred")
			observations.append({"case":"draining_frontier_completed","tick":world.get_tick_index(),
				"fragments":frame.metrics.fragments,"native_steel":frame.world_material_counts[STEEL],"body_count":component.status().body_count})
		population_balance(frame)
		check(component.status().body_count <= 16,"sustained population respects the unchanged body ceiling")
		for shard: Dictionary in frame.shards:
			if not shard.has_body: continue
			var id: int = int(shard.id)
			if shard.sleeping: sleeping_ids[id] = true
			elif sleeping_ids.has(id): woken_ids[id] = true
			var position := Vector2(float(shard.position_x),float(shard.position_y))
			if initial_poses.has(id) and position.distance_to(initial_poses[id]) > 1.0: moved_ids[id] = true
		if interval % 32 == 0 and not frame.shards.is_empty():
			var target: Vector2i = body_cell(frame.shards[0])
			var before_hash: String = world.get_physical_state_hash()
			check(not component.brush_admission(target,1).get("accepted",false),"live brush over moving coherent material refuses")
			check(world.get_physical_state_hash() == before_hash,"moving brush refusal preserves native state")
		record_contacts(component,world)
		largest_scanned = maxi(largest_scanned,int(world.get_scanned_last_tick()))
		if (interval+1)%64 == 0:
			var row: Dictionary = native_stats(world)
			row["interval"] = interval+1
			row["body_count"] = component.status().body_count
			row["native_steel"] = frame.world_material_counts[STEEL]
			row["all_steel"] = material_count(frame,STEEL)
			row["native_oak"] = frame.world_material_counts[OAK]
			row["all_wood"] = material_count(frame,7)
			row["contacts"] = contact_observations
			row["living_contacts"] = living_contact_observations
			observations.append(row)
			print("BIOLOGY_CAPACITY_PROGRESS ",JSON.stringify(row))
			await process_frame
	check(int(world.get_tick_index()) == native_start+CONTINUATION_INTERVALS,"all 2048 native intervals complete without hidden or repeated time")
	check(moved_ids.size() >= 12,"near-capacity bodies execute actual physical movement")
	check(contact_observations > 0 and living_contact_observations > 0,"moving bodies produce actual terrain contacts adjacent to living tissue")
	check(not sleeping_ids.is_empty() and pulse_id > 0 and woken_ids.has(pulse_id),"actual settled body sleeps then wakes from owner-delivered impulse")
	check(largest_scanned > 0,"native activity responds after the literal resting preflight")
	var final: Dictionary = component.frame()
	check(int(final.accounting.authored_destroyed[OAK]) == authored_flora_cuts,
		"only precisely witnessed root, branch and trunk cuts are labelled authoring")
	check(int(final.accounting.promoted[OAK]) == 0,"living material never crosses coherent custody")
	check(int(final.accounting.world_tick_delta[7]) > 0,"native damage law produces the continuing dead-Wood domain")
	var final_plane: PackedByteArray = world.diagnostic_snapshot(Vector2i.ZERO,EXTENT).cells
	var above: int = 0
	var below: int = 0
	for index: int in range(final_plane.size()):
		if int(final_plane[index]) != OAK: continue
		if index / EXTENT.x < 616: above += 1
		else: below += 1
	check(above == 0 and below > 0,"severed old crown retires while supported native roots remain")
	observations.append({"case":"severe_cut_continuation","living_above_blocker":above,"living_below_blocker":below,
		"all_wood":material_count(final,7),"world_tick_delta_wood":final.accounting.world_tick_delta[7],
		"promoted_wood":final.accounting.promoted[7],"promoted_living":final.accounting.promoted[OAK]})
	check(material_count(final,STEEL) == 237,"final steel population accounts for every explicitly removed carrier")
	check(int(str(world.get_wave_flow_status().water_quantity)) == 255,
		"live native Water retains all visible, overfill and ballistic quanta through mixed continuation")
	var prior_hash: String = world.get_physical_state_hash()
	check(not component.capture().get("accepted",false),"mature mixed scene does not claim unsupported exact reconstruction")
	check(world.get_physical_state_hash() == prior_hash,"mixed capture refusal preserves actual continuation")
	var sorted: Array[float] = interval_samples.duplicate()
	sorted.sort()
	if not sorted.is_empty():
		observations.append({"case":"continuation_summary","intervals":interval_samples.size(),"segments":completed_segments,
			"p50_ms":sorted[mini(sorted.size()-1,ceili(sorted.size()*0.50)-1)],
			"p95_ms":sorted[mini(sorted.size()-1,ceili(sorted.size()*0.95)-1)],
			"p99_ms":sorted[mini(sorted.size()-1,ceili(sorted.size()*0.99)-1)],"worst_ms":sorted.back(),
			"moved_ids":moved_ids.keys(),"sleeping_ids":sleeping_ids.keys(),"woken_ids":woken_ids.keys(),
			"pulse_id":pulse_id,"contact_observations":contact_observations,"living_contact_observations":living_contact_observations,
			"first_living_contact":first_living_contact,"largest_scanned":largest_scanned,
			"final_accounting":final.accounting,"final_admission":final.admission,
			"timing_scope":"local development diagnostic, observer included; no general throughput claim"})
	if above > 0: await physical_unmask_control(component,world)


func mature_capacity() -> void:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world.diagnostic_reset({"extent":EXTENT,"workbench":true,"workers":1,"telemetry":false}),
		"actual finite original-geometry botanical specimen"): return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,EXTENT,0,0)
	world.set_cadence_lod_enabled(false)
	for rectangle: Rect2i in [Rect2i(0,0,256,1),Rect2i(0,767,256,1),Rect2i(0,0,1,768),Rect2i(255,0,1,768)]:
		check(world.diagnostic_fill_rect(rectangle.position,rectangle.size,1),"bounded native specimen wall")
	check(world.diagnostic_fill_rect(Vector2i(20,641),Vector2i(216,126),56),"original finite PackedEarth geometry")
	check(world.diagnostic_fill_rect(Vector2i(128,640),Vector2i.ONE,OAK),"one actual native BroadOak seed")
	var began: int = Time.get_ticks_usec()
	for tick: int in range(GROWTH_TICKS):
		if not check(world.simulation_tick(),"literal native seed-growth tick"): return
		if (tick+1)%1024 == 0:
			print("BIOLOGY_NATIVE_GROWTH ",JSON.stringify(native_stats(world)))
			await process_frame
	var growth: Dictionary = native_stats(world)
	growth["case"] = "original_8192_tick_observation"
	growth["rest"] = is_rest(world)
	growth["contract"] = "Retained original horizon; later hazard settling does not close its maturity obligation."
	observations.append(growth)
	var settling: int = 0
	while not is_rest(world) and settling < MAX_SETTLING_TICKS:
		if not check(world.simulation_tick(),"separately bounded native hazard settling tick"): return
		settling += 1
		if settling%1024 == 0: await process_frame
	if not check(is_rest(world),"actual hazard preflight reaches literal native rest within the separate bound"): return
	for tick: int in range(16):
		check(world.simulation_tick() and is_rest(world),"sixteen consecutive literal resting native controls")
	var settled: Dictionary = native_stats(world)
	settled["case"] = "separate_mature_hazard_preflight"
	settled["growth_ticks"] = GROWTH_TICKS
	settled["settling_ticks"] = settling
	settled["rest_controls"] = 16
	settled["seconds"] = float(Time.get_ticks_usec()-began)/1000000.0
	observations.append(settled)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	mature_checkpoint = bridge.export_physical_state(world)
	check(not mature_checkpoint.is_empty(),"native-only completed mature checkpoint is captured before coherent ownership exists")
	var host := Node.new()
	root.add_child(host)
	var component: RefCounted = Component.new()
	var tick_before: int = world.get_tick_index()
	var admitted: Dictionary = component.initialize(host,world,Rect2i(Vector2i.ZERO,EXTENT),156.0)
	if not check(admitted.get("accepted",false),"same naturally developed World admits the selected mechanical owner"):
		host.free()
		return
	check(int(world.get_tick_index()) == tick_before,"owner admission preserves mature native semantic time")
	check(component.status().body_count == 0,"living structure alone creates no coherent body")
	var census: Dictionary = tissue_census(world)
	check(census.roles[1] >= 10 and census.roles[2] >= 16 and census.roles[3] >= 4 \
		and census.roles[4]+census.roles[5] >= 8,"native grown specimen contains roots, trunk, branches and distal tissue")
	observations.append({"case":"actual_mature_tissues","census":census,"admission":admitted})
	var y: int = maxi(8,int(census.minimum_y)-32)
	for index: int in range(17):
		var origin := Vector2i(8+index*15,y)
		for dy: int in range(3):
			for dx: int in range(5):
				var target := origin+Vector2i(dx,dy)
				check(int(world.stored_material_at(target.x,target.y)) == 0,"steel authoring begins in actual empty space")
				check(component.edit_cell(target,STEEL).get("accepted",false),"ordinary owner-accounted steel authoring")
	check(component.synchronize(true).get("accepted",false),"near-capacity population admitted through bounded discovery")
	var frame: Dictionary = component.frame()
	check(component.status().body_count == 16 and int(frame.world_material_counts[STEEL]) == 15,
		"sixteen bodies admit and the seventeenth fifteen-cell component remains native")
	check(material_count(frame,STEEL) == 255,"initial capacity outcome preserves all authored steel")
	population_balance(frame)
	await run_continuation(component,world,census)
	close({"world":world,"component":component,"host":host})
	await native_hazard_control(census)


func run() -> void:
	await mature_capacity()
	print("WORKBENCH_MECHANICAL_BIOLOGY_CAPACITY ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"observations":observations,
		"scope":"actual native-grown BroadOak and selected Rapier, same World, unchanged coherent material and capacity policy"}))
	quit(0 if failures.is_empty() else 1)
