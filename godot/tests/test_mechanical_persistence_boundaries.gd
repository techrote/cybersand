extends "res://tests/test_object_shard_m5_partial_native_credit.gd"

## Native-only persistence must not serialize an incomplete material ledger or
## dispose live physical resources. Every specimen uses the actual shared owner,
## native World and selected Rapier RIDs. Original M5 fixtures remain unchanged.
const BOUNDARY_EXTENT := Vector2i(512,512)
var persistence_bridge: Object
var persistence_records: Array[Dictionary] = []
var persistence_native_control: Dictionary = {}
var persistence_bytes := PackedByteArray()


func persistence_native_world() -> Object:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world != null and world.diagnostic_reset({"extent":BOUNDARY_EXTENT,"workbench":true,"workers":2}),
		"persistence fixture constructs an actual two-worker native World"):
		return null
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,480),Vector2i(512,4),1),"native persistence floor authored")
	check(world.simulation_tick(),"native persistence fixture reaches a completed frontier")
	return world


func persistence_native_roundtrip() -> void:
	var world: Object = persistence_native_world()
	if world == null:
		return
	check(world.diagnostic_fill_rect(Vector2i(80,16),Vector2i(4,3),2),"ordinary native Sand remains authorable")
	var before: String = world.get_physical_state_hash()
	persistence_bytes = persistence_bridge.export_physical_state(world)
	var physical_error: String = persistence_bridge.get_last_error()
	var baseline: Dictionary = persistence_bridge.capture_material_baseline(world)
	var level: PackedByteArray = persistence_bridge.export_level(world)
	var level_error: String = persistence_bridge.get_last_error()
	check(not persistence_bytes.is_empty() and physical_error.is_empty(),"native-only physical state capture remains supported")
	check(baseline.get("ok",false) and baseline.get("cells",PackedByteArray()).size()==512*512*2,
		"native-only complete material baseline remains supported")
	check(not level.is_empty() and level_error.is_empty(),"native-only authored level export remains supported")
	var after_capture: String = world.get_physical_state_hash()
	check(before==after_capture,"native-only captures preserve the native physical frontier")
	var restored: Object = persistence_native_world()
	var imported: bool = persistence_bridge.import_physical_state(restored,persistence_bytes)
	check(imported and restored.get_physical_state_hash()==before,"physical save reopens on the exact original native frontier")
	var continuation: Array[Dictionary] = []
	for index: int in range(4):
		var advanced: bool = world.simulation_tick() and restored.simulation_tick()
		var matched: bool = world.get_physical_state_hash()==restored.get_physical_state_hash()
		check(advanced and matched,"restored native-only simulation continues exactly")
		continuation.append({"tick":world.get_tick_index(),"source_hash":world.get_physical_state_hash(),
			"restored_hash":restored.get_physical_state_hash(),"advanced":advanced})
	persistence_native_control = {"before_hash":before,"capture_after_hash":after_capture,
		"physical_bytes":persistence_bytes.size(),"physical_error":physical_error,
		"baseline_bytes":baseline.get("cells",PackedByteArray()).size(),"baseline_ok":baseline.get("ok",false),
		"level_bytes":level.size(),"level_error":level_error,"imported":imported,"continuation":continuation}


func persistence_fixture(representation: String) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = persistence_native_world()
	var owner: RefCounted = MaterialOwner.new()
	var value := {"world":world,"owner":owner,"view":view,"host":host,"valid":false,"count":1}
	if world == null:
		return value
	var admitted: Dictionary = owner.initialize_material_owner(host,world,Rect2i(Vector2i.ZERO,BOUNDARY_EXTENT),0.0,"diagnostic_fixed60")
	if not check(admitted.get("accepted",false),"same-World persistence owner admitted"):
		return value
	for y: int in range(3):
		for x: int in [0,1,2,4,5,6]:
			check(world.object_shard_edit_cell(Vector2i(20+x,40+y),43,0,0,200).get("ok",false),
				"actual coherent persistence payload authored")
	check(world.object_shard_edit_cell(Vector2i(23,41),43,0,0,200).get("ok",false),"actual coherent bridge authored")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size()==1,
		"ordinary full coherent body remains available"):
		return value
	if representation in ["compact","pending"]:
		var id: int = cut(value)
		if id==0:
			return value
		var receipt: Dictionary = owner.request_m5_transfer(id,false,"Prepared" if representation=="pending" else "",true)
		if not check(receipt.get("accepted",false),"explicit compact persistence fixture admitted"):
			value["failure"] = receipt
			return value
		check(owner._m5_pending==(representation=="pending"),"fixture reaches the requested completed or pending custody")
	value.valid = true
	return value


func persistence_observe(value: Dictionary) -> Dictionary:
	var owner: RefCounted = value.owner
	var bodies: Array[Dictionary] = []
	for id: Variant in owner._material_bodies:
		bodies.append({"id":str(id),"physical":source_resource(owner._material_bodies[id].node)})
	var occupancy: Array[int] = []
	for y: int in range(40,43):
		for x: int in range(20,27):
			occupancy.append(value.world.rigid_body_id_at(x,y))
	var compact: Dictionary = numeric_actual(actual_micro(owner)) if owner._m5_micro_destination != null else {}
	return {"world_hash":value.world.get_physical_state_hash(),"tick":value.world.get_tick_index(),
		"generation":value.world.get_liquid_policy_session_generation(),"physics_steps":owner._manual_step_count,
		"attached":value.world.object_shard_status().get("attached",false),
		"inventory":complete_inventory(owner),"m5":owner.m5_status(),"bodies":bodies,
		"terrain":actual_terrain(owner),"compact":compact,"occupancy":occupancy,
		"owner_bound":value.world.mechanical_interval_status().get("owner_bound",false)}


func persistence_retire(value: Dictionary, record: Dictionary) -> bool:
	if value.owner._m5_pending:
		var cancelled: Dictionary = value.owner.cancel_m5_preparation()
		record["cancel"] = cancelled
		if not check(cancelled.get("accepted",false),"prepared transfer cancellation retains its original inventory"):
			return false
	var helper: RefCounted = value.owner._m5_micro_destination
	value.owner.shutdown()
	var retired: Dictionary = value.owner._native_retirement_receipt.duplicate(true)
	var resources_empty: bool = value.owner._material_bodies.is_empty() and value.owner._material_terrain.is_empty()
	if helper != null:
		resources_empty = resources_empty and helper._slots.is_empty() and helper._shapes.is_empty()
	record["retirement"] = {"receipt":retired,"resources_empty":resources_empty,
		"owner_initialized":value.owner._initialized,"owner_world_present":value.owner._native_world!=null}
	return check(retired.get("accepted",false) and resources_empty and not value.owner._initialized,
		"explicit native acknowledgement retires all actual physical resources")


func persistence_reopen(value: Dictionary, record: Dictionary, token: int = 0) -> void:
	if not persistence_retire(value,record):
		held_fixtures.append(value)
		return
	var reopened: bool = persistence_bridge.commit_liquid_world(value.world,token) if token>0 \
		else persistence_bridge.import_physical_state(value.world,persistence_bytes)
	var error: String = persistence_bridge.get_last_error()
	check(reopened,"acknowledged owner retirement permits explicit fresh/native World reopening")
	var advanced: bool = reopened and value.world.simulation_tick()
	check(advanced and not value.world.object_shard_status().get("attached",true)
		and not value.world.object_shard_m5_status().get("enabled",true),"subsequent ordinary simulation has no inherited M5 authority")
	record["reopen"] = {"accepted":reopened,"error":error,"advanced":advanced,"tick":value.world.get_tick_index(),
		"attached":value.world.object_shard_status().get("attached",true),
		"m5_enabled":value.world.object_shard_m5_status().get("enabled",true)}
	value.view.free()


func persistence_capture_case(representation: String) -> void:
	var value: Dictionary = persistence_fixture(representation)
	if not value.valid:
		close(value)
		return
	var record := {"case":representation+"-capture","representation":representation,"operations":[]}
	persistence_records.append(record)
	for operation: String in ["export_level","export_physical_state","capture_material_baseline"]:
		for repeat: int in range(2):
			var before: Dictionary = persistence_observe(value)
			var result: Dictionary
			if operation=="capture_material_baseline":
				var capture: Dictionary = persistence_bridge.capture_material_baseline(value.world)
				result = {"accepted":capture.get("ok",false),"bytes":capture.get("cells",PackedByteArray()).size(),
					"error":capture.get("error","")}
			else:
				var bytes: PackedByteArray = persistence_bridge.call(operation,value.world)
				result = {"accepted":not bytes.is_empty(),"bytes":bytes.size(),"error":persistence_bridge.get_last_error()}
			var after: Dictionary = persistence_observe(value)
			check(not result.accepted and result.bytes==0 and not str(result.error).is_empty(),
				representation+" native-only "+operation+" explicitly refuses incomplete ownership")
			check(before==after,representation+" capture refusal preserves exact custody, resources, occupancy and clocks")
			record.operations.append({"operation":operation,"repeat":repeat,"result":result,"before":before,"after":after})
	persistence_reopen(value,record)


func persistence_replacement_case(representation: String, operation: String) -> void:
	var value: Dictionary = persistence_fixture(representation)
	if not value.valid:
		close(value)
		return
	var token: int = 0
	if operation=="prepared_commit":
		token = persistence_bridge.prepare_liquid_default_demo(value.world,persistence_bridge.default_liquid_policy(),
			{"region":PackedInt32Array([0,0,320,180]),"intent":"exploratory","pacing":"host_paced",
			"simulation_window_enabled":true,"cadence_lod_enabled":false,"liquid_surface_adhesion_enabled":true,
			"maximum_rule_radius":2})
		if not check(token>0,"non-retaining replacement has an actual private prepared candidate"):
			close(value)
			return
	var before: Dictionary = persistence_observe(value)
	var accepted: bool
	match operation:
		"physical_import": accepted = persistence_bridge.import_physical_state(value.world,persistence_bytes)
		"prepared_commit": accepted = persistence_bridge.commit_liquid_world(value.world,token)
		"diagnostic_reset": accepted = value.world.diagnostic_reset({"extent":BOUNDARY_EXTENT,"workbench":true,"workers":2})
		"demo_reset": accepted = value.world.reset_demo_world(false)
	var error: String = value.world.get_last_tick_error() if operation in ["diagnostic_reset","demo_reset"] \
		else persistence_bridge.get_last_error()
	var after: Dictionary = persistence_observe(value)
	var record := {"case":representation+"-"+operation,"representation":representation,"operation":operation,
		"accepted":accepted,"error":error,"prepared_token":token,"before":before,"after":after}
	persistence_records.append(record)
	check(not accepted and not error.is_empty(),"live "+representation+" "+operation+" refuses before owner disposal")
	check(before==after,"replacement refusal preserves exact authority, resources, occupancy and clocks")
	if accepted:
		# On the adverse baseline the native ledger has already disappeared while
		# its RIDs remain. Keep the evidence alive until process disposal instead
		# of pretending an acknowledged cleanup or normal continuation occurred.
		held_fixtures.append(value)
		return
	persistence_reopen(value,record,token)


func run() -> void:
	persistence_bridge = ClassDB.instantiate(&"CyberDemoBridge")
	persistence_native_roundtrip()
	var arm: String = "all"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--persistence-arm="):
			arm = argument.trim_prefix("--persistence-arm=")
	for representation: String in ["full","compact","pending"]:
		if arm in ["all","capture"]:
			persistence_capture_case(representation)
		if arm in ["all","replacement"]:
			for operation: String in ["physical_import","prepared_commit","diagnostic_reset","demo_reset"]:
				persistence_replacement_case(representation,operation)
	var leases: Dictionary = get_meta(&"_cybersand_physics_space_leases_v1",{})
	check(leases.is_empty(),"all accepted fixture cleanup releases its physical-space leases")
	print("MECHANICAL_PERSISTENCE_BOUNDARIES ",JSON.stringify({"schema":"cybersand.mechanical-persistence.actual-engine.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"arm":arm,
		"native_control":persistence_native_control,"records":persistence_records,"remaining_leases":leases.size(),
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),
		"scope":"native-only persistence, live coherent/compact custody refusal, acknowledged retirement and fresh ordinary continuation; not full M5 qualification"}))
	quit(0 if failures.is_empty() else 1)
