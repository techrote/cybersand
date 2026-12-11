extends SceneTree
## Mission008 independent fixture observation. The original007 recipes remain intact.
## Natural rendering/native ticks. Terminal failures are durably written immediately.

const Setup = preload("res://scripts/workbench_setup.gd")

class MeasuredHost extends "res://scripts/main.gd":
	var measure := false
	var main_elapsed_usec := 0
	var shader_elapsed_usec := 0
	var upload_calls: Array = []
	var observed_fields: Dictionary = {}
	func _process(delta: float) -> void:
		var began := Time.get_ticks_usec()
		super._process(delta)
		if measure: main_elapsed_usec += Time.get_ticks_usec()-began
	func update_shader_parameters() -> void:
		var began := Time.get_ticks_usec()
		super.update_shader_parameters()
		if measure: shader_elapsed_usec += Time.get_ticks_usec()-began
	func upload_texture_patches(rectangles: PackedInt32Array, cells: PackedByteArray,
			revision: int, channels: int) -> bool:
		var began := Time.get_ticks_usec()
		var result := super.upload_texture_patches(rectangles,cells,revision,channels)
		var ended := Time.get_ticks_usec()
		if measure:
			var row := {"start_usec":began,"end_usec":ended,"elapsed_usec":ended-began,
				"world_revision":revision,"rectangle_count":rectangles.size()/6,
				"patch_bytes":cells.size(),"channels":channels,"accepted":result}
			if observed_fields.has("_material_publication_last"):
				row.publication = get("_material_publication_last").duplicate(true)
			for key: String in ["_material_image_patch_usec","_presentation_upload_cache_usec"]:
				if observed_fields.has(key): row[key] = get(key)
			upload_calls.append(row)
		return result

var host: Control
var bench: Control
var worker: RefCounted
var editor: Control
var output := ""
var fixture := "water"
var seconds := 30
var requested_workers := 1
var requested_capacity := 2048
var minimum_ticks := 0
var observation_complete := false
var native_window_begin := 0
var failures: Array[String] = []
var rows: Array = []
var events: Array = []
var warmup_frames := 0
var recording := false
var last_draw_usec := 0
var first_draw_usec := 0
var last_main_usec := 0
var last_shader_usec := 0
var snapshot_fields: Dictionary = {}
var host_fields: Dictionary = {}
var recipe: Dictionary = {}
var initial_snapshot: Dictionary = {}
var final_snapshot: Dictionary = {}
var pending_edit: Dictionary = {}
var edit_sequence := 0
var next_edit_usec := 0
var camera_started_usec := 0
var setup_started_usec := 0
var first_ready_usec := 0
var result: Dictionary = {}

func _initialize() -> void:
	output = OS.get_environment("CYBERSAND_007_OUTPUT")
	if output.is_empty():
		push_error("PURGE007: output directory is required")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("PURGE007: cannot create output directory")
		quit(1)
		return
	var pid_file := FileAccess.open(output.path_join("process-id.txt"),FileAccess.WRITE)
	if pid_file != null:
		pid_file.store_string(str(OS.get_process_id()))
		pid_file.close()
	result.host_clock_alignment = {"unix_seconds":Time.get_unix_time_from_system(),
		"process_usec":Time.get_ticks_usec(),"scope":"adjacent clock reads for 1 Hz host sample alignment"}
	fixture = OS.get_environment("CYBERSAND_007_FIXTURE")
	if fixture.is_empty(): fixture = "water"
	var requested := int(OS.get_environment("CYBERSAND_007_SECONDS"))
	if requested >= 1 and requested <= 300: seconds = requested
	var workers_text := OS.get_environment("CYBERSAND_007_WORKERS")
	if not workers_text.is_empty():
		if workers_text not in ["1","4","6"]:
			push_error("PURGE007: workers must be 1, 4 or 6")
			quit(1)
			return
		requested_workers = int(workers_text)
	var capacity_text := OS.get_environment("CYBERSAND_008_GAS_CAPACITY")
	if not capacity_text.is_empty():
		if capacity_text not in ["1024","2048"]:
			push_error("STABILITY008: capacity must be 1024 or 2048")
			quit(1)
			return
		requested_capacity = int(capacity_text)
	minimum_ticks = clampi(int(OS.get_environment("CYBERSAND_008_MINIMUM_TICKS")),0,5000)
	ProjectSettings.set_setting("cybersand/native_worker_threads",requested_workers)
	run.call_deferred()

func fail(message: String) -> bool:
	failures.append(message)
	# A terminal native fault can arrive before Main consumes its immutable
	# snapshot. Read the native owner's published failure directly, first.
	if worker != null and worker.has_failed() and not result.has("native_fault"):
		var fault_snapshot: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
		if fault_snapshot != null:
			var fault := {"trigger":message,"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
				"fixture":fixture,"profile":OS.get_environment("CYBERSAND_007_PROFILE"),
				"requested_workers":requested_workers,"requested_gas_capacity":requested_capacity,
				"snapshot_serial":fault_snapshot.serial,"last_valid_tick":fault_snapshot.tick_index,
				"failed_tick_index":fault_snapshot.failed_tick_index,
				"tick_failure_count":fault_snapshot.tick_failure_count,
				"last_tick_error":fault_snapshot.last_tick_error,"simulation_failed":fault_snapshot.simulation_failed,
				"paused":fault_snapshot.paused,"physics_world_generation":fault_snapshot.physics_world_generation,
				"render_world_generation":fault_snapshot.render_world_generation,
				"native_context":fault_snapshot.lab_context.duplicate(true),
				"effective_water_options":result.get("effective_water_options",{}),
				"initial_snapshot":initial_snapshot,"observed_frames":rows.size(),
				"adapter":RenderingServer.get_video_adapter_name()}
			result.native_fault = fault
			var fault_file := FileAccess.open(output.path_join("native-fault.json"),FileAccess.WRITE)
			if fault_file != null:
				fault_file.store_string(JSON.stringify(fault,"\t")+"\n")
				fault_file.close()
			else:
				result.diagnostic_write_error = "native-fault.json could not be written; stdout retains authoritative fault"
			print("STABILITY008_NATIVE_FAULT ",JSON.stringify(fault))
	if is_instance_valid(host) and worker != null and bench != null and host.latest_snapshot != null:
		final_snapshot = state()
	if native_window_begin > 0: result.native_observation_window_usec = Time.get_ticks_usec()-native_window_begin
	persist_observation()
	push_error("STABILITY008: "+message)
	return false

func until(predicate: Callable,label: String,limit_ms: int = 180000) -> bool:
	var deadline := Time.get_ticks_msec()+limit_ms
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		if worker != null and worker.has_failed(): return fail(label+": native worker failed")
		await process_frame
	return fail(label+": timeout")

func installed() -> bool:
	if bench == null or worker == null or bench.applied.is_empty() or bench.busy(): return false
	if not host.pending_microscenario_apply.is_empty(): return false
	var state: Dictionary = worker.paint_state()
	return int(state.get("generation",0))>0 and not bool(state.get("busy",true)) \
		and not bool(state.get("receipt_ready",false)) and not bool(state.get("legacy_busy",false))

func pause_ack() -> bool:
	if not host.paused and not bench.toggle_pause(): return fail("ordinary Pause refused")
	var request: int = worker.workbench_pause_request_serial()
	return await until(func() -> bool: return host.paused and host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=request,
		"native Pause acknowledgement")

func sn(name: String, fallback: Variant = -1) -> Variant:
	return host.latest_snapshot.get(name) if snapshot_fields.has(name) else fallback

func hn(name: String, fallback: Variant = -1) -> Variant:
	return host.get(name) if host_fields.has(name) else fallback

func presentation_context() -> Dictionary:
	var context := {"logical_view":[host.current_view_size.x,host.current_view_size.y],
		"camera_origin":[host.camera_origin.x,host.camera_origin.y],
		"presentation_origin":host.presentation_camera_origin(),"content_rect":host.view_content_rect(),
		"root_hdr_2d":root.use_hdr_2d,"material_publication":host.material_publication_status()}
	context.world_units_per_screen_pixel = [float(host.current_view_size.x)/host.view_content_rect().size.x,
		float(host.current_view_size.y)/host.view_content_rect().size.y]
	context.water_presentation_mode = host.world_shader.get_shader_parameter("water_presentation_mode")
	context.snapshot_blend = host.world_shader.get_shader_parameter("snapshot_blend")
	context.palette_shader = {"path":host.world_shader.shader.resource_path,
		"code_sha256":host.world_shader.shader.code.sha256_text()}
	for key: String in ["_palette_cache_requested","_palette_static_region_requested","_palette_domain_requested",
		"render_channels","glow_enabled","_foundation_timing"]:
		if host_fields.has(key): context[key] = host.get(key)
	if host_fields.has("_palette_presentation_cache"):
		context.palette_cache = host.get("_palette_presentation_cache").status()
	else: context.palette_cache = {"unavailable_in_source":true}
	for key: String in ["_exact_material_upload","_emission_presentation_reuse"]:
		if host_fields.has(key): context[key] = host.get(key).status()
	for method: String in ["get_owner_policy_status","native_cadence_wait_status"]:
		if worker.has_method(method): context[method] = worker.call(method)
	return context

func state() -> Dictionary:
	var s: Dictionary = worker.paint_state()
	return {"tick":int(s.get("tick",-1)),"revision":int(s.get("revision",-1)),
		"generation":int(s.get("generation",-1)),"paused":bool(s.get("paused",false)),
		"snapshot_tick":sn("tick_index"),"snapshot_serial":sn("serial"),
		"uploaded_generation":host.last_uploaded_world_generation,
		"uploaded_revision":host.last_uploaded_revision,
		"uploaded_serial":host.last_uploaded_render_snapshot_serial,
		"worker_failed":worker.has_failed(),"step_pending":bench.step_pending,
		"native_worker_request":sn("native_worker_request"),
		"effective_worker_capacity":sn("scheduler_thread_capacity_hint")}

func verify_applied_capacity(stage: String) -> bool:
	var context: Dictionary = host.latest_snapshot.lab_context
	var wave: Dictionary = context.get("wave_flow",{})
	var options: Dictionary = wave.get("construction_options",{})
	var applied := int(options.get("pressure_gas_compartment_capacity",-1))
	result.applied_gas_capacity = applied
	result.applied_solver = context.get("liquid_solver_policy",{})
	if not result.has("capacity_readbacks"): result.capacity_readbacks = []
	result.capacity_readbacks.append({"stage":stage,"requested":requested_capacity,"applied":applied,
		"generation":sn("physics_world_generation"),"native_options":options.duplicate(true)})
	if applied != requested_capacity: return fail("native capacity readback differs at "+stage)
	if int(options.get("pressure_gas_cadence",-1)) != 1: return fail("exact gas cadence was not applied")
	return true

func make_recipe() -> Dictionary:
	var extent := Vector2i(1024,512)
	# Workbench's accepted canvas contract starts at 512 on each side. Keep
	# ordinary authored material populations small within that valid canvas.
	if fixture in ["gameplay-water","gameplay-mixed"]: extent = Vector2i(512,512)
	if fixture in ["water","capacity-control","sandwater","camera"]: extent = Vector2i(2048,1024)
	if fixture == "ocean": extent = Vector2i(4096,1024)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var found_policy := false
	for choice: Dictionary in bridge.liquid_policy_assignment_choices(policy,Setup.WATER):
		if str(choice.get("family",""))=="pressure_flow_v1" and str(choice.get("variant",""))=="cached_dormant" \
			and bool(choice.get("accepted",false)):
			policy = PackedInt32Array(choice.request)
			found_policy = true
			break
	if not found_policy: return {"unsupported":"Required accepted cached_dormant PressureFlow Water policy unavailable"}
	var data: Dictionary = Setup.fresh(policy,extent)
	data.brush = 2
	data.edits = [[0,extent.y-8,extent.x,8,58],[0,0,8,extent.y,58],[extent.x-8,0,8,extent.y,58]]
	match fixture:
		"empty", "editing", "reopen", "controlled-failure": data.edits = []
		"settled", "camera":
			for y: int in range(32,extent.y-32,64):
				for x: int in range(32,extent.x-32,64):
					data.edits.append([x,y,48,48,[13,28,35,58,98,100,120,122][(x/64+y/64)%8]])
		"water", "capacity-control", "ocean":
			data.edits.append([16,64,extent.x/3,extent.y-80,3])
			data.edits.append([extent.x/2,extent.y-256,extent.x/2-16,248,3])
			data.edits.append([extent.x/2-8,extent.y-320,8,200,58])
		"gameplay-water":
			data.edits.append([32,96,144,208,3])
			data.edits.append([240,288,216,88,3])
			data.edits.append([232,256,8,56,58])
		"gameplay-mixed":
			data.edits.append([32,272,448,104,3])
			data.edits.append([64,48,72,96,2])
			data.edits.append([200,72,48,96,2])
			data.edits.append([320,208,96,16,58])
		"sandwater":
			data.edits.append([16,extent.y-384,extent.x-32,376,3])
			for x: int in range(64,extent.x-64,160): data.edits.append([x,32,80,384,2])
		"catalogue":
			# Common accepted materials only; paused after installation.
			var ids := [2,3,7,8,9,12,13,14,16,23,25,26,27,28,29,30,33,35,36,46,47,58,81,93,98,99,100,101,102,103,105,106,107,108,109,110,113,115,116,117,120,121,122,123,124,125,126,127,128]
			for index: int in ids.size():
				data.edits.append([16+(index%10)*98,16+(index/10)*98,88,88,ids[index]])
		"botanical":
			if not ResourceLoader.exists("res://scripts/megaflora_starts.gd"): return {"unsupported":"Megaflora is not present in this source"}
			var starts: Variant = load("res://scripts/megaflora_starts.gd")
			return starts.create("megaflora-young-woodland",policy)
		"mechanical":
			data = Setup.water_evaluation(policy)
		_:
			return {"unsupported":"Unknown fixture: "+fixture}
	return data

func on_draw() -> void:
	if not recording: return
	var began := Time.get_ticks_usec()
	if last_draw_usec == 0:
		last_draw_usec = began
		first_draw_usec = began
		last_main_usec = host.main_elapsed_usec
		last_shader_usec = host.shader_elapsed_usec
		return
	var main_total: int = host.main_elapsed_usec
	var shader_total: int = host.shader_elapsed_usec
	var row := {"timestamp_usec":began,"interval_usec":began-last_draw_usec,
		"drawn_frame":Engine.get_frames_drawn(),"process_frame":Engine.get_process_frames(),
		"native_tick":sn("tick_index"),"native_sample_usec":float(sn("simulation_time_ms",0.0))*1000.0,
		"native_completed_usec":sn("last_native_tick_completed_usec"),
		"native_lateness_usec":sn("last_native_tick_lateness_usec"),
		"scanned_cells":sn("scanned_last_tick"),"moves":sn("moves_last_tick"),
		"workbench_sample_tick":int(host.latest_snapshot.lab_context.get("tick",-1)),
		"workbench_moves":int(host.latest_snapshot.lab_context.get("moves",-1)),
		"scheduler_jobs":sn("scheduler_jobs_last_tick"),"snapshot_serial":sn("serial"),
		"uploaded_generation":host.last_uploaded_world_generation,
		"uploaded_revision":host.last_uploaded_revision,
		"main_elapsed_usec":main_total-last_main_usec,"shader_elapsed_usec":shader_total-last_shader_usec,
		"foundation_process_usec":hn("_foundation_process_usec"),
		"foundation_material_usec":hn("_foundation_material_usec"),
		"foundation_shader_usec":hn("_foundation_shader_usec"),
		"static_memory_bytes":OS.get_static_memory_usage(),"window_focused":DisplayServer.window_is_focused()}
	rows.append(row)
	last_draw_usec = began
	last_main_usec = main_total
	last_shader_usec = shader_total
	if not pending_edit.is_empty() and int(host.last_uploaded_world_generation)==int(pending_edit.generation) \
		and int(host.last_uploaded_revision)>int(pending_edit.revision):
		var material := roundi(host.image.get_pixel(int(pending_edit.x),int(pending_edit.y)).r*255.0)
		if material != int(pending_edit.expected_material):
			fail("newer uploaded image does not contain the submitted edit")
		pending_edit.visible_draw_usec = began
		pending_edit.inject_to_draw_usec = began-int(pending_edit.injected_usec)
		pending_edit.uploaded_revision = host.last_uploaded_revision
		pending_edit.observed_material = material
		events.append(pending_edit.duplicate(true))
		pending_edit.clear()
	row.observer_usec = Time.get_ticks_usec()-began

func timed_actions() -> void:
	var now := Time.get_ticks_usec()
	if fixture == "camera":
		var extent: Vector2i = Setup.extent_of(bench.applied)
		var t := float(now-camera_started_usec)/1000000.0
		var position := Vector2(300.0+250.0*sin(t*0.7),200.0+150.0*sin(t*0.5))
		bench._set_view(position,host.current_view_size.min(extent))
	if fixture == "editing" and now>=next_edit_usec and pending_edit.is_empty() and not editor.busy():
		var current: Dictionary = worker.paint_state()
		var columns := maxi(1,(host.current_view_size.x-64)/48)
		var row_count := maxi(1,(host.current_view_size.y-64)/48)
		var origin: Vector2i = Vector2i(host.presentation_camera_origin().floor())
		var x := origin.x+32+(edit_sequence%columns)*48
		var y := origin.y+32+((edit_sequence/columns)%row_count)*48
		var material := 28 if edit_sequence%2==0 else 58
		var cells := PackedInt32Array([x,y,material])
		var injected := Time.get_ticks_usec()
		if editor.commit_cells(cells,"007 ordinary editing response"):
			pending_edit = {"sequence":edit_sequence,"generation":current.generation,"revision":current.revision,
				"x":x,"y":y,"expected_material":material,"injected_usec":injected,
				"scope":"in-view ordinary PAINT command to first drawn newer revision containing the requested material"}
		else: fail("ordinary editing action refused")
		edit_sequence += 1
		next_edit_usec = now+500000

func run_window() -> bool:
	var active := fixture in ["water","capacity-control","sandwater","ocean","botanical","mechanical","gameplay-water","gameplay-mixed"]
	if active and not bench.toggle_pause(): return fail("ordinary Play refused")
	# Warm up the actual requested world and material program. Excluded entirely.
	var warmup_end := Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<warmup_end or warmup_frames<60:
		await process_frame
		warmup_frames += 1
		if worker.has_failed(): return fail("native worker failed during warm-up")
	if active:
		# Compile and warm the live scene, then restore the same physical tick-zero
		# recipe. Different rendering rates must not choose different Water states
		# merely because one arm completed more native work during warm-up.
		if not await pause_ack(): return false
		result.warmup_native_ticks = worker.paint_state().tick
		var old_generation: int = worker.paint_state().generation
		if not bench.apply(recipe): return fail("post-warm-up exact recipe reset refused")
		if not await until(func() -> bool: return installed() and int(worker.paint_state().generation)>old_generation,
			"post-warm-up exact native reset"): return false
		if result.view_request == "overview": bench.set_camera(2)
		await process_frame
		await process_frame
		result.warmup_simulation_reset_before_timing = true
	initial_snapshot = state()
	native_window_begin = Time.get_ticks_usec()
	result.presentation_before = presentation_context()
	result.native_context_before = host.latest_snapshot.lab_context.duplicate(true)
	if not verify_applied_capacity("after warm-up reset"): return false
	if active and not bench.toggle_pause(): return fail("ordinary Play after warm-up reset refused")
	host.main_elapsed_usec = 0
	host.shader_elapsed_usec = 0
	host.upload_calls.clear()
	host.measure = true
	recording = true
	camera_started_usec = Time.get_ticks_usec()
	next_edit_usec = camera_started_usec+500000
	var end := camera_started_usec+seconds*1000000
	var hard_end := camera_started_usec+1200*1000000
	while Time.get_ticks_usec()<end or (active and int(sn("tick_index",0))<minimum_ticks):
		if Time.get_ticks_usec()>hard_end: return fail("timed population native tick target timed out")
		await process_frame
		timed_actions()
		if fixture == "controlled-failure":
			fail("intentional benchmark runner failure sentinel (no native fault injected)")
			break
		if worker.has_failed():
			fail("native worker failed in timed population")
			break
	recording = false
	host.measure = false
	final_snapshot = state()
	result.native_observation_window_usec = Time.get_ticks_usec()-native_window_begin
	result.presentation_after = presentation_context()
	result.timed_upload_calls = host.upload_calls.duplicate(true)
	if not pending_edit.is_empty(): events.append({"unfinished_edit":pending_edit.duplicate(true)})
	# Save the completed/partial population before pause acknowledgement or screenshots.
	observation_complete = failures.is_empty() and Time.get_ticks_usec()>=end
	persist_observation()
	if worker.has_failed() or not failures.is_empty(): return false
	if not await pause_ack(): return false
	if not verify_applied_capacity("after final Pause"): return false
	if rows.is_empty(): return fail("no graphical draw intervals were collected")
	if active and int(final_snapshot.tick)<=int(initial_snapshot.tick): return fail("active native work did not progress")
	return true

func capture_picture(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var pixels: Image = root.get_texture().get_image()
	if pixels == null or pixels.get_size()!=Vector2i(1920,1080):
		fail("actual1920x1080 framebuffer unavailable")
		return
	var path := output.path_join(label+".png")
	if pixels.save_png(path)!=OK: fail("cannot save actual framebuffer")
	result[label] = {"file":label+".png","sha256":FileAccess.get_sha256(path),"size":[pixels.get_width(),pixels.get_height()]}

func persist_observation() -> void:
	var library := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	var environment := {}
	for key: String in ["CYBERSAND_PALETTE_RGBA_CACHE","CYBERSAND_VAPOUR_SEED_SCAN","CYBERSAND_WATER_NEIGHBOUR_REUSE_006A",
		"CYBERSAND_EXACT_MATERIAL_UPLOAD","CYBERSAND_EXPERIMENTAL_EMISSION_REUSE","CYBERSAND_NATIVE_OWNER_POLICY",
		"CYBERSAND_NATIVE_CADENCE_MODE","CYBERSAND_NATIVE_STEP_QUIESCENCE","CYBERSAND_NATIVE_STEP_STATUS",
		"CYBERSAND_PALETTE_CACHE","CYBERSAND_PALETTE_MATERIAL_DOMAIN","CYBERSAND_PALETTE_STATIC_REGION_CACHE"]:
		environment[key] = OS.get_environment(key)
	result.merge({"schema":"cybersand.stability008.gameplay.v1","fixture":fixture,
		"selected_environment":environment,
		"arm":OS.get_environment("CYBERSAND_007_ARM"),"profile":OS.get_environment("CYBERSAND_007_PROFILE"),
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"observer_sha256":FileAccess.get_sha256(get_script().resource_path),
		"process_id":OS.get_process_id(),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+library),
		"main_sha256":FileAccess.get_sha256("res://scripts/main.gd"),
		"display":DisplayServer.get_name(),"os":OS.get_name(),"engine":Engine.get_version_info().string,
		"engine_details":Engine.get_version_info(),"engine_file_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"adapter":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"rendering_method":RenderingServer.get_current_rendering_method(),"window_size":[root.size.x,root.size.y],
		"vsync_mode":DisplayServer.window_get_vsync_mode(),"physics_hz":Engine.physics_ticks_per_second,
		"max_fps":Engine.max_fps,"rectangle_cap":Setup.MAX_RUNS,"workers":requested_workers,
		"effective_workers":sn("scheduler_thread_capacity_hint") if is_instance_valid(host) and host.latest_snapshot != null else -1,
		"warmup_frames":warmup_frames,"requested_seconds":seconds,"minimum_ticks":minimum_ticks,
		"requested_gas_capacity":requested_capacity,"observation_complete":observation_complete,"recipe":recipe,
		"initial":initial_snapshot,"final":final_snapshot,"frames":rows,"events":events,
		"failures":failures,"ok":failures.is_empty() and observation_complete and not result.has("unsupported"),
		"outcome":"PASS" if failures.is_empty() and observation_complete and not result.has("unsupported") else "FAIL",
		"failure_class":"native_tick_failure" if result.has("native_fault") else ("application_failure" if not failures.is_empty() else ("" if observation_complete and not result.has("unsupported") else "incomplete_observation")),
		"physical_acceptance":false,
		"frame_scope":"Natural RenderingServer.frame_post_draw callback intervals, not display scanout or GPU execution",
		"native_scope":"Latest published tick sampled at each draw; repeated ticks are not additional native work",
		"call_scope":"Elapsed CPU-side calls including scheduling/waits; nested shader cost is included in Main",
		"unavailable":["GPU execution time","physical input-device latency","scanout latency","complete per-native-tick work population"]},true)
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("gameplay.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result));file.close()

func finish() -> void:
	persist_observation()
	print("STABILITY008_GAMEPLAY ",JSON.stringify({"ok":result.get("ok",false),"fixture":fixture,"frames":rows.size(),"failures":failures}))
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	quit(0 if bool(result.get("ok",false)) else 1)

func run() -> void:
	setup_started_usec = Time.get_ticks_usec()
	root.size = Vector2i(1920,1080)
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		fail("actual native extension is required")
		await finish();return
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(MeasuredHost)
	# Identical explicit accepted solver bundle for every arm. The full applied
	# recipe/options and native snapshot context are retained below.
	host.workbench_water_options = {"workbench_wave_flow":false,"workbench_ballistic":true,
		"pressure_bulk_transport":true,"pressure_bulk_ballistic_pour":8,"pressure_bulk_inertia":true,
		"workbench_worker_threads":requested_workers,"pressure_gas_compartment_capacity":requested_capacity}
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench!=null,"Workbench mount"):
		await finish();return
	bench = host.shared_workbench
	worker = host.simulation_worker
	editor = bench.paint_editor
	if not await until(installed,"initial native Workbench installation"):
		await finish();return
	for item: Dictionary in host.get_property_list(): host_fields[str(item.name)] = true
	host.observed_fields = host_fields
	if host_fields.has("_foundation_timing"): host.set("_foundation_timing",true)
	for item: Dictionary in host.latest_snapshot.get_property_list(): snapshot_fields[str(item.name)] = true
	recipe = make_recipe()
	if recipe.has("unsupported"):
		result.unsupported = recipe.unsupported
		await finish();return
	var errors: String = Setup.validate(recipe)
	if not errors.is_empty(): fail("recipe refused: "+str(errors));await finish();return
	var old_generation: int = worker.paint_state().generation
	if not bench.apply(recipe): fail("ordinary Apply refused");await finish();return
	if not await until(func() -> bool: return installed() and int(worker.paint_state().generation)>old_generation,
		"exact recipe native installation"):
		await finish();return
	# Preserve the ordinary freshly applied source's view by default. Overview
	# is a separately labelled workload, never a silent cache-fitting zoom.
	var view_request := OS.get_environment("CYBERSAND_007_VIEW")
	if view_request.is_empty(): view_request = "source-default"
	if view_request == "overview": bench.set_camera(2)
	elif view_request != "source-default": fail("Unknown comparison view: "+view_request)
	result.view_request = view_request
	if OS.get_environment("CYBERSAND_007_GLOW")=="0": host.set_glow_enabled(false)
	result.effective_water_options = host.workbench_water_options.duplicate(true)
	result.effective_recipe = bench.applied.duplicate(true)
	result.native_context_before = host.latest_snapshot.lab_context.duplicate(true)
	if not verify_applied_capacity("initial recipe"): await finish();return
	result.startup_and_install_usec = Time.get_ticks_usec()-setup_started_usec
	if fixture=="reopen":
		bench._name.text = "purge007-reopen"
		if not bench.save_setup(): fail("ordinary Save refused")
		var began := Time.get_ticks_usec()
		var previous: int = worker.paint_state().generation
		if not bench.load_setup(): fail("ordinary reopen refused")
		elif await until(func() -> bool: return installed() and int(worker.paint_state().generation)>previous,"ordinary reopen"):
			events.append({"event":"ordinary_save_reopen","elapsed_usec":Time.get_ticks_usec()-began,
				"old_generation":previous,"new_generation":worker.paint_state().generation})
	RenderingServer.frame_post_draw.connect(on_draw)
	await capture_picture("before")
	await run_window()
	RenderingServer.frame_post_draw.disconnect(on_draw)
	# Native faults and partial intervals are already durable. Avoid optional
	# screenshot or pause work against a quarantined owner.
	if not worker.has_failed(): await capture_picture("after")
	result.native_context_after = host.latest_snapshot.lab_context.duplicate(true)
	await finish()
