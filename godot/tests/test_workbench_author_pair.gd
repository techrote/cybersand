extends "res://tests/test_workbench_session_lifetime.gd"

# Two processes share one fresh profile. Both use --pilot-by-instance.
# The second adds --reopen and continues editing the saved start.
const LABEL := "quay-author-pair"
const WITNESS := "user://quay-author-pair.json"
const MARK := Vector2i(380,120)
const FIRST := Vector2(464,192)
const SECOND := Vector2(568.75,192.25)
const THIRD := Vector2(382.25,192.5)


func tune(panel: Window, scale: float) -> bool:
	panel.tabs.current_tab = 3
	panel.tuning.mass_multiplier.value = scale
	panel._apply_tuning()
	if not await until(paused_publication,"tuning installed"): return false
	panel.refresh()
	return check(not panel._tuning_dirty and is_equal_approx(ui.actor(ui.applied,ui.selected_id()).options.mass_multiplier,scale),
		"applied tuning on inspected Scout / "+ui.message)


func duplicate_at(panel: Window, target: Vector2, id: int) -> bool:
	panel.tabs.current_tab = 0
	panel.placement_x.value = target.x
	panel.placement_y.value = target.y
	if not check(not panel._copy_button.disabled,"Duplicate at X/Y available while paused"): return false
	panel._copy_button.pressed.emit()
	if not await until(paused_publication,"copy installed"): return false
	panel.refresh()
	return check(ui.selected_id()==id and panel.instances.get_selected_id()==id and ui.applied.next_id==id+1
		and Vector2(panel.placement_x.value,panel.placement_y.value)==target
		and Setup.point(ui.actor(ui.applied,id).spawn)==target and ui.body_state(id).position.is_equal_approx(target),
		"inspector, authored spawn and live copy agree for #%d / " % id+ui.message)


func verify_pair() -> bool:
	if not check(ui.applied.actors.size()==4 and ui.applied.next_id==6 and ui.actor(ui.applied,4).is_empty()
		and ui.actor_observation(1).has("boat") and ui.actor_observation(3).has("pixelflyers")
		and ui.applied.edits.has([MARK.x,MARK.y,3,Setup.WOOD]),"mixed quay, retired #4 and brush stroke"): return false
	for spec: Array in [[2,FIRST,1.1],[5,SECOND,0.9]]:
		var actor: Dictionary = ui.actor(ui.applied,spec[0])
		var body: Dictionary = ui.body_state(spec[0])
		if not check(actor.get("model")==Tracked.ID and Setup.point(actor.spawn)==spec[1]
			and body.position.is_equal_approx(spec[1]) and is_equal_approx(actor.options.mass_multiplier,spec[2])
			and is_equal_approx(body.mass,Tracked.definition().parts[0].mass*spec[2]),
			"authored and physical position and mass for #%d" % spec[0]): return false
	var result: Dictionary = await ui.capture_batch_source(Rect2i(MARK-Vector2i.ONE,Vector2i(3,3)))
	var cells: PackedByteArray = result.get("config",{}).get("source_cells",PackedByteArray())
	if not check(result.ok and cells.size()==18,"read back the brush centre from native terrain"): return false
	for i: int in range(0,18,2):
		if not check(cells.decode_u16(i)==Setup.WOOD,"Wood at the authored marker"): return false
	return true


func drive(id: int, peer: int) -> bool:
	if not check(ui.pilot_instance(id) and ui.select_instance(peer) and ui._roster.get_selected_id()==id
		and ui.selected_id()==peer,"inspect #%d while piloting #%d" % [peer,id]): return false
	if host.paused and not ui.toggle_pause(): return false
	if not await advance("settle and rearm",70 if id==5 else 6): return false
	var session: Node = host.physical_actor_session
	var start: float = ui.body_state(id).position.x
	var idle: int = session.workbench_control(peer).accepted
	key(KEY_D,true)
	if not await advance("drive #%d" % id,72): return false
	key(KEY_D,false)
	var finish: float = ui.body_state(id).position.x
	evidence.append({"pilot":id,"inspected":peer,"from_x":start,"to_x":finish})
	return check(finish>start+3 and session.workbench_control(id).lease_remaining>0
		and session.workbench_control(peer).accepted==idle and session.workbench_control(peer).lease_remaining==0,
		"only the pilot receives drive commands")


func author() -> bool:
	if not check(not FileAccess.file_exists(saved_path) and not FileAccess.file_exists(WITNESS),"fresh profile"): return false
	if not check(ui.yard.create("twins"),"open Twin Scouts") or not await until(paused_publication,"quay"): return false
	ui._brush.value = 3
	if not check(ui.paint(MARK,Setup.WOOD),"mark the quay"): return false
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"brush acknowledged"): return false
	if not check(ui.select_instance(4) and ui.remove_selected(),"retire #4"): return false
	if not await until(paused_publication,"removal installed") or not ui.select_instance(2): return false
	ui.open_actor_composition()
	var panel: Window = ui._actor_panel
	if not await tune(panel,1.1) or not await duplicate_at(panel,SECOND,5): return false
	if not check(ui.pilot_id()==2 and ui.actor(ui.applied,5).options==ui.actor(ui.applied,2).options,
		"copy inherits applied tuning without taking control"): return false
	if not await tune(panel,0.9): return false
	panel._close_and_focus()
	if not await verify_pair() or not await drive(5,2): return false
	ui._name.text = LABEL
	if not check(ui.save_setup(),"save while #5 is moving / "+ui.message): return false
	var saved := {"phase":"saved","sha256":FileAccess.get_sha256(saved_path),"pid":OS.get_process_id(),
		"native":_native_sha256,"source":OS.get_environment("CYBERSAND_SOURCE_REVISION")}
	evidence.append(saved)
	var file := FileAccess.open(WITNESS,FileAccess.WRITE)
	if not check(file!=null and saved.sha256.length()==64,"new save and witness"): return false
	file.store_string(JSON.stringify(saved))
	file.close()
	return true


func reopen() -> bool:
	if not check(FileAccess.file_exists(WITNESS) and FileAccess.file_exists(saved_path),"writer's files"): return false
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	if not check(saved is Dictionary and int(saved.pid)!=OS.get_process_id() and saved.native==_native_sha256
		and saved.source==OS.get_environment("CYBERSAND_SOURCE_REVISION") and saved.sha256==FileAccess.get_sha256(saved_path),
		"same save and runtime in a new process"): return false
	evidence.append(saved)
	ui._name.text = LABEL
	if not check(ui.load_setup(),"reopen pair") or not await until(paused_publication,"loaded start"): return false
	# paint_version belongs to the file. Compare the entire transport and
	# the complete decoded recipe at their respective boundaries.
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(saved_path))
	if not check(disk is Dictionary and disk.get("paint_version")==Setup.PAINT_VERSION
		and JSON.parse_string(JSON.stringify(Setup.for_save(ui.applied),"",true,true))==disk,
		"exact versioned setup on disk"): return false
	if not check(ui.selected_id()==2 and ui.pilot_id()==2 and native_tick()==0 and physical_tick()==0
		and not ui.applied.has("paint_version") and Setup.read_named(LABEL).get("setup",{})==ui.applied,
		"saved inspection chooses the initial pilot and the entire recipe reopens"): return false
	for id: int in [2,5]:
		var control: Dictionary = host.physical_actor_session.workbench_control(id)
		if not check(control.lease_remaining==0 and control.accepted==0,"no drive state restored for #%d" % id): return false
	if not await verify_pair(): return false
	ui.workspace_layout.set_collapsed(false)
	ui.workspace_layout.tabs.current_tab = 1
	ui._set_view(Vector2(96,34),Vector2i(670,342))
	await capture("author-pair-reopened")
	if not await drive(5,2) or not await drive(2,5): return false
	if not ui.toggle_pause() or not await until(paused_publication,"paused after driving"): return false
	var retained: Vector2 = ui.body_state(5).position
	ui.open_actor_composition()
	if not await duplicate_at(ui._actor_panel,THIRD,6): return false
	ui._actor_panel._close_and_focus()
	return check(ui.pilot_id()==2 and ui.actor(ui.applied,6).options==ui.actor(ui.applied,5).options
		and Setup.point(ui.actor(ui.applied,5).spawn)==SECOND and ui.body_state(5).position.is_equal_approx(retained)
		and FileAccess.get_sha256(saved_path)==saved.sha256,"#6 copies #5 without moving it or rewriting the save")


func exercise() -> bool:
	var reader := "--reopen" in OS.get_cmdline_user_args()
	saved_path = Setup._path(LABEL)
	evidence.append({"operation":"reopen" if reader else "author","pid":OS.get_process_id()})
	if not await until(paused_publication,"initial inlet"): return false
	if reader: return await reopen()
	return await author()
