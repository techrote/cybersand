extends "res://tests/test_megaflora_performance_app.gd"

## One common additive observer for untouched B and frozen candidate sources.
## No production property or selector is mutated by this probe. Both sources
## retain their own normal complete publication, effects and lifecycle paths.
const INPUT_SHA := "5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c"
const SOURCE_FILES := ["main.gd", "exact_material_upload.gd", "palette_material_domain_certificate.gd",
	"vapour_source_certificate.gd", "emission_presentation_reuse.gd"]
const BLOCK_COUNT := 3
const BLOCK_SAMPLES := 64
const WARMUP := 8
var source_mode := OS.get_environment("CYBERSAND_SOURCE_REPLAY_MODE")
var rows: Array[Dictionary] = []
var blocks: Array[Dictionary] = []
var native_before: Dictionary = {}
var native_after: Dictionary = {}
var census_before: Dictionary = {}
var census_after: Dictionary = {}
var phase_rows: Array[Dictionary] = []


func digest(data: PackedByteArray) -> String:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(data)
	return hasher.finish().hex_encode()


func source_identity_observed() -> Dictionary:
	var result := identity()
	for name: String in SOURCE_FILES:
		var path := "res://scripts/" + name
		result[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
	result.observer_sha256 = FileAccess.get_sha256(get_script().resource_path)
	return result


func resources() -> Dictionary:
	if OS.get_name() != "Linux" or not FileAccess.file_exists("/proc/self/stat"): return {}
	var stream := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if stream == null: return {}
	var line := stream.get_line()
	stream.close()
	var closing := line.rfind(")")
	if closing < 0: return {}
	var fields := line.substr(closing + 2).split(" ", false)
	if fields.size() < 22: return {}
	return {"source":"/proc/self/stat", "user_cpu_ticks":int(fields[11]), "system_cpu_ticks":int(fields[12]),
		"virtual_bytes":int(fields[20]), "resident_pages":int(fields[21])}


func boundary() -> Dictionary:
	var native: Dictionary = worker.paint_state()
	var snapshot: Variant = host.latest_snapshot
	var scan: Dictionary = {}
	if host._vapour_source_certificate.has_method("source_scan_status"):
		scan = host._vapour_source_certificate.source_scan_status()
	return {"tick":int(native.tick), "generation":int(native.generation), "revision":int(native.revision),
		"paused":bool(native.paused), "snapshot_tick":int(snapshot.tick_index),
		"native_ms":float(snapshot.simulation_time_ms), "visited_cells":int(snapshot.scanned_last_tick),
		"scheduled_jobs":int(snapshot.scheduler_jobs_last_tick), "moves":int(snapshot.moves_last_tick),
		"snapshot_serial":int(snapshot.serial), "render_serial":int(snapshot.render_snapshot_serial),
		"uploaded_serial":int(host.last_uploaded_render_snapshot_serial),
		"uploaded_generation":int(host.last_uploaded_world_generation), "uploaded_revision":int(host.last_uploaded_revision),
		"process_frame":Engine.get_process_frames(), "rendered_frame":Engine.get_frames_drawn(),
		"publication":host.material_publication_status(), "vapour_scan":scan, "resources":resources(),
		"camera_origin":[host.camera_origin.x,host.camera_origin.y],
		"view_size":[host.current_view_size.x,host.current_view_size.y], "zoom":bench._zoom,
		"emission_extent":[host.glow_viewport.size.x,host.glow_viewport.size.y],
		"emission_shader_sha256":host.glow_source_shader.shader.code.sha256_text(),
		"palette_shader_sha256":host.world_shader.shader.code.sha256_text(),
		"glow_enabled":host.glow_enabled}


func raw_frame(value: Image, name: String) -> Dictionary:
	if value == null: return {}
	var bytes := value.get_data()
	var file := FileAccess.open(evidence.path_join(name), FileAccess.WRITE)
	if file != null:
		file.store_buffer(bytes)
		file.close()
	return {"file":name,"bytes":bytes.size(),"sha256":digest(bytes),"format":value.get_format(),
		"size":[value.get_width(),value.get_height()]}


func run_replay() -> void:
	var install_started := Time.get_ticks_usec()
	if not await install_fixture(): return
	if not await until(settled,"same original seed World paused before source comparison"): return
	phase_rows.append({"phase":"original_install","elapsed_usec":Time.get_ticks_usec()-install_started})
	var input_path := OS.get_environment("CYBERSAND_PUBLICATION_INPUT")
	if not check(FileAccess.get_sha256(input_path) == INPUT_SHA,"authentic complete Mature projection"): return
	var input := FileAccess.get_file_as_bytes(input_path)
	if not check(input.size() == 4194304 and host.image.get_format() == Image.FORMAT_RG8,
		"same original 2048x1024 RG8 replay input"): return
	census_before = await flora_census(Vector2i(2048,1024))
	native_before = boundary()
	var seed: Image = host.image.duplicate()
	var seed_bytes := seed.get_data()
	var revision: int = host.last_uploaded_revision
	for ignored: int in range(WARMUP):
		host.upload_texture(input,revision)
		await process_frame
	await RenderingServer.frame_post_draw
	# Readback allocations are initialized before the measured blocks in both sources.
	for texture: ImageTexture in [host.texture,host.previous_texture]:
		check(texture.get_image().get_data() == input,"primed complete GPU material history")
	var prime_main: Image = root.get_texture().get_image()
	var prime_emission: Image = host.glow_viewport.get_texture().get_image()
	check(prime_main != null and prime_emission != null,"both raw capture paths primed")
	var last_frame := Time.get_ticks_usec()
	for block: int in range(BLOCK_COUNT):
		var before := boundary()
		for index: int in range(BLOCK_SAMPLES + WARMUP):
			await process_frame
			var now := Time.get_ticks_usec()
			var interval := now-last_frame
			last_frame = now
			var began := Time.get_ticks_usec()
			host.upload_texture(input,revision)
			var ended := Time.get_ticks_usec()
			var native: Dictionary = worker.paint_state()
			check(int(native.tick)==native_before.tick and int(native.generation)==native_before.generation
				and int(native.revision)==native_before.revision and bool(native.paused),"fixed zero native work")
			check(host.last_uploaded_render_snapshot_serial==native_before.uploaded_serial,
				"replay grants no native acknowledgement")
			if index>=WARMUP:
				var publication: Dictionary = host.material_publication_status()
				check(bool(publication.get("exact_upload_reused",false)) == (source_mode=="C"),
					"actual source-specific transfer path")
				rows.append({"block":block,"index":index-WARMUP,"publication_usec":ended-began,
					"frame_interval_usec":interval,"process_frame":Engine.get_process_frames(),
					"rendered_frame":Engine.get_frames_drawn(),"memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
					"native_tick":int(native.tick),"generation":int(native.generation),"revision":int(native.revision),
					"publication":publication})
		var measured_end := boundary()
		await RenderingServer.frame_post_draw
		var material_readbacks: Array[Dictionary] = []
		for texture: ImageTexture in [host.texture,host.previous_texture]:
			var returned := texture.get_image()
			var returned_bytes := returned.get_data()
			check(returned.get_size()==Vector2i(2048,1024) and returned.get_format()==Image.FORMAT_RG8
				and returned_bytes==input,"both GPU material histories exactly match complete source")
			material_readbacks.append({"bytes":returned_bytes.size(),"sha256":digest(returned_bytes),
				"size":[returned.get_width(),returned.get_height()],"format":returned.get_format()})
		blocks.append({"block":block,"before":before,"measured_end":measured_end,"material_readbacks":material_readbacks,
			"main":raw_frame(root.get_texture().get_image(),"source-%02d-main.rgba"%block),
			"emission":raw_frame(host.glow_viewport.get_texture().get_image(),"source-%02d-emission.rgba"%block)})
		print("SOURCE_REPLAY_006C_BLOCK ",JSON.stringify({"mode":source_mode,"block":block,"rows":rows.size(),
			"publication":measured_end.publication,"native_tick":measured_end.tick}))
	for ignored: int in range(2):
		host.upload_texture(seed_bytes,revision)
		await process_frame
	check(host.image.get_data()==seed_bytes,"restore genuine seed presentation")
	census_after = await flora_census(Vector2i(2048,1024))
	native_after = boundary()
	check(census_after==census_before,"complete native material census conserved")
	for name: String in ["tick","generation","revision","uploaded_serial","uploaded_generation","uploaded_revision"]:
		check(native_after[name]==native_before[name],"native and ACK custody: "+name)


func run() -> void:
	var launch_started := Time.get_ticks_usec()
	root.size = Vector2i(1600,900)
	source_identity = source_identity_observed()
	check(source_mode in ["B","C"],"declared source arm")
	check(DisplayServer.get_name() != "headless","actual graphical Workbench")
	check(source_identity.native_sha256==expected_native_sha256 and expected_native_sha256.length()==64,
		"same verified genuine native runtime")
	if failures.is_empty():
		check(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary feature launcher")
		await scene_changed
		current_scene.launch("shared_workbench")
		await scene_changed
		host = current_scene
		bench = host.shared_workbench
		worker = host.simulation_worker
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
		if await until(ready,"ordinary native Workbench ready",180000):
			phase_rows.append({"phase":"startup_ready","elapsed_usec":Time.get_ticks_usec()-launch_started})
			await run_replay()
	var shutdown_started := Time.get_ticks_usec()
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	check(not is_instance_valid(host),"natural ordinary Main/native retirement")
	phase_rows.append({"phase":"shutdown","elapsed_usec":Time.get_ticks_usec()-shutdown_started})
	check(source_identity_observed()==source_identity,"source/runtime bytes unchanged during complete run")
	var result := {"schema":"cybersand.006c.main-source-replay.v1","source_mode":source_mode,
		"source_identity":source_identity,"engine":Engine.get_version_info(),"adapter":RenderingServer.get_video_adapter_name(),
		"backend":RenderingServer.get_current_rendering_driver_name(),"checks":checks,"failures":failures,
		"rows":rows,"blocks":blocks,"native_before":native_before,"native_after":native_after,
		"census_before":census_before,"census_after":census_after,"phases":phase_rows,"input_sha256":INPUT_SHA,
		"production_selectors_mutated":false,"native_ticks_in_replay":0,"original_acceptance":false,
		"gpu_timing":false,"physical_gpu":false,"mature_native_reconstruction":false,
		"scope":"same-source-independent additive Main projection replay; includes all candidate proof-owner overhead; zero-native-work seed World, not original Mature completion"}
	var output := FileAccess.open(evidence.path_join("main-source-replay.json"),FileAccess.WRITE)
	if output!=null:
		output.store_string(JSON.stringify(result,"  ")+"\n")
		output.close()
	print("SOURCE_REPLAY_006C_RESULT ",JSON.stringify({"mode":source_mode,"checks":checks,"failures":failures,"rows":rows.size()}))
	quit(0 if failures.is_empty() else 1)
