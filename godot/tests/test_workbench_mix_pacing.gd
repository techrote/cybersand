extends "res://tests/test_workbench_session_lifetime.gd"

# Bare launch is the stock control for regression auto-discovery.
# One fresh process per arm: -- --stock or -- --shared, optionally --no-wood
# and one of --one-worker or --four-workers.
# Count actor completions, including continuations between process frames. The
# ordinary worker can make more native ticks than there are actor intervals.
# Native timings are unique published samples and can undersample that worker.
const Quay = preload("res://scripts/workbench_mechanical_scenarios.gd")
const STEPS := 240
const RATE := 60

class MeteredHost extends "res://scripts/main.gd":
	var observe: Callable
	var ordinary_start := -1

	func _actor_window_has_focus() -> bool:
		return DisplayServer.get_name()=="headless" or super._actor_window_has_focus()

	func _physics_process(delta: float) -> void:
		if not observe.is_valid():
			super._physics_process(delta)
			return
		var mixed := workbench_mechanical_active()
		var before: int = physical_actor_session.tick
		ordinary_start = Time.get_ticks_usec()
		super._physics_process(delta)
		if mixed and physical_actor_session.tick > before:
			observe.call(Time.get_ticks_usec()-ordinary_start)
		ordinary_start = -1

	func _complete_physics_callback(delta: float, single: bool, snap: CyberSimulationSnapshot) -> void:
		if not observe.is_valid():
			super._complete_physics_callback(delta,single,snap)
			return
		# A held flight callback can resume here outside _physics_process.
		var began := ordinary_start if ordinary_start >= 0 else Time.get_ticks_usec()
		var before: int = physical_actor_session.tick
		super._complete_physics_callback(delta,single,snap)
		if physical_actor_session.tick > before:
			observe.call(Time.get_ticks_usec()-began)
			if ordinary_start >= 0: ordinary_start = Time.get_ticks_usec()

var shared := false
var wood := true
var ctl: Node
var _window: Array[Dictionary] = []
var _traces := {}
var _label := "idle"
var _draws := {"idle":[],"drive":[]}
var _workers := 0
var _recipe_hash := ""
var _headless := false


func run() -> void:
	var args := OS.get_cmdline_user_args()
	shared = "--shared" in args
	wood = "--no-wood" not in args
	_workers = 4 if "--four-workers" in args else (1 if "--one-worker" in args else 0)
	if not check(not (shared and "--stock" in args),"Conflicting --stock and --shared options.") or not check(
			"--four-workers" not in args or "--one-worker" not in args,"Select one worker count."):
		quit(1)
		return
	root.size = Vector2i(1600,900)
	_headless = DisplayServer.get_name()=="headless"
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(MeteredHost)
	root.add_child(host)
	var finished := false
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"inlet installed"): finished = await exercise()
	host.observe = Callable()
	release_keys()
	check(finished,"Both pacing windows completed")
	var report := {"arm":"shared" if shared else "stock","wood":wood,"recipe_sha256":_recipe_hash,
		"checks":checks,"failures":failures,"passed":failures.is_empty(),"phases":phases,
		"throttled_callbacks":ctl.throttled_callbacks if ctl != null else 0,
		"full_catchup":"--full-catchup" in args,"target_hz":RATE,"actor_steps_per_window":STEPS,"screenshots":screenshots,
		"four_workers":_workers==4,"worker_override":_workers,
		"headless":_headless,"physics_target":Engine.physics_ticks_per_second,"fps_limit":Engine.max_fps,
		"render_publication_target":host.render_snapshot_hz,"window":[root.size.x,root.size.y],
		"native":_native_sha256,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"godot":Engine.get_version_info().hash,"platform":OS.get_name()}
	print("WB_MIX_PACING ",JSON.stringify(report))
	if not output.is_empty():
		report["samples"] = _traces
		report["post_draw_usec"] = _draws
		var file := FileAccess.open(output.path_join("mix-pacing.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report,"\t"))
			file.close()
		else: check(false,"write mix-pacing.json")
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func exercise() -> bool:
	if not check(Engine.physics_ticks_per_second==RATE,"60 Hz engine callbacks required"): return false
	host.open_workbench_mechanics()
	ctl = host.workbench_mechanics
	ctl._panel.hide()
	if "--full-catchup" in OS.get_cmdline_user_args(): ctl._draw_budget.button_pressed = false
	var recipe := Quay.transfer_quay(ui.applied.liquid_policy)
	if not wood:
		if not check(recipe.edits.back()==[462,92,4,2,Setup.WOOD],"only remove the quay bundle"): return false
		recipe.edits.pop_back()
	_recipe_hash = JSON.stringify(recipe).sha256_text()
	if _workers>0: host.workbench_water_options["workbench_worker_threads"] = _workers
	if not check(ui.apply(recipe),"Transfer Quay"): return false
	if not await until(paused_publication,"paused quay"): return false
	if _workers>0 and not check(host.latest_snapshot.scheduler_thread_capacity_hint==_workers,
			"accepted worker capacity "+str(_workers)): return false
	if not check(ui.pilot_instance(2) and ui.pilot_id()==2,"Scout selected"): return false
	var owners := identity()
	# Structures normally requests this exact Step when enabled at tick zero.
	if not check(native_tick()==0 and ui.step_once(),"prime both arms with one paused Step"): return false
	if not await until(paused_publication,"Step acknowledged"): return false
	if not check(native_tick()==1 and physical_tick()==1,"common paused start"): return false
	if shared:
		ctl._mixed.button_pressed = true
		var enabled: Dictionary = ctl.enable()
		if not check(enabled.get("accepted",false) and ctl.active(),"share quay / "+str(enabled)): return false
	elif not check(not ctl.owns_world(),"ordinary worker retains ownership"): return false
	await capture("quay-start")
	var measure := "--measure" in OS.get_cmdline_user_args()
	if measure and not check(ui.run_desk.arm(),"Arm shared recorder · "+ui.message): return false

	if not check(ui.toggle_pause(),"play"): return false
	_traces.idle = _window
	if not _headless: RenderingServer.frame_post_draw.connect(_draw)
	host.observe = _observe
	var done := await until(func() -> bool: return not host.observe.is_valid() or host.paused or not host._workbench_frame_error.is_empty(),"idle and drive")
	host.observe = Callable()
	if not _headless: RenderingServer.frame_post_draw.disconnect(_draw)
	key(KEY_D,false)
	if not done or not check(_label=="drive" and _window.size()==STEPS+1 and not host.paused,
			"uninterrupted "+_label+" / "+str(ctl.fault)+" / "+str(ui.message)): return false
	if not check(ui.toggle_pause(),"pause after drive"): return false
	if not await until(paused_publication,"drive paused"): return false
	await capture("quay-stop")
	if measure:
		var data: Dictionary = ui.run_desk.recorder.last.duplicate()
		data.erase("raw")
		print("WB_MEASURE_SHARED ",JSON.stringify(data))
		if not check(data.get("status")=="Complete" and data.shared and data.native_ticks>400 and data.native_ticks==data.actor_steps \
				and data.manual_steps==data.actor_steps and data.accepted_segments==data.rapier_steps and data.rapier_steps>data.actor_steps,
				"Shared report binds delivered intervals and substeps"): return false

	if not _summarize("idle") or not _summarize("drive"): return false
	return check(identity()==owners,"stable worker, World, actor slots, space and RIDs")


func _draw() -> void:
	# Completed renderer work inside each timed window, not display scanout.
	if not _window.is_empty() and host.observe.is_valid(): _draws[_label].append(Time.get_ticks_usec())


func _pose() -> Dictionary:
	var result := {}
	for id: int in [1,2,3]:
		var body: Dictionary = ui.body_state(id)
		result[str(id)] = [body.position.x,body.position.y,body.rotation,body.linear_velocity.x,body.linear_velocity.y]
	if shared and wood:
		var bundle: Dictionary = ctl.material.body_summary(1)
		result["wood"] = [bundle.get("id",-1),bundle.get("structural",-1),
			bundle.get("position_x",0.0),bundle.get("position_y",0.0)]
	return result


func _observe(main_usec: int) -> void:
	var now := Time.get_ticks_usec()
	var snap: CyberSimulationSnapshot = host.simulation_worker.take_latest_snapshot(0)
	var bridge: RefCounted = host.physical_actor_session.bridge
	var row := {"window_focus":host.get_window().has_focus(),"keyboard_allowed":host.actor_keyboard_allowed(),"usec":now,"actor":physical_tick(),"manual":bridge.manual_step_count(),
		"physics":Engine.get_physics_frames(),"process":Engine.get_process_frames(),"drawn":Engine.get_frames_drawn(),
		"native":snap.tick_index,"render_tick":snap.render_tick_index,"published_serial":snap.serial,
		"moves":snap.moves_last_tick,"visited":snap.scanned_last_tick,"active_blocks":snap.active_blocks_last_tick,
		"main_ms":main_usec*0.001,"native_ms":snap.simulation_time_ms,"worker_ms":snap.worker_step_time_ms,
		"publication_ms":snap.snapshot_publication_time_ms,"owner_ms":-1.0,
		"segments":0,"last_segment_ms":bridge.last_step_time_ms(),"overruns":snap.worker_overruns}
	if shared:
		row.owner_ms = float(ctl.last_interval.public_turn_usec)*0.001
		row.segments = ctl.completed_segments
		row.last_segment_ms = ctl.material._owner.last_step_time_ms()
		row["rapier"] = ctl.material._owner.manual_step_count()
		row["accepted"] = ctl.last_interval.get("accepted",false) and ctl.last_interval.native_tick_after==snap.tick_index
	else:
		row.rapier = row.manual
	if _window.size() in [0,STEPS]:
		row["poses_xy_rad_vx_vy"] = _pose()
		row["commands"] = host.physical_actor_session.workbench_control(2).accepted
		row["worker_request"] = snap.native_worker_request
		row["worker_capacity"] = snap.scheduler_thread_capacity_hint
		row["worker_sample"] = snap.native_worker_participation
		row["holds"] = host._cadence_physics_hold_counts.duplicate()
	_window.append(row)
	if _window.size()!=STEPS+1: return
	if _label=="idle":
		# Queue an ordinary key at the same completion, even if several ticks
		# run before the renderer returns. Do not touch the actor command.
		_label = "drive"
		_window = []
		_traces.drive = _window
		key(KEY_D,true)
	else:
		host.observe = Callable()


static func _distribution(values: Array) -> Dictionary:
	if values.is_empty(): return {"n":0}
	values.sort()
	var n := values.size()
	return {"n":n,"mean":values.reduce(func(a: float,b: float) -> float: return a+b,0.0)/n,
		"p50":values[ceili(n*0.5)-1],"p95":values[ceili(n*0.95)-1],"max":values.back(),
		"over_60hz_budget":values.filter(func(v: float) -> bool: return v>1000.0/RATE).size()}


func _summarize(label: String) -> bool:
	# First accepted completion is the boundary. Price exactly the next 240,
	# even if the renderer delivers several callbacks before resuming our test.
	_window = _traces[label]
	var a: Dictionary = _window.front()
	var b: Dictionary = _window.back()
	var elapsed: int = b.usec-a.usec
	var rate := 1000000.0/maxi(elapsed,1)
	var costs := {"main":[],"native":[],"worker":[],"publication":[],"last_segment":[],"completion_gap":[]}
	if shared: costs["owner"] = []
	var valid: bool = a.actor==(2 if label=="idle" else STEPS+3)
	if not _headless:
		costs["draw_gap"] = []
		for i: int in range(1,_draws[label].size()):
			costs.draw_gap.append((_draws[label][i]-_draws[label][i-1])*0.001)
	for i: int in range(1,_window.size()):
		var row: Dictionary = _window[i]
		var prev: Dictionary = _window[i-1]
		valid = valid and row.actor==prev.actor+1 and row.manual==prev.manual+1 and row.native>=prev.native
		if shared:
			valid = valid and row.accepted and row.segments==prev.segments+4 and row.native==prev.native+1
			costs.owner.append(row.owner_ms)
		costs.completion_gap.append((row.usec-prev.usec)*0.001)
		costs.main.append(row.main_ms)
		costs.last_segment.append(row.last_segment_ms)
		if row.native!=prev.native:
			costs.native.append(row.native_ms)
			costs.worker.append(row.worker_ms)
			costs.publication.append(row.publication_ms)
	for field: String in costs: costs[field] = _distribution(costs[field])
	var dx: float = b.poses_xy_rad_vx_vy["2"][0]-a.poses_xy_rad_vx_vy["2"][0]
	var rapier: int = b.rapier-a.rapier
	phases.append({"label":label,"wall_usec":elapsed,"actor_hz":(b.actor-a.actor)*rate,
		"native_hz":(b.native-a.native)*rate,"native_ticks":b.native-a.native,
		"physics_callback_hz":(b.physics-a.physics)*rate,"process_fps":(b.process-a.process)*rate,
		"drawn_fps":null if _headless else (b.drawn-a.drawn)*rate,"rapier_steps":rapier,
		"accepted_segments":b.segments-a.segments if shared else null,"stats_ms":costs,
		"scout_dx":dx,"begin":a,"end":b})
	check(valid and rapier==STEPS*(4 if shared else 1) and b.native>a.native,
		"accepted actor, Rapier, segment and native clocks / "+label)
	if shared and wood:
		check(a.poses_xy_rad_vx_vy.wood[1]==8 and b.poses_xy_rad_vx_vy.wood[1]==8,"eight-cell load / "+label)
	if label=="drive":
		check(b.commands>a.commands and dx>2.0,"fresh D drives the Scout")
	return check(host._workbench_frame_error.is_empty() and not host.simulation_worker.has_failed()
		and (not shared or ctl.active()),"no worker or owner fault / "+label)
