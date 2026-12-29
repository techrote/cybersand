extends "res://tests/test_pixelboats_workbench.gd"

# Real Setup, viewport gestures, Step and full-plane native material readback.
# Pixels in the presentation layer are never used to infer offscreen motion.
const EXTENT := Vector2i(512,512)
const EXTENT_VIEW := Vector2i(240,135)
const PATCHES := [Vector2i(56,54),Vector2i(136,192),Vector2i(296,54),Vector2i(416,54)]
const NAMES := ["near","below","right","far"]
const WIDTH := 12
const HEIGHT := 8
var _prior: Array = []
var _generation := -1


func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	var finished := false
	if await until(func() -> bool: return host.shared_workbench!=null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"Workbench ready"): finished = await _exercise_scope()
	check(finished,"Whole, visible, independent margins and re-entry complete")
	var result := {"checks":checks,"failures":failures,"passed":failures.is_empty(),
		"headless":DisplayServer.get_name()=="headless","phases":phases,"screenshots":screenshots,
		"native":_native_sha256,"godot":Engine.get_version_info().hash,"platform":OS.get_name(),
		"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION")}
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("sim-window.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(result,"\t"))
			file.close()
	print("WB_SIM_WINDOW ",JSON.stringify(result))
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _ready_for_step() -> bool:
	if not installed() or not host.paused or host.latest_snapshot==null: return false
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	var state: Dictionary = host.simulation_worker.paint_state()
	return snap.paused and state.get("paused",false) and not ui.step_pending and not ui.step_requested \
		and state.get("tick",-1)==snap.tick_index and state.get("generation",-1)==host.last_uploaded_world_generation \
		and snap.render_world_generation==host.last_uploaded_world_generation \
		and snap.simulation_world_revision==host.last_uploaded_revision


static func _rect(rect: Rect2i) -> Array:
	return [rect.position.x,rect.position.y,rect.size.x,rect.size.y]


func _read(label: String, moving: Array) -> bool:
	var tick := native_tick()
	var reply: Dictionary = await ui.capture_batch_source(Rect2i(Vector2i.ZERO,EXTENT))
	var cells: PackedByteArray = reply.get("config",{}).get("source_cells",PackedByteArray())
	if not check(reply.get("ok",false) and cells.size()==EXTENT.x*EXTENT.y*2,
			label+" native capture / "+str(reply.get("reason",""))): return false
	var provenance: Dictionary = reply.config.source_provenance
	if not check(_ready_for_step() and tick==native_tick() and provenance.source_world_generation==_generation
			and host.physical_actor_session==null,label+" same paused actor-free World"): return false
	# These four disjoint x lanes span every stored cell. Compare the complete
	# sorted occupied indices in each held lane, not just a few probe cells.
	var lanes := [[],[],[],[]]
	var totals := [0,0,0,0]
	for offset: int in range(0,cells.size(),2):
		var material := cells.decode_u16(offset)
		if material==0: continue
		if material!=Setup.SAND: return check(false,label+" unexpected material "+str(material))
		var index := offset>>1
		var x := index%EXTENT.x
		var lane := 0 if x<100 else (1 if x<224 else (2 if x<360 else 3))
		lanes[lane].append(index)
		totals[lane] += index/EXTENT.x
	var scope: Dictionary = host.simulation_worker.workbench_scope_status()
	var row := {"label":label,"tick":tick,"generation":_generation,"view_origin":[host.camera_origin.x,host.camera_origin.y],
		"requested":_rect(scope.requested),"effective":_rect(scope.region),"scope_generation":scope.generation,
		"view_size":[host.current_view_size.x,host.current_view_size.y],"sha256":provenance.whole_plane_sha256,
		"revision":host.last_uploaded_revision,"moves":host.latest_snapshot.moves_last_tick,"patches":{}}
	var ok := true
	for i: int in lanes.size():
		var n: int = lanes[i].size()
		var mean_y: float = float(totals[i])/maxi(1,n)
		var dy := 0.0
		var changed := false
		if not _prior.is_empty():
			dy = mean_y-float(phases.back().patches[NAMES[i]].mean_y)
			changed = lanes[i]!=_prior[i]
		row.patches[NAMES[i]] = {"count":n,"mean_y":mean_y,"dy":dy,"changed":changed,"expected_motion":NAMES[i] in moving}
		ok = check(n==WIDTH*HEIGHT,label+" / "+NAMES[i]+" exact Sand count") and ok
		if _prior.is_empty():
			ok = check(mean_y==PATCHES[i].y+(HEIGHT-1)*0.5,"initial "+NAMES[i]+" height") and ok
		elif NAMES[i] in moving:
			ok = check(changed and dy>0.0,label+" / "+NAMES[i]+" fell") and ok
		else:
			ok = check(not changed,label+" / "+NAMES[i]+" held exactly") and ok
	phases.append(row)
	_prior = lanes
	await capture(label)
	return ok


func _step(label: String, moving: Array) -> bool:
	if not await until(_ready_for_step,label+" paused frontier"): return false
	var before := native_tick()
	if not check(before==phases.back().tick and ui.step_once(),label+" single Step"): return false
	if not await until(func() -> bool: return _ready_for_step() and native_tick()>before,label+" completion"): return false
	if not check(native_tick()==before+1,label+" exactly one native tick"): return false
	return await _read(label,moving)


func _pan(to_right: bool) -> bool:
	var content: Rect2 = host.view_content_rect()
	var transform: Transform2D = host.world_view.get_global_transform_with_canvas()
	var a := transform*(content.position+content.size*Vector2(0.75,0.5))
	var b := transform*(content.position+content.size*Vector2(0.25,0.5))
	var start := a if to_right else b
	var end := b if to_right else a
	for drag: int in 2:
		var move := InputEventMouseMotion.new()
		move.position = start
		move.global_position = start
		root.push_input(move,true)
		var edge := InputEventMouseButton.new()
		edge.position = start
		edge.global_position = start
		edge.button_index = MOUSE_BUTTON_MIDDLE
		edge.pressed = true
		edge.button_mask = MOUSE_BUTTON_MASK_MIDDLE
		root.push_input(edge,true)
		move = InputEventMouseMotion.new()
		move.position = end
		move.global_position = end
		move.relative = end-start
		move.button_mask = MOUSE_BUTTON_MASK_MIDDLE
		root.push_input(move,true)
		edge = InputEventMouseButton.new()
		edge.position = end
		edge.global_position = end
		edge.button_index = MOUSE_BUTTON_MIDDLE
		root.push_input(edge,true)
		await process_frame
	var expected := Vector2(240,0) if to_right else Vector2.ZERO
	return check(host.camera_origin.distance_to(expected)<1.0 and not ui._pan and native_tick()==phases.back().tick,
		"middle drag moves the paused view / "+str(host.camera_origin))


func _scope(mode: String, margin := Vector2i.ZERO) -> bool:
	return check(ui.set_simulation_scope(mode,margin),mode+" "+str(margin)+" / "+str(ui.message))


func _exercise_scope() -> bool:
	if not host.paused and not ui.toggle_pause(): return false
	var recipe := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),EXTENT)
	for p: Vector2i in PATCHES: recipe.edits.append([p.x,p.y,WIDTH,HEIGHT,Setup.SAND])
	var previous: int = host.last_uploaded_world_generation
	if not check(ui.apply(recipe),"install ordinary Sand-only map"): return false
	if not await until(func() -> bool: return _ready_for_step() and host.last_uploaded_world_generation>previous,
			"new paused canvas"): return false
	_generation = host.last_uploaded_world_generation
	ui.zoom_by(-1,host.view_content_rect().position+Vector2(0.1,0.1))
	await process_frame
	if not check(host.current_view_size==EXTENT_VIEW and host.camera_origin.length()<1.0 and native_tick()==0,
			"zoom into upper left at tick zero / "+str(host.camera_origin)+" "+str(host.current_view_size)): return false
	if not await _read("00-start",[]): return false
	if not await _step("01-default-whole",NAMES): return false
	if not _scope("visible") or not await _step("02-visible",["near"]): return false
	if not _scope("buffered",Vector2i(128,0)) or not await _step("03-x-buffer",["near","right"]): return false
	if not _scope("buffered",Vector2i(0,128)) or not await _step("04-y-buffer",["near","below"]): return false
	if not _scope("visible") or not await _pan(true): return false
	if not await _step("05-pan-east",["right","far"]): return false
	if not await _pan(false): return false
	if not await _step("06-reenter-west",["near"]): return false
	if not _scope("whole") or not await _step("07-whole-restored",NAMES): return false
	if not _scope("tiles") or not await _step("08-tiles",["near","right","below"]): return false
	var tiles: Dictionary = phases.back()
	if not check(tiles.requested==[0,0,320,256] and tiles.effective==tiles.requested and tiles.scope_generation==_generation,
			"one spare 64-cell block clipped and rounded out to a 320×256 region"): return false
	if not _scope("whole"): return false
	ui.set_camera(2)
	await process_frame
	await capture("09-overview")
	return check(ui.applied.actors.is_empty() and host.physical_actor_session==null and native_tick()==8
		and host.last_uploaded_world_generation==_generation and not host.simulation_worker.has_failed(),
		"no owner replacement, unrequested ticks or implicit actors")
