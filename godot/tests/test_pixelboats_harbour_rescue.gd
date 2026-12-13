extends "res://tests/test_pixelboats_maritime_workbench.gd"

# One uninterrupted authored voyage: real keys, finite cable, the original
# damaged casualty, ordinary Lab repair/bilge and all-owner Water custody.
var rescue: Dictionary = {}
var conserved_quantity := -1
var sampled_tick := -1
var physical_sample := -1
var physical_sample_usec := 0
var native_ms: Array[float] = []
var coupled_ms: Array[float] = []
var total_samples := 0

func quantity(snapshot: CyberSimulationSnapshot) -> int:
	var result := int(snapshot.lab_context.get("wave_flow",{}).get("water_quantity",-1))
	for row: Dictionary in snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
		result += int(row.get("flooding",{}).get("quantity",0))
	return result

func percentile(values: Array[float], fraction: float) -> float:
	if values.is_empty(): return -1.0
	var ordered := values.duplicate()
	ordered.sort()
	return ordered[clampi(ceili(fraction*ordered.size())-1,0,ordered.size()-1)]

func completed_observation() -> bool:
	if host.simulation_worker.has_failed(): return check(false,"continuous rescue native owner stays healthy")
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	if snapshot.tick_index != sampled_tick:
		sampled_tick = snapshot.tick_index
		total_samples += 1
		native_ms.append(snapshot.simulation_time_ms)
		if not check(quantity(snapshot)==conserved_quantity,"exact exterior plus every vessel's Water during rescue"): return false
		var driver: Dictionary = snapshot.lab_context.get("water_driver",{})
		rescue.changed_faces = maxi(int(rescue.get("changed_faces",0)),int(driver.get("changed_faces",0)))
		rescue.driver_active = bool(rescue.get("driver_active",false)) or bool(driver.get("settings",{}).get("enabled",false))
	var current := physics_tick()
	if current != physical_sample:
		var now := Time.get_ticks_usec()
		if physical_sample >= 0: coupled_ms.append(float(now-physical_sample_usec)/1000.0/maxi(1,current-physical_sample))
		physical_sample = current
		physical_sample_usec = now
		var source: Dictionary = ui.body_state(1)
		var target: Dictionary = ui.body_state(2)
		if not check(Vector2(source.position).is_finite() and Vector2(target.position).is_finite(),"both rescue hulls retain finite actual poses"): return false
		rescue.source_y_min = minf(float(rescue.get("source_y_min",INF)),float(source.position.y))
		rescue.source_y_max = maxf(float(rescue.get("source_y_max",-INF)),float(source.position.y))
		rescue.casualty_y_min = minf(float(rescue.get("casualty_y_min",INF)),float(target.position.y))
		rescue.casualty_y_max = maxf(float(rescue.get("casualty_y_max",-INF)),float(target.position.y))
		var line: Dictionary = host.physical_actor_session.pixelboat_tow_state(1)
		rescue.peak_load = maxf(float(rescue.get("peak_load",0.0)),float(line.get("load",0.0)))
		if bool(rescue.get("line_required",false)) and not check(line.get("state")=="attached","each completed rescue step retains its finite physical cable"): return false
	return true

func navigate_to(x: float,limit_ticks: int=900) -> bool:
	var begin := physics_tick()
	var deadline := Time.get_ticks_msec()+120000
	key(KEY_W,true)
	while physics_tick()<begin+limit_ticks and Time.get_ticks_msec()<deadline:
		if not completed_observation(): return false
		if float(ui.body_state(1).position.x)>=x:
			release_keys()
			return true
		helm()
		await process_frame
	release_keys()
	return check(false,"continuous keyboard approach reaches original casualty")

func measured_ticks(ticks: int,label: String) -> bool:
	var begin := physics_tick()
	var begin_native := native_tick()
	var deadline := Time.get_ticks_msec()+240000
	while physics_tick()<begin+ticks and Time.get_ticks_msec()<deadline:
		if not completed_observation(): return false
		await process_frame
	rescue.measured_phases.append({"label":label,"requested":ticks,"native_ticks":native_tick()-begin_native,
		"physical_ticks":physics_tick()-begin})
	return check(physics_tick()>=begin+ticks,label+" completes its entire physical duration")

func helm() -> void:
	var body: Dictionary = ui.body_state(1)
	var attitude: float = wrapf(float(body.rotation),-PI,PI)+0.2*float(body.angular_velocity)
	key(KEY_SHIFT,true)
	key(KEY_A,attitude>0.04)
	key(KEY_D,attitude< -0.04)

func tow_to_harbour() -> bool:
	var begin := physics_tick()
	var deadline := Time.get_ticks_msec()+600000
	var next_receipt := begin
	key(KEY_S,true)
	while physics_tick()<begin+7200 and Time.get_ticks_msec()<deadline:
		if not completed_observation(): return false
		var source: Dictionary = ui.body_state(1)
		var target: Dictionary = ui.body_state(2)
		var line: Dictionary = host.physical_actor_session.pixelboat_tow_state(1)
		if line.get("state")!="attached": return check(false,"rescue cable remains attached until harbour arrival")
		if float(target.position.x)<190.0:
			release_keys()
			rescue.tow_ticks = physics_tick()-begin
			return true
		helm()
		if physics_tick()>=next_receipt:
			print("PIXELBOATS_RESCUE_PROGRESS ",JSON.stringify(Catalog._json_value({"tick":physics_tick(),"source":source.position,
				"casualty":target.position,"source_velocity":source.linear_velocity,"casualty_velocity":target.linear_velocity,
				"line":line,"source_machinery":rig._boat_state})))
			next_receipt = physics_tick()+600
		await process_frame
	release_keys()
	return check(false,"ordinary reverse thrust tows casualty continuously into the start harbour")

func rescue_voyage() -> bool:
	var settings := Config.with_sea(Config.defaults("archipelago"),"rough_inlet")
	if not check(ui.pixelboats.load_scene("archipelago",settings,Vector2i(1024,512),&"pixelboat_tug"),"authored rough Archipelago and Tug admitted"): return false
	if not await until(installed,"rough rescue owners installed"): return false
	rig = ui.pixelboats.selected_rig()
	var session: Node2D = host.physical_actor_session
	var casualty: Node2D = session._rigs[session.slot_for_instance(2)]
	var original_body: int = casualty._parts[0].get_instance_id()
	var original_roster: Array[int] = []
	for body: RigidBody2D in session.bodies(): original_roster.append(body.get_instance_id())
	check(original_roster.size()==11,"authored tug casualty and original cargo retain eleven bodies")
	var unpowered := float(casualty._boat_runtime.settings.thrust_multiplier)==0.0
	var damaged := float(casualty._boat_runtime.flood_settings.breach_a)>0.0
	check(unpowered and damaged,"original casualty is damaged and has no propulsion")
	if not check(ui.toggle_pause(),"Play continuous rough-water rescue"): return false
	if not await advance("real wave forcing and breached casualty settle",120): return false
	conserved_quantity = quantity(host.latest_snapshot)
	rescue = {"begin_native_tick":native_tick(),"begin_physical_tick":physics_tick(),"begin_usec":Time.get_ticks_usec(),
		"water_quantity":conserved_quantity,"body_count":original_roster.size(),"sea":Scenes.waterline(host.world_extent),
		"measured_phases":[],"unpowered_casualty":unpowered,"damaged_casualty":damaged,
		"casualty_instance":2,"casualty_model":str(ui.actor(ui.applied,2).model),
		"original_casualty_body":original_body,"original_body_ids":original_roster.duplicate()}
	if not await navigate_to(float(Worlds.rescue_x(host.world_extent))+2.0,1800): return false
	if not completed_observation(): return false
	await pulse(KEY_T)
	var line: Dictionary = session.pixelboat_tow_state(1)
	if not check(line.get("state")=="attached" and int(line.get("target_instance",-1))==2,"ordinary T connects the original damaged survey vessel"): return false
	rescue.casualty_before = ui.body_state(2).position
	rescue.attached_line = line
	rescue.line_required = true
	rescue.water_before = float(casualty.pixelboat_state().water_mass)
	check(float(rescue.water_before)>0.1,"real breach has admitted exterior Water before recovery")
	key(KEY_Z,true)
	if not await measured_ticks(45,"finite rescue winch takes up slack"): return false
	key(KEY_Z,false)
	key(KEY_Y,true)
	if not await measured_ticks(30,"operator pays out usable towing clearance"): return false
	key(KEY_Y,false)
	if not await tow_to_harbour(): return false
	var arrival: Vector2 = ui.body_state(2).position
	rescue.harbour_arrival = arrival
	check(Vector2(rescue.casualty_before).x-arrival.x>120.0,"unpowered casualty travels over 120 real cells into shelter")
	check(ui.select_instance(2),"select original casualty for onboard engineering")
	await pulse(KEY_F9)
	var lab: RefCounted = ui.pixelboats.laboratory
	if not check(is_instance_valid(lab.window) and lab.window.visible,"ordinary F9 opens casualty Physics Lab"): return false
	lab.marine_fields.breach_a.value = 0.0
	lab.marine_fields.breach_b.value = 0.0
	lab.bilge.button_pressed = true
	lab.fields.bilge_per_second.value = 64.0
	lab.apply_fields()
	check(casualty._boat_runtime.flood_settings.bilge and float(casualty._boat_runtime.flood_settings.breach_a)==0.0,"Lab repair and bilge reach the actual damaged owner")
	lab.close()
	rescue.pump_start_water = float(casualty.pixelboat_state().water_mass)
	if not await measured_ticks(1200,"real bilge and rough-water harbour recovery"): return false
	var final: Vector2 = ui.body_state(2).position
	var water: float = casualty.pixelboat_state().water_mass
	check(water<0.01 and water<float(rescue.pump_start_water),"actual bilge returns casualty Water to the same exterior World")
	check(final.x>96.0 and final.x<235.0 and final.y<float(rescue.sea)+24.0,"original casualty remains afloat inside the start harbour")
	check(float(rescue.peak_load)>1.0 and bool(rescue.driver_active) and int(rescue.changed_faces)>0,"finite tow tension and actual rough-water forcing act during rescue")
	check(float(rescue.source_y_max)-float(rescue.source_y_min)>0.25,"tug has observed vertical motion in the driven sea")
	var final_roster: Array[int] = []
	for body: RigidBody2D in session.bodies(): final_roster.append(body.get_instance_id())
	rescue.final_body_ids = final_roster
	rescue.final_casualty_body = casualty._parts[0].get_instance_id()
	rescue.original_roster = check(casualty._parts[0].get_instance_id()==original_body and final_roster==original_roster,"rescue preserves all eleven original body identities")
	rescue.final_water_quantity = quantity(host.latest_snapshot)
	rescue.exact_water = check(int(rescue.final_water_quantity)==conserved_quantity,"complete rescue closes exact external and internal Water custody")
	check(ui.select_instance(1),"return control to the original rescue Tug")
	if not await measured_ticks(3,"neutral rearm after engineering selection"): return false
	rescue.line_required = false
	await pulse(KEY_T)
	check(session.pixelboat_tow_state(1).get("state")!="attached","operator releases the original casualty after recovery")
	rescue.final_position = final
	rescue.final_water_mass = water
	rescue.completed = failures.is_empty()
	return failures.is_empty()

func run() -> void:
	if await make_host(): await rescue_voyage()
	await finish()

func finish() -> void:
	release_keys()
	check(bool(rescue.get("completed",false)),"complete continuous rough-water harbour rescue")
	if host != null and host.physical_actor_session != null:
		rescue.final_casualty = ui.body_state(2)
		rescue.final_tug = ui.body_state(1)
		rescue.final_line = host.physical_actor_session.pixelboat_tow_state(1)
		rescue.native_ticks = native_tick()-int(rescue.get("begin_native_tick",native_tick()))
		rescue.physical_ticks = physics_tick()-int(rescue.get("begin_physical_tick",physics_tick()))
		rescue.elapsed_usec = Time.get_ticks_usec()-int(rescue.get("begin_usec",Time.get_ticks_usec()))
		rescue.coupled_steps_per_second = float(rescue.physical_ticks)*1000000.0/maxi(1,int(rescue.elapsed_usec))
		rescue.native_step_ms = {"p50":percentile(native_ms,0.5),"p95":percentile(native_ms,0.95),"p99":percentile(native_ms,0.99)}
		rescue.coupled_step_ms = {"p50":percentile(coupled_ms,0.5),"p95":percentile(coupled_ms,0.95),"p99":percentile(coupled_ms,0.99)}
		rescue.sampled_native_completions = total_samples
	print("PIXELBOATS_HARBOUR_RESCUE_RESULT ",JSON.stringify(Catalog._json_value({"suite":"pixelboats_harbour_rescue",
		"passed":failures.is_empty(),"checks":checks,"failures":failures,"operation":rescue,
		"source_revision":source_revision,"native_sha256":native_sha256,"platform":OS.get_name(),
		"headless":DisplayServer.get_name()=="headless","rendered_fps":null,"elapsed_usec":Time.get_ticks_usec()-started})))
	await release_host()
	quit(0 if failures.is_empty() else 1)
