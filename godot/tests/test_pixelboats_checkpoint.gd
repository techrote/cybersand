extends SceneTree

# Exact native+driver continuation through the ordinary prepared World API.
# A real native body also proves paused adoption is an exact no-change boundary.
# Rapier mass/state restoration is covered by the integrated owner save witness.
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

func body_sample(serial: int = 0, center: Vector2 = Vector2(192,300),
		velocity: Vector2 = Vector2.ZERO, angle: float = 0.0) -> Dictionary:
	return {"session":1,"epoch":1,
		"states":PackedFloat64Array([1,center.x,center.y,angle,28,8,
			velocity.x,velocity.y,0,1,serial,70,center.x,center.y,0.6,1.0/60.0,1]),
		"geometry":PackedFloat64Array([0,0,28,8]),
		"bodies":[{"id":1,"instance_id":9001,"generation":1,"first_proxy":1,
			"count":1,"budget":20.0,"gravity":92.0,"external_drive":false}]}

func publish(world: Variant, sample: Dictionary, resolve_overlaps: bool) -> bool:
	return bool(world.prepare_workbench_coupling(sample.states,sample.geometry,
		sample.bodies,sample.session,sample.epoch,resolve_overlaps))

func local_mask(world: Variant) -> PackedInt32Array:
	var result := PackedInt32Array()
	for y: int in range(294,306):
		for x: int in range(176,208):
			result.append(int(world.rigid_body_id_at(x,y)))
	return result

func options() -> Dictionary:
	return {"workbench_extent":SIZE,"workbench_response":"LA-SELECTIVE",
		"workbench_sample":body_sample(),
		"region":PackedInt32Array([0,0,SIZE.x,SIZE.y]),"intent":"exploratory",
		"definition_hash":checked.hash,
		"initial_bodies":PackedFloat32Array([1,192,300,0,28,8,0,0,0,1,0]),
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
	check_delayed_driver(false)
	check_delayed_driver(true)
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
	check(source.rigid_body_id_at(192,300)==1 and source.rigid_body_id_at(177,300)==0,
		"fresh preparation installs the real bounded body mask")
	var initial_hash: String=source.get_physical_state_hash()
	check(publish(source,body_sample(),false),"first paused source sample accepted")
	check(source.get_physical_state_hash()==initial_hash,
		"initial paused adoption preserves the installed mask and native state")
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
	check(target.rigid_body_id_at(192,300)==1,"restored mask belongs to the retained body")
	check(publish(target,body_sample(),false),"first restored paused sample accepted")
	check(target.get_physical_state_hash()==hash_before,
		"first restored paused publication does not wake or reset the native Wave state")
	for serial: int in range(1,33):
		check(publish(target,body_sample(serial),false),"repeated paused sample accepted")
		check(target.get_physical_state_hash()==hash_before,
			"repeated paused samples preserve exact native continuation")
	var unchanged: Dictionary=target.capture_pixelboats_checkpoint()
	check(unchanged.get("ok",false),"paused body checkpoint recaptured")
	if unchanged.get("ok",false):
		check(unchanged.capsule.bytes==capsule.bytes and unchanged.capsule.sha256==capsule.sha256,
			"paused body checkpoint is byte-for-byte identical after sample adoption")
	var paused_result: Dictionary=target.workbench_coupling_results()
	check(paused_result.get("valid",false) and paused_result.get("active_bodies",0)==1 and
		paused_result.get("active_proxies",0)==1 and paused_result.get("rows",[]).size()==1,
		"unchanged pause still publishes a valid owner result")
	if paused_result.get("rows",[]).size()==1:
		check(paused_result.rows[0].sample==32 and paused_result.rows[0].contacts==0,
			"paused owner serial advances without stale contact observations")
	check(target.get_water_driver().phase_ticks==source.get_water_driver().phase_ticks,"actuator phase retained")
	check(target.get_water_driver().settings==source.get_water_driver().settings,"actuator parameters retained")
	for tick: int in 96:
		check(publish(source,body_sample(100+tick),true) and
			publish(target,body_sample(100+tick),true),"paired ordinary body coupling resumed")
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
	# Counterexamples: a changed physical state must retain the ordinary wake
	# path even when its integer raster coverage happens to be identical.
	var same_mask: PackedInt32Array=local_mask(source)
	var before_change: String=source.get_physical_state_hash()
	check(publish(source,body_sample(500,Vector2(192.125,300)),false),
		"paused subpixel translation accepted")
	check(local_mask(source)==same_mask,"subpixel counterexample has identical integer coverage")
	check(source.get_physical_state_hash()!=before_change,
		"subpixel physical change still wakes the coupled World")
	var moved_hash: String=source.get_physical_state_hash()
	check(publish(source,body_sample(501,Vector2(192.125,300)),false),
		"unchanged translated body accepted")
	check(source.get_physical_state_hash()==moved_hash,
		"translated body becomes an exact paused no-op after its change")
	check(source.simulation_tick(),"counterexample settles one native boundary")
	before_change=source.get_physical_state_hash()
	check(publish(source,body_sample(502,Vector2(192.125,300),Vector2(2,0)),false),
		"paused velocity change accepted")
	check(local_mask(source)==same_mask,"velocity counterexample retains identical raster")
	check(source.get_physical_state_hash()!=before_change,
		"velocity change is not mistaken for an unchanged physical sample")
	check(source.simulation_tick(),"rotation counterexample settles one native boundary")
	before_change=source.get_physical_state_hash()
	check(publish(source,body_sample(503,Vector2(192.125,300),Vector2(2,0),0.0001),false),
		"paused subpixel rotation accepted")
	check(local_mask(source)==same_mask,"rotation counterexample retains identical raster")
	check(source.get_physical_state_hash()!=before_change,
		"subpixel rotation still takes the normal mask wake path")
	var rejected:=body_sample(504,Vector2(192.125,300),Vector2(2,0),0.0001)
	rejected.bodies[0].instance_id=9002
	var before_reject: String=source.get_physical_state_hash()
	check(not publish(source,rejected,false),"owner roster replacement remains refused")
	check(source.get_physical_state_hash()==before_reject,"rejected owner cannot mutate the World")
	# New material beneath a stationary hull must still be processed on Play.
	check(source.water_experiment_erase_rect(Vector2i(174,284),Vector2i(38,34)),
		"prepare bounded empty contact neighborhood")
	# Native edits correctly refuse nonempty writes beneath a body. Move aside,
	# author Water in a free cell, then cover it through the normal paused pose
	# path. The final unchanged pause must not consume that material interaction.
	check(publish(source,body_sample(505,Vector2(240.125,300),Vector2(2,0),0.0001),false),
		"paused hull moves aside for an authorized material edit")
	check(source.rigid_body_id_at(192,297)==0,"Water edit target is genuinely unmasked")
	check(source.water_experiment_fill_rect(Vector2i(192,297),Vector2i.ONE,255,0),
		"inject actual Water at an unmasked authored location")
	check(publish(source,body_sample(506,Vector2(192.125,300),Vector2(2,0),0.0001),false),
		"paused hull returns over authored Water without resolving contact")
	check(source.rigid_body_id_at(192,297)==1 and source.stored_material_at(192,297)==3,
		"new Water really intersects the stationary native mask")
	var before_material_resume: String=source.get_physical_state_hash()
	check(publish(source,body_sample(507,Vector2(192.125,300),Vector2(2,0),0.0001),false),
		"unchanged paused hull over new Water remains accepted")
	check(source.get_physical_state_hash()==before_material_resume and source.stored_material_at(192,297)==3,
		"unchanged pause preserves the pending real material interaction")
	check(publish(source,body_sample(508,Vector2(192.125,300),Vector2(2,0),0.0001),true),
		"ordinary resumed coupling processes changed material")
	var resumed_result: Dictionary=source.workbench_coupling_results()
	check(resumed_result.get("valid",false) and resumed_result.get("rows",[]).size()==1,
		"resumed material contact result is valid")
	if resumed_result.get("rows",[]).size()==1:
		check(resumed_result.rows[0].contacts>0 and resumed_result.rows[0].displaced>0,
			"stationary hull still observes and displaces newly injected Water")
	check(source.stored_material_at(192,297)==0,
		"resumed material interaction removes the original overlap")
	print("PIXELBOATS_CHECKPOINT ", "PASS" if failures.is_empty() else "FAIL",
		" checks=",checks," captured_tick=96 resumed_ticks=96 bytes=",capsule.bytes.size(),
		" exact_native_state=true driver_phase_retained=true",
		" paused_body_publications=33 body_counterexamples=3 resumed_material_interaction=true")
	quit(0 if failures.is_empty() else 1)


# A never-configured driver starts its clock on the first command. A disabled
# driver that has already been configured retains its phase across restoration.
func check_delayed_driver(configured: bool) -> void:
	var source: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var target: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var token := prepare(source, options())
	if not check(token > 0 and bridge.commit_liquid_world(source, token), "delayed source prepared"): return
	if configured:
		check(source.set_water_driver({"enabled":false}).accepted, "explicit disabled driver accepted")
	for i in 12:
		if not check(source.simulation_tick(), "pre-save tick"): return
	var saved: Dictionary = source.capture_pixelboats_checkpoint()
	if not check(saved.get("ok", false), "capture before first enable"): return
	var restore := options()
	restore.workbench_checkpoint = saved.capsule
	check(saved.capsule.get("driver_configured") == configured, "driver configuration marker")
	token = prepare(target, restore)
	if not check(token > 0 and bridge.commit_liquid_world(target, token), "delayed restore committed"): return
	var generation: int = target.get_liquid_policy_session_generation()
	for malformed in [0, "false", null]:
		var bad := restore.duplicate(true)
		bad.workbench_checkpoint.driver_configured = malformed
		check(prepare(target, bad) == 0, "non-boolean configuration marker refused")
	var inconsistent := restore.duplicate(true)
	inconsistent.workbench_checkpoint.driver_configured = false
	inconsistent.workbench_checkpoint.water_driver.settings.enabled = true
	check(prepare(target, inconsistent) == 0, "unconfigured marker cannot erase settings")
	check(target.get_liquid_policy_session_generation() == generation, "failed adoption preserves generation")
	for i in 24:
		if not check(source.simulation_tick() and target.simulation_tick(), "delay before enable"): return
	check(source.get_physical_state_hash() == target.get_physical_state_hash(), "same world before enable")
	var command := {"enabled":true, "region":Rect2i(416,256,8,96), "period_ticks":96, "amplitude":6.0, "current":0.25}
	check(source.set_water_driver(command).accepted and target.set_water_driver(command).accepted, "enable without restart")
	var expected := 36 if configured else 0
	check(source.get_water_driver().phase_ticks == expected and target.get_water_driver().phase_ticks == expected,
		"first enable respects previous configuration")
	for i in 12:
		source.water_driver_before_tick()
		target.water_driver_before_tick()
		if not check(source.simulation_tick() and target.simulation_tick(), "after enable"): return
		if not check(source.get_physical_state_hash() == target.get_physical_state_hash(), "delayed driver continuation"): return
	var legacy := restore.duplicate(true)
	legacy.workbench_checkpoint.erase("driver_configured")
	token = prepare(target, legacy)
	if not check(token > 0 and bridge.commit_liquid_world(target, token), "legacy capsule admitted"): return
	check(target.simulation_tick() and target.get_water_driver().phase_ticks == (13 if configured else 1),
		"legacy capsule preserves historical configured interpretation")
