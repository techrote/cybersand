extends "res://tests/test_pixelboats_maritime_workbench.gd"

# Every original schedule runs to its original physical deadline through the
# ordinary Lab and shared Workbench. Completing a schedule alone does not assert
# that a sunk hull has completely refloated; its measured outcome is retained.
const Laboratory = preload("res://scripts/pixelboats_lab.gd")
const DURATIONS := [900,1200,720,720,480,1020,600,900,1800,1560,1080,1200]
var experiments: Array[Dictionary] = []

func quantity(snapshot: CyberSimulationSnapshot) -> int:
	var result := int(snapshot.lab_context.get("wave_flow",{}).get("water_quantity",-1))
	for row: Dictionary in snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
		result += int(row.get("flooding",{}).get("quantity",0))
	return result

func run() -> void:
	if not check(Laboratory.PRESETS.size()==DURATIONS.size() and str(Laboratory.PRESETS.back().id)=="neutral_flotation",
		"every Lab schedule has an independent expected duration and Neutral Flotation is last"):
		quit(1)
		return
	if await make_host():
		for index: int in Laboratory.PRESETS.size():
			if not await experiment(index): break
	await finish()

func experiment(index: int) -> bool:
	release_keys()
	var preset: Dictionary = Laboratory.PRESETS[index]
	var scene := "flooding_lab" if index in [8,9] else "constraint_lab" if index in [3,4,7,10] else "mechanical_basin"
	var model := &"pixelboat_flood_test" if index in [8,9] else &"pixelboat_motor"
	if not check(ui.pixelboats.load_scene(scene,{},Vector2i(512,512),model),"fresh authored Lab basin / "+str(preset.id)): return false
	if not await until(installed,"fresh physical Lab owner"): return false
	ui.pixelboats.open()
	ui.pixelboats.hydro_model.select(1)
	if not check(ui.pixelboats.apply_hull_fields(),"maritime hull selector admitted"): return false
	ui.pixelboats.close()
	if not await until(installed,"selected maritime hull owner"): return false
	rig=ui.pixelboats.selected_rig()
	var lab: RefCounted = ui.pixelboats.laboratory
	lab.open()
	lab.marine_enabled.button_pressed=true
	lab.apply_fields()
	check(int(rig.pixelboat_state().flood_settings.version)==2,"real compartment machinery admitted")
	lab.close()
	if not check(ui.toggle_pause(),"settle actual Lab vessel"): return false
	if not await advance("Lab precondition settling",120): return false
	if not check(ui.toggle_pause(),"pause before schedule dispatch"): return false
	var conserved := quantity(host.latest_snapshot)
	check(conserved>0,"populated cellular Water before schedule")
	var original_body: int = rig._parts[0].get_instance_id()
	var begin_native := native_tick()
	var begin_physical := physics_tick()
	var begin_position: Vector2 = ui.body_state(1).position
	var evidence: Dictionary = {"id":preset.id,"model":str(model),"duration":DURATIONS[index],"minimum_weight":1.0,"maximum_weight":1.0,
		"minimum_y":begin_position.y,"maximum_y":begin_position.y,"maximum_water_mass":0.0,"peak_anchor_load":0.0,"peak_drogue_load":0.0,
		"peak_throttle":0.0,"minimum_payloads":2,"initial_quantity":conserved,"exact_water":true,"original_body":true}
	lab.preset.select(index)
	lab.start_experiment()
	check(lab.experiment_active and not host.paused,"ordinary Lab starts original schedule")
	var deadline := Time.get_ticks_msec()+240000
	var previous := -1
	while lab.experiment_active and Time.get_ticks_msec()<deadline:
		if host.simulation_worker.has_failed(): break
		var tick := native_tick()
		if tick!=previous:
			previous=tick
			evidence.exact_water=bool(evidence.exact_water) and quantity(host.latest_snapshot)==conserved
			if not check(evidence.exact_water,"exact exterior + internal Water / "+str(preset.id)): break
			var body: Dictionary = ui.body_state(1)
			if not check(Vector2(body.position).is_finite() and Vector2(body.linear_velocity).is_finite()
				and is_finite(float(body.rotation)) and str(ui.actor_observation(1).get("fault","")).is_empty(),"finite healthy real Lab vessel"): break
			var state: Dictionary = rig.pixelboat_state()
			var action: Dictionary = rig._boat_state
			evidence.minimum_weight=minf(float(evidence.minimum_weight),float(state.gravity_multiplier))
			evidence.maximum_weight=maxf(float(evidence.maximum_weight),float(state.gravity_multiplier))
			evidence.minimum_y=minf(float(evidence.minimum_y),float(body.position.y))
			evidence.maximum_y=maxf(float(evidence.maximum_y),float(body.position.y))
			evidence.maximum_water_mass=maxf(float(evidence.maximum_water_mass),float(state.get("water_mass",0.0)))
			evidence.peak_anchor_load=maxf(float(evidence.peak_anchor_load),float(state.get("anchor_load",0.0)))
			evidence.peak_drogue_load=maxf(float(evidence.peak_drogue_load),float(state.get("drogue_load",0.0)))
			evidence.peak_throttle=maxf(float(evidence.peak_throttle),absf(float(action.get("throttle",0.0))))
			evidence.minimum_payloads=mini(int(evidence.minimum_payloads),int(state.get("payload_count",2)))
		await process_frame
	check(not lab.experiment_active and lab._message.contains("schedule completed"),"original schedule completes through ordinary dispatch / "+str(preset.id))
	check(physics_tick()-begin_physical>=DURATIONS[index] and native_tick()-begin_native>=DURATIONS[index]-1,"original complete physical and native duration")
	check(not host.simulation_worker.has_failed() and rig._parts[0].get_instance_id()==original_body
		and host.physical_actor_session.bodies().size()==5,"same physical hull and equipment survive schedule")
	var record: Dictionary = lab.laboratory.snapshot()
	check(int(record.observations)>=DURATIONS[index] and record.history.size()>=mini(DURATIONS[index],900)
		and record.history.size()<=900,"bounded Lab history records full schedule")
	var consecutive := true
	var retained_ledger := true
	for row: Dictionary in record.history:
		retained_ledger=retained_ledger and int(row.get("combined_water_quantity",-1))==conserved
		retained_ledger=retained_ledger and int(row.get("external_water_quantity",-1))+int(row.get("owned_water_quantity",-1))==conserved
	for row: int in range(1,record.history.size()):
		consecutive=consecutive and int(record.history[row].physics_tick)==int(record.history[row-1].physics_tick)+1
	if preset.id=="neutral_flotation":
		check(evidence.peak_throttle==0.0 and is_equal_approx(evidence.minimum_weight,1.0)
			and is_equal_approx(evidence.maximum_weight,1.0),"neutral schedule maintains ordinary weight and zero throttle")
	check(consecutive,"scientific history retains each consecutive completed physical step")
	check(retained_ledger,"each retained completed-step record closes the full Water ledger")
	evidence.consecutive_history=consecutive
	evidence.retained_water_ledger=retained_ledger
	var state: Dictionary = rig.pixelboat_state()
	if index in [1,2,10]: check(float(evidence.maximum_weight)>1.5,"scheduled real effective-weight increase observed")
	if index in [2,10]: check(float(evidence.minimum_weight)<0.5,"scheduled real low-weight interval observed")
	if index in [3,4,7,10]: check(float(evidence.peak_throttle)>0.5,"scheduled ordinary propulsion observed")
	if index==5: check(float(state.ballast)==1.5 and absf(float(state.trim))<0.001,"scheduled real ballast redistribution completes")
	if index==6: check(int(evidence.minimum_payloads)==0,"both original physical payloads released")
	if index in [8,9]: check(float(evidence.maximum_water_mass)>0.1,"real cellular ingress changes vessel mass")
	evidence.final_water_mass=state.get("water_mass",0.0)
	evidence.final_y=ui.body_state(1).position.y
	evidence.native_ticks=native_tick()-begin_native
	evidence.physical_ticks=physics_tick()-begin_physical
	evidence.observations=record.observations
	evidence.history=record.history.size()
	evidence.completed=not lab.experiment_active and failures.is_empty()
	evidence.final_quantity=quantity(host.latest_snapshot)
	experiments.append(evidence)
	print("PIXELBOATS_LAB_SCHEDULE ",JSON.stringify(Catalog._json_value(evidence)))
	if not host.paused: check(ui.toggle_pause(),"pause completed original schedule")
	return failures.is_empty()

func finish() -> void:
	release_keys()
	check(experiments.size()==12,"all eleven original Lab schedules and Neutral Flotation completed")
	var worker: Variant = host.simulation_worker if host!=null else null
	var session: Variant = host.physical_actor_session if host!=null else null
	await release_host()
	var retired: bool = worker!=null and not worker._thread.is_started() and not is_instance_valid(session)
	check(retired,"native thread joined and mechanical owners retired")
	print("PIXELBOATS_LAB_CAMPAIGN_RESULT ",JSON.stringify(Catalog._json_value({"suite":"pixelboats_lab_campaign","passed":failures.is_empty(),
		"checks":checks,"failures":failures,"experiments":experiments,"owners_retired":retired,"source_revision":source_revision,
		"native_sha256":native_sha256,"platform":OS.get_name(),"elapsed_usec":Time.get_ticks_usec()-started})))
	quit(0 if failures.is_empty() else 1)
