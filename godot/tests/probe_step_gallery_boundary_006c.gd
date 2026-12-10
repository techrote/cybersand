extends "res://tests/test_workbench_step_material_completion.gd"

## Read-only observation of the original Step-to-gallery boundary. A false
## gallery predicate is retained as an observation; this is not a replacement
## acceptance test and never waits to make that original predicate pass.
const BOUNDARY_STEPS := 257
var boundary_rows: Array[Dictionary] = []
var output_path := OS.get_environment("CYBERSAND_006C_BOUNDARY_OUTPUT")


func source_identity() -> Dictionary:
	var result := {}
	for path: String in [get_script().resource_path,"res://scripts/main.gd",
		"res://scripts/shared_workbench.gd","res://scripts/simulation_worker.gd",
		"res://scripts/vapour_source_certificate.gd","res://scripts/exact_material_upload.gd",
		"res://scripts/emission_presentation_reuse.gd",
		"res://tests/material_renaissance_002_test.gd",
		"res://tests/test_workbench_step_material_completion.gd"]:
		result[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
	return result


func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1600,900)
	var source_before := source_identity()
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	host = current_scene
	panel = host.shared_workbench
	var before_images := {}
	var after_images := {}
	var terminal_boundary := {}
	var eventual_pause := {}
	if await until(idle,"ordinary Workbench installed") and await install_material_fixture(false):
		panel.set_camera(2)
		if await until(func() -> bool: return idle() and image_current() and bool(host.simulation_worker.paint_state().paused),
			"initial static World is actually paused and published"):
			before_images = state_row("before-boundary-observation")
			for index: int in range(BOUNDARY_STEPS):
				var before_state: Dictionary = host.simulation_worker.paint_state()
				var before_tick := int(before_state.tick)
				var began := Time.get_ticks_usec()
				if not require(panel.step_once(),"ordinary Step admitted "+str(index)): break
				if not await until(func() -> bool: return not panel.step_pending \
					and host.latest_snapshot.tick_index == before_tick+1 \
					and int(host.simulation_worker.paint_state().tick) == before_tick+1,
					"original exact one-tick acknowledgement "+str(index)): break
				# This is the same immediate paused predicate used by the original
				# gallery. Read it before hashes, another await, or any new action.
				var state: Dictionary = host.simulation_worker.paint_state()
				var row := {"index":index,"time_usec":Time.get_ticks_usec(),
					"ack_usec":Time.get_ticks_usec()-began,"host_paused":host.paused,
					"paint_paused":bool(state.paused),"gallery_boundary":host.paused and bool(state.paused),
					"snapshot_paused":host.latest_snapshot.paused,"step_pending":panel.step_pending,
					"generation":int(state.generation),"before_tick":before_tick,"tick":int(state.tick),
					"snapshot_tick":host.latest_snapshot.tick_index,"revision":int(state.revision),
					"snapshot_serial":host.latest_snapshot.serial,
					"simulation_revision":host.latest_snapshot.simulation_world_revision,
					"uploaded_revision":host.last_uploaded_revision,
					"uploaded_generation":host.last_uploaded_world_generation,
					"uploaded_serial":host.last_uploaded_render_snapshot_serial,
					"completion_ready":state.get("paused_step_completion_ready",{}),
					"disposition":state.get("paused_step_disposition",{}),
					"native_started_usec":host.latest_snapshot.last_native_tick_started_usec,
					"native_completed_usec":host.latest_snapshot.last_native_tick_completed_usec}
				boundary_rows.append(row)
				require(image_current(),"completed Step retains authoritative material image "+str(index))
			if not boundary_rows.is_empty(): terminal_boundary = boundary_rows.back().duplicate(true)
			var returned := Time.get_ticks_usec()
			var frames_waited := 0
			while not bool(host.simulation_worker.paint_state().paused) and Time.get_ticks_usec()-returned<1000000:
				await process_frame
				frames_waited += 1
			var final_state: Dictionary = host.simulation_worker.paint_state()
			eventual_pause = {"paint_paused":bool(final_state.paused),"frames_waited":frames_waited,
				"elapsed_usec":Time.get_ticks_usec()-returned,"tick":int(final_state.tick),
				"scope":"diagnostic after all original immediate predicates; no acceptance repaired"}
			after_images = state_row("after-boundary-observation")
	require(boundary_rows.size()==BOUNDARY_STEPS,"complete bounded observation")
	require(before_images.get("image_sha256","") == after_images.get("image_sha256","missing"),
		"static authoritative image unchanged through exact native Steps")
	var refused := 0
	for row: Dictionary in boundary_rows:
		if not row.gallery_boundary: refused += 1
	var native_path := "res://addons/cybersand_native/bin/" + (
		"cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")
	var result := {"schema":"cybersand.006c.step-gallery-boundary.v1","checks":checks,"failures":failures,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"source_sha256":source_before,
		"source_unchanged":source_identity()==source_before,"native_sha256":FileAccess.get_sha256(native_path),
		"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"steps":BOUNDARY_STEPS,
		"rows":boundary_rows,"gallery_predicate_false_count":refused,"terminal_boundary":terminal_boundary,
		"eventual_pause":eventual_pause,"before_images":before_images,"after_images":after_images,
		"original_acceptance":false,"scope":"Original Step and original immediate gallery predicate observed without authority changes"}
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	result.natural_shutdown = not is_instance_valid(host)
	if not output_path.is_empty():
		var file := FileAccess.open(output_path,FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(result,"  ")+"\n")
	print("STEP_GALLERY_BOUNDARY_006C ",JSON.stringify({"checks":checks,"failures":failures,
		"steps":boundary_rows.size(),"gallery_predicate_false_count":refused,"terminal_boundary":terminal_boundary}))
	quit(0 if failures.is_empty() else 1)
