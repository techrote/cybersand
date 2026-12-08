extends "../../completion_002/presentation/region_abba.gd"

# Supplemental one-lifetime causal observation after the original growth/rest
# population. This does not run cutting, recovery, live editing or reopening,
# so it never claims the original Mature application gate. No production edits.
const MATURE_SCHEMA := "cybersand.mature-rest-emission.abba.v1"
const STABLE: Array[String] = ["tick","snapshot_tick","texture_id","previous_texture_id",
	"texture_rid","previous_texture_rid","shader_id","image_id","uploaded_serial","uploaded_revision",
	"upload_completed_usec","domain_publications","domain_classified_bytes","domain_retained_publications"]
const CONTROL_INPUTS: Array[String] = ["root_hdr_2d","main_hdr_2d","palette_cache_requested","palette","domain",
	"domain_requested","domain_policy","region_requested","trace_requested","content_pixels","world_extent",
	"view_size","camera","image_format","render_channels","image_sha256","current_bytes_sha256",
	"previous_bytes_sha256","material_lut_id","material_program_id","water_presentation_mode","structured_detail",
	"emission_inputs","emission_material_id","glow_enabled","glow_visible","glow_update_mode",
	"glow_target_size","glow_target_id","appearance_changes","emission_shader_changes",
	"publication_mode","vapour_enabled","vapour_history_possible","vapour_strength","particle_sources_absent","environment"]
var preparation: Dictionary = {}
var natural_host_retirement := false
var host_identity := 0
var reference_emission: Shader
var candidate_emission: Shader
var appearance_changes := 0
var emission_shader_changes := 0
const REFERENCE_EMISSION_SHA := "35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d"
const EMISSION_UNIFORMS: Array[String] = ["world_texture", "material_program_lut", "world_size_px",
	"view_size_px", "camera_origin_px", "condition_projection_enabled", "ambient_sources_absent",
	"ambient_bounds_valid", "ambient_source_bounds", "sample_radius_px", "presentation_time_override"]

func _appearance_changed() -> void:
	appearance_changes += 1

func _emission_shader_changed() -> void:
	emission_shader_changes += 1

func _emission_controls() -> Dictionary:
	var values := {}
	for key: String in EMISSION_UNIFORMS:
		var value: Variant = host.glow_source_shader.get_shader_parameter(key)
		if value is Texture2D:
			values[key] = {"id":_id(value), "rid":value.get_rid().get_id(), "size":[value.get_width(),value.get_height()]}
		elif value is Vector2:
			values[key] = [value.x,value.y]
		elif value is Vector4:
			values[key] = [value.x,value.y,value.z,value.w]
		else:
			values[key] = value
	return values

func _controls() -> Dictionary:
	var result := super._controls()
	result.emission_inputs = _emission_controls()
	result.emission_shader_sha256 = host.glow_source_shader.shader.code.sha256_text()
	result.emission_shader_id = _id(host.glow_source_shader.shader)
	result.emission_material_id = _id(host.glow_source_shader)
	result.glow_enabled = host.glow_enabled
	result.glow_visible = host.glow_overlay.is_visible_in_tree()
	result.glow_update_mode = host.glow_viewport.render_target_update_mode
	result.glow_target_size = [host.glow_viewport.size.x,host.glow_viewport.size.y]
	result.glow_target_id = _id(host.glow_viewport.get_texture())
	result.appearance_changes = appearance_changes
	result.emission_shader_changes = emission_shader_changes
	return result

func _sample() -> Dictionary:
	var began := Time.get_ticks_usec()
	var row := super._sample()
	row.domain_retained_publications = host._palette_domain_certificate.retained_publications
	row.emission_shader_id = _id(host.glow_source_shader.shader)
	row.emission_current_alias = host.glow_source_shader.get_shader_parameter("world_texture") == host.texture
	row.emission_program_alias = host.glow_source_shader.get_shader_parameter("material_program_lut") == host.world_shader.get_shader_parameter("material_program_lut")
	row.glow_enabled = host.glow_enabled
	row.glow_visible = host.glow_overlay.is_visible_in_tree()
	row.glow_update_mode = host.glow_viewport.render_target_update_mode
	row.appearance_changes = appearance_changes
	row.emission_shader_changes = emission_shader_changes
	row.native_visited = int(host.latest_snapshot.scanned_last_tick)
	row.native_jobs = int(host.latest_snapshot.scheduler_jobs_last_tick)
	row.native_eligible = int(host.latest_snapshot.eligible_blocks_last_tick)
	row.native_moves = int(host.latest_snapshot.moves_last_tick)
	row.observation_elapsed_usec = Time.get_ticks_usec()-began
	return row

func _healthy(row: Dictionary, generation: int, arm: String) -> bool:
	return _require(bool(row.paused) and not bool(row.step_pending) and not bool(row.worker_failed)
		and not bool(row.snapshot_failed) and bool(row.world_visible) and bool(row.processing)
		and int(row.native_generation)==generation and int(row.uploaded_generation)==generation
		and int(row.snapshot_render_generation)==generation and int(row.upload_record_generation)==generation
		and int(row.tick)==int(row.snapshot_tick) and int(row.upload_record_tick)<=int(row.tick)
		and int(row.upload_record_serial)==int(row.uploaded_serial) and int(row.uploaded_serial)>0
		and int(row.upload_completed_usec)>0 and String(row.upload_event)=="texture_upload"
		and bool(row.current_alias_matches) and bool(row.previous_alias_matches)
		and String(row.domain_reason)=="exact_current_previous_domain" and bool(row.domain_requested)
		and String(row.domain_policy)=="measured" and not bool(row.region_requested)
		and not bool(row.region_active) and not bool(row.cache_active)
		and bool(row.emission_current_alias) and bool(row.emission_program_alias)
		and bool(row.glow_enabled) and bool(row.glow_visible) and int(row.glow_update_mode)==SubViewport.UPDATE_ALWAYS
		and int(row.appearance_changes)==0 and int(row.emission_shader_changes)==0
		and int(row.emission_shader_id)==_id(candidate_emission if arm=="on" else reference_emission)
		and not bool(row.region_pending) and int(row.tick)>=32768+257
		and int(row.native_visited)==0 and int(row.native_jobs)==0 and int(row.native_eligible)==0
		and int(row.native_moves)==0,
		"healthy unchanged mature native-rest Main with measured mask7 and emission "+arm)

func _document(complete: bool) -> Dictionary:
	return {"schema":MATURE_SCHEMA,"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"observer_sha256":FileAccess.get_sha256(get_script().resource_path),
		"shared_observer_sha256":FileAccess.get_sha256(get_script().resource_path.get_base_dir().path_join("../../completion_002/presentation/region_abba.gd")),
		"source_identity":source_identity,"environment":environment,"process_id":OS.get_process_id(),
		"host_id":host_identity,"reference_emission_sha256":reference_emission.code.sha256_text() if reference_emission!=null else "",
		"candidate_emission_sha256":candidate_emission.code.sha256_text() if candidate_emission!=null else "",
		"arm_sources":{"on":"candidate","off":"baselineB"},"order":ORDER,"cohorts":cohorts,"preparation":preparation,
		"frontier":frontier,"complete":complete,"ok":complete and failures.is_empty(),
		"checks":checks,"failures":failures,"natural_host_retirement":natural_host_retirement,
		"admission":false,"original_mature_qualified":false,"physical_acceptance":false,
		"population":"original32768_growth_then257_literal_rest_same_live_world",
		"scope":"One ordinary Main lifetime, original32768 growth and257 quiescent Steps before same-world candidate/B/B/candidate emission programs. Each arm has8warmup and32measured naturally returned draws. Images, histories, tick, live LUT, all glow controls, process and profile remain fixed; only the complete emission shader resource changes. Regional reuse stays OFF. No damage/recovery/reopen, original-Mature, cold, physical or60FPS admission. Main stage intervals include observation and scheduling, not ownCPU orGPU."}

func _checkpoint(phase: String) -> void:
	frontier = phase
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	if file == null:
		check(false,"mature diagnostic checkpoint writable")
		return
	file.store_string(JSON.stringify(_document(false))+"\n")
	file.close()
	print("MATURE_EMISSION_ABBA_FRONTIER ",JSON.stringify({"phase":phase,"cohorts":cohorts.size(),"failures":failures.size()}))

func _window(cohort: Dictionary, phase: String, count: int, measured: bool, generation: int) -> bool:
	_checkpoint("window_begin:"+phase)
	await RenderingServer.frame_post_draw
	var previous_usec := Time.get_ticks_usec()
	var anchor := _sample()
	anchor.time_usec = previous_usec
	var previous := anchor
	var window := {"phase":phase,"requested":count,"measured":measured,"anchor":anchor,"rows":[],"complete":false}
	cohort.windows.append(window)
	if not _healthy(anchor,generation,String(cohort.arm)): return false
	for index: int in range(count):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var row := _sample()
		row.index=index
		row.time_usec=now
		row.previous_time_usec=previous_usec
		row.interval_usec=now-previous_usec
		window.rows.append(row)
		var good := _healthy(row,generation,String(cohort.arm))
		good = _require(int(row.process_frame)>int(previous.process_frame)
			and int(row.rendered_frame)==int(previous.rendered_frame)+1 and int(row.interval_usec)>0,
			"one natural returned mature frame interval") and good
		for key: String in STABLE:
			good = _require(row[key]==anchor[key],"no native tick, upload, image, shader or publication work: "+key) and good
		good = _require(int(row.main_guard_calls)>int(previous.main_guard_calls)
			and int(row.main_guard_elapsed_usec)>=int(previous.main_guard_elapsed_usec)
			and int(row.main_parameters_calls)>=int(previous.main_parameters_calls)
			and int(row.main_parameters_elapsed_usec)>=int(previous.main_parameters_elapsed_usec),"actual Main stage counters") and good
		good = _require(int(row.region_fills)==int(anchor.region_fills)
			and int(row.region_fill_returns)==int(anchor.region_fill_returns),"no cache refills in measured rest") and good
		good = _require(int(row.region_reuse_returns)==int(anchor.region_reuse_returns),
			"regional reuse stays OFF in every emission arm") and good
		if not good: break
		previous=row
		previous_usec=now
	window.complete=window.rows.size()==count and failures.is_empty()
	_checkpoint("window_end:"+phase)
	return bool(window.complete)

func _prepare_mature() -> bool:
	host=load("res://main.tscn").instantiate()
	host.set_script(ObservedMain)
	host._palette_domain_requested=true
	host._palette_domain_policy="measured"
	# Preserve production regional default OFF throughout preparation and arms.
	host._palette_static_region_requested=false
	host._palette_static_region_trace=false
	root.add_child(host)
	host_identity=_id(host)
	if not await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench opens",180000): return false
	bench=host.shared_workbench
	worker=host.simulation_worker
	editor=bench.paint_editor
	panel=bench._ensure_art_batches()
	art=panel.executor
	if not await until(ready,"ordinary native Workbench ready",180000) or not await install_fixture(): return false
	host._palette_static_region_requested=false
	host.update_shader_parameters()
	preparation.before_growth=_sample()
	_checkpoint("original_growth_begin")
	if not await play_window("growth",int(fixture.minimum_growth_ticks),1800): return false
	preparation.growth=measurements.back()
	preparation.after_growth=_sample()
	performance.mature_census=await flora_census(Vector2i(2048,1024))
	if not check(performance.mature_census.get("megaflora_cells",0)>performance.seed_census.get("megaflora_cells",0),
		"unchanged original seeds developed into a real forest"): return false
	var rest: Array = []
	for step: int in range(int(fixture.literal_rest_steps)):
		if not await literal_step("mature-before-cut",true): return false
		rest.append(samples.back())
	preparation.rest=rest
	preparation.performance=performance
	preparation.complete=rest.size()==257 and int(preparation.growth.requested_ticks)==32768
	preparation.after_rest=_sample()
	var live_program: Texture2D = host.glow_source_shader.get_shader_parameter("material_program_lut")
	live_program.changed.connect(_appearance_changed)
	candidate_emission.changed.connect(_emission_shader_changed)
	reference_emission.changed.connect(_emission_shader_changed)
	_checkpoint("original_mature_rest_complete")
	return check(bool(preparation.complete),"unchanged original32768growth and257literalrest population")

func _cohort(index: int, arm: String) -> bool:
	var cohort := {"index":index,"arm":arm,"windows":[],"complete":false}
	cohorts.append(cohort)
	var saved := {}
	for key: String in EMISSION_UNIFORMS:
		saved[key] = host.glow_source_shader.get_shader_parameter(key)
	host.glow_source_shader.shader = candidate_emission if arm=="on" else reference_emission
	for key: String in EMISSION_UNIFORMS:
		host.glow_source_shader.set_shader_parameter(key,saved[key])
	host.update_shader_parameters()
	# Keep first compilation/return inside the literal1200 supervisor, outside
	# measured intervals. No world, appearance or glow-enable control changes.
	for draw: int in range(3): await RenderingServer.frame_post_draw
	cohort.controls_before=_controls()
	cohort.emission_shader_sha256 = cohort.controls_before.emission_shader_sha256
	var controls: Dictionary=cohort.controls_before
	var good := check(controls.world_extent==[2048,1024] and controls.view_size==[2048,1024]
		and int(controls.image_format)==Image.FORMAT_RG8 and int(controls.render_channels)==2
		and bool(controls.domain.active) and int(controls.domain.absent_families)==7
		and controls.domain_policy=="measured" and controls.palette.program_specialization=="material_domain"
		and int(controls.palette.absent_material_families)==7,"same original mature mask7 view and histories")
	good = check(bool(controls.glow_enabled) and bool(controls.glow_visible)
		and int(controls.glow_update_mode)==SubViewport.UPDATE_ALWAYS
		and controls.emission_shader_sha256==(candidate_emission.code.sha256_text() if arm=="on" else REFERENCE_EMISSION_SHA),
		"actual enabled source shader bound to the original glow target") and good
	var generation := int(performance.generation)
	if good: good=await _window(cohort,"warmup",8,false,generation)
	if good: good=await _window(cohort,"paused",32,true,generation)
	cohort.controls_after=_controls()
	for key: String in CONTROL_INPUTS + ["emission_shader_sha256","emission_shader_id"]:
		good=check(cohort.controls_before[key]==cohort.controls_after[key],"unchanged arm input: "+key) and good
	cohort.complete=good and failures.is_empty()
	_checkpoint("cohort_complete")
	return bool(cohort.complete)

func run() -> void:
	root.size=Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	source_identity=identity()
	var output := OS.get_environment("CYBERSAND_MATURE_EMISSION_ABBA_OUTPUT")
	var reference_path := OS.get_environment("CYBERSAND_MATURE_EMISSION_REFERENCE")
	reference_emission = Shader.new()
	reference_emission.code = FileAccess.get_file_as_string(reference_path)
	candidate_emission = load("res://shaders/material_emission.gdshader")
	check(reference_emission.code.sha256_text()==REFERENCE_EMISSION_SHA,"exact immutable baselineB emission source")
	check(candidate_emission.code.sha256_text()==FileAccess.get_sha256("res://shaders/material_emission.gdshader"),
		"actual candidate emission matches committed file")
	check(not output.is_empty(),"supervisor supplies mature diagnostic output")
	if output.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	output_path=output.path_join("mature-emission-abba.json")
	environment=_environment()
	check(OS.get_name()=="Windows" and DisplayServer.get_name()=="Windows"
		and environment.driver=="opengl3_angle","actual graphical Windows ANGLE required")
	check(expected_native_sha256.length()==64 and source_identity.native_sha256==expected_native_sha256,
		"fresh source-built native runtime matches external pin")
	check(source_identity.source_sha==OS.get_environment("CYBERSAND_SOURCE_REVISION"),"source markers agree")
	for key: String in PROFILE_KEYS: check(not String(environment.profiles[key]).is_empty(),"owned profile "+key)
	_checkpoint("started")
	if failures.is_empty() and await _prepare_mature():
		for index: int in range(ORDER.size()):
			if not await _cohort(index,ORDER[index]): break
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	natural_host_retirement=not is_instance_valid(host)
	check(natural_host_retirement,"ordinary mature World and worker retired naturally")
	check(identity()==source_identity,"source and runtime unchanged")
	var complete := cohorts.size()==4 and failures.is_empty()
	for cohort: Dictionary in cohorts: complete=complete and bool(cohort.complete)
	frontier="complete" if complete else "incomplete"
	var result := _document(complete)
	var file := FileAccess.open(output_path,FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify(result)+"\n")
		file.close()
	else: result.ok=false
	print("MATURE_EMISSION_ABBA_RESULT ",JSON.stringify(result))
	quit(0 if bool(result.ok) else 1)
