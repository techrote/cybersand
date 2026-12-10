extends "res://tests/test_workbench_wave.gd"

# Additive fixed-work application observation. Original Wave/Mature/Step tests
# and their deadlines remain unchanged. Main owns rendering and control input;
# the worker alone executes and hashes the native World.
const FixedWorker = preload("qualification_population_worker.gd")
var fixed_worker: RefCounted
var frames_usec: Array[int] = []
var last_frame_usec := 0
var record_frames := false
var trace_ready_path := OS.get_environment("CYBERSAND_006B_TRACE_READY")
var trace_ready_written := false

func option(name: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(name+"="): return argument.substr(name.length()+1)
	return fallback

func collect_frame() -> void:
	var now := Time.get_ticks_usec()
	if record_frames and last_frame_usec > 0: frames_usec.append(now-last_frame_usec)
	last_frame_usec = now
	if record_frames and not trace_ready_path.is_empty() and not trace_ready_written:
		var account: Dictionary = fixed_worker.fixed_work_thread_begin()
		if bool(account.get("valid",false)):
			# Diagnostic-only optional main-thread write. ABBA never enables it.
			# It starts no wait and grants no simulation or acknowledgement work.
			var marker := FileAccess.open(trace_ready_path,FileAccess.WRITE)
			if marker != null:
				marker.store_string(JSON.stringify({"schema":"cybersand.006b.fixed-work-trace-ready.v1",
					"execution_id":option("--006b-execution",""),
					"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"account":account})+"\n")
				marker.close()
				trace_ready_written = true

func wait_policy() -> Dictionary:
	if fixed_worker.has_method("native_cadence_wait_status"):
		return fixed_worker.native_cadence_wait_status().duplicate(true)
	return {"mode":"published_poll","requested_mode":"","slice_usec":250,"binding_available":false,
		"instance_available":false,"deadline_wait_available":false,"statistics":{}}

func run() -> void:
	var count := int(option("--006b-ticks","600"))
	var warmup := int(option("--006b-warmup","120"))
	var workers := int(option("--006b-workers","1"))
	var fixture := option("--006b-fixture","wall")
	var destination := option("--006b-output","")
	var execution := option("--006b-execution","")
	var arm := option("--006b-arm","observation")
	if not require(count >= 2 and count <= 3600 and warmup >= 2 and warmup <= 600 \
			and workers >= 1 and workers <= 32 and fixture in ["wall","sand_water"] \
			and execution.length()==32 and execution.is_valid_hex_number(false) \
			and arm in ["observation","reference","candidate"] \
			and not destination.is_empty(),"bounded explicit companion arguments"):
		quit(1)
		return
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	fixed_worker = FixedWorker.new(true)
	host.simulation_worker = fixed_worker
	host.workbench_water_options = {"workbench_wave_flow":true,"workbench_worker_threads":workers}
	for key: String in TUNING: host.workbench_water_options["workbench_wave_"+key] = TUNING[key]
	root.add_child(host)
	current_scene = host
	panel = host.shared_workbench
	process_frame.connect(collect_frame)
	var result: Dictionary = {}
	var recipe: Dictionary = {}
	var stop_usec := -1
	var policy_before: Dictionary = {}
	var policy_after: Dictionary = {}
	var owner_before: Dictionary = {}
	var owner_after: Dictionary = {}
	if await until(idle,"ordinary Workbench startup"):
		recipe = Setup.fresh(panel._liquids.bridge.default_liquid_policy(),Vector2i(2048,1024))
		recipe.edits = [[0,1000,2048,24,Setup.WALL],[0,0,4,1000,Setup.WALL],[2044,0,4,1000,Setup.WALL]]
		if fixture == "sand_water":
			recipe.edits.append_array([[64,256,256,96,Setup.SAND],[512,768,256,128,Setup.WATER]])
		var before_generation := generation()
		if require(panel.apply(recipe),"ordinary fixed-work setup requested") \
				and await installed_after(before_generation,"ordinary fixed-work setup") \
				and await until(func() -> bool: return idle() and host.paused \
					and bool(host.simulation_worker.paint_state().get("paused",false)),"setup paused before measurement"):
			var before_tick := int(host.latest_snapshot.tick_index)
			policy_before = wait_policy()
			owner_before = fixed_worker.get_owner_policy_status()
			require(arm=="observation" or (arm=="reference" and policy_before.mode=="published_poll") \
				or (arm=="candidate" and policy_before.mode!="published_poll"),"requested arm matches effective worker policy")
			require(fixed_worker.begin_render_cadence_trace(),"bounded native trace starts")
			if require(fixed_worker.arm_fixed_work(before_tick,generation(),warmup,count),"exact native work target armed") \
					and require(panel.toggle_pause(),"ordinary Workbench Play requested"):
				record_frames = true
				var deadline := Time.get_ticks_msec()+120000
				while Time.get_ticks_msec() < deadline:
					result = fixed_worker.fixed_work_result()
					if not result.is_empty() or fixed_worker.has_failed(): break
					await process_frame
				record_frames = false
				require(not result.is_empty(),"fixed native work naturally reaches target within companion watchdog")
				require(not result.has("error"),"generation and contiguous native tick identity retained")
				var stop_started := Time.get_ticks_usec()
				fixed_worker.stop_worker()
				stop_usec = Time.get_ticks_usec()-stop_started
				policy_after = wait_policy()
				owner_after = fixed_worker.get_owner_policy_status()
				var trace: Dictionary = fixed_worker.finish_render_cadence_trace()
				result["trace_dropped"] = trace.dropped
				require(int(trace.dropped)==0,"complete bounded native trace")
				if not result.is_empty() and result.has("actual_last_tick"):
					require(int(result.actual_last_tick)==before_tick+warmup+count,"exact requested completed native count")
					require(result.events.size()==warmup+count,"all native executions accounted")
					require(not bool(result.native_failed),"native World remains healthy")
	var envelope := {"schema":"cybersand.006b.fixed-work-application.v3",
		"checks":checks,"failures":failures,"fixture":fixture,"recipe":recipe,
		"execution_id":execution,"requested_arm":arm,"wait_policy_before":policy_before,"wait_policy_after":policy_after,
		"owner_policy_before":owner_before,"owner_policy_after":owner_after,
		"workers_requested":workers,"ticks_requested":count,"warmup_requested":warmup,
		"platform":OS.get_name(),"engine":Engine.get_version_info().string,
		"display_server":DisplayServer.get_name(),"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"frame_intervals_usec":frames_usec,"shutdown_usec":stop_usec,"result":result,
		"scope":"Companion actual Main/native fixed-work observation; no original Mature qualification"}
	var file := FileAccess.open(destination,FileAccess.WRITE)
	if file == null:
		push_error("FIXED_WORK: cannot write explicit output")
		quit(2)
		return
	file.store_string(JSON.stringify(envelope)+"\n")
	file.close()
	if not write_population_sidecar(destination+".population.json",execution):
		quit(2)
		return
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	print("NATIVE_CADENCE_FIXED_WORK_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"fixture":fixture,"ticks_requested":count,"output":destination}))
	quit(0 if failures.is_empty() else 1)

# External observer custody only; all native reads occurred in the owner hook.
func write_population_sidecar(destination: String, execution: String) -> bool:
	# stop_worker is idempotent; error paths must also join before export.
	fixed_worker.stop_worker()
	var sidecar := {"schema":"cybersand.006b.actual-worker-population-observer.v1",
		"execution_id":execution,"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"observer_source_revision":OS.get_environment("CYBERSAND_006B_OBSERVER_SOURCE"),
		"probe_sha256":FileAccess.get_sha256(get_script().resource_path),
		"worker_sha256":FileAccess.get_sha256(fixed_worker.get_script().resource_path),
		"base_worker_sha256":FileAccess.get_sha256("res://tests/support/native_cadence_fixed_worker.gd"),
		"terminal":fixed_worker.population_terminal()}
	var sidecar_file := FileAccess.open(destination,FileAccess.WRITE)
	if sidecar_file == null:
		push_error("WORKER_POPULATION: cannot write explicit copied sidecar")
		return false
	sidecar_file.store_string(JSON.stringify(sidecar)+"\n")
	sidecar_file.close()
	return true
