extends SceneTree
# Full-owner flooding witness: ordinary Workbench, real Rapier body mass,
# actual native Water ingress/bilge, normal keyboard weight and anchor actions.
const Config = preload("res://scripts/pixelboats_config.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool:
		return DisplayServer.get_name()=="headless" or super._actor_window_has_focus()
var host: Control
var ui: Control
var rig: Variant
var failures: Array[String] = []
var checks := 0
var phases: Array[Dictionary] = []
var start_usec := 0
var keys: Dictionary = {}
var completed_native_ticks := 0
var completed_physical_ticks := 0
func _initialize() -> void:
	start_usec=Time.get_ticks_usec()
	run.call_deferred()
func check(ok: bool,label: String) -> bool:
	checks+=1
	if not ok:
		failures.append(label)
		push_error("PIXELBOATS FLOODING WORKBENCH: "+label)
	return ok
func native_tick() -> int:
	return int(host.latest_snapshot.tick_index) if host!=null and host.latest_snapshot!=null else -1
func physics_tick() -> int:
	return int(host.physical_actor_session.tick) if host!=null and host.physical_actor_session!=null else -1
func installed() -> bool:
	return ui!=null and not ui.applied.is_empty() and not ui.busy() and host.pending_microscenario_apply.is_empty() and not ui.pixelboats.pending()
func until(predicate: Callable,label: String) -> bool:
	var deadline := Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<deadline:
		if bool(predicate.call()): return true
		if host!=null and host.simulation_worker!=null and host.simulation_worker.has_failed(): break
		await process_frame
	return check(false,label+" / "+str(ui.message if ui!=null else "startup"))
func key(code: Key,pressed: bool) -> void:
	if bool(keys.get(code,false))==pressed: return
	keys[code]=pressed
	var event := InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
func release_keys() -> void:
	for code: Key in [KEY_W,KEY_CTRL,KEY_SPACE,KEY_SHIFT,KEY_X,KEY_V,KEY_F]: key(code,false)
func advance(label: String,ticks: int) -> bool:
	var begin_native := native_tick()
	var begin_physics := physics_tick()
	var begin := Time.get_ticks_usec()
	var ok := await until(func() -> bool: return native_tick()>=begin_native+maxi(1,ticks-1) and physics_tick()>=begin_physics+ticks,label)
	var body: Dictionary = ui.body_state(1)
	var state: Dictionary = rig.pixelboat_state()
	phases.append({"label":label,"native_ticks":native_tick()-begin_native,"physical_ticks":physics_tick()-begin_physics,
		"elapsed_usec":Time.get_ticks_usec()-begin,"body":body,"mechanics":state,"body_count":host.physical_actor_session.bodies().size()})
	if not ok: return false
	check(Vector2(body.get("position",Vector2.INF)).is_finite() and Vector2(body.get("linear_velocity",Vector2.INF)).is_finite(),"finite motion "+label)
	check(is_finite(float(body.get("mass",NAN))) and float(body.get("mass",0))>0,"positive finite real mass "+label)
	check(str(ui.actor_observation(1).get("fault","")).is_empty(),"no actor fault "+label)
	check(str(host.tower_context.get("workbench_refusal","")).is_empty(),"native coupling accepted "+label)
	return true
func pulse(code: Key) -> void:
	key(code,true)
	var tick := physics_tick()
	await until(func() -> bool: return physics_tick()>=tick+2,"keyboard edge consumed")
	key(code,false)

func paused_capsule(label: String) -> Dictionary:
	# The live World stays on its worker. This is the same finite read-only
	# capture token used by ordinary Save voyage, with no file or owner swap.
	var worker: Variant = host.simulation_worker
	var request: Dictionary = worker.pixelboats_checkpoint_request(int(host.last_uploaded_world_generation))
	if not check(bool(request.get("ok",false)),label+" native capture admitted / "+str(request.get("reason",""))): return {}
	var token := int(request.token)
	var result := {"value":{}}
	var ready := await until(func() -> bool:
		result.value = worker.pixelboats_checkpoint_poll(token)
		return not result.value.is_empty(),label+" native capture completes")
	var finished: Dictionary = worker.pixelboats_checkpoint_finish(token)
	check(bool(finished.get("ok",false)),label+" capture token retired")
	if not ready or not check(bool(result.value.get("ok",false)),label+" native capture accepted / "+str(result.value.get("error",""))): return {}
	return result.value.get("capsule",{})

func wet_water_apply_refusal() -> bool:
	if not check(ui.toggle_pause(),"pause before wet Water Apply"): return false
	var pause_serial := int(host.simulation_worker.workbench_pause_request_serial())
	if not await until(func() -> bool: return host.latest_snapshot.paused \
			and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=pause_serial \
			and host.physical_actor_session._suspended,"both owners acknowledge wet Apply pause"): return false
	var before := await paused_capsule("before wet Apply")
	if before.is_empty(): return false
	var before_tick := native_tick()
	var before_physics := physics_tick()
	var generation := int(host.last_uploaded_world_generation)
	var mass := float(ui.body_state(1).mass)
	var owned := int(rig.pixelboat_state().get("flooding",{}).get("quantity",0))
	var rounds := int(host.tower_context.get("wave_flow",{}).get("substeps",-1))
	var field: SpinBox = ui.water_spray._wave_fields.workbench_wave_substeps
	field.value = rounds+1 if rounds<8 else rounds-1
	check(not ui.water_spray._apply_wave(),"ordinary Water Apply refuses owned compartment Water")
	check(str(ui.message).contains("Bilge"),"wet Water Apply gives the actual custody recovery route")
	for frame: int in 4: await process_frame
	var after := await paused_capsule("after wet Apply")
	if after.is_empty(): return false
	check(after.physical_hash == before.physical_hash and after.flooding == before.flooding,
		"refused Water Apply preserves exact native physical hash and compartment custody")
	check(native_tick()==before_tick and physics_tick()==before_physics and int(host.last_uploaded_world_generation)==generation,
		"refused Water Apply advances neither clock nor owner generation")
	check(is_equal_approx(float(ui.body_state(1).mass),mass) \
			and int(rig.pixelboat_state().get("flooding",{}).get("quantity",-1))==owned,
		"refused Water Apply preserves actual inertial mass and owned Water")
	check(int(host.tower_context.get("wave_flow",{}).get("substeps",-2))==rounds,
		"staged tuning is not reported as applied native tuning after refusal")
	phases.append({"label":"wet Water Apply custody refusal","physical_hash_before":before.physical_hash,
		"physical_hash_after":after.physical_hash,"native_tick":before_tick,"physical_tick":before_physics,
		"world_generation":generation,"owned_water":owned,"body_mass":mass})
	field.value = rounds
	return check(ui.toggle_pause(),"resume the same wet vessel after Water Apply refusal")

func dry_water_apply() -> bool:
	var generation := int(host.last_uploaded_world_generation)
	var before: Dictionary = host.tower_context.get("wave_flow",{}).duplicate(true)
	var dry_mass := float(ui.body_state(1).mass)
	var target := int(before.get("substeps",2))+1
	if target>8: target=1
	ui.water_spray._wave_fields.workbench_wave_substeps.value = target
	if not check(ui.water_spray._apply_wave(),"ordinary retained Water Apply admitted after real bilge discharge"): return false
	if not await until(func() -> bool: return installed() and int(host.last_uploaded_world_generation)!=generation,
			"dry retained Water tuning and vessel owners acknowledged"): return false
	rig=ui.pixelboats.selected_rig()
	var actual: Dictionary = host.tower_context.get("wave_flow",{})
	check(int(actual.get("substeps",-1))==target and str(ui.applied.pixelboats.solver)=="wave",
		"dry Water Apply publishes actual native tuning and coherent boat solver metadata")
	check(int(actual.get("water_quantity",-1))==int(before.get("water_quantity",-2)),
		"dry Water Apply retains the actual external Water quantity")
	# Prepared replacement is deliberately paused. A new rig has not yet
	# consumed a completed mechanical response, so its optional flooding
	# observation may still be absent. Inspect actual worker-owned custody at
	# this boundary; an absent presentation receipt is not a Water quantity.
	var capsule := await paused_capsule("after dry Apply")
	if capsule.is_empty(): return false
	var flooding: Dictionary = capsule.get("flooding",{})
	var owners: Array = flooding.get("owners",[])
	check(int(flooding.get("quantity",-1))==0 and owners.size()==1 \
			and int(owners[0].get("instance_id",-1))==1 and int(owners[0].get("quantity",-1))==0,
		"dry Water Apply does not reintroduce compartment Water in authoritative native custody")
	check(int(flooding.get("generation",-1))==int(actual.get("session_generation",-2)),
		"dry compartment custody belongs to the newly accepted native owner")
	check(rig!=null and is_equal_approx(float(ui.body_state(1).mass),dry_mass),
		"dry Water Apply preserves the actual dry inertial mass")
	phases.append({"label":"dry retained Water Apply","native_tick":native_tick(),
		"physical_tick":physics_tick(),"world_generation":int(host.last_uploaded_world_generation),
		"native_substeps":int(actual.get("substeps",-1)),"owned_water":flooding.get("quantity",-1),
		"body_mass":ui.body_state(1).mass,"flooding":flooding,
		"rig_observation_available":not rig.pixelboat_state().get("flooding",{}).is_empty()})
	return true

func run() -> void:
	root.size=Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","flooding_lab")
	host=load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench opened"):
		finish()
		return
	ui=host.shared_workbench
	if not await until(installed,"actual Flooding Lab acknowledged"):
		finish()
		return
	rig=ui.pixelboats.selected_rig()
	if not check(rig!=null and rig.has_method("set_pixelboat_parameters"),"real boat rig"):
		finish()
		return
	var original_count: int = host.physical_actor_session.bodies().size()
	check(ui.pilot_id()==1,"normal human input owner")
	check(rig.set_pixelboat_parameters({"valve_mask":0,"bilge":false,"ingress_per_second":32.0,"bilge_per_second":32.0,"anchor_mode":"laboratory"}),"normal bounded flood parameters")
	check(ui.toggle_pause(),"normal Play")
	if not await advance("dry equilibrium",120):
		finish()
		return
	var dry_mass := float(ui.body_state(1).mass)
	check(int(rig.pixelboat_state().get("flooding",{}).get("quantity",0))==0,"initial hull dry")
	await pulse(KEY_X)
	check(rig.set_pixelboat_parameters({"valve_mask":1}),"open real aft valve")
	key(KEY_CTRL,true)
	if not await advance("anchored Pump with asymmetric ingress",180):
		finish()
		return
	key(KEY_CTRL,false)
	check(rig.set_pixelboat_parameters({"valve_mask":0}),"close real aft valve")
	await advance("closed-valve mass receipt settles",6)
	var partial: Dictionary = rig.pixelboat_state().get("flooding",{})
	var quantity := int(partial.get("quantity",0))
	check(quantity>0,"actual Water enters moving Rapier vessel")
	check(float(partial.get("mass",0.0))>0.1,"meaningful real flood mass")
	check(float(ui.body_state(1).mass)>dry_mass+0.1,"actual rigid-body inertial mass increased")
	check(absf(float(ui.body_state(1).mass)-dry_mass-float(partial.get("mass",0.0)))<0.05,"owned Water mass reaches physical body")
	var water_center: Vector2 = partial.get("center_of_mass_local",Vector2.ZERO)
	check(water_center.x<0,"asymmetric internal Water shifts COM aft")
	check(int(partial.get("compartment_quantities",PackedInt32Array([0,0]))[1])==0,"closed fore compartment stays dry")
	check(not ui.remove_selected(),"wet preserve-world deletion refused")
	check(not ui.reset_selected(),"wet preserve-world reset refused")
	check(ui.applied.actors.size()==1 and host.physical_actor_session.bodies().size()==original_count,"refusals retain actual owners")
	if not await wet_water_apply_refusal():
		finish()
		return
	key(KEY_SPACE,true)
	await advance("flood mass under Unweight",60)
	key(KEY_SPACE,false)
	key(KEY_SHIFT,true)
	await advance("flood mass under Brace",60)
	key(KEY_SHIFT,false)
	check(int(rig.pixelboat_state().get("flooding",{}).get("quantity",-1))==quantity,"force manoeuvres cannot alter owned Water")
	await pulse(KEY_V)
	if not await advance("bilge recovery into external world",240):
		finish()
		return
	var recovered: Dictionary = rig.pixelboat_state().get("flooding",{})
	check(int(recovered.get("quantity",-1))==0,"moving vessel bilge empties compartments")
	check(absf(float(ui.body_state(1).mass)-dry_mass)<0.05,"actual mass returns to dry value")
	check(int(recovered.get("cumulative_ingress",-1))==int(recovered.get("cumulative_discharge",-2)),"runtime transfer ledger balances")
	release_keys()
	check(ui.toggle_pause(),"pause before dry retained reset")
	await until(func() -> bool: return ui._save_block_reason().is_empty(),"native pause and edit fence")
	completed_native_ticks=native_tick()
	completed_physical_ticks=physics_tick()
	if not await dry_water_apply():
		finish()
		return
	check(host.physical_actor_session.bodies().size()==original_count,"dry Water Apply preserves the original body roster")
	if check(ui.reset_selected(),"dry preserve-world reset admitted"):
		await until(installed,"replacement actor acknowledged")
		check(host.physical_actor_session.bodies().size()==original_count,"reset does not duplicate body roster")
	finish()

func finish() -> void:
	release_keys()
	var result := {"suite":"pixelboats_flooding_workbench","passed":failures.is_empty(),"checks":checks,"failures":failures,
		"elapsed_usec":Time.get_ticks_usec()-start_usec,"native_tick":native_tick(),"physical_tick":physics_tick(),
		"semantic_ticks":maxi(completed_native_ticks,native_tick()),"physical_ticks":maxi(completed_physical_ticks,physics_tick()),
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"platform":OS.get_name(),
		"headless":DisplayServer.get_name()=="headless","phases":phases,"physical_windows_qualification":"pending"}
	var encoded: Dictionary = Catalog._json_value(result)
	var output := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("pixelboats-flooding-workbench.json"),FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(encoded,"\t"))
			file.close()
	print("PIXELBOATS_FLOODING_WORKBENCH_RESULT ",JSON.stringify(encoded))
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	quit(0 if failures.is_empty() else 1)
