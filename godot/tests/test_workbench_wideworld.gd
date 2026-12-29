extends "res://tests/test_workbench_mixed_inlet.gd"
const Map = preload("res://scripts/workbench_wideworld.gd")
var observe := false
var last := -1
var peer_hits := 0
var peak_impulse := 0.0
var runner_start := -1
var propulsion_samples: Array[Dictionary] = []
var buffered := false
var timing := false
var timed_tick := -1
var native_ms: Array[float] = []
var frames_ms: Array[float] = []
var frame_clock := 0
var handoff := {}
var worker_ms: Array[float] = []
var drawn := 0
var jumps: Array = []
var jumping := false
var timed_frames := {}
var timed_native := {}
var upload_samples: Array[float] = []
var probes := PackedVector2Array([Vector2(2372,256),Vector2(3216,325),Vector2(4351,325),Vector2(7640,256)])

func boat_sample() -> Dictionary:
	var obs: Dictionary = ui.actor_observation(3)
	var state: Dictionary = ui.body_state(3)
	return {"tick":native_tick(),"step":physical_tick(),"x":state.position.x,"y":state.position.y,
		"wetness":obs.boat.wetness,"wet_area":obs.hydromechanics.wet_area,"throttle":obs.boat.throttle,
		"work":obs.boat.propulsive_step_work,"force_x":obs.boat.force.x}

func write_signal() -> void:
	if output.is_empty(): return
	var coverage: Array = host.simulation_worker.workbench_interest_trace()
	var file := FileAccess.open(output.path_join("signal.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"handoff":handoff,"source_ticks":coverage,"probes":probes,
		"jumps":jumps,"frame_gaps":timed_frames,"native_samples":timed_native,
		"phases":phases,"publication":host.material_publication_status().backend,
		"workers":host.latest_snapshot.native_worker_request,"capacity":host.latest_snapshot.scheduler_thread_capacity_hint},"",true,true))
	file.close()



func _process(delta: float) -> bool:
	super._process(delta)
	if timing and host.latest_snapshot != null:
		var now := Time.get_ticks_usec()
		if frame_clock>0: frames_ms.append(float(now-frame_clock)/1000.0)
		frame_clock = now
		upload_samples.append(host.upload_time_ms)

		if native_tick() != timed_tick:
			timed_tick = native_tick()
			native_ms.append(host.latest_snapshot.simulation_time_ms)
			worker_ms.append(host.latest_snapshot.worker_step_time_ms)


	if not observe or physical_tick()==last: return false
	last = physical_tick()
	var session: Node = host.physical_actor_session
	var chassis: RigidBody2D = session._rigs[session.slot_for_instance(1)].bodies()[0]
	var airframe: RigidBody2D = session._rigs[session.slot_for_instance(2)].bodies()[0]
	var state := PhysicsServer2D.body_get_direct_state(airframe.get_rid())
	if state != null:
		for i: int in state.get_contact_count():
			if state.get_contact_collider(i) != chassis.get_rid(): continue
			var impulse := state.get_contact_impulse(i).length()
			if peer_hits==0:
				print("WIDEWORLD_PEER ",last," Scout ",chassis.get_rid()," Wisp ",airframe.get_rid()," impulse ",impulse)
			peer_hits += 1
			peak_impulse = maxf(impulse,peak_impulse)
	if runner_start < 0: return false
	if jumping and last-runner_start in [45,105]:
		var target := 7 if last-runner_start==45 else 3
		check(ui.wideworld.visit(target),"jump during throttle")
		jumps.append({"step":last,"native":native_tick(),"stop":target,"origin":host.camera_origin,"pilot":ui.pilot_id()})

	var obs: Dictionary = ui.actor_observation(3)
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	propulsion_samples.append({"step":last,"native":native_tick(),"force_x":obs.boat.force.x,
		"work":obs.boat.propulsive_step_work,"throttle":obs.boat.throttle,"wetness":obs.boat.wetness,
		"wet_area":obs.hydromechanics.wet_area,"x":ui.body_state(3).position.x,
		"tick_ms":snap.simulation_time_ms,"worker_ms":snap.worker_step_time_ms,
		"cache_us":host._presentation_upload_cache_usec,"patch_us":host._material_image_patch_usec,
		"submit_us":host._material_publication_last.get("backend_submit_usec",-1),
		"frame_ms":host.frame_time_ms,"upload_ms":host.upload_time_ms})
	return false



func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	var reopen := "--verify-reopen" in OS.get_cmdline_user_args()
	if not reopen: set_meta("cybersand_wideworld",true)
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		host.world_view.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton: _paint_events += 1)
		if await until(installed,"one World admitted"):
			if reopen: await verify_reopen()
			else: await tour()
	check(completed,"finished Wideworld route")
	print("WIDEWORLD_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"buffered":buffered}))
	await finish()

func pace(label: String, steps: int) -> bool:
	native_ms.clear()
	frames_ms.clear()
	frame_clock = Time.get_ticks_usec()
	drawn = Engine.get_frames_drawn()
	var window_start := Time.get_ticks_usec()

	worker_ms.clear()
	upload_samples.clear()

	timed_tick = native_tick()
	timing = true
	var ok := await phase(label,steps)
	var window_end := Time.get_ticks_usec()

	timing = false
	if not ok: return false
	var r: Dictionary = phases[-1]
	r.drawn = Engine.get_frames_drawn()-drawn
	r.start_us = window_start
	r.end_us = window_end

	r.delivered_fps = r.drawn*1000000.0/maxi(1,r.elapsed_usec)
	r.worker_mean_ms = worker_ms.reduce(func(a: float,v: float) -> float: return a+v,0.0)/maxi(1,worker_ms.size())
	timed_frames[label] = frames_ms.duplicate()
	timed_native[label] = {"native":native_ms.duplicate(),"worker":worker_ms.duplicate(),"upload":upload_samples.duplicate()}

	var area: Dictionary = host.simulation_worker.workbench_scope_status()
	var rect: Rect2i = area.get("region",Rect2i())
	var covered := int(area.get("generation",-1)) == int(host.latest_snapshot.physics_world_generation)
	if not check(covered and rect.has_area()==buffered,label+" · requested simulation mode reached worker"): return false
	frames_ms.sort()
	r.scope = area
	r.native_samples = native_ms.size()
	r.native_mean_ms = native_ms.reduce(func(a: float,v: float) -> float: return a+v,0.0)/maxi(1,native_ms.size())
	r.frame_gap_p95_ms = frames_ms[floori(frames_ms.size()*0.95)] if not frames_ms.is_empty() else -1
	r.frame_gap_p99_ms = frames_ms[floori(frames_ms.size()*0.99)] if not frames_ms.is_empty() else -1

	print("WIDEWORLD_TIMING ",label," ",area," sampled ms ",r.native_mean_ms," p95 frame ",r.frame_gap_p95_ms)

	print("WIDEWORLD_SAMPLE ",label," native/physical ",r.native_steps,"/",r.physical_steps," Hz ",r.semantic_steps_per_second," fps ",r.render_fps,
		" Scout ",ui.body_state(1).position," Wisp ",ui.body_state(2).position," Runner ",ui.body_state(3).position)
	return true

# The UI can suspend the actors while the last native step is still in flight.
func capture_ready() -> bool:
	var state: Dictionary = host.simulation_worker.paint_state()
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	return host.paused and snap != null and snap.paused and bool(state.get("paused", false)) \
		and int(state.get("tick", -1)) == int(snap.tick_index) and not ui.paint_editor.art_context_state().busy

func hopper_sand() -> int:
	if not await until(capture_ready, "worker confirms paused tick for readback"): return -1
	var source: Dictionary = ui.paint_editor.art_context_state().source
	print("WIDEWORLD_CAPTURE_BEGIN ",source," native ",native_tick()," physical ",physical_tick())

	var receipt := {}
	var answer: Dictionary = ui.paint_editor.art_context_capture(Rect2i(1336,340,192,99),func(frozen: Dictionary) -> void: receipt.merge(frozen))
	if not check(answer.ok,"borrow native readback / "+str(answer.get("error",""))): return -1
	if not await until(func() -> bool: return not receipt.is_empty(),"readback"): return -1
	var values: PackedInt32Array = receipt.get("materials",PackedInt32Array())
	print("WIDEWORLD_CAPTURE_END ",receipt.status," ",receipt.get("reason","")," ",receipt.get("source",{})," size ",values.size()," live ",ui.paint_editor.art_context_state().source," published ",native_tick()," physical ",physical_tick())

	if not check(receipt.status=="completed" and values.size()==192*99,"entire spill window returned"): return -1
	return values.count(Setup.SAND)

func tour() -> void:
	var guide: Node = ui.wideworld
	await process_frame
	buffered = ui.simulation_scope.mode=="tiles"
	var args := OS.get_cmdline_user_args()
	jumping = "--signal-jump" in args
	if not check(ui.simulation_scope.basin==("--wideworld-signal" in args),"correct basin request"): return
	if not check(buffered==("--wideworld-buffered" in args or "--wideworld-signal" in args),"correct startup area / "+ui.message): return
	check(guide.area.is_visible_in_tree(),"simulation area accessible in guide")

	print("WIDEWORLD_RENDER ",RenderingServer.get_current_rendering_driver_name()," ",host.material_publication_status().backend," ",host.material_publication_status().fallback_reason)

	if not check(Setup.extent_of(ui.applied)==Map.EXTENT and ui.applied.actors.size()==3,"eight districts and three actors"): return
	check(guide.row.visible and ui.actions.invoke("wideworld.route") and not guide.row.visible,"hide guide")
	check(ui.actions.invoke("wideworld.route") and guide.row.visible,"recover guide")
	var original: Dictionary = ui.applied.duplicate(true)
	if not check(ui.actions.invoke("wideworld.open"),"request a replacement"): return
	await process_frame
	check(guide.confirm.visible,"confirmation protects this document")
	guide.confirm.get_cancel_button().pressed.emit()
	await process_frame
	check(not guide.confirm.visible and original==ui.applied,"cancel retains the map")

	var session: Node = host.physical_actor_session
	var generation := int(host.last_uploaded_world_generation)
	for i: int in 8:
		if not check(guide.visit(i),"visit "+Map.STOPS[i][0]): return
		for j: int in 5: await process_frame
		check(Rect2(host.camera_origin,Vector2(host.current_view_size)).has_point(Map.STOPS[i][1]),"camera reaches "+str(i))
		await capture("district-"+str(i+1))
	if not check(guide.visit(0) and guide.pilot(1),"Wisp selected"): return
	host.simulation_worker.trace_workbench_interest(probes)

	if not check(ui.toggle_pause(),"play"): return
	if not await pace("coast",10): return
	var y: float = ui.body_state(2).position.y
	key(KEY_W,true)
	if not await pace("lift",32): return
	key(KEY_W,false)
	check(ui.body_state(2).position.y < y,"Wisp takes off")
	if not check(guide.pilot(0),"Scout selected"): return
	observe = true

	if not await pace("ground",10): return
	var x: float = ui.body_state(1).position.x
	key(KEY_D,true)
	if not await pace("drive",186): return
	key(KEY_D,false)
	await capture("scout")
	check(ui.goal.finished_step>0,"physical Scout enters finish")
	print("WIDEWORLD_FINISH ",ui.goal.finished_step)

	check(ui.body_state(1).position.x > x+10,"Scout drives on the runway")
	handoff.at_switch = boat_sample()
	if not check(guide.pilot(2),"boat selected"): return
	if not await pace("wet",8): return
	var departure: float = ui.body_state(3).position.x
	handoff.departure = boat_sample()

	runner_start = physical_tick()

	key(KEY_W,true)
	if not await pace("propulsion",180): return
	key(KEY_W,false)
	observe = false
	runner_start = -1
	var driven := propulsion_samples.filter(func(r: Dictionary) -> bool:
		return r.work>0 and r.throttle>0 and r.wet_area>0 and r.wetness>0 and r.force_x>0)
	var distance: float = ui.body_state(3).position.x-departure
	print("WIDEWORLD_DRIVE ",driven.size(),"/",propulsion_samples.size()," dx ",distance," last ",propulsion_samples.back())
	print("WIDEWORLD_PEER_CONTACTS ",peer_hits," peak impulse ",peak_impulse," Wisp ",ui.body_state(2).position)
	check(peer_hits>0 and peak_impulse>0 and ui.body_state(2).position.x>415,"Scout and Wisp exchange a Rapier contact impulse on the runway")

	check(driven.size()>=30 and distance>10.0,"wet thrust does positive work and the boat advances")
	if not output.is_empty():
		var ledger := FileAccess.open(output.path_join("propulsion.json"),FileAccess.WRITE)
		ledger.store_string(JSON.stringify(propulsion_samples,"",true,true))
		ledger.close()
		write_signal()
		host.simulation_worker.trace_workbench_interest(PackedVector2Array())

	await capture("runner")
	check(ui.toggle_pause(),"pause at sea")
	if not await until(func() -> bool: return session._suspended and ui._save_block_reason().is_empty(),"pause fence"): return
	if not check(guide.visit(1),"hoppers"): return
	for j: int in 6: await process_frame
	ui.paint_editor.select_tool("Eraser")
	ui._brush.value = 12
	var count: int = ui.applied.edits.size()
	var before := await hopper_sand()

	if not await _click_canvas(Vector2i(1370,333)): return
	if not await until(func() -> bool: return not ui.busy() and ui.applied.edits.size()>count,"erase a real hopper floor"): return
	check(session==host.physical_actor_session and host.last_uploaded_world_generation==generation,"stops, piloting and painting retained World and space")
	await capture("hatch")
	if not check(ui.toggle_pause(),"release sand"): return
	if not await pace("spill",80): return
	await capture("spill")
	check(ui.toggle_pause(),"pause after draining")
	if not await until(func() -> bool: return session._suspended and ui._save_block_reason().is_empty(),"save fence"): return
	var after := await hopper_sand()
	print("WIDEWORLD_HOPPER ",before," -> ",after)
	check(before==0 and after>before,"native Sand actually reaches the spill window")

	saved_name = "wideworld-verify-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	ui._name.text = saved_name
	saved_path = Setup._path(saved_name)
	var doc := JSON.stringify(ui.applied,"",true,true)
	if not check(ui.save_setup(),"save edited start / "+str(ui.message)): return
	if "--retain-for-reopen" in OS.get_cmdline_user_args() and not output.is_empty():
		var proof := FileAccess.open(output.path_join("wideworld-reopen.json"),FileAccess.WRITE)
		proof.store_string(JSON.stringify({"name":saved_name,"sha256":FileAccess.get_sha256(saved_path),
			"document":JSON.parse_string(doc)},"",true,true))
		proof.close()
		saved_path = ""

	if not check(ui.load_setup(),"reopen edited start / "+str(ui.message)): return
	if not await until(installed,"reopen"): return
	check(JSON.parse_string(doc)==JSON.parse_string(JSON.stringify(ui.applied,"",true,true)),"full authored start and finish survive")
	check(ui.simulation_scope.mode=="whole" and not guide.row.visible,"fresh load discards temporary scope and tour")
	if not check(ui.actions.invoke("wideworld.route") and ui.set_simulation_scope("tiles",Vector2i(321,96)),"tour and custom area"): return
	var prior := int(host.latest_snapshot.physics_world_generation)
	if not check(ui.pilot_model("pixeltank_scout_virtual"),"replace pilot on same terrain / "+ui.message): return
	if not await until(func() -> bool: return installed() and host.latest_snapshot.physics_world_generation!=prior,"retained owner replacement"): return
	check(guide.row.visible and ui.simulation_scope.mode=="tiles" and ui.simulation_scope.margin==Vector2i(321,96) and
			ui.simulation_scope.generation==host.latest_snapshot.physics_world_generation,"tour and area rebound to retained terrain")

	completed = true

func verify_reopen() -> void:
	if not check(not output.is_empty(),"need disposable profile and output folder from producer"): return
	var raw := FileAccess.get_file_as_string(output.path_join("wideworld-reopen.json"))
	var receipt: Dictionary = JSON.parse_string(raw) if not raw.is_empty() else {}
	if not check(str(receipt.get("name","")).begins_with("wideworld-verify-"),"producer record"): return
	ui._name.text = receipt.name
	if not check(FileAccess.get_sha256(Setup._path(receipt.name))==receipt.sha256,"same file on disk"): return
	if not check(ui.load_setup(),"open in fresh Workbench"): return
	if not await until(installed,"reopened start"): return
	if not check(JSON.parse_string(JSON.stringify(ui.applied,"",true,true))==receipt.document,"entire authored start, fresh process"): return
	check(ui.goal.finished_step<0 and ui.applied.has(Setup.FINISH_REGION),"score is transient")
	check(ui.applied.actors.size()==3 and ui.applied.extent==[8192,512],"three actors in full 8K World")
	check(ui.actions.invoke("wideworld.route") and ui.wideworld.visit(1),"recover guide via Ctrl+K")
	check(ui.wideworld.pilot(0) and ui.toggle_pause(),"drive after reopening")
	if not await pace("rebuild terrain",48): return
	key(KEY_D,true)
	if not await pace("fresh drive",90): return
	key(KEY_D,false)
	check(ui.body_state(1).position.x>260,"movement through native ground")
	print("WIDEWORLD_REOPENED ",receipt.name," ",receipt.sha256)
	completed = true
