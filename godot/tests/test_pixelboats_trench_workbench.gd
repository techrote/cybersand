extends "res://tests/test_pixelboats_voyage.gd"

# Actual authored Trench, ordinary F9 machinery and keyboard propulsion. This
# complements the isolated fixed-duration Tug subsystem population.
var voyage: Dictionary = {}
var water_quantity := -1
var last_sample := -1
var original_bodies: Array[int] = []

func release_keys() -> void:
	for code: Key in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_T,KEY_SHIFT,KEY_CTRL,KEY_SPACE,KEY_F9]: key(code,false)

func quantity(snapshot: CyberSimulationSnapshot) -> int:
	var total := int(snapshot.lab_context.get("wave_flow",{}).get("water_quantity",-1))
	for row: Dictionary in snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
		total += int(row.get("flooding",{}).get("quantity",0))
	return total

func phase(label: String,ticks: int) -> Dictionary:
	var begin := physics_tick()
	var native_begin := native_tick()
	var begin_usec := Time.get_ticks_usec()
	var deadline := Time.get_ticks_msec()+300000
	var values: Array[float] = []
	var minimum := INF
	var maximum := -INF
	var minimum_immersion := 1.0
	var maximum_pitch := 0.0
	var previous := begin
	var observations := 0
	while physics_tick()<begin+ticks and Time.get_ticks_msec()<deadline:
		if host.simulation_worker.has_failed(): break
		var snapshot: CyberSimulationSnapshot = host.latest_snapshot
		if snapshot.tick_index!=last_sample:
			last_sample=snapshot.tick_index
			observations+=1
			if not check(quantity(snapshot)==water_quantity,"authored Trench conserves exterior and every vessel reservoir / "+label): return {}
		if physics_tick()!=previous:
			previous=physics_tick()
			var state: Dictionary=ui.body_state(1)
			minimum=minf(minimum,float(state.position.y))
			maximum=maxf(maximum,float(state.position.y))
			maximum_pitch=maxf(maximum_pitch,absf(wrapf(float(state.rotation),-PI,PI)))
			minimum_immersion=minf(minimum_immersion,float(rig._hydro_observation.get("immersion",0.0)))
			if previous>=begin+ticks-300: values.append(float(state.position.y))
		await process_frame
	if not check(physics_tick()>=begin+ticks,"complete authored Trench phase / "+label): return {}
	if not check(quantity(host.latest_snapshot)==water_quantity,"completed Trench phase retains exact Water / "+label): return {}
	var mean := 0.0
	for value: float in values: mean+=value
	var row := {"label":label,"requested_ticks":ticks,"physical_ticks":physics_tick()-begin,"native_ticks":native_tick()-native_begin,
		"elapsed_usec":Time.get_ticks_usec()-begin_usec,"minimum_y":minimum,"maximum_y":maximum,"mean_y":mean/maxi(1,values.size()),
		"minimum_immersion":minimum_immersion,"maximum_pitch":maximum_pitch,"body":ui.body_state(1),"machinery":rig.pixelboat_state(),
		"exact_water":true,"final_water_quantity":quantity(host.latest_snapshot),"observed_native_completions":observations}
	voyage.phases.append(row)
	return row

func set_depth(target: float) -> bool:
	var before: Dictionary=rig.pixelboat_state().parameters.duplicate(true)
	await pulse(KEY_F9)
	var lab: RefCounted=ui.pixelboats.laboratory
	if not check(is_instance_valid(lab.window) and lab.window.visible,"ordinary F9 exposes Trench tank machinery"): return false
	lab.marine_fields.tank_rate.value=64.0
	lab.marine_fields.depth_target.value=target
	lab.marine_switches.depth_hold.button_pressed=true
	lab.marine_switches.level_trim.button_pressed=true
	lab.marine_switches.emergency_blow.button_pressed=false
	lab.fields.thrust_multiplier.value=0.35
	lab.apply_fields()
	var after: Dictionary=rig.pixelboat_state().parameters
	var preserved := true
	for field: String in ["ballast","trim","shaft_power"]:
		preserved=check(after.get(field)==before.get(field),"unrelated F9 depth edit preserves exact live "+field) and preserved
	voyage.loading_receipts.append({"target":target,"before":{"ballast":before.ballast,"trim":before.trim,"shaft_power":before.shaft_power},
		"after":{"ballast":after.ballast,"trim":after.trim,"shaft_power":after.shaft_power},"unchanged":preserved})
	var accepted := check(rig._boat_runtime.flood_settings.depth_hold and is_equal_approx(float(rig._boat_runtime.flood_settings.depth_target),target),"F9 target reaches actual finite Water governor")
	lab.close()
	return accepted and preserved

func authored_trench() -> bool:
	if not check(ui.pixelboats.load_scene("coastal_trench",{},Vector2i(1024,512),&"pixelboat_tug"),"ordinary authored Coastal Trench with Tug admitted"): return false
	if not await until(installed,"Trench World and original cargo acknowledged"): return false
	rig=ui.pixelboats.selected_rig()
	var session: Node2D=host.physical_actor_session
	for body: RigidBody2D in session.bodies(): original_bodies.append(body.get_instance_id())
	check(original_bodies.size()==7,"authored Tug and both original submerged cargo bodies retained")
	var sea := Scenes.waterline(host.world_extent)
	voyage={"scene":"coastal_trench","sea":sea,"extent":host.world_extent,"body_count":original_bodies.size(),"phases":[],"loading_receipts":[],
		"initial_parameters":rig.pixelboat_state().parameters.duplicate(true),"original_body_ids":original_bodies.duplicate()}
	if not check(ui.toggle_pause(),"Play actual authored Trench"): return false
	if not await advance("loaded Tug settles in its authored harbour",180): return false
	water_quantity=quantity(host.latest_snapshot)
	voyage.water_quantity=water_quantity
	if not await set_depth(float(sea+48)): return false
	var deep: Dictionary=await phase("descent and depth hold",1800)
	if deep.is_empty(): return false
	check(absf(float(deep.mean_y)-float(sea+48))<8.0,"actual Trench Tug descends and holds requested depth")
	var beginning: Vector2=ui.body_state(1).position
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	var forward: Dictionary=await phase("continuous submerged propulsion",1200)
	release_keys()
	if forward.is_empty(): return false
	var finish: Vector2=ui.body_state(1).position
	check(finish.x-beginning.x>120.0,"ordinary keyboard propulsion crosses a real submerged Trench reach")
	check(float(forward.minimum_y)>float(sea+25) and float(forward.maximum_y)<float(sea+72),"powered travel stays below the surface and clear of the works roof")
	check(float(forward.minimum_immersion)>0.9,"authored submerged motion retains the same strict hull-immersion bound")
	voyage.travel={"start":beginning,"finish":finish,"horizontal_cells":finish.x-beginning.x}
	if not await set_depth(float(sea+20)): return false
	var shallow: Dictionary=await phase("controlled ascent",1800)
	if shallow.is_empty(): return false
	check(absf(float(shallow.mean_y)-float(sea+20))<8.0,"same actual Tug ascends through real tank discharge")
	await pulse(KEY_F9)
	var lab: RefCounted=ui.pixelboats.laboratory
	lab._emergency_ascent()
	lab.close()
	var surface: Dictionary=await phase("emergency surface recovery",900)
	if surface.is_empty(): return false
	check(float(surface.mean_y)<float(sea+18) and float(rig.pixelboat_state().water_mass)<0.01,"actual authored voyage surfaces with empty shared tanks")
	var final_bodies: Array[int]=[]
	for body: RigidBody2D in session.bodies(): final_bodies.append(body.get_instance_id())
	voyage.original_roster=check(final_bodies==original_bodies,"continuous Trench voyage retains every original physical owner")
	voyage.exact_water=check(quantity(host.latest_snapshot)==water_quantity,"entire authored Trench closes conservative Water custody")
	voyage.final_body_ids=final_bodies.duplicate()
	voyage.final_water_quantity=quantity(host.latest_snapshot)
	voyage.final_water_mass=rig.pixelboat_state().water_mass
	voyage.ordinary_f9_controls=true
	voyage.completed=failures.is_empty()
	return failures.is_empty()

func run() -> void:
	if await make_host(): await authored_trench()
	await finish()

func finish() -> void:
	release_keys()
	check(bool(voyage.get("completed",false)),"complete actual authored Trench operation")
	print("PIXELBOATS_TRENCH_WORKBENCH_RESULT ",JSON.stringify(Catalog._json_value({"suite":"pixelboats_trench_workbench",
		"passed":failures.is_empty(),"checks":checks,"failures":failures,"voyage":voyage,"source_revision":source_revision,
		"native_sha256":native_sha256,"headless":DisplayServer.get_name()=="headless","platform":OS.get_name(),
		"elapsed_usec":Time.get_ticks_usec()-started})))
	await release_host()
	quit(0 if failures.is_empty() else 1)
