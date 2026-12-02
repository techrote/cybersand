extends "res://tests/pixelflyers/test_flight_workbench.gd"

const Values = preload("res://scripts/atmosphere_lab/state_values.gd")

func run() -> void:
	started_usec = Time.get_ticks_usec()
	native_sha256_start = FileAccess.get_sha256(native_path())
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	if await launcher(): await combined_weather()
	await finish()

func combined_weather() -> bool:
	if not await pause(): return false
	var config := Atmosphere.preset("expedition",Vector2(512,512))
	if not await edit("atmosphere",{"configuration":config}): return false
	var candidate: Dictionary = ui.applied.duplicate(true)
	candidate.actors[0].spawn = [130.0,100.0]
	candidate.actors[0].pixelflyers.flight.gravity = 0.0
	candidate.actors[0].pixelflyers.flight.body_drag_coefficient = 0.1
	candidate.actors[0]["pixelflyers_motion"] = {"velocity":[28.0,0.0],"angular_velocity":0.0}
	var epoch: int = host._physical_epoch
	if not check(ui.apply(candidate,true,0,false,false,{}, {},false),"retain World while preparing airborne reference"): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch,"reference installed"): return false
	var weather = ui.pixel_flight.weather
	check(weather!=null and weather.transport_enabled,"ordinary host owns bounded transported weather")
	var start_seconds: float = weather.seconds
	var start_tick: int = host.physical_actor_session.tick
	check(ui.toggle_pause(),"start actual weather and flight")
	if not await physics_steps(90,"shared weather advances with actual fixed steps"): return false
	if not await pause(): return false
	var completed: int = host.physical_actor_session.tick-start_tick
	check(absf(weather.seconds-start_seconds-float(completed)*host.physical_actor_session.bridge.fixed_delta())<0.000001,
		"one weather clock equals completed host physical progress")
	var retained_seconds: float = weather.seconds
	var owner_id: int = weather.get_instance_id()
	for frame: int in 12: await process_frame
	check(weather.seconds==retained_seconds,"presentation and pause do not advance weather")
	var paused_tick: int = host.physical_actor_session.tick
	check(ui.step_once(),"ordinary single-step accepted")
	if not await until(func() -> bool: return host.physical_actor_session.tick==paused_tick+1 and not ui.step_pending,"one completed paused step"): return false
	check(absf(weather.seconds-retained_seconds-host.physical_actor_session.bridge.fixed_delta())<0.000001,
		"single-step advances weather exactly once")
	retained_seconds = weather.seconds
	candidate = ui.applied.duplicate(true)
	var newcomer: Dictionary = Setup.instance("pxf_zephyr",int(candidate.next_id),Vector2(270,120))
	newcomer.pixelflyers.flight.gravity = 0.0
	newcomer.pixelflyers.assistance = "glide"
	newcomer["pixelflyers_motion"] = {"velocity":[40.0,0.0],"angular_velocity":0.0}
	candidate.actors.append(newcomer)
	candidate.next_id = int(candidate.next_id)+1
	epoch = host._physical_epoch
	check(ui.apply(candidate,true,0,false,false,{}, {},false),"staggered aircraft admission retains native World")
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch,"staggered aircraft installed"): return false
	check(ui.pixel_flight.weather.get_instance_id()==owner_id and weather.seconds==retained_seconds,"new aircraft preserves environmental identity and time")
	check(ui.toggle_pause(),"resume two actual aircraft")
	if not await physics_steps(45,"both aircraft sample evolving weather"): return false
	if not await pause(): return false
	var seen: Array = []
	for slot: int in host.physical_actor_session._rigs.size():
		var observation: Dictionary = host.physical_actor_session._view(slot,false).get("pixelflyers",{})
		if observation.is_empty(): continue
		var air: Dictionary = observation.atmosphere
		check(bool(air.get("shared_weather",false)),"each actual aircraft consumes the environment sampler")
		seen.append(float(air.weather_seconds))
		check(not observation.forces.is_empty() and bool(observation.forces.get("valid",false)),"shared wind enters valid actual flight forces")
	check(seen.size()==2 and seen[0]==seen[1],"staggered aircraft have identical sampled weather time")
	var before: Dictionary = weather.snapshot()
	var sampled_before: Dictionary = weather.sample(Vector2(245,136))
	if not await persistence(): return false
	var after: Dictionary = ui.pixel_flight.weather.snapshot()
	if not Values.equivalent(before,after):
		var before_file := FileAccess.open("user://aerogenesis-weather-before.json",FileAccess.WRITE)
		if before_file!=null: before_file.store_string(JSON.stringify(before,"",true,true)); before_file.close()
		var after_file := FileAccess.open("user://aerogenesis-weather-after.json",FileAccess.WRITE)
		if after_file!=null: after_file.store_string(JSON.stringify(after,"",true,true)); after_file.close()
	check(Values.equivalent(before,after),"actual Workbench save/reopen retains bounded weather state")
	var sampled_after: Dictionary = ui.pixel_flight.weather.sample(Vector2(245,136))
	check(Vector2(sampled_before.wind).distance_to(sampled_after.wind)<0.00001,"reopened ordinary environment samples identical air")
	check(ui.pixel_flight.weather.get_instance_id()!=owner_id,"reopen reconstructs semantic state in a fresh runtime")
	stages.append({"stage":"shared_weather_continuity","completed_steps":completed,"staggered_samples":seen,
		"weather_seconds":after.seconds,"snapshot_bytes":JSON.stringify(after).length(),"sample_wind":sampled_after.wind,
		"weather_diagnostics":ui.pixel_flight.weather.diagnostics()})
	return true

func finish() -> void:
	release_keys()
	if is_instance_valid(host):
		var worker = host.simulation_worker
		var owner_id := host.get_instance_id()
		host.queue_free()
		await process_frame
		await process_frame
		check(not is_instance_id_valid(owner_id) and not worker._thread.is_started(),"combined host completely retires")
	for label: String in save_names:
		if FileAccess.file_exists(Setup._path(label)):
			check(DirAccess.remove_absolute(Setup._path(label))==OK,"remove only fixture-owned save")
	var result := {"checks":checks,"failures":failures,"stages":stages,"diagnostics":diagnostics,
		"native_sha256":FileAccess.get_sha256(native_path()),"wall_seconds":float(Time.get_ticks_usec()-started_usec)/1000000.0,
		"scope":"Actual ordinary Main/Workbench/native World/Rapier, shared atmosphere, staggered aircraft, pause/single-step and complete save/reopen. Headless focus predicate only."}
	print("AEROGENESIS_CONTINUITY_RESULT "+JSON.stringify(result))
	quit(1 if not failures.is_empty() else 0)
