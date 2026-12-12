extends SceneTree
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Worlds = preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_PRESENTATION_FAIL: "+label)

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func distribution(values: Array[float]) -> Dictionary:
	if values.is_empty(): return {}
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return {"samples":sorted.size(),"p50":sorted[int((sorted.size()-1)*0.50)],
		"p95":sorted[int((sorted.size()-1)*0.95)],"p99":sorted[int((sorted.size()-1)*0.99)],
		"maximum":sorted[-1]}

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	expect(DisplayServer.get_name()!="headless","actual graphical display is active")
	root.size = Vector2i(1920,1080)
	expect(change_scene_to_file("res://pixeltanks.tscn")==OK,"actual Workshop scene opens")
	await process_frame
	await process_frame
	var workshop: Node = current_scene
	var runtime: Node = workshop.runtime
	for scenario: Dictionary in [
		{"id":"compact","extent":Vector2i(1024,512),"environment":"suspension"},
		{"id":"traverse","extent":Vector2i(8192,1024),"environment":"traverse"},
		{"id":"ascent","extent":Vector2i(4096,2048),"environment":"ascent"}]:
		workshop._vehicles.select(Definitions.ids().find("scout"))
		workshop._architecture.select(0)
		workshop._canvases.select(Worlds.CANVASES.find(scenario.extent))
		workshop._worlds.select(Worlds.ENVIRONMENTS.find(scenario.environment))
		workshop._open()
		expect(runtime.active() and not runtime.failed,scenario.id+": actual canvas constructs")
		if not runtime.active() or runtime.failed: continue
		workshop._trace_mode.select(5 if scenario.id=="traverse" else (2 if scenario.id=="ascent" else 0))
		workshop._zoom = 1
		workshop._follow = true
		workshop._rearm = false
		workshop._focused = true
		workshop._experiment_tick = -1
		runtime.set_paused(true)
		await create_timer(0.5).timeout
		var initial: Vector2 = runtime.observation().position
		var first_tick: int = runtime.tick
		var frames: int = 0
		var intervals: Array[float] = []
		var first: int = Time.get_ticks_usec()
		var previous: int = first
		workshop._rearm = false
		key(KEY_D,true)
		runtime.set_paused(false)
		# Observe ordinary physics/process callbacks. Never manually advance.
		while Time.get_ticks_usec()-first < 8_000_000 and not runtime.failed:
			await process_frame
			var now: int = Time.get_ticks_usec()
			intervals.append((now-previous)/1000.0)
			previous = now
			frames += 1
		key(KEY_D,false)
		runtime.set_paused(true)
		var wall_seconds: float = (Time.get_ticks_usec()-first)/1000000.0
		var completed: int = runtime.tick-first_tick
		var state: Dictionary = runtime.observation()
		expect(not runtime.failed and state.position.is_finite(),scenario.id+": ordinary rendered run remains finite")
		expect(frames>=6 and completed>=30,scenario.id+": renderer and semantic clock both advance")
		expect(state.position.x>initial.x+5.0,scenario.id+": ordinary held drive makes physical progress")
		var step_ms: Array[float] = []
		for sample: Dictionary in runtime.history:
			step_ms.append(float(sample.get("step_ms",0.0)))
		var row := {"id":scenario.id,"extent":str(scenario.extent),"window_size":str(root.size),
			"seconds":wall_seconds,"render_frames":frames,"semantic_ticks":completed,
			"render_frames_per_second":frames/wall_seconds,"semantic_steps_per_second":completed/wall_seconds,
			"frame_interval_ms":distribution(intervals),"semantic_step_ms":distribution(step_ms),
			"distance":state.position.x-initial.x,"state":state}
		rows.append(row)
		print("PIXELTANKS_PRESENTATION_PROGRESS "+JSON.stringify(row))
		workshop._process(0.06)
		runtime.refresh_render(true)
		await process_frame
		await RenderingServer.frame_post_draw
		var output: String = OS.get_environment("CYBERSAND_PIXELTANKS_OUTPUT")
		if not output.is_empty():
			DirAccess.make_dir_recursive_absolute(output)
			var capture: Image = root.get_texture().get_image()
			expect(not capture.is_empty() and capture.save_png(output.path_join(scenario.id+"-presentation.png"))==OK,
				scenario.id+": actual post-drive image retained")
	workshop.queue_free()
	await process_frame
	await process_frame
	print("PIXELTANKS_PRESENTATION_RESULT "+JSON.stringify({"schema":1,"checks":checks,"failures":failures,
		"rows":rows,"seconds":(Time.get_ticks_usec()-started)/1000000.0,
		"headless":DisplayServer.get_name()=="headless","renderer":RenderingServer.get_video_adapter_name(),
		"scope":"ordinary rendered application callbacks with real held input; hosted cohort, no owner-hardware FPS claim",
		"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)
