extends "res://tests/test_megaflora_performance_app.gd"

# Separate diagnostic specimen. It does not replace the original 32,768-tick
# botanical performance fixture or claim botanical maturity qualification.
var step_requested_usec: int = 0
var step_render_before: int = 0
var step_upload_before: int = 0

func native_sample(phase: String, acknowledgement_ms: float = 0.0) -> Dictionary:
	var row := super.native_sample(phase,acknowledgement_ms)
	var state: CyberSimulationSnapshot = host.latest_snapshot
	row["step_requested_usec"] = step_requested_usec
	row["observed_usec"] = Time.get_ticks_usec()
	row["native_started_usec"] = state.last_native_tick_started_usec
	row["native_completed_usec"] = state.last_native_tick_completed_usec
	row["handoff_usec"] = state.worker_handoff_usec
	row["snapshot_serial"] = state.serial
	row["native_revision"] = state.simulation_world_revision
	row["render_revision"] = state.world_revision
	row["render_serial"] = state.render_snapshot_serial
	row["render_serial_before"] = step_render_before
	row["upload_serial"] = host.last_uploaded_render_snapshot_serial
	row["upload_serial_before"] = step_upload_before
	row["patch_bytes"] = state.render_patch_cells.size()
	row["copy_ms"] = state.snapshot_copy_time_ms
	row["publication_ms"] = state.snapshot_publication_time_ms
	row["render_exchange_ms"] = state.render_exchange_time_ms
	row["hard_surface_ms"] = state.hard_surface_packet_time_ms
	row["main_frame_ms"] = host.frame_time_ms
	return row

func literal_step(phase: String, require_rest: bool = false) -> bool:
	step_requested_usec = Time.get_ticks_usec()
	step_render_before = host.latest_snapshot.render_snapshot_serial
	step_upload_before = host.last_uploaded_render_snapshot_serial
	return await super.literal_step(phase,require_rest)

func exercise() -> bool:
	var data := Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(2048,1024))
	data.edits = [[0,1000,2048,8,58]]
	var generation := int(worker.paint_state().generation)
	if not check(bench.apply(data),"ordinary static terrain control admitted"): return false
	var request := int(host.pending_microscenario_apply.get("serial",0))
	if not await laboratory_installed("rest-publication-control",generation,request): return false
	bench.set_camera(2)
	for step: int in range(8):
		if not await literal_step("static-warmup"): return false
	for step: int in range(48):
		if not await literal_step("static-rest",true): return false
		var row: Dictionary = samples.back()
		if not check(row.render_serial==row.render_serial_before and row.upload_serial==row.upload_serial_before,
			"zero-work literal Step retains original render and upload serial"): return false
	return true

func run() -> void:
	root.size = Vector2i(1600,900)
	source_identity = identity()
	check(DisplayServer.get_name()!="headless","actual graphical display required")
	check(expected_native_sha256.length()==64 and source_identity.native_sha256==expected_native_sha256,
		"source-bound actual native extension required")
	if failures.is_empty():
		check(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary feature launcher loads")
		await scene_changed
		current_scene.launch("shared_workbench")
		await scene_changed
		host = current_scene
		bench = host.shared_workbench
		worker = host.simulation_worker
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
		if await until(ready,"initial ordinary native Workbench",180000):
			native_backend = int(worker.paint_state().generation)>0
			if native_backend: await exercise()
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	check(not is_instance_valid(host),"ordinary World and worker shut down naturally")
	check(identity()==source_identity,"source and runtime remain unchanged")
	var result := {"schema":"cybersand.rest-publication-diagnostic.v1","ok":failures.is_empty(),
		"checks":checks,"failures":failures,"source_identity":source_identity,"samples":samples,
		"scope":"Separate static-terrain literal-step diagnostic; not original botanical performance qualification",
		"physical_owner_acceptance":false,"disposition":"Draft/HOLD"}
	print("REST_PUBLICATION_DIAGNOSTIC ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
