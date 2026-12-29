extends "res://tests/test_workbench_session_lifetime.gd"

# Fresh process with -- --whole or -- --tiles. Keep the Scout outside the
# camera and the remote falling load outside its swept tile envelope. Both
# arms author the same map. Freezing distant Sand changes the simulated work.
const Meter = preload("res://tests/test_workbench_mix_pacing.gd")
const SIZE := Vector2i(1024,1024)
const LOCAL := Rect2i(0,0,320,256)
const REMOTE := Rect2i(736,16,256,512)
const WARM := 30
var tiles := false
var generation := -1
var recipe_sha := ""
var drive := {}
var guard := {}
var frames: Array[Dictionary] = []


func run() -> void:
	var args := OS.get_cmdline_user_args()
	tiles = "--tiles" in args
	if not check(not (tiles and "--whole" in args),"Conflicting scope controls."):
		quit(1)
		return
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(Meter.MeteredHost)
	root.add_child(host)
	var done := false
	if await until(func() -> bool: return host.shared_workbench!=null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"Workbench ready"): done = await exercise()
	host.observe = Callable()
	release_keys()
	check(done,"Run and both Structures guards completed")
	var report := {"arm":"tiles" if tiles else "whole","checks":checks,"failures":failures,
		"passed":failures.is_empty(),"headless":DisplayServer.get_name()=="headless",
		"recipe_sha256":recipe_sha,"target_hz":Meter.RATE,"generation":generation,
		"drive":drive,"coverage":evidence,"guard":guard,"screenshots":screenshots,
		"native":_native_sha256,"godot":Engine.get_version_info().hash,"platform":OS.get_name(),
		"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION")}
	print("WB_SCOPE_DRIVE ",JSON.stringify(report))
	if not output.is_empty():
		report["samples"] = frames
		var file := FileAccess.open(output.path_join("scope-drive.json"),FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(report,"\t"))
			file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


static func _rect(rect: Rect2i) -> Array:
	return [rect.position.x,rect.position.y,rect.size.x,rect.size.y]


func _acked(expected: Rect2i) -> bool:
	var ack: Dictionary = host.simulation_worker.workbench_scope_status()
	return ack.get("generation",-1)==generation and ack.get("requested")==expected


func _coverage(label: String, expected: Rect2i) -> bool:
	for i: int in 120:
		if _acked(expected): break
		await process_frame
	if not check(_acked(expected),label+" area acknowledgement "+str(host.simulation_worker.workbench_scope_status())+" / "+str(host.camera_origin)+" "+str(host.current_view_size)): return false
	var state: Dictionary = host.simulation_worker.workbench_scope_status()
	var actual: Rect2i = state.region
	var at: Vector2 = ui.body_state(1).position
	evidence.append({"label":label,"native":native_tick(),"actor":physical_tick(),"scout":[at.x,at.y],
		"requested":_rect(state.requested),"effective":_rect(actual),"expanded":state.expanded,
		"camera":[host.camera_origin.x,host.camera_origin.y,host.current_view_size.x,host.current_view_size.y]})
	if expected==LOCAL:
		return check(state.expanded and not LOCAL.has_point(Vector2i(at)) and actual.has_point(Vector2i(at))
			and actual.encloses(LOCAL) and not actual.intersects(REMOTE),label+" Scout expands camera area only")
	return check(not state.expanded and actual==expected,label+" full coverage")


func _witness(label: String) -> PackedByteArray:
	var tick := native_tick()
	var reply: Dictionary = await ui.capture_batch_source(REMOTE)
	var cells: PackedByteArray = reply.get("config",{}).get("source_cells",PackedByteArray())
	if not check(reply.get("ok",false) and cells.size()==REMOTE.get_area()*2 and native_tick()==tick
			and reply.config.source_provenance.source_world_generation==generation,
			label+" paused Sand capture / "+str(reply.get("reason",""))): return PackedByteArray()
	var count := 0
	for i: int in range(0,cells.size(),2):
		if cells.decode_u16(i)==Setup.SAND: count += 1
	evidence.append({"label":label,"native":tick,"sand_in_source_box":count,
		"crop_sha256":reply.config.source_provenance.crop_sha256})
	return cells


func _meter(main_usec: int) -> void:
	var step := physical_tick()
	if step<=WARM+1:
		if step==WARM+1: key(KEY_D,true)
		return
	var now := Time.get_ticks_usec()
	var snap: CyberSimulationSnapshot = host.simulation_worker.take_latest_snapshot(0)
	var scope: Dictionary = host.simulation_worker.workbench_scope_status()
	var point: Vector2 = host.rapier_bridge.body_transform(0).origin
	var area: Rect2i = scope.region
	var ok: bool = scope.generation==generation and scope.requested==LOCAL and scope.expanded \
		and area.has_point(Vector2i(point)) and not LOCAL.has_point(Vector2i(point)) \
		and area.encloses(LOCAL) and not area.intersects(REMOTE)
	if not tiles: ok = scope.generation==generation and area==Rect2i() and scope.requested==Rect2i()
	frames.append({"actor":step,"manual":host.rapier_bridge.manual_step_count(),"native":snap.tick_index,
		"step_ms":main_usec*0.001,"rapier_ms":host.rapier_bridge.last_step_time_ms(),
		"worker_ms":snap.worker_step_time_ms,"native_ms":snap.simulation_time_ms,"area":_rect(area),
		"moves":snap.moves_last_tick,"blocks":snap.active_blocks_last_tick,"usec":now,
		"physics":Engine.get_physics_frames(),"process":Engine.get_process_frames(),"drawn":Engine.get_frames_drawn(),
		"x":point.x,"y":point.y,"coverage_ok":ok,"worker_capacity":snap.scheduler_thread_capacity_hint})
	if frames.size()==Meter.STEPS+1: host.observe = Callable()


func _price() -> bool:
	var a: Dictionary = frames.front()
	var b: Dictionary = frames.back()
	var valid: bool = a.actor==WARM+2 and a.coverage_ok
	var costs := {"step":[],"rapier":[],"native":[],"worker":[]}
	var moved := 0
	for i: int in range(1,frames.size()):
		var row: Dictionary = frames[i]
		var prior: Dictionary = frames[i-1]
		valid = valid and row.actor==prior.actor+1 and row.manual==prior.manual+1 \
			and row.native>=prior.native and row.coverage_ok
		costs.step.append(row.step_ms)
		costs.rapier.append(row.rapier_ms)
		if row.native!=prior.native:
			costs.native.append(row.native_ms)
			costs.worker.append(row.worker_ms)
			moved += int(row.moves)
	for field: String in costs: costs[field] = Meter._distribution(costs[field])
	var rate := 1000000.0/maxi(1,b.usec-a.usec)
	drive = {"begin":a,"end":b,"wall_usec":b.usec-a.usec,"actor_hz":(b.actor-a.actor)*rate,
		"physics_callback_hz":(b.physics-a.physics)*rate,"native_hz":(b.native-a.native)*rate,
		"process_fps":(b.process-a.process)*rate,"drawn_fps":null if DisplayServer.get_name()=="headless" else (b.drawn-a.drawn)*rate,
		"actor_steps":b.actor-a.actor,"native_ticks":b.native-a.native,"sampled_moves":moved,
		"scout_dx":b.x-a.x,"stats_ms":costs}
	return check(valid and b.actor-a.actor==Meter.STEPS and b.native>a.native and b.x>a.x+32.0
		and (not tiles or b.area[2]>a.area[2]),"Scout moves under D with matching Rapier steps and area throughout")


func _limits(owners: Dictionary) -> bool:
	# Exercise the real handoff on a canvas which is within Structures' limit.
	if not tiles and not ui.set_simulation_scope("tiles",Vector2i.ZERO): return false
	if not await _coverage("local after drive",LOCAL): return false
	ui.set_camera(2)
	if not await _coverage("overview",Rect2i(Vector2i.ZERO,SIZE)): return false
	await capture("scope-overview")
	if not check(ui.camera_navigation.previous_view(),"restore narrow zoom"): return false
	if not await _coverage("shrink after overview",LOCAL): return false
	var controller: Node = host.workbench_mechanics
	controller._mixed.button_pressed = true
	var held: Dictionary = controller.enable()
	guard["while_limited"] = held.get("reason","")
	if not check(not held.get("accepted",false) and "Whole canvas" in guard.while_limited
		and not controller.owns_world() and identity()==owners,"Structures refused without lease transfer / "+str(held)): return false
	if not ui.set_simulation_scope("whole",Vector2i.ZERO): return false
	if not await _coverage("exit scope",Rect2i()): return false
	if not await until(func() -> bool: return host.simulation_worker.workbench_scope_whole(),
			"whole owner before Structures"): return false
	var enabled: Dictionary = controller.enable()
	guard["whole_enabled"] = enabled.get("accepted",false)
	if not check(controller.active() and guard.whole_enabled,"same Structures request after whole / "+str(enabled)): return false
	var refused: bool = not ui.set_simulation_scope("tiles",Vector2i.ZERO)
	guard["under_structures"] = ui.message
	return check(refused and "Structures" in ui.message and controller.active() and identity()==owners
		and ui.simulation_scope.mode=="whole","Structures keeps sole ownership / "+str(ui.message))


func exercise() -> bool:
	if not check(Engine.physics_ticks_per_second==Meter.RATE,"60 Hz engine callbacks"): return false
	host.open_workbench_mechanics()
	host.workbench_mechanics._panel.hide()
	var recipe := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),SIZE)
	recipe.actors.append(Setup.instance(Tracked.ID,1,Vector2(408,192)))
	recipe.selected = 1
	recipe.next_id = 2
	recipe.edits = [[0,228,704,8,Setup.WALL],[20,24,100,24,Setup.SAND],[8,108,136,6,Setup.WALL],
		[REMOTE.position.x,REMOTE.position.y,REMOTE.size.x,REMOTE.size.y,Setup.SAND]]
	recipe_sha = JSON.stringify(recipe).sha256_text()
	if not check(ui.apply(recipe),"ordinary Scout map / "+str(ui.message)): return false
	if not await until(paused_publication,"Scout map paused"): return false
	generation = host.last_uploaded_world_generation
	if not check(ui.pilot_instance(1) and ui.step_once(),"common first Step"): return false
	if not await until(paused_publication,"primed map"): return false
	if not check(physical_tick()==1 and native_tick()==1,"one paused interval"): return false
	var owners := identity()
	ui.camera_navigation._restore({"origin":Vector2.ZERO,"size":Vector2i(240,135)})
	await process_frame
	if not check(ui.set_simulation_scope("tiles" if tiles else "whole",Vector2i.ZERO),"select scope"): return false
	if not await _coverage("start",LOCAL if tiles else Rect2i()): return false
	var before := await _witness("source before")
	if before.is_empty(): return false
	await capture("scope-start")
	if not check(ui.toggle_pause(),"play"): return false
	host.observe = _meter
	var done := await until(func() -> bool: return not host.observe.is_valid() or host.paused or not host._workbench_frame_error.is_empty(),"Scout drive")
	host.observe = Callable()
	key(KEY_D,false)
	if not done or not check(frames.size()==Meter.STEPS+1 and not host.paused,"full timed drive"): return false
	if not check(ui.toggle_pause(),"pause after drive"): return false
	if not await until(paused_publication,"paused after D"): return false
	if not _price(): return false
	var after := await _witness("source after")
	if not check(not after.is_empty() and (before==after)==tiles,"remote source stationary only under tiles"): return false
	if not check(identity()==owners and ui.pilot_id()==1 and host._workbench_frame_error.is_empty(),"no replacement or pilot loss"): return false
	await capture("scope-stop")
	return await _limits(owners)
