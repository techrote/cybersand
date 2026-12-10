extends "res://tests/test_workbench_wave.gd"

# Separate paused-Step companion. The original Main, Step/Wave tests, control
# paths and 1,200-second graphical fixtures remain unchanged.
const ORIGINAL_WAVE_SHA256 := "e393bfb652b2b28049b4e7af004fefd25f5aa2992de8b7c4b0ff35624e7ca812"
const ORIGINAL_MATERIAL_STEP_SHA256 := "3bf92bdc00692c30e3bf7dec29ecb90b6adb942e8be50c4c981b8ced471175f5"
var step_worker: RefCounted
var step_phases: Array[Dictionary] = []
var step_frames_usec: Array[int] = []
var step_frames_dropped: int = 0
var step_last_frame_usec: int = 0
var step_record_frames: bool = false

func step_option(name: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(name+"="): return argument.substr(name.length()+1)
	return fallback

func step_bytes_sha(bytes: PackedByteArray) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	return digest.finish().hex_encode()

func step_wait_policy() -> Dictionary:
	if step_worker.has_method("native_cadence_wait_status"):
		return step_worker.native_cadence_wait_status().duplicate(true)
	return {"mode":"published_poll","slice_usec":250,"binding_available":false,
		"instance_available":false,"deadline_wait_available":false,"statistics":{}}

func collect_step_frame() -> void:
	var now: int = Time.get_ticks_usec()
	if step_record_frames and step_last_frame_usec>0:
		if step_frames_usec.size()<65536: step_frames_usec.append(now-step_last_frame_usec)
		else: step_frames_dropped += 1
	step_last_frame_usec = now

func step_image_current() -> bool:
	return host.latest_snapshot != null and host.image != null \
		and host.last_uploaded_world_generation==host.latest_snapshot.physics_world_generation \
		and host.latest_snapshot.world_revision==host.latest_snapshot.simulation_world_revision \
		and host.last_uploaded_revision==host.latest_snapshot.simulation_world_revision

func step_main_state() -> Dictionary:
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	return {"generation":snapshot.physics_world_generation,"tick":snapshot.tick_index,
		"snapshot_serial":snapshot.serial,"simulation_revision":snapshot.simulation_world_revision,
		"render_revision":snapshot.world_revision,"render_generation":snapshot.render_world_generation,
		"render_serial":snapshot.render_snapshot_serial,"render_tick":snapshot.render_tick_index,
		"main_receipt_usec":host._cadence_received_usec,
		"uploaded_generation":host.last_uploaded_world_generation,"uploaded_revision":host.last_uploaded_revision,
		"uploaded_serial":host.last_uploaded_render_snapshot_serial,
		"last_render_ack_serial":host._engine_lab_last_ack_serial,"last_render_ack_usec":host._engine_lab_last_ack_usec,
		"upload":host._cadence_upload.duplicate(true),
		"step_serial":panel.step_serial,"step_pending":panel.step_pending,
		"image_sha256":step_bytes_sha(host.image.get_data()),
		"current_sha256":step_bytes_sha(host._presentation_current_bytes),
		"water_quantity":wave().get("water_quantity",-1),"wave_status":wave().duplicate(true),
		"native_failed":step_worker.has_failed()}

func step_owner_hash(expected_generation: int, expected_tick: int) -> Dictionary:
	var token: int = step_worker.request_step_boundary_hash(expected_generation,expected_tick)
	if not require(token>0,"paused owner admits an out-of-measurement hash request"): return {}
	var result: Dictionary = {}
	var deadline: int = Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		result = step_worker.step_boundary_hash_result(token)
		if not result.is_empty(): break
		await process_frame
	if not require(not result.is_empty() and result.get("ok",false),"exclusive owner returns exact paused physical hash"): return {}
	require(int(result.generation)==expected_generation and int(result.tick)==expected_tick,
		"physical hash remains in the requested generation and native tick")
	return result

func boundary_step(label: String, index: int, moving: bool, before: Dictionary) -> Dictionary:
	var request_usec: int = Time.get_ticks_usec()
	if not require(panel.step_once(),label+" original Step admitted"): return {}
	var request_returned_usec: int = Time.get_ticks_usec()
	var admitted: Dictionary = panel._native_step_admission.duplicate(true)
	if not require(panel.step_pending,label+" admission does not acknowledge execution"): return {}
	var last_pending_usec: int = request_returned_usec
	var acknowledged_usec: int = -1
	var samples: int = 0
	var deadline: int = request_usec+30000000
	while Time.get_ticks_usec()<deadline:
		var now: int = Time.get_ticks_usec()
		if not panel.step_pending:
			acknowledged_usec = now
			break
		last_pending_usec = now
		samples += 1
		if step_worker.has_failed(): break
		await process_frame
	if not require(acknowledged_usec>=0,label+" Step acknowledgement observed within companion bound"): return {}
	# Capture the observation time before any image hashing. UI acknowledgement
	# is bounded by these polls; it is not falsely labeled an exact callback time.
	var observed: Dictionary = step_main_state()
	var copied_owner: Dictionary = step_worker.paint_state()
	var rows: Dictionary = step_worker.step_boundary_publications()
	if not require(rows.errors.is_empty() and rows.rows.size()==index+1,label+" exact completed publication is retained"): return {}
	var publication: Dictionary = rows.rows[index]
	var exact: bool = int(observed.generation)==int(before.generation) \
		and int(observed.tick)==int(before.tick)+1 \
		and int(copied_owner.get("generation",-1))==int(observed.generation) \
		and int(copied_owner.get("tick",-1))==int(observed.tick) \
		and int(publication.generation)==int(observed.generation) and int(publication.tick)==int(observed.tick) \
		and int(publication.step_serial)==int(observed.step_serial)
	require(exact,label+" exactly one native tick in the retained generation")
	require(not observed.native_failed and not host.latest_snapshot.simulation_failed,label+" healthy authoritative completion")
	require(step_image_current(),label+" current completed material image exists when acknowledgement is observed")
	require(observed.image_sha256==observed.current_sha256,label+" current immutable material bytes match CPU image")
	require(observed.water_quantity==before.water_quantity,label+" exact native Water quantity retained")
	if moving:
		require(int(observed.simulation_revision)>int(before.simulation_revision) \
			and observed.image_sha256!=before.image_sha256,label+" Water Step changes actual material image")
		require(int(observed.uploaded_serial)>int(before.uploaded_serial),label+" changed Step has a new accepted material publication")
	else:
		require(int(observed.simulation_revision)==int(before.simulation_revision) \
			and observed.image_sha256==before.image_sha256 \
			and int(observed.uploaded_serial)==int(before.uploaded_serial),label+" unchanged Wall Step needs no new upload")
	require(int(publication.native_start_usec)>=request_usec \
		and int(publication.native_completed_usec)>=int(publication.native_start_usec) \
		and int(publication.worker_handoff_usec)>=int(publication.native_completed_usec) \
		and acknowledged_usec>=int(publication.worker_handoff_usec),label+" native/publication clocks join to the actual request")
	return {"index":index,"request_usec":request_usec,"request_returned_usec":request_returned_usec,
		"admission":admitted,"ui_ack_lower_observed_usec":last_pending_usec,
		"ui_ack_upper_observed_usec":acknowledged_usec,"pending_samples":samples,
		"before":before,"publication":publication,"observed":observed,
		"ui_ack_clock_scope":"interval from last observed pending state to first observed cleared state; not exact callback or GPU completion"}

func run_step_phase(label: String, moving: bool, count: int, workers: int, render_hz: int) -> bool:
	var recipe: Dictionary = Setup.fresh(panel._liquids.bridge.default_liquid_policy(),Vector2i(2048,1024))
	recipe.edits = [[0,1000,2048,24,Setup.WALL],[0,0,4,1000,Setup.WALL],[2044,0,4,1000,Setup.WALL]]
	# Fixed falling Water starts well above the floor. No per-Step edits, resets,
	# extra ticks, changing damage counts or early physical-time advances occur.
	if moving: recipe.edits.append([64,128,96,120,Setup.WATER])
	var before_generation: int = generation()
	if not require(panel.apply(recipe),label+" ordinary setup requested") \
		or not await installed_after(before_generation,label+" ordinary setup") \
		or not await until(func() -> bool: return idle() and host.paused and step_image_current() \
			and bool(step_worker.paint_state().get("paused",false)),label+" initial completed paused image"):
		return false
	var first: Dictionary = step_main_state()
	var initial_hash: Dictionary = await step_owner_hash(int(first.generation),int(first.tick))
	if initial_hash.is_empty(): return false
	if not require(step_worker.begin_render_cadence_trace(),label+" original bounded native trace starts"): return false
	if not require(step_worker.begin_step_boundary_phase(label,int(first.generation),int(first.tick),panel.step_serial+1,count),
			label+" copied exact Step population armed"): return false
	var phase := {"fixture":label,"moving":moving,"recipe":recipe,"count_requested":count,
		"workers_requested":workers,"render_hz":render_hz,"initial":first,"initial_physical":initial_hash,
		"wait_policy_before":step_wait_policy(),"rows":[],"frame_intervals_usec":[],"frames_dropped":0}
	step_phases.append(phase)
	step_frames_usec = []
	step_frames_dropped = 0
	step_last_frame_usec = Time.get_ticks_usec()
	step_record_frames = true
	var began: int = Time.get_ticks_usec()
	var before: Dictionary = first
	for index: int in count:
		var row: Dictionary = await boundary_step(label+" "+str(index),index,moving,before)
		if row.is_empty(): break
		phase.rows.append(row)
		before = row.observed
		if (index+1)%8==0:
			print("NATIVE_CADENCE_STEP_PROGRESS ",JSON.stringify({"fixture":label,"completed":index+1,
				"requested":count,"tick":before.tick,"elapsed_usec":Time.get_ticks_usec()-began}))
	phase["measured_phase_elapsed_usec"] = Time.get_ticks_usec()-began
	step_record_frames = false
	phase.frame_intervals_usec = step_frames_usec.duplicate()
	phase.frames_dropped = step_frames_dropped
	phase["trace"] = step_worker.finish_render_cadence_trace()
	phase["publications"] = step_worker.step_boundary_publications()
	phase["wait_policy_after"] = step_wait_policy()
	phase["final_physical"] = await step_owner_hash(int(first.generation),int(first.tick)+phase.rows.size())
	require(phase.rows.size()==count,label+" complete unchanged Step population")
	require(int(phase.trace.get("dropped",-1))==0 and step_frames_dropped==0,label+" bounded observations are complete")
	require(phase.publications.errors.is_empty() and phase.publications.rows.size()==count,
		label+" every completed native Step publication accounted once")
	return phase.rows.size()==count and failures.is_empty()

func run() -> void:
	var count: int = int(step_option("--006b-step-count","64"))
	var workers: int = int(step_option("--006b-workers","1"))
	var render_hz: int = int(step_option("--006b-render-hz","60"))
	var output: String = step_option("--006b-output","")
	var execution: String = step_option("--006b-execution","")
	var arm: String = step_option("--006b-arm","observation")
	var observer_worker: String = step_option("--006b-step-worker","res://tests/support/native_cadence_step_worker.gd")
	if not require(count>0 and count<=128 and workers>0 and workers<=16 and render_hz in [1,60] \
		and execution.length()==32 and execution.is_valid_hex_number(false) and not output.is_empty() \
		and arm in ["observation","reference","candidate"],"bounded explicit Step companion arguments"):
		quit(1)
		return
	if not require(FileAccess.get_sha256("res://tests/test_workbench_wave.gd")==ORIGINAL_WAVE_SHA256 \
		and FileAccess.get_sha256("res://tests/test_workbench_step_material_completion.gd")==ORIGINAL_MATERIAL_STEP_SHA256,
		"original Wave and completed-image Step sources remain immutable"):
		quit(1)
		return
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	# An authenticated external observer can run against an unchanged application
	# checkout. Its parent still resolves to that application's res:// worker.
	step_worker = load(observer_worker).new(true)
	host.simulation_worker = step_worker
	host.workbench_water_options = {"workbench_wave_flow":true,"workbench_worker_threads":workers}
	for key: String in TUNING: host.workbench_water_options["workbench_wave_"+key] = TUNING[key]
	root.add_child(host)
	current_scene = host
	panel = host.shared_workbench
	process_frame.connect(collect_step_frame)
	if await until(idle,"ordinary actual Workbench starts"):
		host.render_snapshot_hz = render_hz
		step_worker.set_render_snapshot_hz(render_hz)
		var mode: String = str(step_wait_policy().get("mode",""))
		require(arm=="observation" or (arm=="reference" and mode=="published_poll") \
			or (arm=="candidate" and mode in ["native_inner_poll","interruptible_sliced_deadline","interruptible_remaining_deadline"]),
			"requested Step observation arm matches actual wait policy")
		if await run_step_phase("wall",false,count,workers,render_hz):
			await run_step_phase("falling_water",true,count,workers,render_hz)
	var stop_started: int = Time.get_ticks_usec()
	step_worker.stop_worker()
	var stop_usec: int = Time.get_ticks_usec()-stop_started
	var envelope := {"schema":"cybersand.006b.paused-step-boundaries.v1","checks":checks,"failures":failures,
		"execution_id":execution,"requested_arm":arm,"steps_per_phase_requested":count,
		"workers_requested":workers,"render_hz":render_hz,"wave_tuning":TUNING.duplicate(true),
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"observer_source_revision":OS.get_environment("CYBERSAND_006B_OBSERVER_SOURCE"),
		"platform":OS.get_name(),"engine":Engine.get_version_info().string,"display_server":DisplayServer.get_name(),
		"original_wave_sha256":ORIGINAL_WAVE_SHA256,"original_material_step_sha256":ORIGINAL_MATERIAL_STEP_SHA256,
		"probe_sha256":FileAccess.get_sha256(get_script().resource_path),
		"worker_observer_sha256":FileAccess.get_sha256(observer_worker),
		"phases":step_phases,"shutdown_usec":stop_usec,"wait_policy_after_join":step_wait_policy(),
		"scope":"Actual original Main/native paused-Step companion; UI acknowledgement polling interval is explicit; CPU image/upload ACK is not GPU presentation; no continuous-running cadence or original Mature qualification"}
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file==null:
		push_error("STEP_BOUNDARIES: cannot write explicit output")
		quit(2)
		return
	file.store_string(JSON.stringify(envelope)+"\n")
	file.close()
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	print("NATIVE_CADENCE_STEP_BOUNDARIES_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"phases":step_phases.size(),"steps_per_phase_requested":count,"output":output}))
	quit(0 if failures.is_empty() and step_phases.size()==2 else 1)
