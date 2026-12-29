extends "res://tests/test_workbench_worlds.gd"

## Real Shared Workbench with the normal --map=glasshouse launch, pilot, lighting
## and public Breakable owner. Use --proof=drop|weak|live|walk|front|entry|all. Pictures
## requested by --capture=DIR wait for the post-draw and aren't a timing run.
var mode := "all"
var folder := ""
var events: Array = []
var _last := {}
var _peak := 0.0
var _first := -1
var _cut := -1
var _born := {}
var _descended := false
var _matched := {}
var _impact_body := 0
var _approach := 0.0
var _contact := {}


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("Glasshouse "+label)
	return ok


func run() -> void:
	# Provide enough pixels for individual picks through the headless camera.
	if DisplayServer.get_name()=="headless": root.size = Vector2i(1600,900)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): mode = arg.trim_prefix("--proof=")
		if arg.begins_with("--capture="): folder = arg.trim_prefix("--capture=")
	if not folder.is_empty(): DirAccess.make_dir_recursive_absolute(folder)
	seed(1082)
	var complete := false
	var driver := RenderingServer.get_current_rendering_driver_name()
	if check("--map=glasshouse" in OS.get_cmdline_user_args() and mode in ["drop","weak","live","walk","front","entry","all"],"choose Glasshouse and a valid proof"):
		set_meta("cybersand_feature","shared_workbench")
		if check(change_scene_to_file("res://main.tscn")==OK,"open Main") and await _ready_map(0):
			complete = await exercise()
	release_keys()
	check(complete,"Glasshouse proof completed")
	var report := {"mode":mode,"driver":driver,"device":RenderingServer.get_video_adapter_name(),
		"native":_native_sha256,"godot":Engine.get_version_info().hash,
		"commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"checks":checks,
		"failures":failures,"evidence":evidence}
	print("GLASSHOUSE_RESULT ",JSON.stringify(report))
	if not folder.is_empty():
		var file := FileAccess.open(folder.path_join(mode+".json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report,"\t"))
			file.close()
	if is_instance_valid(current_scene): current_scene.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _ready_map(old: int) -> bool:
	var deadline := Time.get_ticks_msec()+90000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if not is_instance_valid(current_scene) or current_scene.get_instance_id() == old: continue
		if not is_instance_valid(current_scene.get("shared_workbench")): continue
		take(current_scene)
		if is_instance_valid(ctl) and not ctl.fault.is_empty(): return check(false,ctl.fault)
		if not ui.applied.has("structures") or ui.busy() or not ui.breakable.awake: continue
		ui.workspace_layout.set_collapsed(true)
		ui.set_camera(0)
		ui._set_view(Vector2.ZERO,Vector2i(768,432))
		ctl.turn_finished.connect(_observe)
		for frame: int in 5: await process_frame
		print("GLASSHOUSE_OPEN ",ui._name.text," ",ui.pilot_id()," ",ui.message," ",host.current_view_size)
		return check(ctl.active() and ctl.strength and ui.pilot_id()==1 and ui.strata.enabled(),"pilot and active layered Breakable owner")
	return check(false,"Glasshouse opening timed out / "+str(ui.message if is_instance_valid(ui) else ""))


func _observe() -> void:
	# Owner callback follows collection and the accepted World publication.
	var turn: int = ctl.completed_intervals
	var event: Dictionary = ctl.structures.last_event
	if not event.is_empty() and event != _last:
		_last = event.duplicate(true)
		events.append(_last)
	for body: Dictionary in ctl.material._frame.shards:
		if not body.get("has_body",false): continue
		var id := int(body.id)
		if not _born.has(id):
			_born[id] = [turn,body.structural,body.mass,body.position_x,body.position_y]
		if id==_impact_body and _contact.is_empty():
			if body.position_y >= 232 and _approach - body.vy > 55:
				_contact = {"name":"shutter-speed-loss","turn":turn,"y":body.position_y,"before":_approach,"after":body.vy}
				evidence.append(_contact)
			_approach = body.vy
		if _cut < 0 or body.structural != 2560: continue
		if _first < 0: _first = turn-_cut
		_peak = maxf(_peak,body.vy)
		_descended = _descended or body.position_y > 210.0


func _play(count: int) -> bool:
	var target: int = ctl.completed_intervals+count
	if host.paused and not check(ui.toggle_pause(),"play / "+str(ui.message)): return false
	if not await until(func() -> bool: return ctl.completed_intervals >= target or not ctl.active(),"advance %d turns" % count): return false
	if not check(ctl.active() and ctl.fault.is_empty(),"mechanical turn / "+ctl.fault): return false
	return check(host.paused or ui.toggle_pause(),"pause at completed boundary / "+str(ui.message))


func _record(label: String) -> void:
	var info: Dictionary = ctl.structures.inspect(Vector2i(128,121))
	var row := {"name":label,"turn":ctl.completed_intervals,"pilot":ui.body_state(1).get("position"),"source":host.physical_actor_session.workbench_control(1).get("producer"),
		"joins":info.get("joins",[]),"events":events.duplicate(true),"births":_born.duplicate(true),
		"loose":loose(),"fractures":ctl.gave,"bodies":[],"front":{}}
	for body: Dictionary in ctl.material._frame.shards:
		if body.get("has_body",false):
			row.bodies.append([body.id,body.structural,body.position_x,body.position_y,body.vy])
	for panel: Dictionary in ui.applied.structures.foreground:
		row.front[panel.id] = ui.foreground.state(panel.id)
	print("GLASSHOUSE ",JSON.stringify(row))
	evidence.append(row)


func _photo(label: String) -> void:
	_record(label)
	if folder.is_empty(): return
	for frame: int in 3: await RenderingServer.frame_post_draw
	var path := folder.path_join(label+".png")
	check(root.get_texture().get_image().save_png(path) == OK,"image "+label)


func _pressed(cell: Vector2i) -> void:
	var use: OptionButton = ui.breakable._bar.get_child(0).get_child(0)
	use.select(1)
	use.item_selected.emit(1)
	for down: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = ctl._overlay._mapping()*(Vector2(cell)+Vector2.ONE*0.5)
		if not check(host.world_cell_from_pointer_position(click.position,true)==cell,"pointer maps to "+str(cell)): return
		ui._world_input(click)


func _bond(id: String) -> Dictionary:
	for row: Dictionary in ctl.structures.inspect(Vector2i(128,121)).get("joins",[]):
		if row.id == id: return row
	return {}


func _play_cell(x: int, y: int) -> int:
	return int(ctl.material._world.stored_material_at(x,y))


func _timber(left: int, right: int) -> int:
	var count := 0
	for x: int in range(left,right):
		for y: int in range(248,256):
			if _play_cell(x,y) != 0: count += 1
	return count


func _reset(reopen: bool = false) -> bool:
	var old: int = host.get_instance_id()
	var accepted: bool = ui.load_setup() if reopen else ui.breakable.again()
	if not check(accepted,"reopen" if reopen else "Again"): return false
	if not await _ready_map(old): return false
	_last.clear()
	events.clear()
	_born.clear()
	_peak = 0
	_first = -1
	_cut = -1
	_impact_body = 0
	_descended = false
	return check(loose() == 0 and _bond("west").active and _bond("east").active,"restored authored hoists")


func _weak_start() -> bool:
	ctl.open_panel()
	var lab: Window = ctl._panel
	await process_frame
	lab.show_page("Tune")
	lab.select("regions","catch")
	lab._fields.impact_threshold.field.value = 55.0
	if not check(lab.apply_draft(mode=="live"),"Apply floor threshold / "+str(lab._notice.text)): return false
	await _photo("tuned-floor")
	lab.hide()
	if mode=="live": return true
	var saved: Dictionary = ui.applied.structures.duplicate(true)
	ui._name.text = "glass-"+Crypto.new().generate_random_bytes(6).hex_encode()
	var path: String = Setup_._path(ui._name.text)
	if not check(ui.save_setup(),"Save start / "+str(ui.message)): return false
	var loaded := await _reset(true)
	if loaded: DirAccess.remove_absolute(path)
	return loaded and check(ui.applied.structures == saved,"saved construction and tuning reproduced")


func _inspect(label: String, kind: String, id: String) -> void:
	ctl.open_panel()
	var lab: Window = ctl._panel
	await process_frame
	lab.show_page("Inspect")
	lab.select(kind,id)
	await _photo(label)
	evidence.append({"name":label+"-readout","details":lab._details.text,"event":lab._event.text,"settings":lab._settings.text})
	lab.hide()
	await process_frame


func _drop(weak: bool, suffix := "") -> bool:
	var prefix := ("weak" if weak else "catch")+suffix
	if not await _play(24): return false
	await _photo(prefix+"-start")
	if not check(loose()==0 and _bond("west").active and _bond("east").active,"both ties carry the intact deck"): return false
	var floor_before := _timber(64,304)
	check(floor_before==1920 and ctl.structures.inspect(Vector2i(136,252)).get("fixed",false)
		and ctl.structures.inspect(Vector2i(232,252)).get("fixed",false),"continuous receiver and two hull rivets")
	_pressed(Vector2i(128,86))
	if not await _play(36): return false
	await _photo(prefix+"-one")
	if not check(not _bond("west").active and _bond("east").active and _bond("east").load>0 and _play_cell(184,121)>0 and loose()==0,"one real tie carries the slab"): return false
	if not weak: await _inspect("inspect-one","joins","east")
	_cut = ctl.completed_intervals
	_pressed(Vector2i(240,86))
	if not await _play(47): return false
	await _photo(prefix+"-air")
	if not check(not _bond("east").active and _play_cell(184,121)==0 and _first>=0,"last tie releases the steel body"): return false
	if not weak:
		ctl.open_panel()
		var lab: Window = ctl._panel
		await process_frame
		lab.show_page("Inspect")
		for body: Dictionary in ctl.material._frame.shards:
			if body.get("has_body",false) and body.structural==2560:
				lab.pick(Vector2i(184,floori(body.position_y)+8))
		await process_frame
		if not check(lab._body_source.visible,"pick airborne deck / "+lab._details.text): return false
		lab.tune_body_source()
		if not check(lab.table=="regions" and lab.picked==Vector2i(104,120),"body source uses the original material cell"): return false
		lab.history(false)
		if not check(lab.draft==lab.applied,"undo body adjustment leaves no live reference"): return false
		lab.hide()
	if not await _play(80): return false
	await _photo(prefix+"-landed")
	if weak and suffix.is_empty(): await _inspect("inspect-impact","regions","catch")
	var remaining := _timber(64,304)
	var impact := events.any(func(row: Dictionary) -> bool: return row.kind=="impact")
	var slab_y := -1.0
	for body: Dictionary in ctl.material._frame.shards:
		if body.get("has_body",false) and body.structural==2560: slab_y = body.position_y
	var result := {"name":prefix,"peak_vy":_peak,"release_after":_first,"timber_before":floor_before,
		"timber_after":remaining,"impact":impact,"slab_y":slab_y}
	print("DROP ",JSON.stringify(result))
	evidence.append(result)
	check(_descended and _peak>100 and _first==1,"real fall onto the receiving floor, release on the first turn")
	if not _matched.is_empty():
		check(_first==_matched.release_after and is_equal_approx(_peak,_matched.peak_vy) and floor_before==_matched.timber_before,"matched release, speed and floor")
		if _matched.impact: check(_matched.timber_after==remaining,"same damage after restore")
	check(_play_cell(464,121)>0 and _play_cell(616,121)>0 and _bond("sling").active and _bond("crane").active,"neighbour still independently supported")
	_matched = result
	if weak:
		# Check the whole 160 × 16 deck clears the receiver.
		return check(impact and slab_y>256 and remaining==384 and _timber(88,280)==0,
			"slab passed through the floor and left both 24-cell seats / "+prefix)
	return check(not impact and remaining==floor_before and absf(slab_y-231)<1.0,"floor caught the deck")


func _hold(code: Key) -> bool:
	# Resume with released controls. Held keys during pause are deliberately
	# ignored until the human input lease rearms on a normal empty sample.
	if host.paused and not ui.toggle_pause(): return false
	var turn: int = ctl.completed_intervals
	if not await until(func() -> bool: return not host._actor_input_rearm or ctl.completed_intervals > turn + 90, "pilot rearm"): return false
	if not check(not host._actor_input_rearm, "focus the game window to drive"): return false
	key(code,true)
	return true


func _reach_door(prefix: String) -> bool:
	ui._set_view(Vector2(200,220),Vector2i(384,216))
	if not await _play(22): return false
	check(_play_cell(377,370)==0 and _play_cell(739,370)!=0,"clear Play doorway and solid east bulkhead")
	await _photo(prefix+"-before")
	var door: Dictionary = ui.foreground._fronts.door
	var piece: Dictionary = ui.foreground._pieces[door.picture.id]
	check(not piece.get("overlap",false),"no pilot cue outside the column")
	if not await _hold(KEY_D): return false
	var crossed := await until(func() -> bool: return ui.body_state(1).position.x >= 373 or ctl.completed_intervals>300 or not ctl.active(),"pilot reaches doorway")
	key(KEY_D,false)
	if not crossed or not check(ui.toggle_pause(),"stop under column"): return false
	for frame: int in 4: await process_frame
	await _photo(prefix+"-behind")
	return check(piece.get("overlap",false) and int(piece.mat.get_shader_parameter("front_parts"))>0,"shader receives the occluded actor")


func _walk() -> bool:
	if not await _reach_door("gallery"): return false
	var piece: Dictionary = ui.foreground._pieces[ui.foreground._fronts.door.picture.id]
	ui.foreground.fade = true
	await _photo("gallery-local-fade")
	ui.foreground.fade = false
	ui._set_view(Vector2(384,220),Vector2i(384,216))
	if not await _hold(KEY_D): return false
	if not await _play(340): return false
	key(KEY_D,false)
	await _photo("gallery-wall")
	var x: float = ui.body_state(1).position.x
	if not check(x>707 and x<736 and not piece.get("overlap",false),"pilot passed behind column but stops at Play wall / %.2f" % x): return false
	if not await _hold(KEY_A): return false
	if not await _play(42): return false
	key(KEY_A,false)
	check(ui.body_state(1).position.x<x-4,"A moves away from the Play obstruction")
	ui._set_view(Vector2(200,220),Vector2i(384,216))
	for frame: int in 4: await process_frame
	_pressed(Vector2i(377,344))
	if not await _play(96): return false
	await _photo("gallery-open")
	return check(ui.foreground.state("door").phase=="gone" and _play_cell(377,370)==0 and loose()==0,"column releases sightline without changing Play")


func _physical(id: String, cells: int, mass: float) -> bool:
	var state: Dictionary = ui.foreground.state(id)
	if not check(state.phase=="physical","entered Play once / "+str(state)): return false
	var body: Dictionary = ctl.material.body_summary(state.body_id)
	var source_id: int = ui.foreground._fronts[id].picture.id
	if not check(not ui.foreground._pieces.has(source_id) and body.structural==cells and body.generation==state.generation and is_equal_approx(body.mass,mass),"one matching owner with authored mass for "+id): return false
	var count := loose()
	return check(not ctl.structures.release(id) and loose()==count,"no duplicate "+id)


func _front() -> bool:
	if not await _play(20): return false
	var floor_before := _timber(408,720)
	_pressed(Vector2i(690,107))
	if not await _play(43): return false
	await _photo("panel-cosmetic")
	if not await _play(65): return false
	check(ui.foreground.state("shutter").phase=="gone" and loose()==0 and _timber(408,720)==floor_before and ctl.gave==0,"cosmetic sheet never reaches the solver")
	_pressed(Vector2i(325,109))
	if not _physical("sign",576,1152.0): return false
	if not await _play(42): return false
	await _photo("panel-physical")
	if not check(loose()==1 and _bond("crane").active and _bond("sling").active,"scenic panel carries no bonds"): return false
	_pressed(Vector2i(457,78))
	if not check(not _bond("sling").active and ui.foreground.state("suspender").phase=="cosmetic","suspender retires support before visual fallout"): return false
	if not await _play(36): return false
	await _photo("panel-load")
	check(ui.foreground.state("suspender").body_id==0 and _play_cell(464,121)==0 and _bond("crane").active,"load released, no physical suspender")
	_pressed(Vector2i(608,80))
	if not _physical("gantry",1470,2940.0): return false
	if not check(not _bond("crane").active,"gantry constraint retired"): return false
	if not await _play(45): return false
	await _photo("gantry-air")
	check(_play_cell(616,121)==0 and _play_cell(128,121)!=0,"crane releases only its load")
	if not await _play(95): return false
	await _photo("gantry-landed")
	return check(events.any(func(row: Dictionary) -> bool: return row.kind=="impact" and row.x>560) and _timber(408,720)<floor_before,"real receiving floor impact under gantry")


func _trial_physical(id: String) -> bool:
	ctl.open_panel()
	var lab: Window = ctl._panel
	await process_frame
	lab.show_page("Author")
	lab.select("foreground",id)
	lab._physical.button_pressed = true
	if not check(lab.apply_draft(true),"physical trial / "+str(lab._notice.text)): return false
	lab.hide()
	for frame: int in 3: await process_frame
	return check(ui.foreground._fronts[id].source.physical and not ui.applied.structures.foreground.any(func(row: Dictionary) -> bool: return row.id==id and row.physical),"trial leaves saved start untouched")


func _entry() -> bool:
	# Same brass shutter, position, receiver and release timing as the
	# cosmetic control in _front. The only edit is the physical switch.
	if not await _trial_physical("shutter") or not await _play(20): return false
	var floor_before := _timber(408,720)
	_pressed(Vector2i(690,107))
	if not _physical("shutter",490,490.0): return false
	_impact_body = ui.foreground.state("shutter").body_id
	if not await _play(43): return false
	await _photo("shutter-physical")
	if not await _play(65): return false
	await _photo("shutter-impact")
	# A front strike may trigger secondary redistribution in the same turn.
	# Check the actual speed loss and damage, independent of the last event.
	check(not _contact.is_empty() and _timber(408,720)<floor_before and ctl.gave>0,"shutter alone strikes the receiving floor")
	# Give the doorway a physical release in a separate trial. The intact
	# pillar must still be traversable; a cut waits until the pilot leaves.
	if not await _reset() or not await _trial_physical("door") or not await _reach_door("entry"): return false
	_pressed(Vector2i(377,344))
	var state: Dictionary = ui.foreground.state("door")
	await _photo("entry-occupied")
	if not check(state.phase=="waiting" and state.body_id==0 and loose()==0,"wait for pilot to clear / "+str(state)): return false
	if not await _hold(KEY_D) or not await _play(42): return false
	key(KEY_D,false)
	await _photo("entry-clear")
	state = ui.foreground.state("door")
	return _physical("door",2240,2240.0) and check(state.entry_turn>state.release_turn and loose()==1,"one pillar enters after actor exits")


func exercise() -> bool:
	if mode in ["walk","all"]:
		if not await _walk(): return false
		if mode=="all" and not await _reset(): return false
	if mode in ["front","all"]:
		if not await _front(): return false
		if mode=="all" and not await _reset(): return false
	if mode in ["entry","all"]:
		if not await _entry(): return false
		if mode=="all" and not await _reset(): return false
	if mode in ["drop","all"]:
		if not await _drop(false): return false
		if mode=="all" and not await _reset(): return false
	if mode in ["weak","all","live"]:
		if not await _weak_start() or not await _drop(true): return false
		if mode!="live" and (not await _reset() or not await _drop(true,"-again")): return false
	return true
