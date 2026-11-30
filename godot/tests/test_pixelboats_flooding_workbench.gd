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

