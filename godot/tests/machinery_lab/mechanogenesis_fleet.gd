extends SceneTree

# Actual ordinary runtime lifecycle: no alternate material owner or physics step.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var semantic_ticks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("MECHANOGENESIS_FLEET_FAIL: "+label)

func fresh(model: String = "scout", architecture: String = "raycast_virtual", extent: Vector2i = Vector2i(1024,512), environment: String = "mechanogenesis") -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle":model,"architecture":architecture,"environment":environment,
		"extent":extent,"workers":1}),"actual shared World construction: "+runtime.last_error)
	return runtime

func advance(runtime: Node, count: int, controls: Dictionary = {}) -> bool:
	var before: int = runtime.tick
	for index: int in range(count):
		runtime.step(controls,true)
		if runtime.failed: break
	semantic_ticks += runtime.tick-before
	var admitted: bool = not runtime.failed and runtime.tick-before==count
	check(admitted,"requested native/Rapier turns complete: "+runtime.last_error)
	check(runtime.tick==int(runtime.world.get_tick_index()),"one native clock owns the entire fleet")
	return admitted

func identities(runtime: Node) -> Array[int]:
	var result: Array[int] = []
	for member: Dictionary in runtime.fleet: result.append(int(member.id))
	return result

func native_total(runtime: Node) -> int:
	var snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,runtime.config.extent)
	var total: int = PackedByteArray(snapshot.get("cells",PackedByteArray())).count(2)
	var parcels: PackedInt32Array = runtime.world.mechanical_cargo_state().get("parcels",PackedInt32Array())
	for index: int in range(0,parcels.size(),5):
		if parcels[index+1]==2: total += 1
	return total

func cargo(runtime: Node, id: int) -> int:
	for bank: Dictionary in runtime.world.mechanical_cargo_state().get("buckets",[]):
		if int(bank.bucket_id)==id: return int(bank.remaining)
	return -1

func body_ids(member: Dictionary) -> Array[int]:
	var result: Array[int] = []
	var bodies: Array[RigidBody2D] = member.vehicle.bodies()
	bodies.append_array(member.equipment.bodies())
	for body: RigidBody2D in bodies: result.append(body.get_instance_id())
	return result

func close_runtime(runtime: Node) -> void:
	var retired: Array[int] = []
	for member: Dictionary in runtime.fleet: retired.append_array(body_ids(member))
	runtime.close()
	check(not runtime.active() and runtime.fleet.is_empty(),"complete fleet World retirement")
	for id: int in retired: check(not is_instance_id_valid(id),"body owner retired exactly once")
	runtime.free()

func _fleet_slots() -> void:
	var runtime: Node = fresh()
	if not runtime.active():
		runtime.free()
		return
	check(runtime.world.diagnostic_fill_rect(Vector2i(4,346),Vector2i(1016,12),2) and runtime._sync_terrain(),
		"continuous native Sand footing authored for all four assembly witnesses")
	for x: float in [350.0,600.0,850.0]:
		check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(x,240)),"bounded raycast peer spawned: "+runtime.last_error)
	check(identities(runtime)==[1,2,3,4],"four distinct initial custody slots")
	check(not runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(950,200)),"fifth assembly refused")
	if runtime.fleet.size()!=4:
		close_runtime(runtime)
		return
	var initial_native_ids: Dictionary = {}
	var initial_tick: int = runtime.tick
	for index: int in range(180):
		var initial_observation: Dictionary = runtime.step({"brake":true},true)
		if runtime.failed: break
		for contact: Dictionary in initial_observation.material.terramechanics.get("contacts",[]):
			initial_native_ids[int(contact.assembly_id)] = int(contact.generation)
	semantic_ticks += runtime.tick-initial_tick
	check(not runtime.failed and runtime.tick-initial_tick==180,"four initial assemblies share actual coupled settling")
	check(initial_native_ids=={1:1,2:1,3:1,4:1},"all original assemblies produce real native soil footprints")
	var inventory: int = native_total(runtime)
	var legacy: Dictionary = runtime.capture_state()
	legacy.erase("fleet_identity")
	for record: Dictionary in legacy.fleet_extra: record.erase("generation")
	check(runtime.restore_state(legacy),"pre-generation semantic continuation remains supported: "+runtime.last_error)
	check(identities(runtime)==[1,2,3,4] and runtime._slot_generations==PackedInt32Array([1,1,1,1]),"legacy identities derive generation one")
	check(runtime.select_vehicle(3),"retain unrelated controlled machine")
	var old_world: Object = runtime.world
	var retired: Array[int] = body_ids(runtime.fleet[1])
	var tick_before: int = runtime.tick
	check(runtime.retire_vehicle(1),"empty middle assembly retires: "+runtime.last_error)
	check(runtime.world==old_world and runtime.tick==tick_before and identities(runtime)==[1,3,4],"retirement retains one World, clock and noncontiguous slots")
	check(int(runtime.fleet[runtime.selected_vehicle].id)==4,"retiring another assembly preserves controlled identity")
	for id: int in retired: check(not is_instance_id_valid(id),"retired middle assembly has no surviving body")
	check(native_total(runtime)==inventory,"empty retirement preserves native inventory")
	var gap: Dictionary = runtime.capture_state()
	check(runtime.restore_state(gap),"noncontiguous fleet restores: "+runtime.last_error)
	check(identities(runtime)==[1,3,4] and runtime._slot_generations==PackedInt32Array([1,1,1,1]),"retired slot generation survives continuation")
	stale_request(runtime,2,1,"restored retired slot")
	old_world = runtime.world
	var broken: Dictionary = gap.duplicate(true)
	broken.fleet_extra[0].id = 1
	check(not runtime.restore_state(broken) and runtime.world==old_world,"duplicate active identity refused before replacing World")
	broken = gap.duplicate(true)
	var counters: PackedInt32Array = broken.fleet_identity.slot_generations
	counters[2] = 2
	broken.fleet_identity.slot_generations = counters
	check(not runtime.restore_state(broken) and runtime.world==old_world,"contradictory generation counter refused atomically")
	check(runtime.retire_vehicle(0),"original primary can retire while another machine remains")
	check(identities(runtime)==[3,4],"primary slot is independent of array index")
	var shifted: Dictionary = runtime.capture_state()
	check(int(shifted.fleet_identity.primary_id)==3 and runtime.restore_state(shifted),"arbitrary primary custody identity reconstructs: "+runtime.last_error)
	check(int(runtime.fleet[0].equipment.export_state().bucket_id)==3,"reconstructed primary equipment owns slot three")
	check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(84,240)),"first empty slot reused")
	check(int(runtime.fleet.back().id)==1 and int(runtime.fleet.back().generation)==2,"slot one generation increases after retirement")
	check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(350,240)),"second empty slot reused")
	check(identities(runtime)==[3,4,1,2] and int(runtime.fleet.back().generation)==2,"arbitrary active ordering preserves stable slots")
	var unordered: Dictionary = runtime.capture_state()
	check(runtime.restore_state(unordered) and identities(runtime)==[3,4,1,2],"unsorted active fleet continuation remains semantic")
	var native_identities: Dictionary = {}
	var prior_tick: int = runtime.tick
	var complete_batches: bool = true
	for index: int in range(180):
		var observation: Dictionary = runtime.step({"brake":true},true)
		if runtime.failed: break
		complete_batches = complete_batches and int(observation.material.terramechanics.get("assemblies",0))==4
		for contact: Dictionary in observation.material.terramechanics.get("contacts",[]):
			native_identities[int(contact.assembly_id)] = int(contact.generation)
	semantic_ticks += runtime.tick-prior_tick
	check(not runtime.failed and runtime.tick-prior_tick==180,"entire reused fleet advances together")
	# Previously settled hulls can legitimately bear on the firm substrate. They
	# remain submitted in every batch without inventing a loaded soil footprint.
	check(complete_batches and native_identities.get(1)==2 and native_identities.get(2)==2,
		"complete retained fleet submits actual replacement soil footprints with new generations")
	for iteration: int in range(3):
		check(runtime.retire_vehicle(runtime._member_index_for_id(2)),"repeat retirement admitted")
		check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(350,240)),"repeat replacement admitted")
		check(int(runtime.fleet.back().generation)==iteration+3,"replacement never rewinds its slot generation")
	check(runtime.retire_vehicle(runtime._member_index_for_id(2)),"generation exhaustion case leaves one free slot")
	var exhausted: Dictionary = runtime.capture_state()
	counters = exhausted.fleet_identity.slot_generations
	counters[1] = 2147483647
	exhausted.fleet_identity.slot_generations = counters
	check(runtime.restore_state(exhausted),"valid exhausted slot counter retains other machines")
	check(not runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(350,240)) and runtime.fleet.size()==3,
		"generation exhaustion refuses reuse without wrapping or leaking bodies")
	while runtime.fleet.size()>1:
		if not runtime.retire_vehicle(runtime.fleet.size()-1):
			check(false,"remaining empty fleet retirement: "+runtime.last_error)
			break
	check(not runtime.retire_vehicle() and runtime.fleet.size()==1,"Workshop retains at least one machine")
	check(native_total(runtime)==inventory,"fleet replacement and continuation conserve native Sand")
	rows.append({"case":"stable_slots","initial_native_contact_generations":initial_native_ids,
		"replacement_native_contact_generations":native_identities,"all_replacement_batches_include_four_assemblies":complete_batches,"final_ids":identities(runtime),
		"slot_generations":runtime._slot_generations,"native_sand":inventory,"final_native_sand":native_total(runtime)})
	close_runtime(runtime)

func mouth(runtime: Node) -> Vector2:
	return Equipment._pose(runtime.equipment.bodies()[runtime.equipment._bucket_index])*Vector2(3.0,5.0)

func target_command(runtime: Node, target: Vector3) -> Vector3:
	var observation: Dictionary = runtime.equipment.refresh_observation()
	var result := Vector3.ZERO
	for index: int in range(mini(3,observation.actuators.size())):
		result[index] = clampf((target[index]-float(observation.actuators[index].target))/(1.2/60.0),-0.3,0.3)
	return result

func brace(runtime: Node, count: int = 240) -> bool:
	var before: int = runtime.tick
	for index: int in range(count):
		runtime.step({"brake":true,"outriggers":index==count/2},true)
		if runtime.failed: break
	semantic_ticks += runtime.tick-before
	check(not runtime.failed and runtime.tick-before==count,"physical braked supports settle")
	return not runtime.failed

func lift_and_deposit(runtime: Node, id: int) -> bool:
	var goal := Vector3(-1.35,1.50,-0.80)
	var before: int = runtime.tick
	for index: int in range(240):
		runtime.step({"brake":true,"equipment_axis":target_command(runtime,goal)},true)
		if runtime.failed: break
	for index: int in range(360):
		if runtime.failed or cargo(runtime,id)==0: break
		runtime.step({"brake":true,"dump":true,"equipment_axis":target_command(runtime,goal)},true)
	semantic_ticks += runtime.tick-before
	check(not runtime.failed and cargo(runtime,id)==0,"powered actual cargo returns completely to native World: "+runtime.last_error)
	return not runtime.failed and cargo(runtime,id)==0

func stale_request(runtime: Node, id: int, generation: int, label: String) -> void:
	var before: Dictionary = runtime.world.mechanical_cargo_state()
	var response: Array[Dictionary] = runtime.terrain.apply_requests([{"kind":"release","origin":Vector2i(450,80),
		"radius":4,"max_cells":16,"bucket_id":id,"request_id":100000,"assembly_generation":generation}])
	var after: Dictionary = runtime.world.mechanical_cargo_state()
	check(response.size()==1 and str(response[0].get("reason",""))=="stale_equipment_generation",label+": previous owner rejected")
	check(before.parcels==after.parcels and before.last_request_id==after.last_request_id,label+": rejection precedes authoritative native command")

func _cargo_retirement() -> void:
	var runtime: Node = fresh("excavator")
	if not runtime.active():
		runtime.free()
		return
	check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(550,240)),"cargo witness retains a second real machine")
	runtime.select_vehicle(0)
	if not brace(runtime):
		close_runtime(runtime)
		return
	check(runtime.paint(Vector2i(mouth(runtime)+Vector2(0,2)),2,6),"native cutting face authored at measured tool")
	var inventory: int = native_total(runtime)
	advance(runtime,60,{"tool":true,"brake":true})
	var collected: int = cargo(runtime,1)
	check(collected>0 and native_total(runtime)==inventory,"actual native capture has explicit conserved custody")
	var bodies_before: Array[int] = body_ids(runtime.fleet[0])
	check(not runtime.retire_vehicle(0) and cargo(runtime,1)==collected,"loaded retirement refuses without dumping cargo")
	check(body_ids(runtime.fleet[0])==bodies_before,"loaded retirement retains every real body")
	var copied_count: int = runtime.equipment._bucket_count
	var copied_mass: float = runtime.equipment._bucket_mass
	runtime.equipment._bucket_count = 0
	runtime.equipment._bucket_mass = 0.0
	check(not runtime.retire_vehicle(0) and cargo(runtime,1)==collected,"native custody independently refuses contradictory empty equipment view")
	runtime.equipment._bucket_count = copied_count
	runtime.equipment._bucket_mass = copied_mass
	if not lift_and_deposit(runtime,1):
		close_runtime(runtime)
		return
	check(native_total(runtime)==inventory,"first complete native cargo cycle conserves every Sand cell")
	runtime.equipment._queue_tool({"dump":true})
	check(not runtime.equipment._requests.is_empty() and not runtime.retire_vehicle(0),"pending material operation prevents retirement")
	runtime.equipment.clear_actions()
	var first_serial: int = int(runtime.equipment._request_serial)
	check(runtime.retire_vehicle(0),"empty completed native owner retires")
	stale_request(runtime,1,1,"retired empty slot")
	check(runtime.spawn_vehicle(Definitions.entry("excavator","raycast_virtual"),Vector2(84,240)),"new actual excavator reuses empty cargo slot")
	check(int(runtime.fleet.back().id)==1 and int(runtime.fleet.back().generation)==2 and int(runtime.equipment._request_serial)==0,
		"replacement starts a fresh local sequence under a new generation")
	stale_request(runtime,1,1,"reused slot")
	if not brace(runtime):
		close_runtime(runtime)
		return
	check(runtime.paint(Vector2i(mouth(runtime)+Vector2(0,2)),2,6),"replacement cutting face authored at actual mouth")
	var next_inventory: int = native_total(runtime)
	if not advance(runtime,60,{"tool":true,"brake":true}):
		close_runtime(runtime)
		return
	var second_collected: int = cargo(runtime,1)
	check(second_collected>0 and native_total(runtime)==next_inventory,"fresh generation collects actual cargo without stale-sequence failure")
	check(int(runtime.equipment.refresh_observation().last_material_receipt.get("assembly_generation",0))==2,"native receipt explicitly returns current owner generation")
	var saved: Dictionary = runtime.capture_state()
	check(runtime.restore_state(saved) and cargo(runtime,1)==second_collected,"reused loaded slot survives semantic continuation: "+runtime.last_error)
	check(runtime._cargo_consistent() and int(runtime.fleet.back().generation)==2,"restored generation and native cargo remain paired")
	if lift_and_deposit(runtime,1):
		check(native_total(runtime)==next_inventory,"replacement loaded continuation and deposition conserve every Sand cell")
		check(runtime.retire_vehicle(runtime._member_index_for_id(1)),"reconstructed empty replacement retires")
	rows.append({"case":"native_cargo_slot_reuse","first_collected":collected,"first_serial":first_serial,
		"second_collected":second_collected,"total_after_second_paint":next_inventory,"final_native_sand":native_total(runtime)})
	close_runtime(runtime)

func _tether_retirement() -> void:
	var runtime: Node = fresh("scout","raycast_virtual",Vector2i(512,512))
	if not runtime.active():
		runtime.free()
		return
	check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(165,290)),"independent recovery target spawned")
	if runtime.fleet.size()!=2 or not advance(runtime,180):
		close_runtime(runtime)
		return
	runtime.select_vehicle(0)
	runtime._refresh_grapple_targets()
	var source: Node2D = runtime.equipment
	var target: RigidBody2D = runtime.fleet[1].vehicle.chassis_body()
	var aim: Vector2 = Equipment._pose(target).origin-source._tether_origin()
	var attached: bool = source.attach_tether(aim,true)
	check(attached and source._tether.target_ref != null and source._tether.target_ref.get_ref()==target,"actual winch ray attaches other admitted machine")
	if attached:
		check(not runtime.retire_vehicle(0),"outgoing live tether prevents retirement")
		check(not runtime.retire_vehicle(1),"incoming live tether prevents target retirement")
		var before: float = Equipment._pose(source._chassis).origin.distance_to(Equipment._pose(target).origin)
		var peak: float = 0.0
		var tick_before: int = runtime.tick
		for index: int in range(90):
			runtime.step({"reel":1.0},true)
			peak = maxf(peak,float(source.refresh_observation().tether.get("tension",0.0)))
			if runtime.failed: break
		semantic_ticks += runtime.tick-tick_before
		var after: float = Equipment._pose(source._chassis).origin.distance_to(Equipment._pose(target).origin)
		check(not runtime.failed and peak>0.0 and after<before-0.5,"bounded winch physically closes machine separation")
		source.detach_tether("explicit_retirement_release")
		check(runtime.retire_vehicle(1),"explicit release permits empty target retirement")
		rows.append({"case":"tether_lifecycle","distance_before":before,"distance_after":after,"peak_tension":peak})
	close_runtime(runtime)

func _released_ballast_retirement() -> void:
	# The inherited sampled reference still permits authored ballast; Mechanogenesis
	# drive profiles do not use that authoring control as a movement bonus.
	var runtime: Node = fresh("scout","sampled")
	if not runtime.active():
		runtime.free()
		return
	check(runtime.spawn_vehicle(Definitions.entry("scout","sampled"),Vector2(550,240)),"ballast lifecycle retains another assembly")
	runtime.select_vehicle(0)
	check(runtime.vehicle.set_ballast(float(runtime.vehicle.definition.ballast_capacity)) and runtime.vehicle.release_ballast(),"actual reference ballast body released from its carrier")
	advance(runtime,1)
	var bodies: Array[int] = body_ids(runtime.fleet[0])
	check(not runtime.retire_vehicle(0) and body_ids(runtime.fleet[0])==bodies,"released owned ballast cannot disappear through carrier retirement")
	close_runtime(runtime)

func _hook_retirement() -> void:
	# Use the ordinary firm working pad: the Mechanogenesis cutting bank occupies
	# this initial hook placement and correctly refuses an overlapping crate.
	var runtime: Node = fresh("atlas","raycast_virtual",Vector2i(1024,512),"articulation")
	if not runtime.active():
		runtime.free()
		return
	check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(550,240)),"hook lifecycle retains a peer")
	runtime.select_vehicle(0)
	advance(runtime,3)
	var hook: RigidBody2D = runtime.equipment.bodies()[runtime.equipment._bucket_index]
	var added: bool = runtime.spawn_object("crate",Equipment._pose(hook).origin+Vector2.DOWN*11.0)
	check(added,"independent crate authored under actual crane hook: "+runtime.last_error)
	if added:
		advance(runtime,1)
		runtime._refresh_grapple_targets()
		var payload: RigidBody2D = runtime.objects.bodies()[0]
		var payload_id: int = payload.get_instance_id()
		var mass: float = payload.mass
		var attached: bool = runtime.equipment.attach_grapple()
		check(attached and payload in runtime.equipment.attached_payload_bodies(),"real crane pin holds independent crate")
		if attached:
			check(not runtime.retire_vehicle(0) and is_instance_valid(payload),"outgoing live hook prevents carrier retirement")
			runtime.equipment.detach_grapple()
			check(runtime.retire_vehicle(0),"explicit crane release permits empty carrier retirement")
			check(is_instance_id_valid(payload_id) and runtime.objects.count()==1 and payload.mass==mass,
				"released independent payload survives carrier retirement with exact identity and mass")
			advance(runtime,60)
			rows.append({"case":"hook_lifecycle","retained_payload_mass":mass,"loose_objects":runtime.objects.count()})
		close_runtime(runtime)
		check(not is_instance_id_valid(payload_id),"complete World retirement releases independent crate owner")
		return
	close_runtime(runtime)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_fleet_slots()
	_cargo_retirement()
	_tether_retirement()
	_released_ballast_retirement()
	_hook_retirement()
	await process_frame
	print("MECHANOGENESIS_FLEET_RESULT "+JSON.stringify({"schema":1,"checks":checks,"failures":failures,
		"rows":rows,"semantic_ticks":semantic_ticks,"wall_ms":float(Time.get_ticks_usec()-started)/1000.0,
		"scope":"actual native World, finite Rapier assemblies, custody and semantic reconstruction",
		"owner_physical_acceptance":false}))
	quit(0 if failures.is_empty() else 1)
