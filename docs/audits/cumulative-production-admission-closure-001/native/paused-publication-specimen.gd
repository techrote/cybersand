extends SceneTree

# Diagnostic only: block the presentation owner without changing the native
# worker, its cadence, its status publications or any acknowledgement gate.
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func record(label: String, value: Dictionary = {}) -> void:
	value["phase"] = label
	value["observed_usec"] = Time.get_ticks_usec()
	print("PAUSED_PUBLICATION_DIAGNOSTIC " + JSON.stringify(value))

func observe(state: CyberSimulationSnapshot) -> Dictionary:
	return {"serial":state.serial,"tick":state.tick_index,"paused":state.paused,
		"world_generation":state.render_world_generation,"render_serial":state.render_snapshot_serial,
		"native_completed_usec":state.last_native_tick_completed_usec,
		"worker_step_ms":state.worker_step_time_ms,"copy_ms":state.snapshot_copy_time_ms,
		"publication_ms":state.snapshot_publication_time_ms,
		"render_exchange_ms":state.render_exchange_time_ms,
		"hard_surface_ms":state.hard_surface_packet_time_ms,
		"patch_bytes":state.render_patch_cells.size(),"cells":state.cells.size()}

func expect(value: bool, message: String) -> void:
	if not value: failures.append(message)

func _run() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	expect(ClassDB.class_exists(&"CyberNativeCellWorld"),"real native runtime exists")
	if not failures.is_empty(): record("terminal",{"ok":false,"failures":failures}); quit(1); return
	var worker := CyberSimulationWorker.new()
	worker.set_frame_state(0.0,false,true,Vector2i(512,512),Vector2i.ZERO,Vector2i(1024,1024),0,0,false,false,true)
	expect(worker.start_worker(Vector2(150,145))==OK,"worker starts")
	var initial: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
	expect(initial!=null,"initial snapshot exists")
	if initial==null: worker.stop_worker(); record("terminal",{"ok":false,"failures":failures}); quit(1); return
	# The immediate start receipt predates consumption of the paused frame.
	var deadline: int = Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<deadline:
		initial = worker.take_latest_snapshot(-1)
		if initial!=null and initial.paused: break
		await process_frame
	expect(initial.paused,"actual native owner acknowledged initial pause")
	var stable_tick: int = initial.tick_index
	var stable_render: int = initial.render_snapshot_serial
	var stable_generation: int = initial.render_world_generation
	var stable_cells: PackedByteArray = initial.cells.duplicate()
	var stable_patches: PackedByteArray = initial.render_patch_cells.duplicate()
	for attempt: int in range(3):
		var before: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
		var start_usec := Time.get_ticks_usec()
		record("blocked_start",{"attempt":attempt,"snapshot":observe(before)})
		OS.delay_msec(5000)
		var after: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
		var row := {"attempt":attempt,"wall_ms":float(Time.get_ticks_usec()-start_usec)/1000.0,
			"serial_delta":after.serial-before.serial,"snapshot":observe(after)}
		expect(after.serial>before.serial,"paused status continues while main blocked")
		expect(after.tick_index==stable_tick and after.render_snapshot_serial==stable_render and
			after.render_world_generation==stable_generation,"paused clock and material generation stay fixed")
		expect(after.cells==stable_cells and after.render_patch_cells==stable_patches,"published material bytes remain identical")
		expect(after.last_native_tick_completed_usec==initial.last_native_tick_completed_usec,"status does not invent native completion")
		record("blocked_end",row)
	# Sample existing per-publication timing fields while the presentation owner
	# is responsive. This read-only observer does not enable production tracing.
	var samples: Array = []
	var serial: int = -1
	deadline = Time.get_ticks_msec()+5000
	record("sampling_start")
	while Time.get_ticks_msec()<deadline:
		var state: CyberSimulationSnapshot = worker.take_latest_snapshot(serial)
		if state!=null:
			serial = state.serial
			samples.append(observe(state))
			expect(state.tick_index==stable_tick,"paused sampled clock remains fixed")
		await process_frame
	record("sampling_end",{"samples":samples})
	worker.stop_worker()
	record("terminal",{"ok":failures.is_empty(),"failures":failures,
		"renderer":RenderingServer.get_rendering_device()!=null,
		"world_extent":[1024,1024],"native_workers":1,"sample_count":samples.size()})
	quit(0 if failures.is_empty() else 1)
