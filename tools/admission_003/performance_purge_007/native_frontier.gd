extends SceneTree

## Additive same-host native comparison. This never changes a production gate.
## The owning Python runner supplies a tiny project and an authenticated binary.
## These are native-call and projection timings, not rendered gameplay frames.

func _init() -> void:
	call_deferred("_run")


func _hash_bytes(value: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(value)
	return context.finish().hex_encode()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _run() -> void:
	var request_path := OS.get_environment("CYBERSAND_007_NATIVE_REQUEST")
	var request: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(request_path))
	if not ClassDB.class_exists("CyberNativeCellWorld"):
		_fail("Authenticated native extension did not load")
		return
	# Both authenticated versions already collect these cumulative stages.
	# This existing option exposes their status; it does not select tiled work.
	ProjectSettings.set_setting("cybersand/pubpres_wave_column_probe", true)
	var world: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	var side := int(request.side)
	var fixture := str(request.fixture)
	var samples := int(request.samples)
	var warmup := int(request.warmup)
	var projection := str(request.projection)
	var options := {"workers":int(request.workers), "telemetry":false,
		"extent":Vector2i(side, side), "wave_flow":fixture == "water_wave",
		"wave_substeps":1}
	if not world.diagnostic_reset(options):
		_fail("Native diagnostic construction refused")
		return
	world.set_simulation_window(Vector2i.ZERO, Vector2i(side, side), 0, 0)
	var rectangles: Array = []
	if fixture != "empty":
		rectangles = [[0,0,side,2,1], [0,0,2,side,1],
			[side-2,0,2,side,1], [0,side-2,side,2,1]]
	if fixture == "settled":
		for y: int in range(16, side - 32, 48):
			for x: int in range(16, side - 32, 48):
				rectangles.append([x,y,28,24,1])
	elif fixture == "sand_water":
		for y: int in range(16, side - 32, 48):
			for x: int in range(16, side - 32, 48):
				rectangles.append([x,y,28,24,2 if (x+y)%96 == 32 else 3])
	elif fixture in ["water", "water_wave"]:
		rectangles.append([8,8,int(side*0.45),int(side*0.65),3])
	elif fixture != "empty":
		_fail("Unknown fixture")
		return
	for rectangle: Array in rectangles:
		if not world.diagnostic_fill_rect(Vector2i(rectangle[0],rectangle[1]),
				Vector2i(rectangle[2],rectangle[3]),rectangle[4]):
			_fail("Native fixture fill refused")
			return
	var initial_materials: PackedByteArray = world.get_cells()
	var policy: Dictionary = world.get_liquid_solver_policy()
	var initial_state: Dictionary = world.diagnostic_snapshot(Vector2i.ZERO,Vector2i.ONE)
	var rows: Array = []
	var wave_before: Dictionary = {}
	var wall_started := Time.get_ticks_usec()
	for tick: int in range(warmup + samples):
		if tick == warmup and fixture == "water_wave":
			wave_before = world.get_wave_flow_status().duplicate(true)
		if fixture == "sand_water" and tick % 12 == 0:
			for x: int in range(32, side - 32, 64):
				world.emit_disc(x,12,8,2 if x%128 == 32 else 3,0)
		var began := Time.get_ticks_usec()
		if not world.simulation_tick():
			_fail(str(world.get_last_tick_error()))
			return
		var completed := Time.get_ticks_usec()
		var packet: Dictionary = {}
		if projection != "none":
			packet = world.take_render_snapshot(projection == "full")
			if packet.get("failed", false):
				_fail("Projection failed")
				return
		var projected := Time.get_ticks_usec()
		if tick >= warmup:
			rows.append({"tick":tick+1, "call_usec":completed-began,
				"native_usec":float(world.get_simulation_time_ms())*1000.0,
				"projection_usec":projected-completed,
				"moves":int(world.get_moves_last_tick()),
				"scanned":int(world.scanned_last_tick),
				"scheduler_jobs":int(world.get_scheduler_jobs_last_tick()),
				"parallel_phases":int(world.get_scheduler_parallel_phases_last_tick())})
	var wall_finished := Time.get_ticks_usec()
	var wave_after: Dictionary = world.get_wave_flow_status().duplicate(true) if fixture == "water_wave" else {}
	var terminal: Dictionary = world.diagnostic_snapshot(Vector2i.ZERO, Vector2i.ONE)
	var materials: PackedByteArray = world.get_cells()
	var result := {"schema":"cybersand.007.native-frontier.v1", "request":request,
		"engine":Engine.get_version_info(), "rendering":"headless; no GPU timing",
		"physical_gpu":false, "gameplay_fps_measured":false,
		"configured_workers":int(world.get_worker_threads()),
		"effective_policy":policy, "initial_material_sha256":_hash_bytes(initial_materials),
		"initial_state_hash":initial_state.get("hash", ""),
		"terminal_material_sha256":_hash_bytes(materials),
		"terminal_state_hash":terminal.get("hash", ""),
		"completed_ticks":terminal.get("completed_ticks", -1),
		"attempted_ticks":terminal.get("attempted_ticks", -1),
		"failed":terminal.get("failed", true),
		"wave_status_before_measured":wave_before,"wave_status_after_measured":wave_after,
		"measured_rows":rows, "total_loop_usec_including_warmup":wall_finished-wall_started}
	var output := FileAccess.open(str(request.output), FileAccess.WRITE)
	if output == null:
		_fail("Cannot write raw comparison result")
		return
	output.store_string(JSON.stringify(result,"  ")+"\n")
	output.close()
	print("CYBERSAND_007_NATIVE_FRONTIER ", JSON.stringify({"fixture":fixture,
		"side":side,"workers":request.workers,"samples":rows.size(),
		"completed_ticks":result.completed_ticks,"output":request.output}))
	quit(0)
