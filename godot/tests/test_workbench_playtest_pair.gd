extends "res://tests/test_workbench_course_studio.gd"

# One private profile, two real processes. Start with Dispatch · Air mail's
# physical cast and terrain. Only the writer opens the author's yard.
const Port = preload("res://scripts/workbench_tideworks.gd")
const LABEL := "dawn-post"
const WITNESS := "user://dawn-post-writer.json"
const ORDERS := [
	{"label":"Let Wisp settle on the deck","actor":4,"region":[580,208,132,112],"action":"board","target":3},
	{"label":"Hold W to deliver the dawn post","actor":3,"region":[676,212,104,108],"action":"carry","target":4}
]


func author() -> bool:
	if not check(not FileAccess.file_exists(saved_path) and not FileAccess.file_exists(WITNESS),"fresh profile"): return false
	if not check(ui.yard.create("airmail"),"Open Dispatch · Air mail") or not await until(paused_publication,"east deck"): return false
	var owner := identity()
	if not check(ui.route.design(),"Open Course"): return false
	await process_frame
	await process_frame
	var d: Control = ui.scene_composer.designer
	if not check(d.events.item_count==2 and d.delete_event() and d.delete_event() and not ui.applied.has(Setup.ROUTE_EVENTS),
		"clear both original stages through Studio"): return false
	for order: Dictionary in ORDERS:
		if not check(d.new_step(),"arm a new step"): return false
		var box: Array = order.region
		var start := Vector2i(box[0],box[1])
		draw_zone(start,start+Vector2i(box[2],box[3])-Vector2i.ONE)
		d.label_field.text = order.label
		pick(d.action,Setup.ROUTE_ACTIONS.find(order.action),true)
		pick(d.actor,order.actor)
		pick(d.target,order.target)
		if not check(d.region==box and d.submit(),"author %s · %s · %s" % [order.action,d.region,d.feedback.text]): return false
	if not check(ui.applied.route_events==ORDERS and identity()==owner and ui.selected_id()==4 and physical_tick()==0,
		"two custom zones and no change to physical ownership"): return false
	await capture("custom-airmail")
	ui._name.text = LABEL
	if not check(ui.save_setup(),"save authored course · "+str(ui.message)): return false
	var receipt := {"phase":"saved","sha256":FileAccess.get_sha256(saved_path),"pid":OS.get_process_id(),
		"native":_native_sha256,"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"course":ORDERS}
	var file := FileAccess.open(WITNESS,FileAccess.WRITE)
	if not check(file!=null and receipt.sha256.length()==64,"save digest and writer witness"): return false
	file.store_string(JSON.stringify(receipt))
	file.close()
	evidence.append(receipt)
	return true


func _stage(count: int, limit: int) -> bool:
	var end := physical_tick()+limit
	if not await until(func() -> bool: return ui.route.progress>=count or host.paused or physical_tick()>=end,"order %d" % count): return false
	evidence.append({"stage":count,"native_tick":native_tick(),"physical_tick":physical_tick(),"pilot":ui.pilot_id(),
		"status":ui.route.status(),"receipts":ui.route.receipts.duplicate(true)})
	if not check(ui.route.progress==count and ui.route.receipts.size()==count,"complete order %d · %s" % [count,ui.route.status()]): return false
	var row: Dictionary = ui.route.receipts.back()
	var order: Dictionary = ORDERS[count-1]
	var box: Array = order.region
	var area := Rect2(box[0],box[1],box[2],box[3])
	return check(row.accepted and row.evidence.accepted and row.evidence.upward>0 and row.epoch==host.physical_actor_session.epoch
		and row.action==order.action and row.label==order.label and row.actor==order.actor and row.target==order.target
		and area.has_point(row.position) and area.has_point(row.target_position),"both accepted roots and real deck support · "+order.label)


func reopen() -> bool:
	if not check(FileAccess.file_exists(WITNESS) and FileAccess.file_exists(saved_path),"writer's files"): return false
	var receipt: Variant = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	if not check(receipt is Dictionary and int(receipt.pid)!=OS.get_process_id() and receipt.native==_native_sha256
		and receipt.source==OS.get_environment("CYBERSAND_SOURCE_REVISION") and receipt.sha256==FileAccess.get_sha256(saved_path),
		"new process, identical source, runtime and save"): return false
	evidence.append(receipt)
	ui._name.text = LABEL
	if not check(ui.load_setup(),"load dawn-post") or not await until(paused_publication,"fresh course"): return false
	# paint_version belongs to the file. Compare the entire transport and
	# the complete decoded recipe at their respective boundaries.
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(saved_path))
	if not check(disk is Dictionary and disk.get("paint_version")==Setup.PAINT_VERSION
		and JSON.parse_string(JSON.stringify(Setup.for_save(ui.applied),"",true,true))==disk,
		"exact versioned setup on disk"): return false
	if not check(not ui.applied.has("paint_version") and Setup.read_named(LABEL).get("setup",{})==ui.applied
		and ui.applied.route_events==ORDERS and ui.pilot_id()==4 and ui.selected_id()==4
		and native_tick()==0 and physical_tick()==0 and ui.route.progress==0 and ui.route.receipts.is_empty(),
		"complete authored recipe reopened before any step, with Wisp selected and no credited progress"): return false
	var owner := identity()
	ui.workspace_layout.open_scene(true)
	ui.set_camera(0)
	ui._set_view(Vector2(Port.EAST.position),Port.EAST.size)
	ui.route.show_progress()
	await process_frame
	if not ui.toggle_pause() or not await _stage(1,220): return false
	var board: Dictionary = ui.route.receipts[0]
	if not check(board.evidence.bearing_steps==10 and board.evidence.slide<=1 and ui.pilot_id()==3,
		"unpowered landing and automatic handoff to #3"): return false
	if not await advance("Helm",6): return false
	key(KEY_W,true)
	var delivered := await _stage(2,320)
	key(KEY_W,false)
	if not delivered or not await until(paused_publication,"automatic arrival pause"): return false
	await capture("custom-delivery")
	var carry: Dictionary = ui.route.receipts[1].evidence
	return check(carry.first_step>board.tick and carry.coverage>=0.85 and carry.bearing_steps>=24 and carry.travel>=8.0
		and carry.dx>0 and carry.peer_dx>0 and identity()==owner and FileAccess.get_sha256(saved_path)==receipt.sha256,
		"new bearing window and shared travel east, same owner and unchanged authored save")


func exercise() -> bool:
	var reader := "--reopen" in OS.get_cmdline_user_args()
	saved_path = Setup._path(LABEL)
	evidence.append({"operation":"reopen" if reader else "author","pid":OS.get_process_id()})
	if not await until(paused_publication,"initial inlet"): return false
	if reader: return await reopen()
	return await author()
