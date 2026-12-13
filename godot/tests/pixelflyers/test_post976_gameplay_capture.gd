extends "res://tests/pixelflyers/test_flight_rendered.gd"

# A continuous wall-clock recording of the production application. Pilot input
# uses Input.parse_input_event; setup/edit actions use existing Lab buttons.
# No body pose, velocity, native material or solver state is written here.
const INPUT_KEYS := [KEY_W,KEY_S,KEY_A,KEY_D,KEY_V,KEY_C,KEY_CTRL,KEY_SPACE,KEY_SHIFT,KEY_F]
var sequence: Array = []
var events: Array = []
var phases: Array = []
var checks := 0
var phase := "preparation"
var begun_usec := 0
var recording := false
var capture_running := false
var native_start := ""
var initial_state: Dictionary = {}
var before_damage: Dictionary = {}
var after_damage: Dictionary = {}
var before_payload: Dictionary = {}
var after_payload: Dictionary = {}
var uncaptured_measurement: Dictionary = {}

func require(value: bool, label: String) -> bool:
	checks += 1
	return super.require(value,label)

func seconds() -> float:
	return float(Time.get_ticks_usec()-begun_usec)/1000000.0 if begun_usec>0 else 0.0

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.window_id = root.get_window_id()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	events.append({"seconds":seconds(),"kind":"ordinary_key","key":OS.get_keycode_string(code),"pressed":down})

func release_keys() -> void:
	for code: Key in INPUT_KEYS: key(code,false)

func press(code: Key) -> void:
	key(code,true)
	key(code,false)

func _button(node: Node, caption: String) -> Button:
	if node is Button and node.text==caption: return node
	for child: Node in node.get_children():
		var found := _button(child,caption)
		if found!=null: return found
	return null

func lab_button(caption: String) -> bool:
	var button := _button(host.shared_workbench.pixel_flight.panel,caption)
	if not require(button!=null and not button.disabled,"Existing Lab button: "+caption): return false
	button.pressed.emit()
	events.append({"seconds":seconds(),"kind":"lab_button","caption":caption,
		"scope":"Existing player-visible button handler; selection widgets configured through their public values."})
	return true

func pilot_focus() -> bool:
	var lab = host.shared_workbench.pixel_flight.panel
	if is_instance_valid(lab) and lab.visible: lab._close()
	root.grab_focus()
	if not await wait_for(func() -> bool: return root.has_focus(),"Actual native pilot window focus",10000): return false
	var control: Control = root.gui_get_focus_owner()
	if control!=null: control.release_focus()
	release_keys()
	return true

func pause_boundary() -> bool:
	release_keys()
	if not await pilot_focus(): return false
	if not host.paused: press(KEY_P)
	host.update_worker_frame_state()
	var serial: int = host.simulation_worker.workbench_pause_request_serial()
	return await wait_for(func() -> bool: return ready() and host.paused and host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=serial,
		"Ordinary P pause reaches acknowledged material boundary",45000)

func resume_pilot() -> bool:
	if not await pilot_focus(): return false
	if host.paused: press(KEY_P)
	var start: int = host.physical_actor_session.tick
	return await wait_for(func() -> bool: return ready() and not host.paused \
		and host.physical_actor_session.tick>=start+3 and not host._actor_input_rearm,
		"Ordinary P resume and release-to-rearm",45000)

func observe() -> Dictionary:
	var snap: Dictionary = host.shared_workbench.pixelflyers_snapshot()
	var actor: Dictionary = snap.observation
	var aircraft: Dictionary = actor.get("pixelflyers",{})
	var force: Dictionary = aircraft.get("forces",{})
	var structure: Dictionary = aircraft.get("structure",{})
	var perf: Dictionary = snap.performance
	var weather: Dictionary = perf.get("weather",{})
	return {"seconds":seconds(),"phase":phase,"paused":host.paused,
		"engine_uptime_usec":Time.get_ticks_usec(),"rendered_frames":Engine.get_frames_drawn(),
		"epoch":host._physical_epoch,"physical_tick":snap.semantic_tick,"native_tick":snap.native_tick,
		"render_fps":snap.render_fps,"render_process_seconds":Performance.get_monitor(Performance.TIME_PROCESS),
		"mechanical_step_usec":perf.get("step_usec"),"mechanical_flush_usec":perf.get("flush_usec"),
		"collider_update_usec":perf.get("collider_update_usec"),"native_step_usec":perf.get("native_usec"),
		"worker_step_usec":perf.get("worker_step_usec"),"snapshot_copy_usec":perf.get("snapshot_copy_usec"),
		"weather_update_usec":weather.get("last_update_usec"),"weather_tick":weather.get("tick"),
		"weather_seconds":weather.get("seconds"),"godot_tracked_static_bytes":perf.get("godot_tracked_static_bytes"),
		"render_video_memory_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"timing":perf.get("timing",{}),"main_focus":root.has_focus(),
		"position":xy(actor.get("position",Vector2.ZERO)),"velocity":xy(actor.get("velocity",Vector2.ZERO)),
		"wind":xy(aircraft.get("atmosphere",{}).get("velocity",Vector2.ZERO)),
		"thrust":xy(force.get("thrust",Vector2.ZERO)),"lift":xy(force.get("lift",Vector2.ZERO)),
		"drag":xy(force.get("drag",Vector2.ZERO)),"assistance_force":xy(force.get("assistance_force",Vector2.ZERO)),
		"force_valid":force.get("valid",false),"airspeed":force.get("airspeed"),
		"mass":aircraft.get("mass"),"inertia":aircraft.get("inertia"),
		"occupied_cells":structure.get("occupied_cells"),"control_authority":structure.get("control_authority"),
		"propulsion_fraction":structure.get("propulsion_fraction"),"payload":aircraft.get("payload",{}),
		"worker_failed":host.simulation_worker.has_failed(),"presentation_error":host._workbench_frame_error}

func capture_sequence() -> void:
	capture_running = true
	while recording and seconds()<60.0:
		if not await completed_draw(): break
		var start := Time.get_ticks_usec()
		var viewport: Viewport = root
		var lab = host.shared_workbench.pixel_flight.panel
		if is_instance_valid(lab) and lab.visible: viewport = lab
		var frame: Image = viewport.get_texture().get_image()
		if frame==null or frame.is_empty():
			require(false,"Continuous viewport readback")
			break
		var row := observe()
		row["index"] = sequence.size()
		row["viewport"] = "flight_lab" if viewport!=root else "pilot"
		row["width"] = frame.get_width()
		row["height"] = frame.get_height()
		var name := "frames/%06d.png" % sequence.size()
		var path := directory.path_join(name)
		if not require(frame.save_png(path)==OK,"Continuous actual viewport frame retained"): break
		row["file"] = name
		row["sha256"] = FileAccess.get_sha256(path)
		row["capture_and_png_usec"] = Time.get_ticks_usec()-start
		sequence.append(row)
		# Sampling never changes the physical/native cadence. The actual observed
		# elapsed gap, including GPU readback and PNG overhead, is retained.
		await create_timer(0.08).timeout
	capture_running = false

func fly_segment(label: String, duration: float, payload: bool = false) -> bool:
	phase = label
	if not await resume_pilot(): return false
	var start := seconds()
	var start_state := observe()
	key(KEY_W,true)
	if payload: key(KEY_V,true)
	await create_timer(0.35).timeout
	key(KEY_W,false)
	key(KEY_D if label=="calm" else KEY_A,true)
	await create_timer(0.10).timeout
	key(KEY_D if label=="calm" else KEY_A,false)
	if payload:
		await create_timer(0.70).timeout
		key(KEY_V,false)
	while seconds()-start<duration:
		if not require(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),
			"Native and presentation ownership remain healthy during "+label): return false
		await create_timer(0.10).timeout
	var end_state := observe()
	var active_seconds: float = float(end_state.seconds)-float(start_state.seconds)
	phases.append({"phase":label,"start":start_state,"end":end_state,"wall_seconds":active_seconds,
		"observed_native_ticks_per_second":float(int(end_state.native_tick)-int(start_state.native_tick))/active_seconds,
		"observed_physical_ticks_per_second":float(int(end_state.physical_tick)-int(start_state.physical_tick))/active_seconds,
		"scope":"Rates use copied tick deltas divided by measured wall time; rendering and capture overhead are included."})
	return true

func measure_uncaptured() -> bool:
	# Bounded telemetry and process RSS observation remain, but this phase has
	# no GPU readback, PNG encoding or video work.
	phase = "uncaptured_calm"
	if not await resume_pilot(): return false
	var start := observe()
	var samples: Array = []
	key(KEY_W,true)
	await create_timer(0.35).timeout
	key(KEY_W,false)
	while seconds()-float(start.seconds)<10.0:
		if not require(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),
			"Healthy ordinary flight during uncaptured measurement"): return false
		samples.append(observe())
		await create_timer(0.10).timeout
	var end := observe()
	var elapsed: float = float(end.seconds)-float(start.seconds)
	uncaptured_measurement = {"phase":"calm","capture_enabled":false,"samples":samples,"start":start,"end":end,
		"wall_seconds":elapsed,"observed_render_frames_per_second":float(int(end.rendered_frames)-int(start.rendered_frames))/elapsed,
		"observed_native_ticks_per_second":float(int(end.native_tick)-int(start.native_tick))/elapsed,
		"observed_physical_ticks_per_second":float(int(end.physical_tick)-int(start.physical_tick))/elapsed,
		"scope":"Ten measured wall seconds of the same compact ordinary NIMBUS flight before recording. No GPU readback or PNG encoding; bounded telemetry/RSS observers remain. Explicit bounded hover assistance."}
	return await pause_boundary()

func prepare() -> bool:
	var ui = host.shared_workbench
	ui.pixel_flight.open()
	var lab = ui.pixel_flight.panel
	lab.tabs.current_tab = 0
	lab._select_value("environment","aerolab")
	lab._select_value("canvas",Vector2i(1024,1024))
	lab._select_value("aircraft","pxf_nimbus")
	var epoch: int = host._physical_epoch
	if not lab_button("Create selected flight world"): return false
	if not await wait_for(func() -> bool: return ready() and host._physical_epoch>epoch,
		"Compact NIMBUS environment installed through ordinary Lab",90000): return false
	lab.tabs.current_tab = 1
	lab._select_value("assistance","hover")
	if not lab_button("Apply assistance"): return false
	if not await wait_for(func() -> bool: return ready() and ui.pixelflyers_snapshot().state.get("assistance","")=="hover",
		"Explicit bounded hover assistance configured",45000): return false
	initial_state = observe()
	return await pilot_focus()

func gameplay() -> void:
	if not await prepare(): return
	begun_usec = Time.get_ticks_usec()
	if not await measure_uncaptured(): return
	phase = "calm"
	recording = true
	capture_sequence.call_deferred()
	if not await fly_segment("calm",6.0): return
	if not await pause_boundary(): return
	phase = "weather_configuration"
	var ui = host.shared_workbench
	ui.pixel_flight.open()
	var lab = ui.pixel_flight.panel
	lab.tabs.current_tab = 1
	lab._select_value("weather","gusts")
	if not lab_button("Stage field preset") or not lab_button("Apply staged atmosphere"): return
	if not await wait_for(func() -> bool: return ready(),"Ordinary gust configuration acknowledged",45000): return
	if not await fly_segment("gusts",6.0): return
	before_payload = observe()
	if not await fly_segment("payload_release",5.0,true): return
	after_payload = observe()
	if not await pause_boundary(): return
	phase = "laboratory_damage"
	before_damage = observe()
	ui.pixel_flight.open()
	lab.tabs.current_tab = 2
	var epoch: int = host._physical_epoch
	if not lab_button("Remove wing material"): return
	if not await wait_for(func() -> bool: return ready() and host._physical_epoch>epoch,
		"Laboratory wing removal reconstructs real structure",45000): return
	after_damage = observe()
	if not await fly_segment("damaged_flight",6.0): return
	release_keys()
	require(int(after_payload.payload.get("released",0))>int(before_payload.payload.get("released",0)),
		"Ordinary V releases native payload during continuous capture")
	require(int(after_payload.payload.stock)==int(after_payload.payload.supplied)+int(after_payload.payload.collected)-int(after_payload.payload.released),
		"Actual acknowledged payload ledger closes")
	require(int(after_damage.occupied_cells)<int(before_damage.occupied_cells) and float(after_damage.mass)<float(before_damage.mass),
		"Explicit laboratory damage changes actual structural cells and mechanical mass")
	var thrust_seen := false
	var wind_seen := false
	for row: Dictionary in sequence:
		thrust_seen = thrust_seen or Vector2(float(row.thrust[0]),float(row.thrust[1])).length()>1.0
		wind_seen = wind_seen or (row.phase=="gusts" and Vector2(float(row.wind[0]),float(row.wind[1])).length()>1.0)
	require(thrust_seen,"Ordinary thrust reaches the physical aircraft")
	require(wind_seen,"Nonzero gust airflow is observed by the aircraft")
	require(phases.size()==4,"Four continuous application phases completed")

func run() -> void:
	directory = OS.get_environment("PIXELFLYERS_GAMEPLAY_EVIDENCE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Continuous gameplay requires an actual display and explicit output directory.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory.path_join("frames"))
	var native_name := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	native_start = FileAccess.get_sha256("res://addons/cybersand_native/bin/"+native_name)
	root.size = Vector2i(1280,720)
	root.gui_embed_subwindows = true
	if require(change_scene_to_file("res://feature_launcher.tscn")==OK,"Production feature launcher"):
		if await wait_for(func() -> bool:
			host = root.get_node_or_null("Main")
			return ready(),"Production PixelFlyers initial application",90000):
			await gameplay()
	recording = false
	while capture_running: await process_frame
	await finish()

func finish() -> void:
	var elapsed := seconds()
	var context := {"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"vendor":RenderingServer.get_video_adapter_vendor(),"version":Engine.get_version_info()}
	if is_instance_valid(host):
		release_keys()
		var worker = host.simulation_worker
		host.queue_free()
		await process_frame
		await process_frame
		require(not worker._thread.is_started(),"Native worker joins after continuous capture")
	var result := {"schema":"pixelflyers-post976-continuous-gameplay-v1",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"native_sha256":native_start,
		"passed":failures.is_empty() and phases.size()==4 and sequence.size()>=30,
		"failures":failures,"checks":checks,"context":context,"elapsed_seconds":elapsed,
		"frames":sequence,"events":events,"phases":phases,"initial":initial_state,
		"uncaptured_measurement":uncaptured_measurement,
		"before_payload":before_payload,"after_payload":after_payload,
		"before_damage":before_damage,"after_damage":after_damage,
		"scope":"Continuous production application recording sampled after real draws. Ordinary keys use Input.parse_input_event, Lab changes use existing button handlers. Hover assistance is explicitly selected and applies bounded forces. Damage here is an explicit laboratory material cut, not a collision witness. No pose or velocity writes. PNG/readback overhead is included; this does not establish owner hardware performance or a successful destination landing."}
	var file := FileAccess.open(directory.path_join("receipt.json"),FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("PIXELFLYERS_GAMEPLAY_RESULT "+JSON.stringify({"passed":result.passed,"frames":sequence.size(),"phases":phases.size(),"failures":failures}))
	quit(0 if bool(result.passed) else 1)
