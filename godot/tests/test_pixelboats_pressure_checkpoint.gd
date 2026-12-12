extends "res://tests/test_pixelboats_checkpoint.gd"

# Explicit PF and B2 capsules carry the real host masks missing from their raw
# native streams. Prescribed mechanical samples make exact continuation a
# meaningful requirement; this does not assert identical Rapier trajectories.
var bulk: bool=false

func options() -> Dictionary:
	var value: Dictionary=super.options()
	value.workbench_wave_flow=false
	value.erase("workbench_wave_substeps")
	value.workbench_ballistic=true
	value.workbench_pressure_voyages=true
	value.workbench_pressure_bulk=bulk
	return value

func prepare(world: Variant,setup: Dictionary) -> int:
	var policy: PackedInt32Array=bridge.default_liquid_policy()
	policy[21]=3
	policy[22]=2
	return int(bridge.prepare_liquid_world(world,
		PackedInt32Array([0,480,512,32,58,0,0,4,480,58,508,0,4,480,58,
			4,280,504,200,3,256,244,56,36,3,248,408,16,72,58]),
		checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array(),policy,setup))

func pressure_case() -> void:
	var source: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var target: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var setup:=options()
	var token:=prepare(source,setup)
	if not check(token>0 and bridge.commit_liquid_world(source,token),"pressure source prepared / "+str(bridge.get_last_error())): return
	check(source.get_wave_flow_status().pixelboats_checkpoint_supported,"explicit pressure voyage capability")
	for tick: int in 48:
		check(publish(source,body_sample(tick),true) and source.simulation_tick(),"actual pressure mechanical step before capture")
	var capture: Dictionary=source.capture_pixelboats_checkpoint()
	if not check(capture.get("ok",false),"pressure capture / "+str(capture.get("error",""))): return
	var capsule: Dictionary=capture.capsule
	check(capsule.schema==2 and capsule.physical_format_version==(8 if bulk else 4),"explicit capsule and native pressure law versions")
	check(capsule.host_masks.occupied.size()>0 and capsule.host_masks.roster==PackedInt64Array([1,9001]),"actual occupied mask and owner roster captured")
	check(not capsule.water_driver.settings.enabled,"pressure checkpoint has no Wave actuator")
	var restore:=options()
	restore.workbench_checkpoint=capsule
	token=prepare(target,restore)
	if not check(token>0 and bridge.commit_liquid_world(target,token),"pressure restore committed / "+str(bridge.get_last_error())): return
	check(target.get_physical_state_hash()==capsule.physical_hash and local_mask(target)==local_mask(source),"exact host masks and physical hash restored")
	for serial: int in range(100,132):
		check(publish(target,body_sample(serial),false),"paused restored pressure sample admitted")
		check(target.get_physical_state_hash()==capsule.physical_hash,"paused publication does not wake restored pressure state")
	var again: Dictionary=target.capture_pixelboats_checkpoint()
	check(again.ok and again.capsule.bytes==capsule.bytes and again.capsule.host_masks==capsule.host_masks,"exact raw native bytes and adjunct custody survive paused adoption")
	for tick: int in 64:
		check(publish(source,body_sample(tick+200),true) and publish(target,body_sample(tick+200),true),"paired pressure samples resumed")
		check(source.simulation_tick() and target.simulation_tick(),"paired pressure semantic tick")
		check(source.get_physical_state_hash()==target.get_physical_state_hash(),"identical actual pressure evolution after checkpoint")
	var retained: String=target.get_physical_state_hash()
	var generation: int=target.get_liquid_policy_session_generation()
	for defect: int in 8:
		var bad:=restore.duplicate(true)
		match defect:
			0: bad.workbench_checkpoint.host_masks.roster[1]+=1
			1: bad.workbench_checkpoint.host_masks.occupied[1]=4096
			2: bad.workbench_checkpoint.host_masks.sha256="0".repeat(64)
			3: bad.workbench_checkpoint.pressure_law="wave_flow_v1"
			4: bad.workbench_checkpoint.schema=1
			5: bad.workbench_pressure_voyages=false
			6: bad.workbench_pressure_bulk=not bulk
			7: bad.workbench_checkpoint.water_driver.settings.enabled=true
		check(prepare(target,bad)==0,"foreign mask, law or actuator refused before adoption / "+str(defect))
		check(target.get_physical_state_hash()==retained and target.get_liquid_policy_session_generation()==generation,"refusal preserves retained physical owner / "+str(defect))
	var unadmitted: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	setup.workbench_pressure_voyages=false
	token=prepare(unadmitted,setup)
	check(token>0 and bridge.commit_liquid_world(unadmitted,token),"ordinary pressure owner remains independently constructible")
	check(not unadmitted.capture_pixelboats_checkpoint().ok and not unadmitted.get_wave_flow_status().pixelboats_checkpoint_supported,"unadmitted generic pressure checkpoint remains refused")

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberNativeCellWorld"),"source-matched native runtime available"):
		quit(1);return
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	for law: bool in [false,true]:
		bulk=law
		pressure_case()
	print("PIXELBOATS_PRESSURE_CHECKPOINT: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
