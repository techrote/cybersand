extends "res://tests/test_workbench_wideworld_locks.gd"

# Two simultaneous Water witnesses in one World. At Beacon, ordinary Buffer
# spans Highwater to reach the Runner, stopping short of this brush dab.
# Activating the basin should reverse which witness moves, without changing
# the camera, pilot, actor owners or edits. This is separate from timed runs.
const DAB := Rect2i(3830,200,120,68)
const REACH := Rect2i(3136,0,1280,512)


func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_wideworld",true)
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	var done := false
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		host.world_view.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton: _paint_events += 1)
		if await until(_ready_to_read,"paused Wideworld"): done = await exercise()
	check(done,"Signal Reach gap / "+str(ui.message if ui!=null else "no host"))
	var report := {"checks":checks,"failures":failures,"passed":failures.is_empty(),"headless":DisplayServer.get_name()=="headless",
		"native":_native_sha256,"godot":Engine.get_version_info().hash,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"dab":DAB,"gate":ARCADE,"windows":windows,"readbacks":reads,"screenshots":screenshots}
	print("WB_SIGNAL_GAP ",JSON.stringify(report))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("signal-gap.json"),FileAccess.WRITE)
		if check(file!=null,"open receipts"):
			file.store_string(JSON.stringify(report,"  "))
			file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _matches(stop: int, split: bool) -> bool:
	var ack: Dictionary = host.simulation_worker.workbench_scope_status()
	if ack.get("generation",-1)!=owners.generation or ack.get("independent",false)!=split or ack.get("fallback","")!="":
		return false
	var wanted: Rect2i = ack.requested
	var bounds: Rect2i = ack.region
	if wanted!=ui.simulation_scope.region or not wanted.has_point(Map.STOPS[stop][1]): return false
	if not split: return bounds.encloses(_crop(ARCADE)) and not bounds.intersects(_crop(DAB))
	var gap := Rect2i(wanted.end.x,0,maxi(0,REACH.position.x-wanted.end.x),Map.EXTENT.y)
	var camera := false
	var basin := false
	for part: Rect2i in ack.regions:
		if stop==0 and part.intersects(gap): return false
		camera = camera or part.encloses(wanted)
		basin = basin or part.encloses(REACH)
	if stop==0:
		return camera and basin and gap.encloses(_crop(ARCADE)) and ack.active_cells==wanted.get_area()+REACH.get_area()
	return camera and basin and wanted.encloses(_crop(ARCADE))


func _span(stop: int, split: bool, label: String, ticks: int) -> bool:
	if not await until(func() -> bool: return _matches(stop,split),"acknowledge "+label):
		print("SIGNAL_GAP_SCOPE ",host.simulation_worker.workbench_scope_status())
		return false
	var start := native_tick()
	if not check(ui.toggle_pause(),"play "+label): return false
	var observed := {"frames":0,"first_mismatch":{}}
	var monitor := func() -> void:
		observed.frames += 1
		if observed.first_mismatch.is_empty() and not _matches(stop,split):
			observed.first_mismatch = {"tick":native_tick(),"scope":host.simulation_worker.workbench_scope_status()}
	process_frame.connect(monitor)
	var advanced := await phase(label,ticks)
	process_frame.disconnect(monitor)
	if not advanced: return false
	if not check(ui.toggle_pause(),"pause "+label): return false
	if not await until(_ready_to_read,label+" pause fence"): return false
	var row := {"label":label,"start":start,"end":native_tick(),"observed":observed,"scope":host.simulation_worker.workbench_scope_status()}
	windows.append(row)
	print("SIGNAL_GAP_WINDOW ",row)
	return check(observed.frames>0 and observed.first_mismatch.is_empty() and _matches(stop,split)
		and identity()==owners and native_tick()>start,label+" progressed with same owners and scope")


func _settings_ack(fine: bool) -> bool:
	var wave: Dictionary = host.tower_context.get("wave_flow",{})
	if not wave.get("enabled",false) or wave.get("scheduling_core_size",0)!=(32 if fine else 64): return false
	if not ui.simulation_scope.basin or ui.simulation_scope.generation!=owners.generation: return false
	if not fine: return _matches(0,true)
	var ack: Dictionary = host.simulation_worker.workbench_scope_status()
	return ack.get("generation",-1)==owners.generation and ack.requested==ui.simulation_scope.region \
		and ack.requested.has_area() and not ack.independent and ack.regions.is_empty() and not ack.region.has_area() \
		and ack.active_cells==Map.EXTENT.x*Map.EXTENT.y and ack.fallback=="Requires WaveFlow and 64-cell cores"


func _retune(fine: bool) -> bool:
	# A staged setting alone must never change the currently running scope.
	var label := "Fine cores Whole fallback" if fine else "64-cell cores split restored"
	var prior := int(owners.generation)
	ui.water_spray._fine.button_pressed = fine
	for i: int in 3: await process_frame
	if not check(_settings_ack(not fine),label+" waiting for Apply keeps previous scope"): return false
	if not check(ui.water_spray._apply_wave(),label+" apply solver / tuning"): return false
	if not await until(func() -> bool: return _ready_to_read() and host.latest_snapshot.physics_world_generation!=prior,
			label+" retained settings"): return false
	owners = identity()
	if not await _visit(0): return false
	if not await until(func() -> bool: return _settings_ack(fine),label+" owner and scope"):
		print("SIGNAL_GAP_SCOPE ",host.simulation_worker.workbench_scope_status())
		return false
	var start := native_tick()
	if not check(ui.step_once(),label+" step"): return false
	if not await until(func() -> bool: return _ready_to_read() and native_tick()>start,label+" completed step"): return false
	var row := {"label":label,"start":start,"end":native_tick(),"scope":host.simulation_worker.workbench_scope_status(),
		"core_size":host.tower_context.wave_flow.scheduling_core_size}
	windows.append(row)
	print("SIGNAL_GAP_WINDOW ",row)
	await capture("fine-fallback" if fine else "regular-restored")
	return check(_settings_ack(fine) and identity()==owners,label+" stable after Step")


func _replacement_controls() -> bool:
	var prior := int(host.latest_snapshot.physics_world_generation)
	if not check(ui.pilot_model("pixeltank_scout_virtual"),"replace on retained terrain"): return false
	if not await until(func() -> bool: return _ready_to_read() and host.latest_snapshot.physics_world_generation!=prior,
			"retained replacement"): return false
	prior = int(host.latest_snapshot.physics_world_generation)
	if not check(ui.simulation_scope.basin and ui.simulation_scope.generation==prior,"retained terrain keeps basin"): return false
	if not check(ui.actions.invoke("wideworld.open"),"request fresh Wideworld"): return false
	await process_frame
	if not check(ui.wideworld.confirm.visible,"confirm replacing this map"): return false
	ui.wideworld.confirm.get_ok_button().pressed.emit()
	if not await until(func() -> bool: return _ready_to_read() and host.latest_snapshot.physics_world_generation!=prior,
			"fresh replacement"): return false
	return check(not ui.simulation_scope.basin and ui.simulation_scope.mode=="whole","fresh terrain resets transient regions")


func exercise() -> bool:
	if not check(Setup.extent_of(ui.applied)==Map.EXTENT and ui.applied.actors.size()==3,"8 K map with crew"): return false
	owners = identity()
	if not await _visit(2): return false
	if not check(ui.step_once(),"first actor sample"): return false
	if not await until(func() -> bool: return _ready_to_read() and native_tick()>0,"initial Step"): return false
	if not check(ui.set_simulation_scope("tiles",Vector2i(256,128)) and not ui.simulation_scope.basin,"ordinary Buffer"): return false
	if not await _erase(ARCADE) or not await _visit(3): return false
	# The upper sample rectangle is clear air above the eastern half of the basin.
	# _read hashes a larger column; its 'empty' count is specific to DAB.
	var air := await _read(DAB,"Reach before brush")
	if air.is_empty() or not check(air.empty==DAB.get_area(),"empty sampler above Reach"): return false
	ui.paint_editor.select_tool("Brush")
	ui.paint_editor.select_material(Setup.WATER)
	ui._brush.value = 7
	var edits: int = ui.applied.edits.size()
	if not await _click_canvas(DAB.get_center()): return false
	if not await until(func() -> bool: return _ready_to_read() and ui.applied.edits.size()>edits,"Water edit"): return false
	var painted := await _read(DAB,"Reach painted")
	if painted.is_empty() or not check(painted.empty<air.empty and painted.water_cells-air.water_cells==air.empty-painted.empty,
			"Water IDs account for every filled sampler cell"): return false
	await capture("reach-dab")
	if not await _visit(0) or not await _span(0,false,"Buffer",36): return false
	var flowing := await _read(ARCADE,"Highwater flowing")
	var excluded := await _read(DAB,"Reach dab outside Buffer")
	if flowing.is_empty() or excluded.is_empty(): return false
	if not check(flowing.below>0 and excluded.sha256==painted.sha256,"Buffer advances offscreen spill but holds east Reach"): return false
	var camera: Vector2 = host.camera_origin
	var pilot: int = ui.pilot_id()
	if not check(ui.wideworld.set_basin(true),"enable independent Reach"): return false
	if not await _span(0,true,"Buffer plus Reach",72): return false
	var held := await _read(ARCADE,"Highwater in gap")
	var active := await _read(DAB,"Reach dab inside basin")
	if held.is_empty() or active.is_empty(): return false
	check(camera==host.camera_origin and pilot==ui.pilot_id(),"same camera and pilot")
	check(flowing.sha256==held.sha256 and held.source.tick>flowing.source.tick,"offscreen spill crop unchanged as World advances")
	check(active.source.tick==held.source.tick and active.empty>excluded.empty and active.sha256!=excluded.sha256,
		"Water leaves upper Reach sampler at the same frontier")
	await capture("beacon-split")
	if not await _visit(2): return false
	await capture("arcade-held")
	if not await _span(2,true,"Highwater re-entry",96): return false
	var resumed := await _read(ARCADE,"Highwater resumed")
	if resumed.is_empty(): return false
	await capture("arcade-resumed")
	check(held.sha256!=resumed.sha256 and resumed.lower>0,"same spill resumes into lower hollow")
	if not await _visit(0) or not check(ui.wideworld.set_basin(false),"disable Reach"): return false
	if not await until(func() -> bool: return _matches(0,false),"ordinary Buffer restored"): return false
	if not check(ui.wideworld.set_basin(true),"restore Reach"): return false
	if not await until(func() -> bool: return _matches(0,true),"independent Reach restored"): return false
	if not await _retune(true) or not await _retune(false): return false
	return await _replacement_controls()
