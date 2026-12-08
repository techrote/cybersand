extends "res://tests/test_megaflora_performance_app.gd"

# EXTERNAL diagnostic only. One process; four new ordinary Main lifetimes.
# The only Main override is the new absence decision; no callback timers.
class DiagnosticHost extends "res://scripts/main.gd":
	var diagnostic_armed: bool = false
	var diagnostic_force_false: bool = false
	var diagnostic_calls: int = 0
	var diagnostic_super_true: int = 0
	var diagnostic_super_false: int = 0
	var diagnostic_forced_false: int = 0
	func _vapour_sources_proven_absent() -> bool:
		var actual: bool = super._vapour_sources_proven_absent()
		if diagnostic_armed:
			diagnostic_calls += 1
			if actual: diagnostic_super_true += 1
			else: diagnostic_super_false += 1
			if diagnostic_force_false:
				diagnostic_forced_false += 1
				return false
		return actual

const OBSERVER_SOURCE := "b2ae3e736af64d8ebd15cc787e6caa892f03d7dc"
const OBSERVER_TREE := "2bc3fd9af802035f48fe9fac1cdc6da79c2cce90"
const OBSERVER_NATIVE_SHA256 := "659b414a156a330d450c6f32235cb8c8e45afc90fd31ea37c4ff600c1e958b66"
const OBSERVER_URI := "res://tests/test_vapour_elision_abba_render.gd"
const ORDER: Array[String] = ["A","B","B","A"]
const PROFILE_KEYS: Array[String] = ["APPDATA","LOCALAPPDATA","TEMP","TMP","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"]
var diagnostic_cohorts: Array[Dictionary] = []
var diagnostic_output: String = ""
var diagnostic_phase: String = "not_started"
var diagnostic_controls: Dictionary = {}

func _observer_id(value: Object) -> int:
	return value.get_instance_id() if value != null else 0


func _observer_state(expected_generation: int) -> Dictionary:
	var proof: RefCounted = host._vapour_source_certificate
	var native_state: Dictionary = worker.paint_state()
	var snapshot: Variant = host.latest_snapshot
	var upload: Dictionary = host._cadence_upload
	var initialized: bool = proof != null and snapshot is CyberSimulationSnapshot \
		and host.image != null and host.texture != null and host.previous_texture != null
	for key: String in ["generation","tick"]:
		initialized = initialized and typeof(native_state.get(key)) == TYPE_INT
	for key: String in ["world_generation","native_tick","render_serial","completed_usec"]:
		initialized = initialized and typeof(upload.get(key)) == TYPE_INT
	if not initialized:
		return {"classification":"UNKNOWN","context_valid":false,"eligible":false,
			"reason":"Missing or incorrectly typed snapshot/native/upload/image/proof context",
			"process_frame":Engine.get_process_frames(),"rendered_frame":Engine.get_frames_drawn()}
	var palette: ShaderMaterial = host.world_shader
	var shader: Shader = palette.shader if palette != null else null
	var strength: Variant = palette.get_shader_parameter("vapour_trail_strength") if palette != null else null
	var trails: Array[Dictionary] = []
	for index: int in range(mini(host.vapour_trail_viewports.size(),host.vapour_trail_shaders.size())):
		var viewport: SubViewport = host.vapour_trail_viewports[index]
		var material: ShaderMaterial = host.vapour_trail_shaders[index]
		trails.append({"viewport_id":_observer_id(viewport),"update_mode":viewport.render_target_update_mode if viewport != null else -1,
			"material_id":_observer_id(material),"world_texture_matches":material != null and material.get_shader_parameter("world_texture") == host.texture})
	var actual_extent: Vector2i = host.world_extent
	var image_extent: Vector2i = host.image.get_size()
	var row: Dictionary = {"classification":"UNKNOWN","eligible":false,
		"processing":host.is_processing(),"can_process":host.can_process(),"world_visible":host.world_view != null and host.world_view.is_visible_in_tree(),
		"process_frame":Engine.get_process_frames(),"rendered_frame":Engine.get_frames_drawn(),
		"expected_installed_generation":expected_generation,"last_uploaded_world_generation":host.last_uploaded_world_generation,
		"snapshot_render_world_generation":int(snapshot.render_world_generation) if snapshot != null else 0,
		"snapshot_tick":int(snapshot.tick_index) if snapshot != null else -1,
		"snapshot_serial":int(snapshot.serial) if snapshot != null else -1,
		"snapshot_render_serial":int(snapshot.render_snapshot_serial) if snapshot != null else -1,
		"snapshot_render_tick":int(snapshot.render_tick_index) if snapshot != null else -1,
		"uploaded_render_serial":host.last_uploaded_render_snapshot_serial,"uploaded_revision":host.last_uploaded_revision,
		"uploaded_generation":int(upload.get("world_generation",0)),"uploaded_tick":int(upload.get("native_tick",-1)),
		"upload_record_serial":int(upload.get("render_serial",-1)),"upload_completed_usec":int(upload.get("completed_usec",-1)),
		"upload_record_event":String(upload.get("event","UNKNOWN")),
		"presentation_content_serial":host._presentation_content_serial,
		"last_render_full_refresh":host.last_render_was_full_refresh,"last_render_patch_bytes":host.last_render_patch_bytes,
		"publication_mode":host._material_publication_last.get("mode","UNKNOWN"),
		"publication_submitted_bytes":host._material_publication_last.get("submitted_bytes",0),
		"native_generation":int(native_state.generation),"tick":int(native_state.tick),
		"simulation_failed":snapshot == null or bool(snapshot.simulation_failed),"worker_failed":worker.has_failed(),
		"mode":host._material_publication_mode,"actual_submission":host._workbench_submission_requested,
		"extent":[actual_extent.x,actual_extent.y],"image_extent":[image_extent.x,image_extent.y],
		"format":host.image.get_format(),"channels":host.render_channels,"paused":host.paused,
		"proof_id":_observer_id(proof),"certified":proof._certified,"sources_absent":proof._sources_absent,"active":proof._active,"poisoned":proof._poisoned,
		"plane_epoch":proof._plane_epoch,"texture_epoch":proof._texture_epoch,"proof_publication_serial":proof._serial,
		"begin_plane_epoch":proof._begin_plane_epoch,"begin_texture_epoch":proof._begin_texture_epoch,
		"texture_id":_observer_id(host.texture),"previous_texture_id":_observer_id(host.previous_texture),"plane_id":_observer_id(host.image),
		"texture_rid":host.texture.get_rid().get_id(),"previous_texture_rid":host.previous_texture.get_rid().get_id(),
		"texture_matches":proof._texture != null and proof._texture.get_ref() == host.texture,
		"plane_matches":proof._plane != null and proof._plane.get_ref() == host.image,
		"palette_accepted":proof._palette_accepted,"palette_matches":shader != null and proof._palette_shader != null and proof._palette_shader.get_ref() == shader,
		"palette_code_matches":shader != null and proof._palette_code == shader.code,"actual_strength":strength,
		"history_possible":host._vapour_history_possible,"latest":host.vapour_trail_latest,"enabled":host.vapour_trail_enabled,
		"viewport_count":host.vapour_trail_viewports.size(),"material_count":host.vapour_trail_shaders.size(),"trails":trails}
	row.context_valid = bool(row.processing) and bool(row.can_process) and bool(row.world_visible) \
		and expected_generation > 0 and int(row.last_uploaded_world_generation) == expected_generation \
		and int(row.snapshot_render_world_generation) == expected_generation and int(row.native_generation) == expected_generation \
		and int(row.uploaded_generation) == expected_generation and int(row.uploaded_tick) >= 0 \
		and int(row.uploaded_tick) <= int(row.tick) and int(row.snapshot_tick) == int(row.tick) \
		and int(row.upload_record_serial) == int(row.uploaded_render_serial) and int(row.uploaded_render_serial) > 0 \
		and int(row.upload_completed_usec) > 0 and String(row.upload_record_event) == "texture_upload" \
		and actual_extent == Vector2i(2048,1024) and image_extent == Vector2i(2048,1024) \
		and int(row.format) == Image.FORMAT_RG8 and int(row.channels) == 2 \
		and String(row.mode) == "full" and not bool(row.actual_submission) and bool(row.paused) \
		and not bool(row.simulation_failed) and not bool(row.worker_failed) and palette != null and shader != null \
		and typeof(strength) in [TYPE_FLOAT,TYPE_INT]
	row.eligible = bool(row.context_valid) and bool(row.certified) and bool(row.sources_absent) \
		and int(row.active) == 0 and not bool(row.poisoned) and bool(row.texture_matches) and bool(row.plane_matches) \
		and bool(row.palette_accepted) and bool(row.palette_matches) and bool(row.palette_code_matches) \
		and not bool(row.history_possible) and int(row.latest) == -1 and bool(row.enabled) \
		and typeof(strength) in [TYPE_FLOAT,TYPE_INT] and float(strength) == 0.0 \
		and int(row.viewport_count) == 2 and int(row.material_count) == 2
	for trail: Dictionary in trails:
		row.eligible = bool(row.eligible) and bool(trail.world_texture_matches) and int(trail.update_mode) == SubViewport.UPDATE_DISABLED
	row.classification = "UNKNOWN" if not bool(row.context_valid) else "ELIGIBLE_RAW_STATE" if bool(row.eligible) else "INELIGIBLE_RAW_STATE"
	return row

func _diagnostic_profiles() -> Dictionary:
	var values: Dictionary = {}
	for key: String in PROFILE_KEYS: values[key] = OS.get_environment(key)
	return values

func _diagnostic_environment() -> Dictionary:
	return {"display":DisplayServer.get_name(),"platform":OS.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"window_size":[root.size.x,root.size.y],"max_fps":Engine.max_fps,"physics_ticks":Engine.physics_ticks_per_second,
		"vsync_mode":DisplayServer.window_get_vsync_mode(),"native_workers":ProjectSettings.get_setting("cybersand/native_worker_threads",-1),
		"profiles":_diagnostic_profiles()}

func _diagnostic_material_controls() -> Dictionary:
	var cache: RefCounted = host._palette_presentation_cache
	return {"cache_requested":host._palette_cache_requested,"cache_active":cache.active,
		"cache_contract":int(cache.rendering_contract),"shader_code_sha256":host.world_shader.shader.code.sha256_text(),
		"view_size":[host.current_view_size.x,host.current_view_size.y],"world_extent":[host.world_extent.x,host.world_extent.y],"render_channels":host.render_channels,
		"palette_source_sha256":FileAccess.get_sha256("res://shaders/material_palette.gdshader"),
		"material_lut_matches":host.world_shader.get_shader_parameter("material_lut") == host.material_appearance_lut,
		"material_program_matches":host.world_shader.get_shader_parameter("material_program_lut") == host.material_appearance_program}

func _diagnostic_sample(generation: int) -> Dictionary:
	var row: Dictionary = _observer_state(generation)
	var controlled: DiagnosticHost = host as DiagnosticHost
	row.host_id = _observer_id(host)
	row.worker_id = _observer_id(worker)
	row.armed = controlled.diagnostic_armed
	row.force_false = controlled.diagnostic_force_false
	row.decision_calls = controlled.diagnostic_calls
	row.super_true = controlled.diagnostic_super_true
	row.super_false = controlled.diagnostic_super_false
	row.forced_false = controlled.diagnostic_forced_false
	row.vapour_frame = host.vapour_trail_frame
	row.cache_requested = host._palette_cache_requested
	row.cache_active = host._palette_presentation_cache.active
	row.cache_contract = int(host._palette_presentation_cache.rendering_contract)
	return row

func _diagnostic_require(ok: bool, label: String) -> bool:
	# No successful-control print/file IO inside natural timing windows.
	return true if ok else check(false,label)

func _diagnostic_row_ok(row: Dictionary, arm: String, initial: bool = false) -> bool:
	if not _diagnostic_require(bool(row.get("context_valid",false)),"typed healthy ordinary-Main observation context"): return false
	var absence: bool = bool(row.certified) and bool(row.sources_absent) and int(row.active) == 0 \
		and not bool(row.poisoned) and bool(row.texture_matches) and bool(row.plane_matches) \
		and bool(row.palette_accepted) and bool(row.palette_matches) and bool(row.palette_code_matches) \
		and bool(row.enabled) and int(row.viewport_count) == 2 and int(row.material_count) == 2
	for trail: Dictionary in row.trails:
		absence = absence and bool(trail.world_texture_matches) and int(trail.update_mode) in [SubViewport.UPDATE_DISABLED,SubViewport.UPDATE_ONCE]
	if not _diagnostic_require(absence,"same certified source-free owned publication and consumers"): return false
	if initial: return _diagnostic_require(bool(row.eligible) and not bool(row.armed) and not bool(row.force_false),"stock eligible initial observation before diagnostic arming")
	if not _diagnostic_require(bool(row.armed) and int(row.decision_calls) > 0 and int(row.super_false) == 0 \
		and int(row.super_true) == int(row.decision_calls),"actual super decision was true on every naturally reached diagnostic call"): return false
	if arm == "A":
		return _diagnostic_require(bool(row.force_false) and int(row.forced_false) == int(row.decision_calls) \
			and bool(row.history_possible) and int(row.latest) in [0,1] and float(row.actual_strength) == 1.0 \
			and int(row.vapour_frame) >= 0,"A forces only the decision false and ordinary trail state advances")
	return _diagnostic_require(not bool(row.force_false) and int(row.forced_false) == 0 and bool(row.eligible) \
		and int(row.vapour_frame) == -1,"B retains actual stock elision without history")

func _diagnostic_document(complete: bool) -> Dictionary:
	return {"schema":"cybersand.vapour.elision-abba.v1","source":OBSERVER_SOURCE,"tree":OBSERVER_TREE,
		"observer_sha256":FileAccess.get_sha256(OBSERVER_URI),"native_sha256":OBSERVER_NATIVE_SHA256,
		"environment":diagnostic_controls,"order":ORDER,"cohorts":diagnostic_cohorts,"phase":diagnostic_phase,
		"complete":complete,"ok":complete and failures.is_empty(),"checks":checks,"failures":failures,
		"source_identity":source_identity,"original_mature_qualified":false,"admission":false,
		"scope":"One shared process/profile/cache, four new Main lifetimes; warm steady diagnostic only. A still pays L publication/certificate costs. Step ACK/publication work occurs outside timed windows. Natural draw intervals include engine/driver/wait/observation overhead; not K-to-L feature cost, isolated GPU, cold, Mature or owner acceptance."}

func _diagnostic_checkpoint(phase: String) -> void:
	diagnostic_phase = phase
	if diagnostic_output.is_empty(): return
	var target := diagnostic_output.path_join("vapour-elision-abba.json")
	var file := FileAccess.open(target,FileAccess.WRITE)
	if file == null:
		check(false,"bounded diagnostic checkpoint is writable")
		return
	file.store_string(JSON.stringify(_diagnostic_document(false))+"\n")
	file.close()
	print("VAPOUR_ELISION_ABBA_FRONTIER ",JSON.stringify({"phase":phase,"cohorts":diagnostic_cohorts.size(),"failures":failures.size()}))

func _diagnostic_window(cohort: Dictionary, phase: String, count: int, measured: bool, generation: int) -> bool:
	# All file/log checkpoints are outside the natural interval collection.
	cohort.pending = {"phase":phase,"requested":count}
	_diagnostic_checkpoint("window_begin:"+phase)
	if not failures.is_empty(): return false
	# One excluded natural anchor draw puts both timestamps at post-draw boundaries.
	await RenderingServer.frame_post_draw
	var previous_usec: int = Time.get_ticks_usec() if measured else 0
	var anchor: Dictionary = _diagnostic_sample(generation)
	var previous: Dictionary = anchor
	var window: Dictionary = {"phase":phase,"requested":count,"measured":measured,"anchor":anchor,"rows":[],"complete":false}
	if not _diagnostic_row_ok(anchor,String(cohort.arm)):
		cohort.windows.append(window)
		cohort.pending = {}
		_diagnostic_checkpoint("window_anchor_failed:"+phase)
		return false
	for index: int in range(count):
		await RenderingServer.frame_post_draw
		var now_usec: int = Time.get_ticks_usec() if measured else 0
		var row: Dictionary = _diagnostic_sample(generation)
		row.index = index
		if measured:
			row.interval_usec = now_usec-previous_usec
			row.time_usec = now_usec
			row.previous_time_usec = previous_usec
		window.rows.append(row)
		var advanced: bool = _diagnostic_require(int(row.process_frame) > int(previous.process_frame) \
			and int(row.rendered_frame)-int(previous.rendered_frame) == 1,"one actual natural drawn frame and advancing process frame")
		if measured: advanced = _diagnostic_require(int(row.interval_usec) > 0,"positive natural draw interval") and advanced
		advanced = _diagnostic_require(int(row.get("tick",-1)) == int(anchor.get("tick",-2)),"paused window adds no native tick") and advanced
		if not advanced or not _diagnostic_row_ok(row,String(cohort.arm)): break
		if String(cohort.arm) == "A" and index > 0:
			if not _diagnostic_require(int(row.vapour_frame) > int(previous.vapour_frame),"ordinary A trail advances on later draws"): break
		previous = row
		previous_usec = now_usec
	window.complete = window.rows.size() == count and failures.is_empty()
	cohort.windows.append(window)
	cohort.pending = {}
	_diagnostic_checkpoint("window_end:"+phase)
	return bool(window.complete)

func _diagnostic_retire(cohort: Dictionary) -> void:
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	cohort.natural_host_retirement = not is_instance_valid(host)
	check(bool(cohort.natural_host_retirement),"ordinary Main retirement after two original process frames")
	# Release only controller references; no production history/reset mutation.
	host = null
	bench = null
	worker = null
	editor = null
	panel = null
	art = null
	cohort.controller_references_released = true
	_diagnostic_checkpoint("cohort_retired")

func _diagnostic_cohort(index: int, arm: String) -> bool:
	var cohort: Dictionary = {"index":index,"arm":arm,"initial":[],"windows":[],"steps":[],"complete":false}
	diagnostic_cohorts.append(cohort)
	_diagnostic_checkpoint("cohort_begin")
	if not failures.is_empty(): return false
	host = load("res://main.tscn").instantiate()
	host.set_script(DiagnosticHost)
	root.add_child(host)
	cohort.host_id = _observer_id(host)
	if not await until(func() -> bool: return host.shared_workbench != null,"ordinary Workbench opens",180000):
		await _diagnostic_retire(cohort)
		return false
	bench = host.shared_workbench
	worker = host.simulation_worker
	editor = bench.paint_editor
	panel = bench._ensure_art_batches()
	art = panel.executor
	cohort.worker_id = _observer_id(worker)
	if not await until(ready,"initial ordinary native Workbench",180000):
		await _diagnostic_retire(cohort)
		return false
	native_backend = int(worker.paint_state().generation) > 0
	if not check(native_backend,"actual native owner initialized") or not await install_fixture():
		await _diagnostic_retire(cohort)
		return false
	var generation: int = int(performance.get("generation",0))
	cohort.generation = generation
	for draw: int in range(3):
		await RenderingServer.frame_post_draw
		var row: Dictionary = _diagnostic_sample(generation)
		cohort.initial.append(row)
		if not _diagnostic_row_ok(row,arm,true): break
		if draw > 0:
			var prior: Dictionary = cohort.initial[draw-1]
			if not check(int(row.process_frame) > int(prior.process_frame) \
				and int(row.rendered_frame) > int(prior.rendered_frame),"three real initial draws advance"): break
	if failures.is_empty() and check(cohort.initial.size() == 3,"three eligible initial draws retained"):
		cohort.environment_before = _diagnostic_environment()
		cohort.material_before = _diagnostic_material_controls()
		var controlled: DiagnosticHost = host as DiagnosticHost
		# Only diagnostic counters/selector change here, after initial eligibility.
		controlled.diagnostic_calls = 0
		controlled.diagnostic_super_true = 0
		controlled.diagnostic_super_false = 0
		controlled.diagnostic_forced_false = 0
		controlled.diagnostic_force_false = arm == "A"
		controlled.diagnostic_armed = true
		var good: bool = await _diagnostic_window(cohort,"warmup",8,false,generation)
		if good: good = await _diagnostic_window(cohort,"paused",32,true,generation)
		for step: int in range(1,3):
			if not good: break
			var before: Dictionary = _diagnostic_sample(generation)
			cohort.pending = {"phase":"original_literal_step","index":step,"before_tick":before.tick}
			_diagnostic_checkpoint("step_begin")
			if not failures.is_empty():
				good = false
				break
			var acknowledged: bool = await literal_step("vapour-abba-step-%d"%step,false)
			var after: Dictionary = _diagnostic_sample(generation)
			var entry: Dictionary = {"index":step,"before":before,"acknowledged":acknowledged,"after_ack":after,
				"original_sample":samples.back() if acknowledged and not samples.is_empty() else {}}
			cohort.steps.append(entry)
			cohort.pending = {}
			good = acknowledged and check(bool(after.get("context_valid",false)) \
				and int(after.get("tick",-1)) == int(before.tick)+1,"original exact one-tick ACK retained")
			_diagnostic_checkpoint("step_acknowledged")
			if good: good = await _diagnostic_window(cohort,"post_step_%d"%step,8,true,generation)
			if good:
				var last: Dictionary = cohort.windows.back().rows.back()
				entry.new_upload_observed = String(last.upload_record_event) == "texture_upload" \
					and int(last.uploaded_generation) == generation and int(last.upload_record_serial) == int(last.uploaded_render_serial) \
					and int(last.uploaded_render_serial) > int(before.uploaded_render_serial) \
					and int(last.uploaded_tick) > int(before.uploaded_tick) \
					and int(last.upload_completed_usec) > int(before.upload_completed_usec)
				good = check(bool(entry.new_upload_observed),"each original Step reaches a genuinely new material upload")
		cohort.environment_after = _diagnostic_environment()
		cohort.material_after = _diagnostic_material_controls()
		good = check(cohort.environment_before == cohort.environment_after,"same process/profile/render/pacing controls through cohort") and good
		good = check(cohort.material_before == cohort.material_after,"same shader/cache/LUT bindings through cohort") and good
		cohort.complete = good and failures.is_empty()
	await _diagnostic_retire(cohort)
	return bool(cohort.complete) and bool(cohort.natural_host_retirement) and failures.is_empty()

func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	expected_native_sha256 = OBSERVER_NATIVE_SHA256
	source_identity = identity()
	diagnostic_output = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if diagnostic_output.is_empty(): diagnostic_output = OS.get_environment("MEGAFLORA_APP_EVIDENCE_DIR")
	check(not diagnostic_output.is_empty(),"original supervisor supplies owned diagnostic evidence directory")
	if not diagnostic_output.is_empty(): DirAccess.make_dir_recursive_absolute(diagnostic_output)
	diagnostic_controls = _diagnostic_environment()
	check(DisplayServer.get_name() == "Windows" and OS.get_name() == "Windows","actual graphical Windows required")
	check(source_identity.native_sha256 == OBSERVER_NATIVE_SHA256,"actual source-equivalent native runtime required")
	check(String(source_identity.get("source_sha","")) == OBSERVER_SOURCE,"original supervisor binds actual L source identity")
	for key: String in PROFILE_KEYS: check(not String(diagnostic_controls.profiles[key]).is_empty(),"owned original child profile present: "+key)
	_diagnostic_checkpoint("started")
	if failures.is_empty():
		for index: int in range(ORDER.size()):
			if not await _diagnostic_cohort(index,ORDER[index]): break
	check(identity() == source_identity,"original source/runtime identity unchanged through all cohorts")
	var complete: bool = diagnostic_cohorts.size() == 4 and failures.is_empty()
	for cohort: Dictionary in diagnostic_cohorts:
		complete = complete and bool(cohort.get("complete",false)) and bool(cohort.get("natural_host_retirement",false))
	diagnostic_phase = "complete" if complete else "incomplete"
	var result: Dictionary = _diagnostic_document(complete)
	if not diagnostic_output.is_empty():
		var file := FileAccess.open(diagnostic_output.path_join("vapour-elision-abba.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(result)+"\n")
			file.close()
		else:
			check(false,"final bounded diagnostic record writable")
			result = _diagnostic_document(false)
	print("VAPOUR_ELISION_ABBA_RESULT ",JSON.stringify(result))
	quit(0 if bool(result.ok) else 1)
