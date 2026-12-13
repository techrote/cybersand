extends "res://tests/test_pixelboats_voyage.gd"

# Actual shared Workbench consumer, including the largest supported canvas.
# This headless-capable witness reports CPU/coupled clocks, never rendered FPS.
const Config=preload("res://scripts/pixelboats_config.gd")
const MEASURED_TICKS:=180
var profiles: Array[Dictionary]=[]

func release_keys() -> void:
	for code: Key in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT,KEY_CTRL,KEY_SPACE]: key(code,false)

func quantity(snapshot: CyberSimulationSnapshot) -> int:
	var external: Dictionary=snapshot.lab_context.get("wave_flow",{})
	var result: int=int(external.get("water_quantity",-1))
	for row: Dictionary in snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
		result+=int(row.get("flooding",{}).get("quantity",0))
	return result

func percentile(values: Array[float],fraction: float) -> float:
	if values.is_empty(): return -1.0
	var sorted:=values.duplicate()
	sorted.sort()
	return sorted[clampi(ceili(fraction*sorted.size())-1,0,sorted.size()-1)]

func profile(solver: String) -> bool:
	release_keys()
	var settings: Dictionary=Config.defaults("archipelago")
	settings.solver=solver
	var loading_started:=Time.get_ticks_usec()
	if not check(ui.pixelboats.load_scene("archipelago",settings,PRINCIPAL_EXTENT,&"pixelboat_rescue"),"ordinary "+solver+" maritime selection"): return false
	if not await until(installed,"largest "+solver+" World is admitted"): return false
	rig=ui.pixelboats.selected_rig()
	var load_usec:=Time.get_ticks_usec()-loading_started
	check(host.world_extent==PRINCIPAL_EXTENT,"entire principal canvas retained")
	check(host.physical_actor_session.bodies().size()==11,"real rescue, casualty and cargo roster installed")
	if not check(ui.toggle_pause(),"Play actual "+solver+" owners"): return false
	if not await advance("settle "+solver,120): return false
	var initial: CyberSimulationSnapshot=host.latest_snapshot
	var applied: Dictionary=initial.lab_context.get("wave_flow",{})
	var construction: Dictionary=applied.get("construction_options",{})
	check(applied.get("healthy",false) and not applied.get("enabled",true),"actual healthy non-Wave solver")
	check(bool(construction.get("workbench_pressure_bulk",false))==(solver=="pressure_bulk"),"native B2 admission matches exact user selection")
	check(construction.get("workbench_pressure_large_repair",false),"explicit large maritime pressure repair admitted")
	check(int(applied.get("workers_requested",0))==4,"scenario-local four-worker execution admitted")
	check(not initial.lab_context.get("water_driver",{}).get("settings",{}).get("enabled",true),"Wave-only actuator remains disabled for pressure laws")
	# Match the inherited principal-native population requirement. Archipelago
	# bathymetry has about 815k Water cells, rather than a rectangular ocean.
	check(int(applied.get("water_cells",0))>PRINCIPAL_EXTENT.x*20,"principal sea remains meaningfully populated")
	var begin_quantity:=quantity(initial)
	var begin_physical:=physics_tick()
	var begin_native:=native_tick()
	var begin_position: Vector2=ui.body_state(1).position
	var started_usec:=Time.get_ticks_usec()
	var previous_native:=begin_native
	var previous_physical:=begin_physical
	var previous_usec:=started_usec
	var native_ms: Array[float]=[]
	var coupled_ms: Array[float]=[]
	var publication: Array[Dictionary]=[]
	var expected_adapter: String="pressure_bulk_b2_maritime_v1" if solver=="pressure_bulk" else "pressure_flow_v1"
	var camera_far:=false
	var deadline:=Time.get_ticks_msec()+300000
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	while physics_tick()<begin_physical+MEASURED_TICKS and Time.get_ticks_msec()<deadline:
		if host.simulation_worker.has_failed(): break
		var snapshot: CyberSimulationSnapshot=host.latest_snapshot
		if snapshot.tick_index!=previous_native:
			previous_native=snapshot.tick_index
			native_ms.append(snapshot.simulation_time_ms)
			check(quantity(snapshot)==begin_quantity,"exact sampled exterior plus all vessel Water")
			check(snapshot.render_patch_rectangles.size()/6<=32768,"retained publication rectangle cap")
			check(snapshot.render_acknowledged_serial<=snapshot.render_snapshot_serial,"publication ACK never advances beyond emitted state")
			var rows: Array=snapshot.lab_context.get("workbench_gcr",{}).get("rows",[])
			check(not rows.is_empty() and rows[0].get("hydromechanics",{}).get("water_solver","")==expected_adapter,"completed mechanical receipt consumes selected Water law")
			if publication.size()<12 and (snapshot.tick_index-begin_native)%15==0:
				publication.append({"native_tick":snapshot.tick_index,"physical_tick":physics_tick(),
					"render_serial":snapshot.render_snapshot_serial,"acknowledged_serial":snapshot.render_acknowledged_serial,
					"rectangles":snapshot.render_patch_rectangles.size()/6,"bytes":snapshot.render_patch_cells.size(),
					"camera_origin":host.camera_origin})
		var current:=physics_tick()
		if current!=previous_physical:
			var now:=Time.get_ticks_usec()
			coupled_ms.append(float(now-previous_usec)/1000.0/maxi(1,current-previous_physical))
			previous_physical=current
			previous_usec=now
			var body: Dictionary=ui.body_state(1)
			check(Vector2(body.position).is_finite() and Vector2(body.linear_velocity).is_finite(),"finite real vessel motion")
			var attitude: float=wrapf(float(body.rotation),-PI,PI)+0.18*float(body.angular_velocity)
			key(KEY_A,attitude>0.045)
			key(KEY_D,attitude< -0.045)
			if current-begin_physical>=60 and not camera_far:
				ui._camera.select(0)
				ui.set_camera(0)
				host.camera_origin=Vector2(7600,420)
				host.update_worker_frame_state()
				camera_far=true
		await process_frame
	release_keys()
	var elapsed:=Time.get_ticks_usec()-started_usec
	var end_position: Vector2=ui.body_state(1).position
	check(physics_tick()-begin_physical>=MEASURED_TICKS and native_tick()-begin_native>=MEASURED_TICKS-1,"complete principal pressure consumer population")
	check(end_position.x-begin_position.x>12.0,"real propulsion moves vessel while camera observes distant coast")
	check(camera_far and host.camera_origin.x>7000.0,"offscreen vessel and native Water continue")
	check(quantity(host.latest_snapshot)==begin_quantity,"final complete Water custody closes")
	check(not host.simulation_worker.has_failed(),"principal pressure owner remains healthy")
	check(ui.toggle_pause(),"pause completed pressure profile")
	profiles.append({"solver":solver,"extent":PRINCIPAL_EXTENT,"body_count":11,"completed":physics_tick()-begin_physical>=MEASURED_TICKS,
		"native_ticks":native_tick()-begin_native,"physical_ticks":physics_tick()-begin_physical,
		"start":begin_position,"finish":end_position,"water_quantity":begin_quantity,
		"initial_water_cells":applied.water_cells,"camera_far":camera_far,"loading_usec":load_usec,
		"elapsed_usec":elapsed,"coupled_steps_per_second":float(physics_tick()-begin_physical)*1000000.0/maxi(1,elapsed),
		"native_step_ms":{"p50":percentile(native_ms,0.5),"p95":percentile(native_ms,0.95),"p99":percentile(native_ms,0.99)},
		"coupled_step_ms":{"p50":percentile(coupled_ms,0.5),"p95":percentile(coupled_ms,0.95),"p99":percentile(coupled_ms,0.99)},
		"godot_static_bytes":OS.get_static_memory_usage(),"publication":publication,"rendered_fps":null})
	return failures.is_empty()

func run() -> void:
	principal_world=true
	if await make_host():
		for solver: String in ["pressure","pressure_bulk"]:
			if not await profile(solver): break
	await finish()

func finish() -> void:
	check(profiles.size()==2,"both actual principal pressure consumers completed")
	print("PIXELBOATS_PRESSURE_WORKBENCH_RESULT ",JSON.stringify(Catalog._json_value({
		"suite":"pixelboats_pressure_workbench","passed":failures.is_empty(),"completed":profiles.size()==2,
		"checks":checks,"failures":failures,"source_revision":source_revision,"native_sha256":native_sha256,
		"headless":DisplayServer.get_name()=="headless","profiles":profiles})))
	await release_host()
	quit(0 if failures.is_empty() else 1)
