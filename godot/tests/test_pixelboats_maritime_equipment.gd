extends "res://tests/test_pixelboats_maritime_workbench.gd"

# Production keyboard and Lab controls; no assigned body pose, velocity, force,
# substitute cargo or authored success. One original submerged body is delivered.
var equipment_result: Dictionary = {}

func run() -> void:
	if await make_host() and await power_controls(): await salvage_delivery()
	await finish()

func power_controls() -> bool:
	var lab: RefCounted = ui.pixelboats.laboratory
	lab.open()
	await process_frame
	check(not lab.finite_power.button_pressed and not rig.pixelboat_state().parameters.has("shaft_power"),"legacy propulsion remains selected on opening Lab")
	lab.apply_fields()
	check(not rig.pixelboat_state().parameters.has("shaft_power"),"untouched Lab preserves legacy propulsion schema")
	lab.finite_power.button_pressed = true
	lab.shaft_power.value = 7200.0
	lab.apply_fields()
	check(is_equal_approx(float(rig.pixelboat_state().parameters.get("shaft_power",0.0)),7200.0),"finite-power control reaches actual runtime")
	lab.shaft_power.value = 7300.0
	lab.refresh(host.tower_context)
	check(is_equal_approx(lab.shaft_power.value,7300.0) and is_equal_approx(float(rig.pixelboat_state().parameters.shaft_power),7200.0),"passive refresh retains unapplied power draft")
	lab.finite_power.button_pressed = false
	lab.apply_fields()
	check(float(rig.pixelboat_state().parameters.shaft_power)==0.0,"explicit disabling restores original force law")
	lab.close()
	return failures.is_empty()

func keep_level() -> void:
	var state: Dictionary = ui.body_state(1)
	var attitude: float = wrapf(float(state.rotation),-PI,PI)+0.2*float(state.angular_velocity)
	key(KEY_SHIFT,true)
	key(KEY_A,attitude>0.04)
	key(KEY_D,attitude< -0.04)

func brake() -> bool:
	var begin := physics_tick()
	var deadline := Time.get_ticks_msec()+120000
	while physics_tick()<begin+360 and Time.get_ticks_msec()<deadline:
		var velocity: Vector2 = ui.body_state(1).linear_velocity
		if absf(velocity.x)<1.5:
			release_keys()
			return true
		keep_level()
		key(KEY_W,velocity.x< -1.0)
		key(KEY_S,velocity.x>1.0)
		if host.simulation_worker.has_failed(): break
		await process_frame
	release_keys()
	return check(false,"reverse thrust arrests travel")

func carry_to(destination: float) -> bool:
	var begin := physics_tick()
	var deadline := Time.get_ticks_msec()+240000
	var next_receipt := begin
	while physics_tick()<begin+3600 and Time.get_ticks_msec()<deadline:
		var cargo: Dictionary = ui.body_state(3)
		var boat: Dictionary = ui.body_state(1)
		var error: float = destination-float(cargo.position.x)
		if absf(error)<10.0 and absf(float(cargo.linear_velocity.x))<3.0 and absf(float(boat.linear_velocity.x))<3.0:
			release_keys()
			return true
		var demanded_speed := clampf(error*0.35,-18.0,28.0)
		key(KEY_W,float(boat.linear_velocity.x)<demanded_speed-1.0)
		key(KEY_S,float(boat.linear_velocity.x)>demanded_speed+1.0)
		keep_level()
		var tow: Dictionary = host.physical_actor_session.pixelboat_tow_state(1)
		equipment_result.peak_load=maxf(float(equipment_result.peak_load),float(tow.get("load",0.0)))
		if physics_tick()>=next_receipt:
			var response: Dictionary = rig._boat_state
			print("MARITIME_CARRY_SAMPLE ",JSON.stringify(Catalog._json_value({"tick":physics_tick(),"boat":boat.position,"cargo":cargo.position,
				"velocity":boat.linear_velocity,"throttle":response.get("throttle"),"wetness":response.get("wetness"),"force":response.get("force"),
				"rearm":host._actor_input_rearm,"pilot":ui.pilot_id(),"held":keys,"load":tow.get("load")})))
			next_receipt=physics_tick()+300
		if tow.get("state")!="attached" or host.simulation_worker.has_failed(): break
		await process_frame
	release_keys()
	return check(false,"continuous keyboard tow reaches receiving cradle")

func salvage_delivery() -> bool:
	var settings: Dictionary = Config.defaults("cargo_route")
	settings.enabled = false
	if not check(ui.pixelboats.load_scene("cargo_route",settings,Vector2i(1024,512),&"pixelboat_tug"),"authored cargo harbour admitted"): return false
	if not await until(installed,"all marine owners installed"): return false
	rig=ui.pixelboats.selected_rig()
	check(rig.set_pixelboat_parameters({"shaft_power":12300.0,"ballast":0.6,"trim":0.2,"reel_speed":17.0}),"configure machinery before feel change")
	if not check(ui.pixelboats.change_feel("loaded"),"ordinary loaded preset admitted"): return false
	if not await until(installed,"loaded owner acknowledged"): return false
	rig=ui.pixelboats.selected_rig()
	var retained: Dictionary=rig.pixelboat_state().parameters
	check(is_equal_approx(float(retained.shaft_power),12300.0) and is_equal_approx(float(retained.ballast),0.6)
		and is_equal_approx(float(retained.trim),0.2) and is_equal_approx(float(retained.reel_speed),17.0)
		and retained.anchor_mode=="physical","feel preserves power, loading and machinery")
	check(ui.actor(ui.applied,1).options.hydromechanics.model=="maritime-v2","feel preserves actual hydrodynamic consumer")
	if not check(ui.pixelboats.change_feel("balanced"),"return to declared balanced mass and resistance"): return false
	if not await until(installed,"balanced owner acknowledged"): return false
	rig=ui.pixelboats.selected_rig()
	check(rig.set_pixelboat_parameters({"shaft_power":19200.0,"ballast":0.0,"trim":0.0,"reel_speed":24.0}),"operator prepares heavy salvage")
	var session: Node2D=host.physical_actor_session
	var target: Node2D=session._rigs[session.slot_for_instance(3)]
	var original_body: int=target._parts[0].get_instance_id()
	var original_mass: float=target._parts[0].mass
	var body_count: int=session.bodies().size()
	var sea := Scenes.waterline(host.world_extent)
	equipment_result={"peak_load":0.0,"cargo_instance":3,"cargo_mass":original_mass,"body_count":body_count}
	if not check(ui.toggle_pause(),"Play submerged cargo operation"): return false
	if not await advance("cargo settles under actual Water and gravity",180): return false
	var submerged: Vector2=ui.body_state(3).position
	check(submerged.y>sea+30.0 and original_mass>2.0,"heavy original cargo is genuinely submerged")
	# Approach with the bow nearest the load. A barrel hoisted tightly against
	# the stern can physically cover the propeller's real Water samples.
	if not await navigate_to(float(submerged.x)-35.0,1800) or not await brake(): return false
	var lab: RefCounted=ui.pixelboats.laboratory
	lab.open()
	lab._sync_tow_targets()
	var selected := false
	for index: int in lab.tow_targets.size():
		if int(lab.tow_targets[index].instance_id)==3 and int(lab.tow_targets[index].part)==0:
			lab.tow_target.select(index)
			selected=true
	check(selected,"Lab lists original independent cargo body")
	# The deck fitting heaves with real Water. Retry the ordinary cast across
	# a bounded part of that cycle; every attempt retains the96-cell range.
	var cast_start := physics_tick()
	var cast_deadline := Time.get_ticks_msec()+60000
	var cast_tick := -1
	var cast_attempts := 0
	while physics_tick()<cast_start+180 and Time.get_ticks_msec()<cast_deadline:
		if physics_tick()!=cast_tick:
			cast_tick=physics_tick()
			cast_attempts+=1
			lab._tow_action(true)
		if session.pixelboat_tow_state(1).get("state")=="attached": break
		await process_frame
	equipment_result.cast_attempts=cast_attempts
	print("MARITIME_SALVAGE_CAST ",JSON.stringify(Catalog._json_value({"boat":ui.body_state(1),"cargo":ui.body_state(3),"message":lab._message})))
	if not check(session.pixelboat_tow_state(1).get("state")=="attached" and int(session.pixelboat_tow_state(1).get("target_instance",-1))==3,"Lab establishes real reachable salvage cable"): return false
	check(Vector2(session.pixelboat_tow_state(1).source_point).x>float(ui.body_state(1).position.x),"approach selects the actual bow fitting clear of the propeller")
	lab.close()
	if not await advance("neutral rearm after equipment selection",3): return false
	key(KEY_Z,true)
	var begin := physics_tick()
	var deadline := Time.get_ticks_msec()+120000
	while physics_tick()<begin+360 and Time.get_ticks_msec()<deadline:
		var current: Dictionary=session.pixelboat_tow_state(1)
		equipment_result.peak_load=maxf(float(equipment_result.peak_load),float(current.get("load",0.0)))
		# Raise the real load above the receiving cradle's rim before travel.
		if current.get("state")!="attached" or float(current.get("length",INF))<=8.0: break
		keep_level()
		await process_frame
	release_keys()
	var lifted: Vector2=ui.body_state(3).position
	var line: Dictionary=session.pixelboat_tow_state(1)
	check(line.get("state")=="attached" and float(line.get("winch_work",0.0))>0.0 and lifted.y<submerged.y-8.0,"physical winch work lifts original submerged cargo")
	equipment_result.submerged=submerged
	equipment_result.lifted=lifted
	equipment_result.winch_work=line.get("winch_work",0.0)
	if not failures.is_empty() or not await carry_to(float(host.world_extent.x)-168.0): return false
	equipment_result.before_release=ui.body_state(3).position
	await pulse(KEY_T)
	check(session.pixelboat_tow_state(1).get("state")!="attached","operator releases original cargo over cradle")
	if not await advance("cargo settles into physical receiving cradle",480): return false
	var delivered: Vector2=ui.body_state(3).position
	check(delivered.x>float(host.world_extent.x)-206.0 and delivered.x<float(host.world_extent.x)-130.0
		and delivered.y>sea+22.0 and delivered.y<sea+52.0,"cargo physically rests inside authored receiving cradle")
	check(target._parts[0].get_instance_id()==original_body and is_equal_approx(target._parts[0].mass,original_mass)
		and session.bodies().size()==body_count,"delivery preserves exact cargo identity, mass and roster")
	check(str(ui.actor_observation(3).get("fault","")).is_empty(),"cargo owner healthy after unloading")
	equipment_result.delivered=delivered
	equipment_result.cargo_displacement=delivered.distance_to(submerged)
	equipment_result.physical_ticks=physics_tick()
	equipment_result.native_ticks=native_tick()
	equipment_result.completed=failures.is_empty()
	return failures.is_empty()

func finish() -> void:
	release_keys()
	if ui != null and host.physical_actor_session != null:
		for id: int in [1,3]:
			var body: Dictionary = ui.body_state(id)
			if not body.is_empty(): equipment_result["final_body_"+str(id)]={"position":body.position,"velocity":body.linear_velocity,"rotation":body.rotation}
		equipment_result.final_line=host.physical_actor_session.pixelboat_tow_state(1)
	check(equipment_result.get("completed",false),"complete physical salvage and harbour delivery")
	print("PIXELBOATS_MARITIME_EQUIPMENT_RESULT ",JSON.stringify(Catalog._json_value({"suite":"pixelboats_maritime_equipment",
		"passed":failures.is_empty(),"checks":checks,"failures":failures,"operation":equipment_result,
		"source_revision":source_revision,"native_sha256":native_sha256,"platform":OS.get_name(),
		"headless":DisplayServer.get_name()=="headless","elapsed_usec":Time.get_ticks_usec()-started})))
	await release_host()
	quit(0 if failures.is_empty() else 1)
