extends "res://tests/test_workbench_step_material_completion.gd"

## Additive fixed native work through ordinary Workbench Step. Original fixtures
## and their deadlines are unchanged. The owner value API obtains physical hashes
## outside measured blocks; this probe never touches a World or worker schedule.
const STEPS := 32
const POPULATIONS := ["empty", "sparse", "water", "dense_mixed", "original_botanical_seed"]
var fixed_rows: Array[Dictionary] = []
var fixed_blocks: Array[Dictionary] = []
var output_path := OS.get_environment("CYBERSAND_006C_FIXED_STEPS_OUTPUT")
var source_hashes: Dictionary = {}
var source_arm := OS.get_environment("CYBERSAND_006C_FIXED_SOURCE_ARM")


func source_identity() -> Dictionary:
	var result := {}
	for path: String in ["res://scripts/main.gd", "res://scripts/exact_material_upload.gd",
		"res://scripts/palette_material_domain_certificate.gd", "res://scripts/vapour_source_certificate.gd",
		"res://scripts/emission_presentation_reuse.gd", "res://scripts/simulation_worker.gd",
		"res://tests/test_workbench_step_material_completion.gd", get_script().resource_path]:
		result[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
	return result


func choose_arm(candidate: bool) -> void:
	if not source_arm.is_empty(): return
	# Fixed launch owns both optional resources for every arm. This diagnostic
	# switches only their exact optimizations; normal effects/quality remain live.
	host._exact_material_upload.enabled = candidate
	host._palette_domain_certificate.exact_upload_enabled = candidate
	host._vapour_source_certificate._native_scan_requested = candidate
	host._emission_presentation_reuse_requested = candidate
	if not candidate:
		host._emission_presentation_reuse.refuse("fixed_work_literal_arm")
		host.glow_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func request_value(request: Dictionary) -> Dictionary:
	var worker: Object = host.simulation_worker
	var admitted: Dictionary = worker.persistent_request(request)
	if not require(admitted.get("ok", false), "read-only physical witness admitted: " + str(admitted)): return {}
	var token := int(admitted.token)
	if not await until(func() -> bool: return worker.persistent_poll(token).get("status", "") != "pending",
		"read-only physical witness completes"): return {}
	var result: Dictionary = worker.persistent_poll(token)
	require(result.get("ok", false) and result.get("status", "") == "complete", "physical witness succeeded")
	return result


func physical_witness(label: String) -> Dictionary:
	var operation := "006c-fixed-" + label
	var frozen := await request_value({"kind":"freeze", "operation_id":operation, "expected_generation":generation()})
	if frozen.is_empty() or not frozen.get("ok", false): return {}
	var witnessed := await request_value({"kind":"status", "operation_id":operation})
	var released := await request_value({"kind":"release", "operation_id":operation})
	require(not released.get("lease_held", true), "physical witness releases original owner")
	var fence: Dictionary = witnessed.get("result", {}).get("owner_fence", {}).duplicate(true)
	require(not str(fence.get("physical_hash", "")).is_empty(), "original native physical hash is present")
	return fence


func recipe(population: String) -> Dictionary:
	var size := Vector2i(2048,1024) if population == "original_botanical_seed" else Vector2i(512,512)
	var result: Dictionary = Setup.fresh(panel._liquids.bridge.default_liquid_policy(), size)
	result.edits = []
	if population == "original_botanical_seed":
		var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/megaflora_performance_rest_cut.json"))
		result.edits = original.rectangles.duplicate(true)
	elif population != "empty":
		result.edits = [[0,500,512,4,Setup.WALL],[0,0,4,500,Setup.WALL],[508,0,4,500,Setup.WALL]]
		if population == "sparse": result.edits.append_array([[32,340,4,4,Setup.WALL],[240,180,8,4,Setup.WALL]])
		if population == "water": result.edits.append_array([[4,300,192,200,Setup.WATER],[196,440,312,60,Setup.WATER]])
		if population == "dense_mixed":
			result.edits.append_array([[4,300,200,200,Setup.WATER],[220,80,160,160,2],[390,180,100,100,56]])
	return result


func resource_sample() -> Dictionary:
	if OS.get_name() != "Linux": return {}
	var file := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if file == null: return {}
	var text := file.get_line()
	file.close()
	var closing := text.rfind(")")
	if closing < 0: return {}
	var fields := text.substr(closing+2).split(" ",false)
	if fields.size()<22: return {}
	return {"user_cpu_ticks":int(fields[11]),"system_cpu_ticks":int(fields[12]),
		"virtual_bytes":int(fields[20]),"resident_pages":int(fields[21])}


func boundary() -> Dictionary:
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	return {"time_usec":Time.get_ticks_usec(), "generation":generation(), "tick":snap.tick_index,
		"native_started_usec":snap.last_native_tick_started_usec, "native_completed_usec":snap.last_native_tick_completed_usec,
		"physics_handoff_usec":snap.first_physics_handoff_usec, "worker_handoff_usec":snap.worker_handoff_usec,
		"native_ms":snap.simulation_time_ms, "worker_step_ms":snap.worker_step_time_ms,
		"snapshot_copy_ms":snap.snapshot_copy_time_ms, "render_exchange_ms":snap.render_exchange_time_ms,
		"snapshot_publication_ms":snap.snapshot_publication_time_ms, "hard_surface_packet_ms":snap.hard_surface_packet_time_ms,
		"visited_cells":snap.scanned_last_tick, "scheduled_jobs":snap.scheduler_jobs_last_tick,
		"eligible_blocks":snap.eligible_blocks_last_tick, "moves":snap.moves_last_tick,
		"publication_serial":snap.serial, "render_serial":snap.render_snapshot_serial,
		"render_generated_usec":snap.render_generated_usec, "uploaded_serial":host.last_uploaded_render_snapshot_serial,
		"revision":snap.simulation_world_revision, "image_current":image_current(),
		"process_frame":Engine.get_process_frames(), "rendered_frame":Engine.get_frames_drawn(),
		"memory_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"process_resources":resource_sample(),
		"publication":host.material_publication_status(),
		"source_scan":host._vapour_source_certificate.source_scan_status() \
			if host._vapour_source_certificate.has_method("source_scan_status") else {}}


func readback_pair(label: String) -> Dictionary:
	# Actual returned texture bytes are read outside all measured Steps. The
	# original host's logical CPU image remains the independent byte oracle.
	var result := {}
	for slot: String in ["current", "previous"]:
		var value: Texture2D = host.texture if slot == "current" else host.previous_texture
		var actual := value.get_image()
		var expected: PackedByteArray = host._presentation_current_bytes if slot == "current" else host._presentation_previous_bytes
		if not require(actual != null and not actual.is_empty(), "actual " + slot + " history readback exists"): return {}
		var original_format := actual.get_format()
		actual.convert(host.image.get_format())
		var bytes := actual.get_data()
		require(bytes == expected, "actual " + slot + " history equals immutable CPU bytes")
		result[slot] = {"sha256":bytes_sha(bytes),"bytes":bytes.size(),"format":original_format,
			"logical_format":actual.get_format(),"size":[actual.get_width(),actual.get_height()]}
		if not output_path.is_empty():
			var raw_path := output_path.get_basename()+"-"+label+"-"+slot+".bin"
			var file := FileAccess.open(raw_path, FileAccess.WRITE)
			file.store_buffer(bytes)
			result[slot].file = raw_path.get_file()
	return result


func one_fixed_block(population: String, ordinal: int, candidate: bool) -> bool:
	choose_arm(candidate)
	var setup := recipe(population)
	# Two ordinary Apply transactions normalize both presentation histories.
	# The first historical measurement omitted this and is retained as adverse
	# unmatched-history evidence; its equal native work alone cannot qualify it.
	for installation: int in range(2):
		var before_generation := generation()
		if not require(panel.apply(setup), "fixed population Apply admitted"): return false
		if not await installed_after(before_generation, "fixed population " + population): return false
		if not await until(func() -> bool: return idle() and image_current() and host.paused, "fixed population paused/current"): return false
	panel.set_camera(2)
	# Let the authored camera and each real target return before the timed work.
	for warm: int in range(8): await process_frame
	var first_physical := await physical_witness(str(ordinal) + "-before")
	if first_physical.is_empty(): return false
	var first := state_row(population + "_before")
	if not require(first.current_sha256 == first.previous_sha256 and first.image_sha256 == first.current_sha256,
		"both initial histories normalized through ordinary Apply"): return false
	var first_readback := readback_pair(population+"-"+str(ordinal)+"-before")
	var first_boundary := boundary()
	for index: int in range(STEPS):
		var before := boundary()
		var requested := Time.get_ticks_usec()
		if not require(panel.step_once(), "fixed original Step admitted"): return false
		var frames: Array[Dictionary] = []
		var previous := requested
		while panel.step_pending and Time.get_ticks_usec() - requested < 90000000:
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append({"time_usec":now,"interval_usec":now-previous,
				"last_main_process_usec":host._foundation_process_usec,
				"last_material_consume_usec":host._foundation_material_usec,
				"last_shader_update_usec":host._foundation_shader_usec})
			previous = now
		var observed := Time.get_ticks_usec()
		var after := boundary()
		var after_images := state_row(population+"-"+str(index)+"-acknowledged")
		require(not panel.step_pending and int(after.tick) == int(before.tick)+1,
			"fixed Step completes exactly one native tick")
		require(after.generation == before.generation and after.image_current,
			"fixed Step keeps generation and authoritative image before acknowledgement")
		require(not host.simulation_worker.has_failed() and not host.latest_snapshot.simulation_failed,
			"fixed Step preserves healthy native owner")
		fixed_rows.append({"population":population,"ordinal":ordinal,"candidate":candidate,"index":index,
			"requested_usec":requested,"observed_usec":observed,"elapsed_usec":observed-requested,
			"before":before,"after":after,"frames":frames,"acknowledged_images":after_images})
	var last := state_row(population + "_after")
	var last_boundary := boundary()
	var last_readback := readback_pair(population+"-"+str(ordinal)+"-after")
	var last_physical := await physical_witness(str(ordinal) + "-after")
	require(int(last.tick)-int(first.tick)==STEPS, "complete fixed native work count")
	fixed_blocks.append({"population":population,"ordinal":ordinal,"candidate":candidate,"steps":STEPS,
		"recipe_sha256":JSON.stringify(setup).sha256_text(),"first":first,"last":last,
		"first_boundary":first_boundary,"last_boundary":last_boundary,
		"first_physical":first_physical,"last_physical":last_physical,
		"first_readback":first_readback,"last_readback":last_readback})
	print("GRAPHICAL_FIXED_STEPS_006C_BLOCK ", JSON.stringify({"population":population,"ordinal":ordinal,
		"candidate":candidate,"steps":STEPS,"failures":failures,"physical_hash":last_physical.get("physical_hash", "")}))
	return failures.is_empty()


func run() -> void:
	source_hashes = source_identity()
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1600,900)
	require(DisplayServer.get_name() != "headless", "fixed graphical work requires actual display")
	require(source_arm in ["", "B", "C"], "known source comparison mode")
	if source_arm != "B":
		require(OS.get_environment("CYBERSAND_EXACT_MATERIAL_UPLOAD") == "1" and
			OS.get_environment("CYBERSAND_EXPERIMENTAL_EMISSION_REUSE") == "1", "fixed launch resource ownership selected")
	else:
		require(OS.get_environment("CYBERSAND_EXACT_MATERIAL_UPLOAD").is_empty() and
			OS.get_environment("CYBERSAND_EXPERIMENTAL_EMISSION_REUSE").is_empty(), "untouched B default resource ownership")
	if failures.is_empty():
		change_scene_to_file("res://feature_launcher.tscn")
		await scene_changed
		current_scene.launch("shared_workbench")
		await scene_changed
		host = current_scene
		panel = host.shared_workbench
		if await until(idle, "ordinary Workbench installed"):
			host.workbench_water_options.workbench_wave_flow = true
			host.workbench_water_options.workbench_worker_threads = 1
			for key: String in TUNING: host.workbench_water_options["workbench_wave_"+key] = TUNING[key]
			for population: String in POPULATIONS:
				for ordinal: int in range(4 if source_arm.is_empty() else 1):
					if not await one_fixed_block(population, ordinal, ordinal in [1,2] if source_arm.is_empty() else source_arm == "C"): break
				if not failures.is_empty(): break
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	require(not is_instance_valid(host), "fixed native owner naturally retires")
	var arm_count := 4 if source_arm.is_empty() else 1
	require(fixed_blocks.size()==POPULATIONS.size()*arm_count and fixed_rows.size()==POPULATIONS.size()*arm_count*STEPS,
		"all five populations complete all four balanced blocks and exact native Steps")
	require(source_identity()==source_hashes, "fixed source stays unchanged")
	var report := {"schema":"cybersand.006c.graphical-fixed-steps.v2","checks":checks,"failures":failures,
		"source_hashes":source_hashes,"engine":Engine.get_version_info(),"platform":OS.get_name(),
		"blocks":fixed_blocks,"rows":fixed_rows,"steps_per_block":STEPS,"order":["literal","candidate","candidate","literal"],
		"source_arm":source_arm,"initial_history_normalization":"two ordinary Apply transactions outside timing",
		"physical_hash_api":"original worker-owned persistent freeze/status/release outside timed blocks",
		"scope":"additive actual Main fixed native Steps; original Mature qualification remains separate",
		"timing_scope":"wall boundaries including scheduling; CPU submission is not GPU execution",
		"original_acceptance":false,"physical_gpu_acceptance":false}
	if not output_path.is_empty():
		var file := FileAccess.open(output_path, FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"\t")+"\n")
	print("GRAPHICAL_FIXED_STEPS_006C ", JSON.stringify({"checks":checks,"failures":failures,
		"blocks":fixed_blocks.size(),"steps":fixed_rows.size()}))
	quit(0 if failures.is_empty() else 1)
