extends "res://tests/pixelflyers/test_flight_workbench.gd"

# Uses the original real Main/World/Rapier apparatus and production input.
# No postlaunch body transforms, velocity overrides, or artificial relocation.
const Environments = preload("res://scripts/pixelflyers/environments.gd")
const ROUTES := {"alpine_soaring":"pxf_zephyr","canyon_descent":"pxf_kestrel",
	"thermal_archipelago":"pxf_pelican","storm_corridor":"pxf_stratus",
	"industrial_airlift":"pxf_atlas","mountain_wave":"pxf_zephyr"}
const TARGET_STEPS := 1200
var route_result: Dictionary = {}
var route_id := ""
var route_status := "NOT_RUN"

func stats(values: Array) -> Dictionary:
	if values.is_empty(): return {"samples":0}
	values.sort()
	return {"samples":values.size(),"p50":values[floori(0.50*(values.size()-1))],
		"p95":values[floori(0.95*(values.size()-1))],"p99":values[floori(0.99*(values.size()-1))],"maximum":values[-1]}

func run() -> void:
	started_usec = Time.get_ticks_usec()
	native_sha256_start = FileAccess.get_sha256(native_path())
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixelflyers-route="): route_id = argument.trim_prefix("--pixelflyers-route=")
	if check(ROUTES.has(route_id),"Known sustained route") and await launcher():
		await sustain()
	await finish()

func sustain() -> void:
	var model: String = ROUTES[route_id]
	var extent: Vector2i = Environments.DEFAULTS[route_id]
	if not await install(route_id,extent,model): return
	var glide: bool = model=="pxf_zephyr"
	if not glide and not await edit("assistance",{"value":"attitude"}): return
	var before: Dictionary = ui.pixelflyers_snapshot()
	var origin: Vector2 = before.observation.position
	var epoch: int = host._physical_epoch
	var session_id: int = host.physical_actor_session.get_instance_id()
	var first_tick: int = host.physical_actor_session.tick
	var native_tick: int = host.latest_snapshot.tick_index
	var weather_start: float = ui.pixel_flight.weather.seconds
	var first_cargo: Dictionary = before.state.payload
	var last_cargo: Dictionary = first_cargo.duplicate(true)
	var trace: Array = []
	var samples := {"worker_ms":[],"rapier_ms":[],"aero_usec":[],"air_usec":[],"headless_frame_usec":[]}
	var start_usec := Time.get_ticks_usec()
	var prior_frame: int = start_usec
	var frame_intervals_seen := 0
	var frame_cursor := 0
	var max_x: float = origin.x
	var min_y: float = origin.y
	var max_y: float = origin.y
	var peak_speed: float = 0.0
	var max_air: float = 0.0
	var wet_samples := 0
	var in_bounds := 0
	var loaded_samples := 0
	var static_peak: int = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var next_sample := first_tick
	var last_tick := first_tick
	var maximum_gap := 0
	var previous_observed := first_tick
	var finite := true
	var continuous := true
	var ledger_ok := true
	var deadline := Time.get_ticks_msec()+240000
	if host.paused and not check(ui.toggle_pause(),"Start actual expedition"): return
	if not await physics_steps(3,"Expedition input rearm"): return
	if not glide: key(KEY_W,true)
	while Time.get_ticks_msec()<deadline:
		var now: int = Time.get_ticks_usec()
		# Fixed ring: retain at most 8192 headless intervals, including late
		# stalls, without unbounded growth during slow or uncapped runs.
		if samples.headless_frame_usec.size()<8192:
			samples.headless_frame_usec.append(now-prior_frame)
		else:
			samples.headless_frame_usec[frame_cursor] = now-prior_frame
			frame_cursor = (frame_cursor+1)%8192
		frame_intervals_seen+=1
		prior_frame = now
		if host._physical_epoch!=epoch or host.physical_actor_session.get_instance_id()!=session_id:
			continuous = false
			break
		last_tick = host.physical_actor_session.tick
		if host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty():
			finite = false
			break
		if last_tick>=next_sample:
			var snap: Dictionary = ui.pixelflyers_snapshot()
			var body: Dictionary = ui.body_state(ui.selected_id())
			var observation: Dictionary = snap.observation.get("pixelflyers",{})
			var force: Dictionary = observation.get("forces",{})
			var air: Dictionary = observation.get("atmosphere",{})
			if body.is_empty() or not bool(force.get("valid",false)) or not str(snap.observation.get("fault","")).is_empty():
				finite = false
				break
			var position: Vector2 = body.position
			var velocity: Vector2 = body.linear_velocity
			if not position.is_finite() or not velocity.is_finite() or not is_finite(float(body.rotation)) or not is_finite(float(body.mass)) or float(body.mass)<=0.0:
				finite = false
				break
			maximum_gap = maxi(maximum_gap,last_tick-previous_observed)
			previous_observed = last_tick
			max_x = maxf(max_x,position.x)
			min_y = minf(min_y,position.y)
			max_y = maxf(max_y,position.y)
			peak_speed = maxf(peak_speed,velocity.length())
			max_air = maxf(max_air,float(force.airspeed))
			if Rect2(Vector2.ZERO,Vector2(extent)).has_point(position): in_bounds+=1
			last_cargo = snap.state.payload
			ledger_ok = ledger_ok and int(last_cargo.stock)==int(last_cargo.supplied)+int(last_cargo.collected)-int(last_cargo.released)
			if int(last_cargo.stock)>0: loaded_samples+=1
			var hydro: Dictionary = observation.get("hydromechanics",{})
			if float(hydro.get("wet_area",0.0))>0.01: wet_samples+=1
			static_peak = maxi(static_peak,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
			samples.worker_ms.append(float(host.latest_snapshot.worker_step_time_ms))
			samples.rapier_ms.append(float(host.physical_actor_session.bridge.last_step_time_ms()))
			samples.aero_usec.append(float(force.get("aerodynamic_usec",0)))
			samples.air_usec.append(float(air.get("sample_usec",0)))
			trace.append({"step":last_tick-first_tick,"native_tick":host.latest_snapshot.tick_index,
				"position":[position.x,position.y],"velocity":[velocity.x,velocity.y],"airspeed":force.airspeed,
				"mass":body.mass,"angle":body.rotation,"wind":[Vector2(air.wind).x,Vector2(air.wind).y],
				"weather_seconds":ui.pixel_flight.weather.seconds,"cargo_stock":last_cargo.stock,
				"native_wet_area":hydro.get("wet_area",0.0),"material_revision":observation.structure.get("revision",-1)})
			next_sample = last_tick+30
		if last_tick-first_tick>=TARGET_STEPS: break
		await process_frame
	if not await pause(): return
	var wall: float = float(Time.get_ticks_usec()-start_usec)/1000000.0
	var completed: int = host.physical_actor_session.tick-first_tick if continuous else last_tick-first_tick
	var native_steps: int = host.latest_snapshot.tick_index-native_tick
	var weather_delta: float = ui.pixel_flight.weather.seconds-weather_start
	var continuity_ok: bool = continuous and finite and completed>=TARGET_STEPS and native_steps>=completed-2 		and absf(weather_delta-completed/60.0)<0.0001 and ledger_ok and not trace.is_empty()
	check(continuity_ok,"Sustained actual owner, 1200 steps, native progress, finite observations, coherent clock and cargo ledger")
	var forward: float = max_x-origin.x
	var progress_ok: bool = forward>=float(extent.x)*0.10 and in_bounds*5>=trace.size()*4
	var loaded_ok: bool = int(first_cargo.stock)==0 or loaded_samples>0
	check(loaded_ok,"Loaded models retain observed cargo during flight")
	route_status = "PASS" if continuity_ok and progress_ok and loaded_ok else ("INCONCLUSIVE" if continuity_ok and loaded_ok else "FAIL")
	var timings: Dictionary = {}
	for key_name: String in samples: timings[key_name] = stats(samples[key_name])
	route_result = {"environment":route_id,"aircraft":model,"extent":[extent.x,extent.y],
		"status":route_status,"continuity":continuity_ok,"forward_progress_cells":forward,
		"observed_travel_fraction":forward/float(extent.x),"destination_reached":max_x>=float(extent.x)*0.85,
		"initial_position":[origin.x,origin.y],"min_y":min_y,"max_y":max_y,
		"peak_ground_speed":peak_speed,"peak_airspeed":max_air,"physical_steps":completed,"native_steps":native_steps,
		"weather_seconds":weather_delta,"wall_seconds":wall,"semantic_steps_per_wall_second":completed/maxf(wall,0.0001),
		"trace":trace,"maximum_observation_gap_steps":maximum_gap,"in_bounds_samples":in_bounds,
		"cargo_before":first_cargo,"cargo_after":last_cargo,"loaded_samples":loaded_samples,"cargo_ledger_closed":ledger_ok,
		"native_wet_samples":wet_samples,"landing_status":"NOT_RUN","delivery_status":"NOT_RUN",
		"godot_tracked_static_peak_bytes":static_peak,"timings":timings,
		"headless_frame_intervals_seen":frame_intervals_seen,"headless_frame_window":"latest bounded 8192 intervals",
		"scope":"Stock launch and actual held inputs; optional stock attitude/glide assistance; no postlaunch relocation. "
			+"Twenty semantic seconds requested. Progress and destination separate; native wet area is not qualified landing. "
			+"Frame intervals are headless process cadence, not rendering FPS."}

func finish() -> void:
	release_keys()
	if is_instance_valid(host):
		var worker = host.simulation_worker
		var owner_id: int = host.get_instance_id()
		host.queue_free()
		await process_frame
		await process_frame
		check(not is_instance_id_valid(owner_id) and not worker._thread.is_started(),"Actual native owner retires")
	if not failures.is_empty(): route_status = "FAIL"
	var result := {"schema":"pixelflyers-sustained-route-v1","source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"native_sha256":FileAccess.get_sha256(native_path()),"native_sha256_start":native_sha256_start,
		"route":route_id,"status":route_status,"checks":checks,"failures":failures,"result":route_result,
		"stages":stages,"wall_seconds":float(Time.get_ticks_usec()-started_usec)/1000000.0}
	var path: String = OS.get_environment("PIXELFLYERS_SUSTAINED_EVIDENCE")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify(result,"\t"))
		file.close()
	print("PIXELFLYERS_SUSTAINED_RESULT "+JSON.stringify(result))
	quit(0 if route_status=="PASS" else 2 if route_status=="INCONCLUSIVE" else 1)
