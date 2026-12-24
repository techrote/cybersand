extends "res://tests/test_megaflora002_app.gd"

# Additional ordinary Workbench evidence. The existing thirteen-scene gate and
# original native cut campaign retain their original horizons and watchdogs.
const FIXTURE_PATH := "res://tests/fixtures/megaflora_performance_rest_cut.json"
var performance: Dictionary = {}
var samples: Array = []
var fixture: Dictionary = {}
var progress_rows: Array[Dictionary] = []
var progress_phase := ""
var progress_next_msec := 0
var progress_phase_started_msec := 0
# Monotonic phase budget (bounded). Each transition closes the previous phase
# with already published counters: no extra tick, frame, capture or wait.
var phase_budget: Array[Dictionary] = []

func identity() -> Dictionary:
	var observed: Dictionary = super.identity()
	observed.performance_app_sha256 = FileAccess.get_sha256("res://tests/test_megaflora_performance_app.gd")
	observed.performance_fixture_sha256 = FileAccess.get_sha256(FIXTURE_PATH)
	return observed

func native_sample(phase: String, acknowledgement_ms: float = 0.0) -> Dictionary:
	var snapshot: Variant = host.latest_snapshot
	return {"phase":phase,"tick":int(snapshot.tick_index),
		"native_ms":float(snapshot.simulation_time_ms),"visited_cells":int(snapshot.scanned_last_tick),
		"scheduled_jobs":int(snapshot.scheduler_jobs_last_tick),"eligible_cores":int(snapshot.eligible_blocks_last_tick),
		"moves":int(snapshot.moves_last_tick),"acknowledgement_ms":acknowledgement_ms,
		"world_generation":int(worker.paint_state().generation)}

func progress_observation(phase: String, force: bool = false) -> void:
	# Preserve a bounded phase frontier even when the original outer watchdog
	# censors the final result. These are published counters, not extra ticks,
	# captures, pauses or replacement acceptance predicates.
	var now := Time.get_ticks_msec()
	if not force and phase==progress_phase and now<progress_next_msec: return
	if phase!=progress_phase:
		progress_phase_started_msec = now
		phase_transition(phase)
	progress_phase = phase
	progress_next_msec = now+10000
	var row := native_sample(phase)
	row.elapsed_msec = now
	row.phase_elapsed_msec = now-progress_phase_started_msec
	row.process_frames = Engine.get_process_frames()
	row.rendered_frames = Engine.get_frames_drawn()
	row.publication_serial = int(host.latest_snapshot.serial)
	row.paused = host.paused
	row.step_pending = bench.step_pending
	row.worker_failed = worker.has_failed()
	row.monotonic_usec = Time.get_ticks_usec()
	row.worker_overruns = int(host.latest_snapshot.worker_overruns)
	row.worker_step_ms = float(host.latest_snapshot.worker_step_time_ms)
	if progress_rows.size()<256: progress_rows.append(row)
	print("MEGAFLORA_PERFORMANCE_PROGRESS ",JSON.stringify(row))

func phase_counters() -> Dictionary:
	var snapshot: Variant = host.latest_snapshot
	return {"usec":Time.get_ticks_usec(),"tick":int(snapshot.tick_index),"process_frames":Engine.get_process_frames(),
		"rendered_frames":Engine.get_frames_drawn(),"publication_serial":int(snapshot.serial),
		"worker_overruns":int(snapshot.worker_overruns)}

func phase_transition(phase: String) -> void:
	# The first entry starts at engine start (usec 0), so it also accounts for
	# launch, import-free startup and ordinary Workbench readiness.
	var counters := phase_counters()
	if phase_budget.is_empty():
		phase_budget.append({"phase":"startup","start":{"usec":0},"end":counters,
			"seconds":float(counters.usec)/1000000.0})
		print("MEGAFLORA_PERFORMANCE_PHASE ",JSON.stringify(phase_budget.back()))
	else:
		var open: Dictionary = phase_budget.back()
		if not open.has("end"):
			open.end = counters
			open.seconds = float(counters.usec-int(open.start.usec))/1000000.0
			print("MEGAFLORA_PERFORMANCE_PHASE ",JSON.stringify(open))
	if phase.is_empty() or phase_budget.size()>=64: return
	phase_budget.append({"phase":phase,"start":counters})

func literal_step(phase: String, require_rest: bool = false) -> bool:
	var before := int(worker.paint_state().tick)
	var began := Time.get_ticks_usec()
	if not check(bench.step_once(),"ordinary Step admitted: "+phase): return false
	if not await until(func() -> bool: return not bench.step_pending and host.latest_snapshot.tick_index==before+1 \
		and int(worker.paint_state().tick)==before+1,"exact one-tick Step acknowledgement",90000): return false
	var row := native_sample(phase,float(Time.get_ticks_usec()-began)/1000.0)
	samples.append(row)
	progress_observation(phase)
	if require_rest:
		return check(row.visited_cells==0 and row.scheduled_jobs==0 and row.eligible_cores==0 and row.moves==0,
			"literal native rest tick: "+str(row.tick))
	return true

# Growing the forest is preparation: 32,768 identical ticks that only waited for a 60 Hz
# clock. Every measured response after it still runs at the ordinary rate.
const GROWTH_HZ := 240
func pace(hz: int) -> void:
	worker.set_engine_lab_pixel_pacing(hz,worker._engine_lab_sample_wake)

func play_window(phase: String, ticks: int, timeout_seconds: int) -> bool:
	var first := int(worker.paint_state().tick)
	var began := Time.get_ticks_usec()
	var previous_frame := began
	var last_sampled_tick := -1
	var intervals: Array[float] = []
	if not check(bench.toggle_pause() and not host.paused,"ordinary Play: "+phase): return false
	progress_observation(phase,true)
	while int(worker.paint_state().tick)<first+ticks and Time.get_ticks_usec()-began<timeout_seconds*1000000:
		await process_frame
		var now := Time.get_ticks_usec()
		intervals.append(float(now-previous_frame)/1000.0)
		previous_frame = now
		if worker.has_failed(): break
		if int(host.latest_snapshot.tick_index)!=last_sampled_tick:
			last_sampled_tick = int(host.latest_snapshot.tick_index)
			if samples.size()<100000: samples.append(native_sample(phase))
		progress_observation(phase)
	var elapsed := float(Time.get_ticks_usec()-began)/1000000.0
	if not await pause_ack(): return false
	var completed := int(worker.paint_state().tick)-first
	intervals.sort()
	var row := {"phase":phase,"first_tick":first,"last_tick":int(worker.paint_state().tick),
		"requested_ticks":ticks,"completed_ticks":completed,"elapsed_seconds":elapsed,
		"timeout_seconds":timeout_seconds,"frames":intervals.size(),"native_sampling":"latest published tick once per rendered frame"}
	if not intervals.is_empty():
		row.frame_ms_p50 = intervals[mini(intervals.size()-1,ceili(intervals.size()*0.50)-1)]
		row.frame_ms_p95 = intervals[mini(intervals.size()-1,ceili(intervals.size()*0.95)-1)]
		row.frame_ms_max = intervals.back()
	measurements.append(row)
	progress_observation(phase+"-window-ended",true)
	return check(completed>=ticks and not worker.has_failed(),"complete ordinary Play window: "+phase)

func install_fixture() -> bool:
	progress_observation("fixture-install",true)
	fixture = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_PATH))
	if not check(fixture.get("schema","")=="cybersand.megaflora-performance.app-rest-cut-fixture","exact diagnostic recipe schema"): return false
	var data: Dictionary = Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(2048,1024))
	data.edits = fixture.rectangles.duplicate(true)
	data.brush = 2
	if not check(Setup.validate(data).is_empty(),"unchanged finite original cut recipe validates"): return false
	var previous := int(worker.paint_state().generation)
	if not check(bench.apply(data),"ordinary Workbench installs original cut recipe"): return false
	var request := int(host.pending_microscenario_apply.get("serial",0))
	if not await laboratory_installed("performance-rested-cut",previous,request): return false
	performance.recipe = fixture
	performance.generation = int(worker.paint_state().generation)
	progress_observation("seed-census",true)
	performance.seed_census = await flora_census(Vector2i(2048,1024))
	bench.set_camera(2)
	return not performance.seed_census.is_empty()

func damage_and_recover() -> bool:
	progress_observation("damage-readback",true)
	var region := Rect2i(256,789,1536,3)
	var before: PackedInt32Array = await capture(region)
	if not check(before.size()==region.get_area(),"complete pre-cut material readback"): return false
	var points := PackedInt32Array()
	for index: int in range(before.size()):
		if before[index]>=FIRST_FLORA and before[index]<=LAST_FLORA:
			points.append_array(PackedInt32Array([region.position.x+index%region.size.x,region.position.y+index/region.size.x,0]))
	if not check(not points.is_empty(),"severe cut removes actual developed living tissue"): return false
	performance.cut_tick = int(worker.paint_state().tick)
	performance.cut_cells = points.size()/3
	performance.cut_before_materials = Array(before)
	progress_observation("cut-paint-acknowledgement",true)
	var began := Time.get_ticks_usec()
	if not check(editor.commit_cells(points,"Botanical performance cut"),"ordinary PAINT erasure admitted"): return false
	if not await until(settled,"ordinary cut receipt completes",240000): return false
	performance.cut_acknowledgement_ms = float(Time.get_ticks_usec()-began)/1000.0
	progress_observation("cut-readback-screenshot",true)
	var erased: PackedInt32Array = await capture(region)
	performance.cut_erased_materials = Array(erased)
	var exact := erased.size()==before.size()
	for index: int in range(mini(erased.size(),before.size())):
		exact = exact and erased[index]==(0 if before[index]>=FIRST_FLORA and before[index]<=LAST_FLORA else before[index])
	if not check(exact,"only selected living cells were erased at the ordinary owner boundary"): return false
	if not await laboratory_screenshot("performance-cut"): return false
	var consecutive_rest := 0
	var responded := false
	var response_steps := 0
	for step: int in range(int(fixture.maximum_response_steps)):
		if not await literal_step("damage-response"): return false
		var row: Dictionary = samples.back()
		responded = responded or row.visited_cells>0
		consecutive_rest = consecutive_rest+1 if row.visited_cells==0 and row.scheduled_jobs==0 and row.eligible_cores==0 and row.moves==0 else 0
		response_steps += 1
		if consecutive_rest>=int(fixture.consecutive_response_rest_steps): break
	performance.response_steps = response_steps
	performance.response_rest_steps = consecutive_rest
	performance.local_wake_observed = responded
	if not check(responded and consecutive_rest>=int(fixture.consecutive_response_rest_steps),"cut wakes native computation and returns to rest"): return false
	progress_observation("recovered-readback-census",true)
	var final_cells: PackedInt32Array = await capture(region)
	performance.cut_recovered_materials = Array(final_cells)
	var regrown := 0
	for index: int in range(mini(final_cells.size(),before.size())):
		if before[index]>=FIRST_FLORA and before[index]<=LAST_FLORA and final_cells[index]>=FIRST_FLORA and final_cells[index]<=LAST_FLORA: regrown += 1
	performance.regrown_cut_cells = regrown
	performance.regrowth_scope = "Observed recolonisation of erased coordinates; zero remains an adverse result, not an automatic repair claim."
	performance.recovered_census = await flora_census(Vector2i(2048,1024))
	for step: int in range(int(fixture.literal_rest_steps)):
		if not await literal_step("mature-after-cut",true): return false
	progress_observation("recovered-screenshot",true)
	# A completed step is published just before the owner reports itself paused again.
	if not await pause_ack(): return false
	return await laboratory_screenshot("performance-recovered")

func live_edit_and_reopen() -> bool:
	progress_observation("live-edit",true)
	var generation := int(worker.paint_state().generation)
	var paint_before: PackedInt32Array = await capture(Rect2i(14,14,5,5))
	performance.live_edit_before_materials = Array(paint_before)
	if not check(paint_before.size()==25 and paint_before.count(0)==25,"live brush footprint starts entirely Empty"): return false
	performance.live_edit_cells = 13
	if not check(bench.toggle_pause() and not host.paused,"ordinary Play before live edit"): return false
	var first := int(worker.paint_state().tick)
	var began := Time.get_ticks_usec()
	if not check(bench.paint(Vector2i(16,16),2),"ordinary radius-two Sand brush during running forest"): return false
	bench.set_camera(1)
	if not await until(func() -> bool: return not bool(worker.paint_state().get("legacy_busy",true)) \
		and int(worker.paint_state().tick)>=first+64,"live edit and continuing native ticks",120000): return false
	performance.live_edit_acknowledgement_ms = float(Time.get_ticks_usec()-began)/1000.0
	if not await pause_ack(): return false
	performance.live_edit_tick = int(worker.paint_state().tick)
	if not check(int(worker.paint_state().generation)==generation,"live paint and camera preserve native owner generation"): return false
	progress_observation("live-edit-census-screenshot",true)
	performance.live_edit_census = await flora_census(Vector2i(2048,1024))
	if not check(not performance.live_edit_census.is_empty() and
		int(performance.live_edit_census.counts[2])==int(performance.recovered_census.counts[2])+13,
		"running ordinary Sand brush adds exactly thirteen native cells"): return false
	bench.set_camera(2)
	if not await laboratory_screenshot("performance-live-edit"): return false
	progress_observation("save-reopen",true)
	bench._name.text = "megaflora-performance-authored-start"
	if not check(bench.save_setup(),"ordinary Save Setup after mature cutting and live edit"): return false
	if not check(bench.load_setup(),"ordinary authored start reopens"): return false
	var request := int(host.pending_microscenario_apply.get("serial",0))
	if not await laboratory_installed("performance-authored-reopen",generation,request): return false
	progress_observation("reopened-census-screenshot",true)
	performance.reopened_census = await flora_census(Vector2i(2048,1024))
	performance.persistence_scope = "Authored seed start, including recorded erasure and Sand paint; not exact live-state continuation."
	if not check(performance.reopened_census.get("megaflora_cells",-1)==performance.seed_census.get("megaflora_cells",-2),
		"reopened living population is the authored seed population"): return false
	if not check(not performance.reopened_census.is_empty() and
		int(performance.reopened_census.counts[2])==int(performance.seed_census.counts[2])+13,
		"authored reopening retains the actual ordinary Sand edit"): return false
	return await laboratory_screenshot("performance-reopened")

func exercise() -> bool:
	if not await install_fixture(): return false
	pace(GROWTH_HZ)
	var grown: bool = await play_window("growth",int(fixture.minimum_growth_ticks),1800)
	pace(60)
	measurements.back().requested_hz = GROWTH_HZ
	if not grown: return false
	progress_observation("mature-census",true)
	performance.mature_census = await flora_census(Vector2i(2048,1024))
	if not check(performance.mature_census.get("megaflora_cells",0)>performance.seed_census.get("megaflora_cells",0),"original seeds develop into a real forest"): return false
	for step: int in range(int(fixture.literal_rest_steps)):
		if not await literal_step("mature-before-cut",true): return false
	progress_observation("settled-screenshot",true)
	# A completed step is published just before the owner reports itself paused again.
	if not await pause_ack(): return false
	if not await laboratory_screenshot("performance-settled"): return false
	if not await damage_and_recover(): return false
	return await live_edit_and_reopen()

func run() -> void:
	root.size = Vector2i(1600,900)
	source_identity = identity()
	check(DisplayServer.get_name()!="headless","actual graphical display required")
	check(expected_native_sha256.length()==64 and source_identity.native_sha256==expected_native_sha256,"source-bound actual native extension required")
	if failures.is_empty():
		check(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary feature launcher loads")
		await scene_changed
		current_scene.launch("shared_workbench")
		await scene_changed
		host = current_scene
		bench = host.shared_workbench
		worker = host.simulation_worker
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
		if await until(ready,"initial ordinary native Workbench",180000):
			native_backend = int(worker.paint_state().generation)>0
			if native_backend: await exercise()
	if host!=null and is_instance_valid(host) and host.latest_snapshot!=null:
		phase_transition("")
	performance.phase_budget = phase_budget
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	performance.natural_shutdown = not is_instance_valid(host)
	check(performance.natural_shutdown,"ordinary World and worker shut down naturally")
	check(identity()==source_identity,"source and runtime unchanged through complete application exercise")
	var result := {"schema":"cybersand.megaflora-performance.app.v1","ok":failures.is_empty(),"checks":checks,"failures":failures,
		"native_backend":native_backend,"source_identity":source_identity,"performance":performance,"frames":frames,
		"samples":samples,"play_windows":measurements,"authored_transitions":authored_transitions,
		"progress_observations":progress_rows,
		"physical_owner_acceptance":false,"disposition":"Draft/HOLD"}
	if not evidence.is_empty():
		var file := FileAccess.open(evidence.path_join("megaflora-performance-app.json"),FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"  ")+"\n")
	print("MEGAFLORA_PERFORMANCE_APP_RESULT ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
