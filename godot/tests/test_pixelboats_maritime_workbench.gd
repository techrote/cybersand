extends "res://tests/test_pixelboats_voyage.gd"

# Every movement uses the ordinary keyboard lease, native Water and Rapier.
const Config = preload("res://scripts/pixelboats_config.gd")
const Worlds = preload("res://scripts/pixelboats_maritime_worlds.gd")
var operations: Array[Dictionary] = []

func release_keys() -> void:
	for code: Key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_T,KEY_Z,KEY_Y,KEY_SHIFT,KEY_CTRL,KEY_SPACE,KEY_X,KEY_G,KEY_C,KEY_V]: key(code,false)

func navigate_to(x: float,limit_ticks: int=900) -> bool:
	var begin := physics_tick()
	var deadline := Time.get_ticks_msec()+120000
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	while physics_tick()<begin+limit_ticks and Time.get_ticks_msec()<deadline:
		var state: Dictionary=ui.body_state(1)
		if float(state.get("position",Vector2.ZERO).x)>=x:
			release_keys()
			return true
		var attitude: float=wrapf(float(state.get("rotation",0.0)),-PI,PI)+0.2*float(state.get("angular_velocity",0.0))
		key(KEY_A,attitude>0.04)
		key(KEY_D,attitude< -0.04)
		if host.simulation_worker.has_failed(): break
		await process_frame
	release_keys()
	return check(false,"continuous keyboard approach reaches real casualty")

func run() -> void:
	if not await make_host():
		await finish()
		return
	for route: String in ["cargo_route","archipelago"]:
		if not await operation(route): break
	await finish()

func operation(route: String) -> bool:
	release_keys()
	if not check(ui.pixelboats.load_scene(route,{},Vector2i(1024,512),&"pixelboat_tug"),"ordinary authored "+route+" admitted"): return false
	if not await until(installed,"authored maritime owners ready"): return false
	rig=ui.pixelboats.selected_rig()
	var session: Node2D=host.physical_actor_session
	var target_slot: int=session.slot_for_instance(2)
	if not check(target_slot>=0 and session._rigs.size()==(4 if route=="cargo_route" else 3),"authored casualty and original cargo bodies installed"): return false
	var target: Node2D=session._rigs[target_slot]
	var original_target: int=target._parts[0].get_instance_id()
	var count: int=session.bodies().size()
	check(ui.actor(ui.applied,1).options.hydromechanics.model=="maritime-v2","explicit maritime forces on authored player vessel")
	check(ui.actor(ui.applied,2).control.source=="passive" and float(target._boat_runtime.settings.thrust_multiplier)==0.0,"casualty has no hidden propulsion")
	var epoch: int=session.epoch
	check(not session.pixelboat_tow_attach(1,2,0,epoch-1),"stale tow epoch refused")
	check(not session.pixelboat_tow_attach(1,2,0,epoch),"out-of-range fitting refused before approach")
	if not check(ui.toggle_pause(),"Play actual maritime scene"): return false
	if not await advance("settle "+route,120): return false
	var starting_position: Vector2=ui.body_state(1).position
	if not await navigate_to(float(Worlds.rescue_x(host.world_extent))+2.0): return false
	check(Vector2(ui.body_state(1).position).x>starting_position.x+100.0,"player navigates continuously to the casualty")
	await pulse(KEY_T)
	var tow: Dictionary=session.pixelboat_tow_state(1)
	print("MARITIME_CAST ",JSON.stringify(Catalog._json_value({"route":route,"source":ui.body_state(1).position,
		"target":ui.body_state(2).position,"tow":tow,"reason":session._boat_towing.last_error})))
	if not check(tow.get("state")=="attached" and int(tow.get("target_instance",-1))==2,"T establishes real cross-vessel attachment"): return false
	var line_before: float=tow.length
	var target_before: Vector2=ui.body_state(2).position
	key(KEY_Z,true)
	if not await advance("physical winch takes up slack",45): return false
	key(KEY_Z,false)
	var reeled: Dictionary=session.pixelboat_tow_state(1)
	if not check(reeled.get("state")=="attached" and float(reeled.get("length",INF))<line_before-1.0,"Z shortens existing physical tow line"): return false
	key(KEY_Y,true)
	if not await advance("controlled cable payout",30): return false
	key(KEY_Y,false)
	check(float(session.pixelboat_tow_state(1).get("length",0.0))>float(reeled.length)+1.0,"Y pays out actual line")
	var peak_load := 0.0
	var begin := physics_tick()
	var deadline := Time.get_ticks_msec()+120000
	key(KEY_S,true)
	key(KEY_SHIFT,true)
	while physics_tick()<begin+480 and Time.get_ticks_msec()<deadline:
		var body: Dictionary=ui.body_state(1)
		var attitude: float=wrapf(float(body.rotation),-PI,PI)+0.2*float(body.angular_velocity)
		key(KEY_A,attitude>0.04)
		key(KEY_D,attitude< -0.04)
		peak_load=maxf(peak_load,float(session.pixelboat_tow_state(1).get("load",0.0)))
		if host.simulation_worker.has_failed(): break
		await process_frame
	release_keys()
	var target_after: Vector2=ui.body_state(2).position
	check(peak_load>1.0 and target_after.distance_to(target_before)>8.0,"finite cable load moves the unpowered casualty")
	check(target._parts[0].get_instance_id()==original_target and session.bodies().size()==count,"original vessel and cargo ownership retained")
	check(str(ui.actor_observation(1).get("fault","")).is_empty() and str(ui.actor_observation(2).get("fault","")).is_empty(),"both coupled vessels remain healthy")
	if route=="archipelago":
		check(float(target.pixelboat_state().get("water_mass",0.0))>0.1,"authored submerged breach admits real internal Water")
		check(ui.select_instance(2),"select casualty without replacing physical owner")
		check(target.set_pixelboat_parameters({"breach_a":0.0,"breach_b":0.0,"bilge":true}),"close damaged seal and operate casualty bilge")
		var wet_before: float=target.pixelboat_state().get("water_mass",0.0)
		if not await advance("casualty bilge recovery",240): return false
		check(float(target.pixelboat_state().get("water_mass",INF))<wet_before,"bilge transfers actual owned Water out of casualty")
		check(ui.select_instance(1),"return to towing vessel controls")
		if not await advance("neutral input rearm after casualty selection",3): return false
	await pulse(KEY_T)
	check(session.pixelboat_tow_state(1).get("state")!="attached","T releases the actual line")
	check(ui.toggle_pause(),"pause completed marine operation")
	operations.append({"route":route,"target_before":target_before,"target_after":target_after,"peak_load":peak_load,
		"body_count":count,"physical_ticks":physics_tick(),"native_tick":native_tick(),"target_water_mass":target.pixelboat_state().get("water_mass",0.0)})
	return failures.is_empty()

func finish() -> void:
	check(operations.size()==2,"both authored maritime operations complete")
	var result := {"suite":"pixelboats_maritime_workbench","passed":failures.is_empty(),"checks":checks,"failures":failures,
		"completed":operations.size()==2,
		"operations":operations,"source_revision":source_revision,"native_sha256":native_sha256,"platform":OS.get_name(),
		"headless":DisplayServer.get_name()=="headless","elapsed_usec":Time.get_ticks_usec()-started}
	print("PIXELBOATS_MARITIME_WORKBENCH_RESULT ",JSON.stringify(Catalog._json_value(result)))
	await release_host()
	quit(0 if failures.is_empty() else 1)
