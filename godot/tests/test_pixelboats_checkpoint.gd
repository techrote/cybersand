extends SceneTree

# Exact native+driver continuation through the ordinary prepared World API.
# Actor mass/state restoration is covered by the integrated owner save witness.
const Contract = preload("res://scripts/microscenario_contract.gd")
const DAM = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
const SIZE := Vector2i(512,512)
var failures: Array[String] = []
var checks := 0
var bridge: Variant
var checked: Dictionary

func check(value: bool,label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("PIXELBOATS_CHECKPOINT: "+label)
	return value

func options() -> Dictionary:
	return {"workbench_extent":SIZE,"workbench_response":"LA-SELECTIVE",
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(),"bodies":[]},
		"region":PackedInt32Array([0,0,SIZE.x,SIZE.y]),"intent":"exploratory",
		"definition_hash":checked.hash,"initial_bodies":PackedFloat32Array(),
		"workbench_wave_flow":true,"workbench_wave_substeps":2,"workbench_worker_threads":1,
		"cadence_lod_enabled":false,"simulation_window_enabled":true,
		"liquid_surface_adhesion_enabled":true}

func prepare(world: Variant,setup: Dictionary) -> int:
	return int(bridge.prepare_liquid_world(world,
		PackedInt32Array([0,480,512,32,58,0,0,4,480,58,508,0,4,480,58,
			4,280,504,200,3,256,244,56,36,3,248,408,16,72,58]),
		checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array(),bridge.default_liquid_policy(),setup))

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		check(false,"native runtime available")
		quit(1)
		return
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	var source: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var target: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(source.has_method(&"capture_pixelboats_checkpoint"),"exact checkpoint API available"):
		quit(1)
		return
	var setup:=options()
	var token:=prepare(source,setup)
	if not check(token>0 and bridge.commit_liquid_world(source,token),"source prepared / "+str(bridge.get_last_error())):
		quit(1)
		return
	var capability: Dictionary=source.get_wave_flow_status()
	check(capability.get("physical_save_supported",false) and capability.get("pixelboats_checkpoint_supported",false),
		"native CYPS6 and Pixelboats capability reported")
	check(not capability.get("legacy_owner_save_supported",true),"older application-owner Wave save remains separate")
	check(source.set_water_driver({"enabled":true,"region":Rect2i(416,256,8,96),
		"period_ticks":96,"amplitude":6.0,"current":0.25,"restart":true}).accepted,"driver configured")
	for tick: int in 96:
		source.water_driver_before_tick()
		if not check(source.simulation_tick(),"source semantic tick"): break
	var hash_before: String=source.get_physical_state_hash()
	var captured: Dictionary=source.capture_pixelboats_checkpoint()
	if not check(captured.get("ok",false),"capture / "+str(captured.get("error",""))):
		quit(1)
		return
	var capsule: Dictionary=captured.capsule
	check(source.get_physical_state_hash()==hash_before,"capture does not mutate authority")
	check(capsule.completed_tick==96 and capsule.physical_hash==hash_before,"capture binds completed boundary")
	var restore:=options()
	restore.workbench_checkpoint=capsule
	token=prepare(target,restore)
	if not check(token>0 and bridge.commit_liquid_world(target,token),"private restore committed / "+str(bridge.get_last_error())):
		quit(1)
		return
	check(target.get_physical_state_hash()==hash_before,"exact native hash after adoption")
	check(target.get_water_driver().phase_ticks==source.get_water_driver().phase_ticks,"actuator phase retained")
	check(target.get_water_driver().settings==source.get_water_driver().settings,"actuator parameters retained")
	for tick: int in 96:
		source.water_driver_before_tick()
		target.water_driver_before_tick()
		check(source.simulation_tick() and target.simulation_tick(),"paired semantic tick")
		if not check(source.get_physical_state_hash()==target.get_physical_state_hash(),"continued state equality"):
			break
	var retained: String=target.get_physical_state_hash()
	var generation: int=target.get_liquid_policy_session_generation()
	var bad:=restore.duplicate(true)
	var damaged: PackedByteArray=bad.workbench_checkpoint.bytes.duplicate()
	damaged[damaged.size()/2] ^= 1
	bad.workbench_checkpoint.bytes=damaged
	check(prepare(target,bad)==0,"corrupt payload refused before replacement")
	check(target.get_physical_state_hash()==retained and target.get_liquid_policy_session_generation()==generation,
		"corrupt restore preserves existing World")
	bad=restore.duplicate(true)
	bad.workbench_checkpoint.completed_tick+=1
	check(prepare(target,bad)==0,"completed tick mismatch refused")
	check(target.get_physical_state_hash()==retained,"failed private candidate cannot mutate live state")
	print("PIXELBOATS_CHECKPOINT ", "PASS" if failures.is_empty() else "FAIL",
		" checks=",checks," captured_tick=96 resumed_ticks=96 bytes=",capsule.bytes.size(),
		" exact_native_state=true driver_phase_retained=true")
	quit(0 if failures.is_empty() else 1)
