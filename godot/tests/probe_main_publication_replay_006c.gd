extends "res://tests/test_megaflora_performance_app.gd"

## Additive real-Main presentation replay. The historical RG8 plane is an
## authentic completed *presentation input*, never a reconstructed native World.
## The ordinary native seed World stays paused and is independently censused.
## No original fixture, native Step, ACK, shader or rendering effect is altered.
const REPLAY_INPUT_SHA := "5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c"
const BLOCKS := 8
const BLOCK_SAMPLES := 32
const BLOCK_WARMUP := 4
const FACTORIAL_ORDER := ["literal", "scan", "both", "upload",
	"scan", "upload", "literal", "both", "upload", "both", "scan", "literal",
	"both", "literal", "upload", "scan"]
var replay_rows: Array[Dictionary] = []
var replay_blocks: Array[Dictionary] = []
var replay_census_before: Dictionary = {}
var replay_census_after: Dictionary = {}
var replay_native_before: Dictionary = {}
var replay_native_after: Dictionary = {}
var replay_probe_sha := ""


func hash_bytes(data: PackedByteArray) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(data)
	return digest.finish().hex_encode()


func replay_identity() -> Dictionary:
	var observed := identity()
	for path: String in ["res://scripts/main.gd", "res://scripts/exact_material_upload.gd",
		"res://scripts/palette_material_domain_certificate.gd", "res://scripts/vapour_source_certificate.gd"]:
		observed[path] = FileAccess.get_sha256(path)
	observed.probe_sha256 = FileAccess.get_sha256(get_script().resource_path)
	return observed


func replay_boundary() -> Dictionary:
	var native: Dictionary = worker.paint_state()
	var snap: Variant = host.latest_snapshot
	return {"tick":int(native.tick), "generation":int(native.generation), "revision":int(native.revision),
		"paused":bool(native.paused), "snapshot_tick":int(snap.tick_index),
		"native_ms":float(snap.simulation_time_ms), "visited_cells":int(snap.scanned_last_tick),
		"scheduled_jobs":int(snap.scheduler_jobs_last_tick), "moves":int(snap.moves_last_tick),
		"snapshot_serial":int(snap.serial), "render_serial":int(snap.render_snapshot_serial),
		"uploaded_serial":int(host.last_uploaded_render_snapshot_serial),
		"uploaded_generation":int(host.last_uploaded_world_generation),
		"uploaded_revision":int(host.last_uploaded_revision),
		"process_frame":Engine.get_process_frames(), "rendered_frame":Engine.get_frames_drawn(),
		"publication":host.material_publication_status(),
		"vapour_scan":host._vapour_source_certificate.source_scan_status(),
		"process_resources":process_resources()}


func process_resources() -> Dictionary:
	# Linux process accounting includes all its threads. Raw ticks/pages are
	# retained; the external runner records sysconf units rather than guessing.
	# Unsupported hosts report absence, never zero CPU consumption.
	if OS.get_name() != "Linux" or not FileAccess.file_exists("/proc/self/stat"): return {}
	# procfs reports a zero file length. Read the stream's first line rather
	# than get_file_as_string(), which would allocate/read that zero length.
	var resource := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if resource == null: return {}
	var text := resource.get_line()
	resource.close()
	var closing := text.rfind(")")
	if closing < 0: return {}
	var fields := text.substr(closing + 2).split(" ", false)
	if fields.size() < 22: return {}
	return {"source":"/proc/self/stat", "user_cpu_ticks":int(fields[11]),
		"system_cpu_ticks":int(fields[12]), "virtual_bytes":int(fields[20]), "resident_pages":int(fields[21])}


func select_replay_arm(candidate: bool) -> void:
	# Only diagnostic presentation selectors vary. The constructor default is
	# not inferred: the explicit private flag changes are disclosed in output.
	host._exact_material_upload.enabled = candidate
	host._palette_domain_certificate.exact_upload_enabled = candidate
	host._vapour_source_certificate._native_scan_requested = candidate


func select_named_arm(arm: String) -> void:
	select_replay_arm(arm == "both")
	if arm == "scan": host._vapour_source_certificate._native_scan_requested = true
	elif arm == "upload":
		host._exact_material_upload.enabled = true
		host._palette_domain_certificate.exact_upload_enabled = true


func replay_expected_exact_upload(arm: String) -> bool:
	return arm in ["upload", "both"]


func replay_selectors_changed() -> Array[String]:
	return ["ExactMaterialUpload.enabled", "PaletteMaterialDomainCertificate.exact_upload_enabled",
		"VapourSourceCertificate._native_scan_requested"]


func replay_scope() -> String:
	return "real Main graphical publication/effects replay of authentic complete input; paired zero-native-work arms, not original Mature/Megaflora completion"


func retain_raw(value: Image, name: String) -> Dictionary:
	if value == null: return {}
	var raw := value.get_data()
	var output := FileAccess.open(evidence.path_join(name), FileAccess.WRITE)
	if output != null:
		output.store_buffer(raw)
		output.close()
	return {"file":name, "sha256":hash_bytes(raw), "bytes":raw.size(),
		"format":value.get_format(), "size":[value.get_width(),value.get_height()]}


func replay() -> bool:
	if not await install_fixture(): return false
	if not await until(settled, "original seed World is paused and settled for presentation replay"): return false
	var input_path := OS.get_environment("CYBERSAND_PUBLICATION_INPUT")
	if not check(FileAccess.get_sha256(input_path) == REPLAY_INPUT_SHA, "complete original Mature input identity"): return false
	var input := FileAccess.get_file_as_bytes(input_path)
	if not check(input.size() == 2048 * 1024 * 2 and host.image.get_format() == Image.FORMAT_RG8,
		"same complete 2048x1024 RG8 replay layout"): return false
	replay_census_before = await flora_census(Vector2i(2048,1024))
	replay_native_before = replay_boundary()
	var seed_image: Image = host.image.duplicate()
	var seed_bytes := seed_image.get_data()
	var source_revision: int = host.last_uploaded_revision
	# A replay is not an authoritative native publication. Call only the real
	# graphical upload path; never call consume_render_snapshot or its ACK.
	# Initialize every resource path and readback allocation before measuring.
	# The four-condition order balances each arm over all four ordinal positions
	# and each ordered pair once inside the four Williams-design rows.
	for arm: String in ["literal", "scan", "upload", "both"]:
		select_named_arm(arm)
		for ignored: int in range(4):
			host.upload_texture(input, source_revision)
			await process_frame
	await RenderingServer.frame_post_draw
	for value: ImageTexture in [host.texture, host.previous_texture]:
		check(value.get_image().get_data() == input, "primed actual full input")
	retain_raw(root.get_texture().get_image(), "main-replay-prime.rgba")
	retain_raw(host.glow_viewport.get_texture().get_image(), "main-replay-prime-emission.rgba")
	var factorial := OS.get_environment("CYBERSAND_REPLAY_ARMS") == "factorial"
	var count := FACTORIAL_ORDER.size() if factorial else BLOCKS
	var last_frame := Time.get_ticks_usec()
	for block: int in range(count):
		var arm: String = FACTORIAL_ORDER[block] if factorial else ("both" if block % 4 in [1, 2] else "literal")
		var candidate := arm != "literal"
		select_named_arm(arm)
		var before := replay_boundary()
		for index: int in range(BLOCK_SAMPLES + BLOCK_WARMUP):
			await process_frame
			var frame_time := Time.get_ticks_usec()
			var frame_interval := frame_time - last_frame
			last_frame = frame_time
			var began := Time.get_ticks_usec()
			host.upload_texture(input, source_revision)
			var publication_end := Time.get_ticks_usec()
			var native: Dictionary = worker.paint_state()
			check(int(native.tick) == int(replay_native_before.tick) and int(native.generation) == int(replay_native_before.generation)
				and int(native.revision) == int(replay_native_before.revision) and bool(native.paused),
				"replay performs no native work or generation/revision transition")
			check(host.last_uploaded_render_snapshot_serial == replay_native_before.uploaded_serial,
				"presentation replay grants no native upload acknowledgement")
			if index >= BLOCK_WARMUP:
				var status: Dictionary = host.material_publication_status()
				check(bool(status.get("exact_upload_reused",false)) == replay_expected_exact_upload(arm),
					"measured publication follows its selected exact/literal arm")
				replay_rows.append({"block":block,"index":index-BLOCK_WARMUP,"candidate":candidate,"arm":arm,
					"publication_usec":publication_end-began,"frame_interval_usec":frame_interval,
					"process_frame":Engine.get_process_frames(),"rendered_frame":Engine.get_frames_drawn(),
					"memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
					"native_tick":int(native.tick),"world_generation":int(native.generation),"native_revision":int(native.revision),
					"publication":status,"native_scan":host._vapour_source_certificate.source_scan_status()})
		await RenderingServer.frame_post_draw
		for value: ImageTexture in [host.texture, host.previous_texture]:
			var returned := value.get_image()
			check(returned.get_size() == Vector2i(2048,1024) and returned.get_format() == Image.FORMAT_RG8
				and returned.get_data() == input, "both actual Main histories match the complete replay input")
		var row := {"block":block,"candidate":candidate,"arm":arm,"before":before,"after":replay_boundary(),
			"frame":retain_raw(root.get_texture().get_image(), "main-replay-%02d.rgba" % block),
			"emission":retain_raw(host.glow_viewport.get_texture().get_image(), "main-replay-%02d-emission.rgba" % block)}
		replay_blocks.append(row)
		print("MAIN_PUBLICATION_REPLAY_006C_BLOCK ", JSON.stringify({"block":block,"candidate":candidate,"arm":arm,
			"native_tick":row.after.tick,"publication":row.after.publication,"vapour_scan":row.after.vapour_scan}))
	# Restore the actual ordinary native seed image before leaving the replay.
	select_replay_arm(false)
	for ignored: int in range(2):
		host.upload_texture(seed_bytes, source_revision)
		await process_frame
	check(host.image.get_data() == seed_bytes, "authoritative seed presentation restored after replay")
	replay_census_after = await flora_census(Vector2i(2048,1024))
	replay_native_after = replay_boundary()
	check(replay_census_after == replay_census_before, "real native material census unchanged by every replay arm")
	check(replay_native_after.tick == replay_native_before.tick and replay_native_after.revision == replay_native_before.revision
		and replay_native_after.generation == replay_native_before.generation, "zero native ticks and unchanged native identity")
	return failures.is_empty()


func run() -> void:
	root.size = Vector2i(1600,900)
	source_identity = replay_identity()
	check(DisplayServer.get_name() != "headless", "real graphical Main replay")
	check(expected_native_sha256.length() == 64 and source_identity.native_sha256 == expected_native_sha256,
		"pinned native owner for equal-work custody")
	if failures.is_empty():
		check(change_scene_to_file("res://feature_launcher.tscn") == OK, "ordinary feature launcher loads")
		await scene_changed
		current_scene.launch("shared_workbench")
		await scene_changed
		host = current_scene
		bench = host.shared_workbench
		worker = host.simulation_worker
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
		if await until(ready, "ordinary native Workbench ready", 180000): await replay()
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	check(not is_instance_valid(host), "ordinary Main and native owner shut down naturally")
	check(replay_identity() == source_identity, "source and loaded runtime unchanged during replay")
	var result := {"schema":"cybersand.006c.main-publication-replay.v1","checks":checks,"failures":failures,
		"source_identity":source_identity,"engine":Engine.get_version_info(),"adapter":RenderingServer.get_video_adapter_name(),
		"backend":RenderingServer.get_current_rendering_driver_name(),"rows":replay_rows,"blocks":replay_blocks,
		"native_before":replay_native_before,"native_after":replay_native_after,
		"census_before":replay_census_before,"census_after":replay_census_after,
		"input_sha256":REPLAY_INPUT_SHA,"original_acceptance":false,"mature_native_reconstruction":false,
		"gpu_timing":false,"physical_acceptance":false,"native_ticks_in_replay":0,
		"arm_design":"four-condition Williams order" if OS.get_environment("CYBERSAND_REPLAY_ARMS") == "factorial" else "two repeated ABBA sequences",
		"selectors_changed":replay_selectors_changed(), "scope":replay_scope()}
	var output := FileAccess.open(evidence.path_join("main-publication-replay.json"), FileAccess.WRITE)
	if output != null:
		output.store_string(JSON.stringify(result,"  ") + "\n")
		output.close()
	print("MAIN_PUBLICATION_REPLAY_006C_RESULT ", JSON.stringify({"checks":checks,"failures":failures,
		"rows":replay_rows.size(),"blocks":replay_blocks.size(),"original_acceptance":false,"native_ticks_in_replay":0}))
	quit(0 if failures.is_empty() else 1)
