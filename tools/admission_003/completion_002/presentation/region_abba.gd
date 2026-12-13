extends "res://tests/test_megaflora_performance_app.gd"

# Isolated diagnostic. No production callback or original admission population
# changes. Four new ordinary Main lifetimes share one process/profile/cache.
class ObservedMain extends "res://scripts/main.gd":
	var observer_calls := 0
	var observer_elapsed_usec := 0
	var observer_max_usec := 0
	var parameters_calls := 0
	var parameters_elapsed_usec := 0
	func _guard_palette_material_domain() -> void:
		var began := Time.get_ticks_usec()
		super._guard_palette_material_domain()
		var elapsed := Time.get_ticks_usec() - began
		observer_calls += 1
		observer_elapsed_usec += elapsed
		observer_max_usec = maxi(observer_max_usec, elapsed)
	func update_shader_parameters() -> void:
		var began := Time.get_ticks_usec()
		super.update_shader_parameters()
		parameters_calls += 1
		parameters_elapsed_usec += Time.get_ticks_usec() - began

const ORDER: Array[String] = ["on", "off", "off", "on"]
const PROFILE_KEYS: Array[String] = ["APPDATA", "LOCALAPPDATA", "TEMP", "TMP",
	"XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"]
const SCHEMA := "cybersand.static-region.abba.v1"
const DomainSelector = preload("res://scripts/palette_shader_selector.gd")
var cohorts: Array[Dictionary] = []
var output_path := ""
var frontier := "initializing"
var environment: Dictionary = {}

func _id(value: Object) -> int:
	return value.get_instance_id() if value != null else 0

func _bytes_sha(value: PackedByteArray) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(value)
	return digest.finish().hex_encode()

func _environment() -> Dictionary:
	var profiles := {}
	for key: String in PROFILE_KEYS: profiles[key] = OS.get_environment(key)
	return {"platform":OS.get_name(), "display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name(), "cpu":OS.get_processor_name(),
		"logical_cpus":OS.get_processor_count(), "window_size":[root.size.x,root.size.y],
		"max_fps":Engine.max_fps, "physics_ticks":Engine.physics_ticks_per_second,
		"vsync_mode":DisplayServer.window_get_vsync_mode(), "profiles":profiles,
		"native_workers":ProjectSettings.get_setting("cybersand/native_worker_threads", -1)}

func _region_status() -> Dictionary:
	var value: Dictionary=host._palette_static_region.status()
	var size: Vector2i=value.logical_size
	value.logical_size=[size.x,size.y]
	var storage: Vector2i=host._palette_presentation_cache.viewport.size
	value.storage_size=[storage.x,storage.y]
	return value

func _controls() -> Dictionary:
	var screen: Transform2D=host._world_view_screen_transform()
	var display: Vector2=host.view_content_rect().size*Vector2(absf(screen.x.x),absf(screen.y.y))
	return {"root_hdr_2d":root.use_hdr_2d, "main_hdr_2d":host.get_viewport().use_hdr_2d,
		"palette_cache_requested":host._palette_cache_requested,
		"palette_cache":host._palette_presentation_cache.status(),
		"palette":DomainSelector.provenance(host.world_shader.shader),
		"domain":host._palette_domain_certificate.status(),
		"domain_requested":host._palette_domain_requested,"domain_policy":host._palette_domain_policy,
		"region_requested":host._palette_static_region_requested,"region":_region_status(),
		"trace_requested":host._palette_static_region_trace,"content_pixels":[display.x,display.y],
		"world_extent":[host.world_extent.x,host.world_extent.y],
		"view_size":[host.current_view_size.x,host.current_view_size.y],
		"camera":[host.camera_origin.x,host.camera_origin.y],
		"image_format":host.image.get_format(), "render_channels":host.render_channels,
		"image_sha256":_bytes_sha(host.image.get_data()),
		"current_bytes_sha256":_bytes_sha(host._presentation_current_bytes),
		"previous_bytes_sha256":_bytes_sha(host._presentation_previous_bytes),
		"material_lut_id":_id(host.world_shader.get_shader_parameter("material_lut")),
		"material_program_id":_id(host.world_shader.get_shader_parameter("material_program_lut")),
		"water_presentation_mode":host.world_shader.get_shader_parameter("water_presentation_mode"),
		"structured_detail":host.world_shader.get_shader_parameter("structured_detail"),
		"publication_mode":host._material_publication_mode,
		"vapour_enabled":host.vapour_trail_enabled, "vapour_history_possible":host._vapour_history_possible,
		"vapour_strength":host.world_shader.get_shader_parameter("vapour_trail_strength"),
		"particle_sources_absent":host.world_shader.get_shader_parameter("particle_sources_absent"),
		"environment":_environment()}

func _sample() -> Dictionary:
	# Only copied state/counters in measured windows. No framebuffer/texture
	# readback, source hashing, log IO or forced render synchronization here.
	var began := Time.get_ticks_usec()
	var observed: ObservedMain = host as ObservedMain
	var state: Dictionary = worker.paint_state()
	var snapshot: Variant = host.latest_snapshot
	var uploaded: Dictionary = host._cadence_upload
	var row := {"process_frame":Engine.get_process_frames(), "rendered_frame":Engine.get_frames_drawn(),
		"native_generation":int(state.get("generation",0)), "tick":int(state.get("tick",-1)),
		"snapshot_tick":int(snapshot.tick_index), "snapshot_serial":int(snapshot.serial),
		"snapshot_render_generation":int(snapshot.render_world_generation),
		"snapshot_render_serial":int(snapshot.render_snapshot_serial),
		"uploaded_generation":host.last_uploaded_world_generation,
		"uploaded_revision":host.last_uploaded_revision, "uploaded_serial":host.last_uploaded_render_snapshot_serial,
		"upload_record_generation":int(uploaded.get("world_generation",0)),
		"upload_record_tick":int(uploaded.get("native_tick",-1)),
		"upload_record_serial":int(uploaded.get("render_serial",-1)),
		"upload_completed_usec":int(uploaded.get("completed_usec",-1)),
		"upload_event":String(uploaded.get("event","")),
		"texture_id":_id(host.texture), "previous_texture_id":_id(host.previous_texture),
		"texture_rid":host.texture.get_rid().get_id(), "previous_texture_rid":host.previous_texture.get_rid().get_id(),
		"current_alias_matches":host.world_shader.get_shader_parameter("current_world_texture")==host.texture,
		"previous_alias_matches":host.world_shader.get_shader_parameter("previous_world_texture")==host.previous_texture,
		"shader_id":_id(host.world_shader.shader), "image_id":_id(host.image),
		"paused":host.paused, "step_pending":bench.step_pending,
		"worker_failed":worker.has_failed(), "snapshot_failed":bool(snapshot.simulation_failed),
		"world_visible":host.world_view.is_visible_in_tree(), "processing":host.is_processing(),
		"cache_active":host._palette_presentation_cache.active, "cache_reason":host._palette_presentation_cache.reason,
		"domain_reason":host._palette_domain_certificate.reason,
		"domain_requested":host._palette_domain_requested,"domain_policy":host._palette_domain_policy,
		"region_requested":host._palette_static_region_requested,"region_active":host._palette_static_region.status().active,
		"region_pending":host._palette_static_region.status().pending_draw,
		"region_fills":host._palette_static_region.fills,
		"region_fill_returns":host._palette_static_region.guarded_fill_returns,
		"region_reuse_returns":host._palette_static_region.guarded_reuse_returns,
		"main_parameters_calls":observed.parameters_calls,"main_parameters_elapsed_usec":observed.parameters_elapsed_usec,
		"main_guard_calls":observed.observer_calls, "main_guard_elapsed_usec":observed.observer_elapsed_usec,
		"main_guard_max_usec":observed.observer_max_usec,
		"domain_publications":host._palette_domain_certificate.publication_count,
		"domain_classified_bytes":host._palette_domain_certificate.classified_bytes}
	row.observation_elapsed_usec = Time.get_ticks_usec()-began
	return row

func _require(value: bool, label: String) -> bool:
	return true if value else check(false,label)

func _healthy(row: Dictionary, generation: int, arm: String) -> bool:
	return _require(bool(row.paused) and not bool(row.step_pending) and not bool(row.worker_failed)
		and not bool(row.snapshot_failed) and bool(row.world_visible) and bool(row.processing)
		and int(row.native_generation) == generation and int(row.uploaded_generation) == generation
		and int(row.snapshot_render_generation) == generation and int(row.upload_record_generation) == generation
		and int(row.tick) == int(row.snapshot_tick) and int(row.upload_record_tick) <= int(row.tick)
		and int(row.upload_record_serial) == int(row.uploaded_serial) and int(row.uploaded_serial) > 0
		and int(row.upload_completed_usec) > 0 and String(row.upload_event) == "texture_upload"
		and bool(row.current_alias_matches) and bool(row.previous_alias_matches)
		and String(row.domain_reason)=="material_domain_policy_refused" and bool(row.domain_requested)
		and String(row.domain_policy)=="startup" and bool(row.region_requested)==(arm=="on")
		and bool(row.region_active)==(arm=="on") and bool(row.cache_active)==(arm=="on")
		and not bool(row.region_pending)
		and (arm!="on" or int(row.region_fill_returns)>0), "healthy source-matched paused Main regional publication")

func _document(complete: bool) -> Dictionary:
	var preparation_steps := 0
	var observed_steps := 0
	for cohort: Dictionary in cohorts:
		if bool(cohort.get("preparation", {}).get("acknowledged", false)): preparation_steps += 1
		for step: Dictionary in cohort.get("steps", []):
			if bool(step.get("acknowledged", false)): observed_steps += 1
	return {"schema":SCHEMA, "source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"observer_sha256":FileAccess.get_sha256(get_script().resource_path),
		"source_identity":source_identity, "environment":environment, "order":ORDER,
		"cohorts":cohorts, "frontier":frontier, "complete":complete,
		"ok":complete and failures.is_empty(), "checks":checks, "failures":failures,
		"admission":false, "original_mature_qualified":false,
		"population":"authored_seed_after_one_native_preparation_tick",
		"preparation_steps":preparation_steps,"observed_steps":observed_steps,
		"native_steps_total":preparation_steps+observed_steps,
		"scope":"Same-process warm regional ON/OFF/OFF/ON with identical startup domain policy and original generic mask7 shader on the authored seed after one explicitly recorded native preparation tick, not32768-growth Mature. One preparation Step plus two original observed Steps per lifetime outside measured windows, all inside the original1200s diagnostic watchdog. Natural intervals include observation and complete Main guard/parameter-stage overhead; elapsed calls are not ownCPU or GPU time. No cold, physical, uncapped VSync or original admission credit."}

func _checkpoint(phase: String) -> void:
	frontier = phase
	var file := FileAccess.open(output_path,FileAccess.WRITE)
	if file == null:
		check(false,"diagnostic checkpoint writable")
		return
	file.store_string(JSON.stringify(_document(false))+"\n")
	file.close()
	print("STATIC_REGION_ABBA_FRONTIER ",JSON.stringify({"phase":phase,"cohorts":cohorts.size(),"failures":failures.size()}))

func _window(cohort: Dictionary, phase: String, count: int, measured: bool, generation: int) -> bool:
	cohort.pending = {"phase":phase,"requested":count}
	_checkpoint("window_begin:"+phase)
	if not failures.is_empty(): return false
	await RenderingServer.frame_post_draw
	var previous_usec := Time.get_ticks_usec()
	var anchor := _sample()
	anchor.time_usec = previous_usec
	var previous := anchor
	var window := {"phase":phase,"requested":count,"measured":measured,"anchor":anchor,"rows":[],"complete":false}
	if not _healthy(anchor,generation,String(cohort.arm)):
		cohort.windows.append(window)
		return false
	for index: int in range(count):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var row := _sample()
		row.index = index
		row.time_usec = now
		row.previous_time_usec = previous_usec
		row.interval_usec = now-previous_usec
		window.rows.append(row)
		var good := _healthy(row,generation,String(cohort.arm))
		good = _require(int(row.process_frame)>int(previous.process_frame)
			and int(row.rendered_frame)==int(previous.rendered_frame)+1 and int(row.interval_usec)>0,
			"exactly one naturally returned draw interval") and good
		for key: String in ["tick","texture_id","previous_texture_id","texture_rid","previous_texture_rid",
			"shader_id","uploaded_serial","uploaded_revision","domain_publications","domain_classified_bytes"]:
			good = _require(row[key]==anchor[key],"paused window keeps actual "+key) and good
		good = _require(int(row.main_guard_calls)>int(previous.main_guard_calls)
			and int(row.main_guard_elapsed_usec)>=int(previous.main_guard_elapsed_usec)
			and int(row.main_parameters_calls)>=int(previous.main_parameters_calls)
			and int(row.main_parameters_elapsed_usec)>=int(previous.main_parameters_elapsed_usec),"actual Main stage counters advance") and good
		if String(cohort.arm)=="on":
			good = _require(int(row.region_reuse_returns)==int(previous.region_reuse_returns)+1
				and int(row.region_fill_returns)==int(anchor.region_fill_returns)
				and int(row.region_fills)==int(anchor.region_fills),"one guarded returned reuse per natural frame, no refill") and good
		else:
			good = _require(int(row.region_fills)==0 and int(row.region_fill_returns)==0
				and int(row.region_reuse_returns)==0,"OFF has no regional draws or returned reuse") and good
		if not good: break
		previous = row
		previous_usec = now
	window.complete = window.rows.size()==count and failures.is_empty()
	cohort.windows.append(window)
	cohort.pending = {}
	_checkpoint("window_end:"+phase)
	return bool(window.complete)

func _prepare_history(cohort: Dictionary, generation: int) -> bool:
	# Authored installation legitimately retains the previously empty history.
	# Never replace/copy that texture to make a proof pass. One real original
	# Step in EVERY arm advances normal publication and is explicitly accounted
	# inside the outer watchdog, before the unchanged four observation windows.
	var preparation := {"kind":"one_original_step_after_install", "before":_sample(),
		"controls_before":_controls(), "complete":false}
	cohort.preparation = preparation
	_checkpoint("history_preparation_begin")
	var acknowledged := await literal_step("region-abba-history-preparation", false)
	preparation.acknowledged = acknowledged
	preparation.after_ack = _sample()
	preparation.original_sample = samples.back() if acknowledged and not samples.is_empty() else {}
	if not acknowledged: return false
	for draw: int in range(3): await RenderingServer.frame_post_draw
	preparation.after_return = _sample()
	preparation.publication = host._material_publication_last.duplicate(true)
	preparation.controls_after = _controls()
	var before: Dictionary = preparation.before
	var returned: Dictionary = preparation.after_return
	var good := check(int(before.tick)==0 and int(preparation.after_ack.tick)==1
		and int(preparation.original_sample.tick)==1 and int(returned.tick)==1,
		"preparation is exactly the original authored seed's first native Step")
	good = check(int(returned.rendered_frame)>int(before.rendered_frame)
		and int(returned.uploaded_serial)>int(before.uploaded_serial)
		and int(returned.upload_record_tick)==1 and int(returned.upload_completed_usec)>int(before.upload_completed_usec)
		and int(preparation.publication.get("submitted_bytes",0))==4194304,
		"preparation reaches a newly uploaded full4MiB history on a naturally returned frame") and good
	good = _healthy(returned,generation,String(cohort.arm)) and good
	preparation.complete = good
	_checkpoint("history_preparation_returned")
	return good


func _retire(cohort: Dictionary) -> void:
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	cohort.natural_host_retirement = not is_instance_valid(host)
	check(bool(cohort.natural_host_retirement),"ordinary Main and worker retire naturally")
	host = null
	bench = null
	worker = null
	editor = null
	panel = null
	art = null
	_checkpoint("cohort_retired")

func _cohort(index: int, arm: String) -> bool:
	var cohort := {"index":index,"arm":arm,"windows":[],"steps":[],"complete":false}
	cohorts.append(cohort)
	_checkpoint("cohort_begin")
	host = load("res://main.tscn").instantiate()
	host.set_script(ObservedMain)
	host._palette_domain_requested = true
	host._palette_domain_policy = "startup"
	host._palette_static_region_requested = arm=="on"
	host._palette_static_region_trace = false
	root.add_child(host)
	cohort.host_id = _id(host)
	if not await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench opens",180000):
		await _retire(cohort)
		return false
	bench = host.shared_workbench
	worker = host.simulation_worker
	editor = bench.paint_editor
	panel = bench._ensure_art_batches()
	art = panel.executor
	cohort.worker_id = _id(worker)
	if not await until(ready,"ordinary native Workbench ready",180000) or not await install_fixture():
		await _retire(cohort)
		return false
	var generation := int(performance.get("generation",0))
	cohort.generation = generation
	for draw: int in range(3): await RenderingServer.frame_post_draw
	if not await _prepare_history(cohort,generation):
		await _retire(cohort)
		return false
	cohort.controls_before = cohort.preparation.controls_after
	var domain: Dictionary = cohort.controls_before.domain
	var good := check(not bool(domain.active) and int(domain.absent_families)==0
		and String(cohort.controls_before.domain_policy)=="startup" and bool(cohort.controls_before.domain_requested)
		and String(cohort.controls_before.palette.variant)=="angle_bounded_crossfade"
		and String(cohort.controls_before.palette.program_specialization)=="none"
		and bool(cohort.controls_before.region.active)==(arm=="on"),
		"identical installed generic mask7 program with actual regional ON or direct OFF")
	good = check(cohort.controls_before.world_extent==[2048,1024] and cohort.controls_before.view_size==[2048,1024]
		and int(cohort.controls_before.image_format)==Image.FORMAT_RG8 and int(cohort.controls_before.render_channels)==2,
		"unchanged original full-size RG8 fixture and overview") and good
	if good: good = await _window(cohort,"warmup",8,false,generation)
	if good: good = await _window(cohort,"paused",32,true,generation)
	for step: int in range(1,3):
		if not good: break
		var before := _sample()
		_checkpoint("original_step_begin")
		var acknowledged := await literal_step("region-abba-step-%d"%step,false)
		var entry := {"index":step,"before":before,"acknowledged":acknowledged,"after_ack":_sample(),
			"original_sample":samples.back() if acknowledged and not samples.is_empty() else {}}
		cohort.steps.append(entry)
		good = acknowledged and check(int(entry.after_ack.tick)==int(before.tick)+1,"original exact one-tick ACK")
		_checkpoint("original_step_acknowledged")
		if good: good = await _window(cohort,"post_step_%d"%step,8,true,generation)
		if good:
			var last: Dictionary = cohort.windows.back().rows.back()
			entry.new_upload_observed = (int(last.uploaded_serial)>int(before.uploaded_serial)
				and int(last.upload_record_tick)>int(before.upload_record_tick)
				and int(last.upload_completed_usec)>int(before.upload_completed_usec))
			entry.publication = host._material_publication_last.duplicate(true)
			good = check(bool(entry.new_upload_observed),"original Step reaches a new complete upload")
	cohort.controls_after = _controls()
	good = check(cohort.controls_before.environment==cohort.controls_after.environment,"unchanged same-host controls") and good
	# Outside all measured windows: missing Main validator must disable reuse.
	var validator:=Callable(host,"_guard_palette_material_domain")
	RenderingServer.frame_pre_draw.disconnect(validator)
	host.update_shader_parameters()
	cohort.missing_guard_refused=not host._palette_domain_owner_supported() 		and not host._palette_static_region.status().active and not host._palette_presentation_cache.active
	good=check(bool(cohort.missing_guard_refused),"disconnected actual Main validator fails closed") and good
	RenderingServer.frame_pre_draw.connect(validator)
	cohort.complete = good and failures.is_empty()
	await _retire(cohort)
	return bool(cohort.complete) and bool(cohort.natural_host_retirement)

func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	source_identity = identity()
	var output := OS.get_environment("CYBERSAND_REGION_ABBA_OUTPUT")
	check(not output.is_empty(),"supervisor supplies diagnostic output directory")
	if output.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	output_path = output.path_join("region-abba.json")
	environment = _environment()
	check(OS.get_name()=="Windows" and DisplayServer.get_name()=="Windows"
		and String(environment.driver)=="opengl3_angle","actual graphical Windows ANGLE required")
	check(expected_native_sha256.length()==64 and source_identity.native_sha256==expected_native_sha256,
		"fresh source-built native runtime matches external pin")
	check(String(source_identity.source_sha)==OS.get_environment("CYBERSAND_SOURCE_REVISION"),"source markers agree")
	for key: String in PROFILE_KEYS: check(not String(environment.profiles[key]).is_empty(),"owned profile "+key)
	_checkpoint("started")
	if failures.is_empty():
		for index: int in range(ORDER.size()):
			if not await _cohort(index,ORDER[index]): break
	if is_instance_valid(host) and not cohorts.is_empty(): await _retire(cohorts.back())
	check(identity()==source_identity,"source and runtime unchanged")
	var complete := cohorts.size()==4 and failures.is_empty()
	for cohort: Dictionary in cohorts:
		complete = complete and bool(cohort.get("complete",false)) and bool(cohort.get("natural_host_retirement",false))
	frontier = "complete" if complete else "incomplete"
	var result := _document(complete)
	var file := FileAccess.open(output_path,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result)+"\n")
		file.close()
	else: result.ok = false
	print("STATIC_REGION_ABBA_RESULT ",JSON.stringify(result))
	quit(0 if bool(result.ok) else 1)
