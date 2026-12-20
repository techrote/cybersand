extends "res://tests/test_workbench_session_lifetime.gd"

# Both sluices are opened on the same paused 8 K World. Highwater lies
# BETWEEN the Scout and Runner, so it stays inside their expanded envelope
# even when off camera. Prism Hollow is the genuinely remote comparison.
const Map = preload("res://scripts/workbench_wideworld.gd")
const ARCADE := Rect2i(2369,248,6,30)
const PRISM := Rect2i(6590,242,10,20)
const ROWS := Rect2i(-88,190,176,250)
var owners := {}
var reads: Array[Dictionary] = []
var windows: Array[Dictionary] = []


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
	check(done,"Highwater Arcade, buffered tiles and re-entry / "+str(ui.message if ui!=null else "no host"))
	var report := {"checks":checks,"failures":failures,"passed":failures.is_empty(),"headless":DisplayServer.get_name()=="headless",
		"native":_native_sha256,"godot":Engine.get_version_info().hash,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"windows":windows,"readbacks":reads,"screenshots":screenshots}
	print("WB_WIDEWORLD_LOCKS ",JSON.stringify(report))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("wideworld-locks.json"),FileAccess.WRITE)
		if check(file!=null,"open receipts"):
			file.store_string(JSON.stringify(report,"  "))
			file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _ready_to_read() -> bool:
	return paused_publication() and not ui.paint_editor.art_context_state().busy


func _visit(index: int) -> bool:
	if not check(ui.wideworld.visit(index),"visit "+Map.STOPS[index][0]): return false
	for i: int in 4: await process_frame
	return check(Rect2(host.camera_origin,Vector2(host.current_view_size)).has_point(Map.STOPS[index][1]),
		"viewport reaches "+Map.STOPS[index][0])


func _crop(gate: Rect2i) -> Rect2i:
	return Rect2i(Vector2i(gate.get_center().x+ROWS.position.x,ROWS.position.y),ROWS.size)


func _read(gate: Rect2i, label: String) -> Dictionary:
	if not await until(_ready_to_read,label+" paused frontier"): return {}
	var region := _crop(gate)
	var source: Dictionary = ui.paint_editor.art_context_state().source
	var receipt := {}
	var request: Dictionary = ui.paint_editor.art_context_capture(region,func(row: Dictionary) -> void: receipt.merge(row))
	if not check(request.ok,label+" native capture / "+str(request.get("error",""))): return {}
	if not await until(func() -> bool: return not receipt.is_empty(),label+" readback"): return {}
	var cells: PackedInt32Array = receipt.get("materials",PackedInt32Array())
	if not check(receipt.status=="completed" and cells.size()==region.get_area() and source==receipt.source
			and source.generation==owners.generation and native_tick()==source.tick,label+" authenticated crop / "+str(receipt.get("reason",""))): return {}
	var amber := 0
	var clear := 0
	for y: int in range(gate.position.y,gate.end.y):
		for x: int in range(gate.position.x,gate.end.x):
			var value := cells[(y-region.position.y)*region.size.x+x-region.position.x]
			amber += int(value==Map.AMBER)
			clear += int(value==0)
	# Count material IDs. A Water cell can hold partial mass.
	var stream := cells.slice((gate.end.y-region.position.y)*region.size.x).count(Setup.WATER)
	var lower := cells.slice((350-region.position.y)*region.size.x).count(Setup.WATER)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(cells.to_byte_array())
	var row := {"label":label,"area":region,"source":source,"sha256":hash.finish().hex_encode(),
		"amber":amber,"empty":clear,"water_cells":cells.count(Setup.WATER),"below":stream,"lower":lower}
	print("LOCK_CROP ",row)
	reads.append(row)
	return row


func _erase(gate: Rect2i) -> bool:
	# Drag along the centre. Radius reaches the top of the seal without
	# touching the Water above it. The last row of the stroke is clear air.
	var label := "arcade" if gate==ARCADE else "prism"
	var sealed := await _read(gate,label+" sealed")
	if sealed.is_empty() or not check(sealed.amber==gate.get_area() and sealed.below==0 and sealed.water_cells>0,
			label+" sealed, water above and dry below"): return false
	ui.paint_editor.select_tool("Eraser")
	ui._brush.value = gate.size.y/2
	var content: Rect2 = host.view_content_rect()
	var previous := _paint_events
	var edits: int = ui.applied.edits.size()
	for pressed: bool in [true,false]:
		var cell := Vector2i(gate.position.x if pressed else gate.end.x-1,gate.get_center().y)
		var point: Vector2 = content.position+(Vector2(cell)+Vector2(0.5,0.5)-host.camera_origin.floor())*content.size/Vector2(host.current_view_size)
		if not check(content.has_point(point),label+" gate in view"): return false
		var event := InputEventMouseButton.new()
		event.position = host.world_view.get_global_transform_with_canvas()*point
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame
	if not check(_paint_events>=previous+2,label+" real eraser press and release"): return false
	if not await until(func() -> bool: return _ready_to_read() and ui.applied.edits.size()>edits,label+" acknowledged edit"): return false
	var opened := await _read(gate,label+" opened")
	if opened.is_empty(): return false
	await capture(label+"-open")
	return check(opened.empty==gate.get_area() and opened.below==0 and sealed.water_cells==opened.water_cells
		and sealed.source.tick==opened.source.tick and identity()==owners,label+" channel opens without deleting Water or replacing owners")


func _covered(stop: int) -> bool:
	var ack: Dictionary = host.simulation_worker.workbench_scope_status()
	if ack.get("generation",-1)!=owners.generation or not ack.get("expanded",false): return false
	var requested: Rect2i = ack.requested
	var effective: Rect2i = ack.region
	return requested==ui.simulation_scope.region and requested.has_point(Map.STOPS[stop][1]) \
		and requested.intersects(ARCADE)==(stop==2) and effective.encloses(_crop(ARCADE)) \
		and (effective.encloses(_crop(PRISM)) if stop==6 else not effective.intersects(_crop(PRISM)))


func _play(stop: int, label: String, ticks: int) -> bool:
	if not await until(func() -> bool: return _covered(stop),"buffered area / "+label): return false
	if not check(ui.toggle_pause(),"play "+label): return false
	if not await phase(label,ticks): return false
	if not check(ui.toggle_pause(),"pause "+label): return false
	if not await until(_ready_to_read,"pause fence / "+label): return false
	var timing: Dictionary = phases.back()
	var ack: Dictionary = host.simulation_worker.workbench_scope_status()
	var row := {"label":label,"requested":ack.requested,"effective":ack.region,"actor_steps":timing.physical_steps,
		"native_steps":timing.native_steps,"usec":timing.elapsed_usec,"native_hz":timing.semantic_steps_per_second,
		"fps":null if DisplayServer.get_name()=="headless" else timing.render_fps}
	windows.append(row)
	print("LOCK_WINDOW ",row)
	return check(_covered(stop) and identity()==owners,label+" same effective scope and owners")


func exercise() -> bool:
	if not check(Setup.extent_of(ui.applied)==Map.EXTENT and ui.applied.actors.size()==3,"8 K map with all crew"): return false
	owners = identity()
	if not await _visit(2): return false
	if not check(ui.step_once(),"first actor sample"): return false
	if not await until(func() -> bool: return _ready_to_read() and native_tick()>0,"initial Step"): return false
	if not check(ui.set_simulation_scope("tiles",Vector2i.ZERO),"Buffered tiles"): return false
	if not await _play(2,"sealed",24): return false
	await capture("arcade-sealed")
	if not await _erase(ARCADE) or not await _visit(6) or not await _erase(PRISM): return false
	if not await _play(6,"release",30): return false
	var moving := await _read(PRISM,"prism flowing")
	if moving.is_empty() or not check(moving.below>0,"Prism already flowing before leaving"): return false
	await capture("prism-flowing")
	if not await _visit(2) or not await _play(2,"arcade in view",96): return false
	var spill := await _read(ARCADE,"arcade spill")
	if spill.is_empty() or not check(spill.lower>0,"Arcade Water descends below y350"): return false
	await capture("arcade-spill")
	if not await _visit(0) or not await _play(0,"arcade offscreen between actors",72): return false
	var held := await _read(PRISM,"prism remote")
	var active := await _read(ARCADE,"arcade between actors")
	if held.is_empty() or active.is_empty(): return false
	check(held.sha256==moving.sha256 and held.source.tick>moving.source.tick,"excluded Prism material crop unchanged")
	check(spill.sha256!=active.sha256 and active.below>0,"Highwater continues offscreen inside actor expansion")
	if not await _visit(6): return false
	await capture("prism-return")
	if not await _play(6,"prism re-entry",96): return false
	var resumed := await _read(PRISM,"prism resumed")
	if resumed.is_empty(): return false
	await capture("prism-resumed")
	return check(held.sha256!=resumed.sha256 and resumed.lower>0,"Prism resumes and fills lower hollow")
