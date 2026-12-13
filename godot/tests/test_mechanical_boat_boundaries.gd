extends "res://tests/test_mechanical_persistence_boundaries.gd"

## The boat value API must preserve the shared mechanical ownership boundary.
## Wet reservoir values come from actual native withdrawal. Their paired World
## checkpoint must remain usable while an unpaired public restore is refused.
const BOAT_CONTRACT = preload("res://scripts/microscenario_contract.gd")
const BOAT_DAM := "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
var boat_checked: Dictionary
var boat_records: Array[Dictionary] = []
var boat_native_control: Dictionary = {}
var boat_native_lease_control: Dictionary = {}
var boat_pressure_schema_controls: Array[Dictionary] = []


func boat_sample(serial: int = 0) -> Dictionary:
	return {"session":1,"epoch":1,
		"states":PackedFloat64Array([1,192,300,0,40,12,0,0,0,3.5,serial,480,192,300,0.4,1.0/60.0,1]),
		"geometry":PackedFloat64Array([0,0,40,12]),
		"bodies":[{"id":1,"instance_id":9001,"generation":1,"first_proxy":1,"count":1,
			"budget":20.0,"gravity":156.0,"external_drive":false,"dynamic_mass":true,
			"hydromechanical_com_offset":Vector2.ZERO,
			"hydromechanics":{"density":0.02,"drag":1.0,"slam":1.0},
			"hydromechanical_probe":Vector2(-23,3),
			"pixelboat_flood":{"version":1,"valve_mask":1,"bilge":false,
				"ingress_per_second":32.0,"bilge_per_second":64.0}}]}


func boat_options() -> Dictionary:
	return {"workbench_extent":BOUNDARY_EXTENT,"workbench_response":"LA-SELECTIVE",
		"workbench_sample":boat_sample(),"region":PackedInt32Array([0,0,512,512]),
		"intent":"exploratory","definition_hash":boat_checked.hash,
		"initial_bodies":PackedFloat32Array([1,192,300,0,40,12,0,0,0,3.5,0]),
		"workbench_wave_flow":true,"workbench_wave_substeps":2,"workbench_worker_threads":1,
		"cadence_lod_enabled":false,"simulation_window_enabled":true,
		"liquid_surface_adhesion_enabled":true}


func boat_prepare(world: Object, options: Dictionary) -> int:
	return persistence_bridge.prepare_liquid_world(world,
		PackedInt32Array([0,480,512,32,58,0,0,4,480,58,508,0,4,480,58,4,280,504,200,3]),
		boat_checked.transport.packed,PackedInt32Array(boat_checked.definition.water_semantics),
		PackedInt32Array(),persistence_bridge.default_liquid_policy(),options)


func boat_publish(world: Object, serial: int) -> bool:
	var sample: Dictionary = boat_sample(serial)
	return world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,
		sample.session,sample.epoch,false)


func boat_native_observe(world: Object) -> Dictionary:
	return {"hash":world.get_physical_state_hash(),"tick":world.get_tick_index(),
		"generation":world.get_liquid_policy_session_generation(),
		"external_quantity":int(world.get_wave_flow_status().water_quantity),
		"flooding":world.get_pixelboat_flooding_state()}


func boat_native_roundtrip() -> void:
	boat_checked = BOAT_CONTRACT.validate(BOAT_CONTRACT.parse(FileAccess.get_file_as_string(BOAT_DAM)).definition)
	var source: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var target: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	for world: Object in [source,target]:
		var token: int = boat_prepare(world,boat_options())
		if not check(token>0 and persistence_bridge.commit_liquid_world(world,token),
			"actual Wave boat native fixture prepared: "+str(persistence_bridge.get_last_error())):
			return
	var initial: Dictionary = boat_native_observe(source)
	check(initial.flooding.quantity==0 and initial.flooding.owners.size()==1,
		"source starts with one actual dry compartment owner")
	var dry: Dictionary = target.get_pixelboat_flooding_state()
	var dry_before: Dictionary = boat_native_observe(target)
	var dry_result: Dictionary = target.restore_pixelboat_flooding_state(dry)
	var dry_after: Dictionary = boat_native_observe(target)
	check(dry_result.get("accepted",false) and dry_before==dry_after,
		"exact current dry compartment initialization remains supported without mutation")
	for serial: int in range(1,4):
		check(boat_publish(source,serial) and source.simulation_tick(),"actual native inlet transfers at a completed tick")
	var wet: Dictionary = source.get_pixelboat_flooding_state()
	var source_wet: Dictionary = boat_native_observe(source)
	check(wet.quantity>0 and initial.external_quantity==source_wet.external_quantity+wet.quantity,
		"nonzero reservoir is actual Water withdrawn from the native World")
	var before: Dictionary = boat_native_observe(target)
	var refused: Dictionary = target.restore_pixelboat_flooding_state(wet)
	var after: Dictionary = boat_native_observe(target)
	check(not refused.get("accepted",true) and not str(refused.get("refusal","")).is_empty(),
		"unpaired foreign nonzero reservoir is explicitly refused")
	check(before==after,"unpaired restore preserves actual target World and compartment ledger")
	var captured: Dictionary = source.capture_pixelboats_checkpoint()
	var source_after_capture: Dictionary = boat_native_observe(source)
	if not check(captured.get("ok",false),"paired wet native checkpoint captures: "+str(captured.get("error",""))):
		return
	check(source_wet==source_after_capture,"paired capture preserves both actual owners")
	var capsule: Dictionary = captured.capsule
	var options: Dictionary = boat_options()
	options.workbench_checkpoint = capsule
	var token: int = boat_prepare(target,options)
	var restored: bool = token>0 and persistence_bridge.commit_liquid_world(target,token)
	check(restored,"paired nonzero reservoir and native checkpoint reopen: "+str(persistence_bridge.get_last_error()))
	var adopted: Dictionary = boat_native_observe(target)
	check(adopted.hash==source_wet.hash and adopted.tick==source_wet.tick,
		"paired checkpoint reopens the exact native frontier")
	check(adopted.flooding.quantity==wet.quantity and adopted.flooding.owners[0].cells==wet.owners[0].cells,
		"paired checkpoint restores exact nonzero compartment cells")
	# Older voyages lack per-mechanism counters. Migration must occur only
	# beside the matching native World, retaining known totals as legacy custody.
	var migrated: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var legacy_capsule: Dictionary = capsule.duplicate(true)
	for owner: Dictionary in legacy_capsule.flooding.owners:
		owner.erase("transfer_ledger")
		owner.erase("tank_credit")
	var legacy_options: Dictionary = boat_options()
	legacy_options.workbench_checkpoint = legacy_capsule
	var legacy_token: int = boat_prepare(migrated,legacy_options)
	var migrated_ok: bool = legacy_token>0 and persistence_bridge.commit_liquid_world(migrated,legacy_token)
	check(migrated_ok,"paired legacy reservoir migration admits its matching actual native state")
	if migrated_ok:
		var legacy_observed: Dictionary = boat_native_observe(migrated)
		var original_owner: Dictionary = wet.owners[0]
		var legacy_owner: Dictionary = legacy_observed.flooding.owners[0]
		check(legacy_observed.hash==source_wet.hash and legacy_observed.flooding.quantity==wet.quantity
			and legacy_owner.cells==original_owner.cells,
			"paired legacy migration preserves exact native and reservoir authority")
		check(legacy_owner.transfer_ledger.legacy_ingress==original_owner.cumulative_ingress
			and legacy_owner.transfer_ledger.legacy_discharge==original_owner.cumulative_discharge,
			"legacy migration preserves known transfer totals without inventing mechanisms")
		for mechanism: String in legacy_owner.transfer_ledger:
			if mechanism in ["version","legacy_ingress","legacy_discharge"]: continue
			check(legacy_owner.transfer_ledger[mechanism]==0,"legacy migration leaves unknown mechanism empty / "+mechanism)
	var continuation: Array[Dictionary] = []
	for serial: int in range(100,104):
		var advanced: bool = boat_publish(source,serial) and boat_publish(target,serial) \
			and source.simulation_tick() and target.simulation_tick()
		var a: Dictionary = boat_native_observe(source)
		var b: Dictionary = boat_native_observe(target)
		check(advanced and a.hash==b.hash and a.flooding.quantity==b.flooding.quantity
			and a.flooding.owners[0].cells==b.flooding.owners[0].cells,
			"paired native and reservoir custody continue exactly")
		check(a.external_quantity+a.flooding.quantity==initial.external_quantity
			and b.external_quantity+b.flooding.quantity==initial.external_quantity,
			"continued World and reservoir quantities conserve their common source")
		if migrated_ok:
			var legacy_advanced: bool = boat_publish(migrated,serial) and migrated.simulation_tick()
			var legacy_observed: Dictionary = boat_native_observe(migrated)
			check(legacy_advanced and legacy_observed.hash==a.hash
				and legacy_observed.flooding.quantity==a.flooding.quantity
				and legacy_observed.flooding.owners[0].cells==a.flooding.owners[0].cells,
				"paired legacy native and reservoir trajectories continue exactly")
		continuation.append({"advanced":advanced,"source":a,"restored":b})
	boat_native_control = {"initial":initial,"dry_before":dry_before,"dry_result":dry_result,
		"dry_after":dry_after,"source_wet":source_wet,"before":before,"refusal":refused,"after":after,
		"source_after_capture":source_after_capture,"capture_ok":captured.get("ok",false),
		"capture_error":captured.get("error",""),"bytes":capsule.bytes.size(),
		"format":capsule.physical_format_version,"hash_version":capsule.physical_hash_version,
		"restored":restored,"adopted":adopted,"continuation":continuation}


func boat_owner_observe(value: Dictionary) -> Dictionary:
	var observed: Dictionary = persistence_observe(value)
	observed["driver"] = value.world.get_water_driver()
	observed["flooding"] = value.world.get_pixelboat_flooding_state()
	observed["boat_checkpoint_supported"] = value.world.get_wave_flow_status().get("pixelboats_checkpoint_supported",true)
	return observed


func boat_owner_case(representation: String) -> void:
	var value: Dictionary = persistence_fixture(representation)
	if not value.valid:
		close(value)
		return
	var record := {"case":representation+"-boat-boundary","representation":representation,"operations":[]}
	boat_records.append(record)
	for operation: String in ["checkpoint_capture","direct_flood_restore","water_driver_settings","water_driver_before_tick"]:
		var before: Dictionary = boat_owner_observe(value)
		var result: Dictionary
		if operation=="checkpoint_capture":
			var capture: Dictionary = value.world.capture_pixelboats_checkpoint()
			result = {"accepted":capture.get("ok",false),"bytes":capture.get("capsule",{}).get("bytes",PackedByteArray()).size(),
				"error":capture.get("error","")}
		elif operation=="direct_flood_restore":
			result = value.world.restore_pixelboat_flooding_state(value.world.get_pixelboat_flooding_state())
		elif operation=="water_driver_settings":
			result = value.world.set_water_driver({"enabled":false})
		else:
			value.world.water_driver_before_tick()
			result = {"void_operation":true}
		var after: Dictionary = boat_owner_observe(value)
		check(before==after,operation+" preserves actual "+representation+" World, material, physical resources and clocks")
		check(not after.boat_checkpoint_supported,"capability truthfully excludes live mechanical ownership")
		if operation!="water_driver_before_tick":
			check(not result.get("accepted",true) and not str(result.get("error",result.get("refusal",""))).is_empty(),
				operation+" explicitly refuses live "+representation+" custody")
		record.operations.append({"operation":operation,"before":before,"after":after,"result":result})
	persistence_reopen(value,record)


func boat_native_lease_case() -> void:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world.diagnostic_reset({"extent":BOUNDARY_EXTENT,"workbench":true,"wave_flow":true,"workers":1}),
		"native-only Wave lease control constructed"):
		return
	var available: Dictionary = world.capture_pixelboats_checkpoint()
	check(available.get("ok",false),"unbound native-only Wave checkpoint is actually supported")
	var bound: Dictionary = world.mechanical_owner_bind({"generation":31})
	check(bound.get("accepted",false),"native-only shared mechanical lease actually bound")
	var before := {"hash":world.get_physical_state_hash(),"tick":world.get_tick_index(),
		"generation":world.get_liquid_policy_session_generation(),"lease":world.mechanical_interval_status(),
		"attached":world.object_shard_status().get("attached",true),"driver":world.get_water_driver(),
		"flooding":world.get_pixelboat_flooding_state()}
	var capture: Dictionary = world.capture_pixelboats_checkpoint()
	var flood: Dictionary = world.restore_pixelboat_flooding_state(world.get_pixelboat_flooding_state())
	var driver: Dictionary = world.set_water_driver({"enabled":false})
	world.water_driver_before_tick()
	var after := {"hash":world.get_physical_state_hash(),"tick":world.get_tick_index(),
		"generation":world.get_liquid_policy_session_generation(),"lease":world.mechanical_interval_status(),
		"attached":world.object_shard_status().get("attached",true),"driver":world.get_water_driver(),
		"flooding":world.get_pixelboat_flooding_state()}
	var supported: bool = world.get_wave_flow_status().get("pixelboats_checkpoint_supported",true)
	check(before==after and before.lease.get("owner_bound",false) and not before.attached,
		"boat operations preserve the actual native-only lease without a coherent owner")
	check(not capture.get("ok",true) and not str(capture.get("error","")).is_empty()
		and not flood.get("accepted",true) and not driver.get("accepted",true) and not supported,
		"native-only mechanical lease receives explicit boat custody refusals")
	var retired: Dictionary = world.mechanical_owner_retire({"generation":31})
	var reset: bool = world.diagnostic_reset({"extent":BOUNDARY_EXTENT,"workbench":true,"workers":1})
	var advanced: bool = reset and world.simulation_tick()
	check(retired.get("accepted",false) and advanced,"native-only lease retirement permits a fresh ordinary World")
	boat_native_lease_control = {"unbound_capture_ok":available.get("ok",false),"bound":bound,
		"before":before,"after":after,"capture_ok":capture.get("ok",true),
		"capture_error":capture.get("error",""),"capture_bytes":capture.get("capsule",{}).get("bytes",PackedByteArray()).size(),
		"flood":flood,"driver":driver,"checkpoint_supported":supported,
		"retired":retired,"reset":reset,"advanced":advanced}


func boat_pressure_prepare(world: Object, options: Dictionary) -> int:
	var policy: PackedInt32Array = persistence_bridge.default_liquid_policy()
	policy[21] = 3
	policy[22] = 2
	return persistence_bridge.prepare_liquid_world(world,
		PackedInt32Array([0,480,512,32,58,0,0,4,480,58,508,0,4,480,58,4,280,504,200,3]),
		boat_checked.transport.packed,PackedInt32Array(boat_checked.definition.water_semantics),
		PackedInt32Array(),policy,options)


func boat_empty_mask_observe(world: Object) -> Dictionary:
	return {"hash":world.get_physical_state_hash(),"tick":world.get_tick_index(),
		"generation":world.get_liquid_policy_session_generation(),
		"mask_reserved":world.workbench_coupling_results().get("native_mask_reserved",-1),
		"external_quantity":int(world.get_wave_flow_status().water_quantity),
		"flooding":world.get_pixelboat_flooding_state()}


func boat_pressure_schema_case(bulk: bool) -> void:
	var source: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var target: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var options: Dictionary = boat_options()
	options.workbench_wave_flow = false
	options.erase("workbench_wave_substeps")
	options.workbench_ballistic = true
	options.workbench_pressure_voyages = true
	options.workbench_pressure_bulk = bulk
	options.workbench_sample = {"session":1,"epoch":1,"states":PackedFloat64Array(),
		"geometry":PackedFloat64Array(),"bodies":[]}
	options.initial_bodies = PackedFloat32Array()
	var token: int = boat_pressure_prepare(source,options)
	if not check(token>0 and persistence_bridge.commit_liquid_world(source,token),
		"genuine empty-mask pressure source prepared"):
		return
	var captured: Dictionary = source.capture_pixelboats_checkpoint()
	if not check(captured.get("ok",false),"genuine empty-mask pressure capsule captures"):
		return
	var capsule: Dictionary = captured.capsule
	check(capsule.schema==2 and capsule.physical_format_version==4 and capsule.physical_hash_version==4
		and capsule.host_masks.occupied.is_empty(),"actual pressure capsule has its own schema and an empty occupied mask")
	var valid: Dictionary = options.duplicate(true)
	valid.workbench_checkpoint = capsule
	token = boat_pressure_prepare(target,valid)
	var restored: bool = token>0 and persistence_bridge.commit_liquid_world(target,token)
	check(restored,"legitimate empty-mask pressure checkpoint remains supported")
	var before: Dictionary = boat_empty_mask_observe(target)
	check(before.hash==source.get_physical_state_hash() and before.mask_reserved==512*512,
		"legitimate pressure restore preserves native state and actual mask reservation")
	var bad: Dictionary = valid.duplicate(true)
	bad.workbench_checkpoint.schema = 1
	var bad_token: int = boat_pressure_prepare(target,bad)
	var refusal: String = persistence_bridge.get_last_error()
	# If an uncorrected implementation admits the candidate, expose the actual
	# lost reservation in this isolated World instead of hiding it behind exit0.
	var committed: bool = bad_token>0 and persistence_bridge.commit_liquid_world(target,bad_token)
	var after: Dictionary = boat_empty_mask_observe(target)
	check(bad_token==0 and not committed and not refusal.is_empty(),
		"pressure schema2 capsule relabelled as Wave schema1 refuses before adoption")
	check(before==after,"schema refusal preserves hash, clock, generation, mask capacity and Water custody")
	var advanced: bool = target.simulation_tick()
	var after_tick: Dictionary = boat_empty_mask_observe(target)
	check(advanced and after_tick.tick==before.tick+1 and after_tick.mask_reserved==512*512,
		"refused schema change leaves the ordinary pressure World usable")
	boat_pressure_schema_controls.append({"law":"bulk" if bulk else "pressure",
		"source_schema":capsule.schema,"source_format":capsule.physical_format_version,
		"source_hash_version":capsule.physical_hash_version,"occupied_entries":capsule.host_masks.occupied.size(),
		"valid_restored":restored,"changed_schema":bad.workbench_checkpoint.schema,
		"bad_token":bad_token,"committed":committed,"refusal":refusal,"before":before,"after":after,
		"advanced":advanced,"after_tick":after_tick})


func run() -> void:
	persistence_bridge = ClassDB.instantiate(&"CyberDemoBridge")
	var probe: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(probe.has_method(&"capture_pixelboats_checkpoint") and probe.has_method(&"restore_pixelboat_flooding_state")
		and probe.has_method(&"set_water_driver"),"source-matched shared boat native APIs available"):
		quit(1)
		return
	var ordinary: Object = persistence_native_world()
	persistence_bytes = persistence_bridge.export_physical_state(ordinary)
	check(not persistence_bytes.is_empty(),"ordinary native reopening payload available")
	boat_native_roundtrip()
	boat_native_lease_case()
	for bulk: bool in [false,true]:
		boat_pressure_schema_case(bulk)
	for representation: String in ["full","compact","pending"]:
		boat_owner_case(representation)
	var leases: Dictionary = get_meta(&"_cybersand_physics_space_leases_v1",{})
	check(leases.is_empty(),"all actual mechanical boat-boundary physical leases retired")
	print("MECHANICAL_BOAT_BOUNDARIES ",JSON.stringify({"schema":"cybersand.mechanical-boat-boundaries.actual-engine.v2",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":boat_records,
		"native_control":boat_native_control,"native_lease_control":boat_native_lease_control,"remaining_leases":leases.size(),
		"pressure_schema_controls":boat_pressure_schema_controls,
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),
		"scope":"shared mechanical resource isolation and paired native/reservoir custody; prescribed native boat, not free Rapier voyage or full M5 qualification"}))
	quit(0 if failures.is_empty() else 1)
