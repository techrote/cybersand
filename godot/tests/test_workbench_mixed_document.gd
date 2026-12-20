extends "res://tests/test_workbench_session_lifetime.gd"

# Run twice in the same fresh, isolated profile. Append -- --reopen on the
# second launch, using a different CYBERSAND_PIXELBOATS_OUTPUT for each.
# The witness belongs to this test. Neither launch replaces an existing save.
const LABEL := "mixed-phase5"
const WITNESS := "user://mixed-phase5-receipt.json"
const EXCAVATOR := "pixeltank_excavator_virtual"
const SPAWN := Vector2(320.25,170.5)
const COPY := Vector2(483.75,170.5)
const AIR := Vector2(413,96)
const FRICTION := 0.4
const TIMBER := Rect2i(620,144,32,8)


func exercise() -> bool:
	var reopen := "--reopen" in OS.get_cmdline_user_args()
	saved_path = Setup._path(LABEL)
	evidence.append({"operation":"reopen" if reopen else "author","pid":OS.get_process_id(),
		"path":ProjectSettings.globalize_path(saved_path)})
	if not await until(paused_publication,"initial inlet at rest"): return false
	if reopen: return await reopen_start()
	if not check(not FileAccess.file_exists(saved_path) and not FileAccess.file_exists(WITNESS),
			"refuse to overwrite an existing test profile"): return false
	if not await compose(): return false
	if not await verify_start("authored"): return false
	if not check(ui.pilot_instance(1),"return controls to Inlet Runner"): return false
	ui._name.text = LABEL
	if not check(ui.save_setup(),"Save start / "+str(ui.message)): return false
	var parsed := Setup.read_named(LABEL)
	if not check(parsed.has("setup") and valid_recipe(parsed.setup),
			"named setup round-trips / "+str(parsed.get("error",""))): return false
	var receipt := {"phase":"saved","sha256":FileAccess.get_sha256(saved_path),
		"pid":OS.get_process_id(),"native":_native_sha256,"source":OS.get_environment("CYBERSAND_SOURCE_REVISION")}
	evidence.append(receipt)
	if not check(receipt.sha256.length()==64 and not FileAccess.file_exists(WITNESS),
			"new named save and unused witness path"): return false
	var file := FileAccess.open(WITNESS,FileAccess.WRITE)
	if not check(file!=null,"open test witness"): return false
	file.store_string(JSON.stringify(receipt))
	file.close()
	return check(FileAccess.file_exists(WITNESS),"saved digest for fresh-process comparison")


func compose() -> bool:
	var start: Dictionary = ui.applied.duplicate(true)
	start.pixelboats = Config.with_sea(start.pixelboats,"harbour")
	start.pixelboats.enabled = false
	start.edits.append([230,214,538,6,1])
	start.edits.append([620,144,32,8,Setup.WOOD])
	start.sandbox_capacity = Setup.SandboxCapacity.defaults()
	start.sandbox_capacity.logical_limit = 4
	if not check(ui.apply(start),"inlet with dry shelf and unsupported timber / "+str(ui.message)): return false
	if not await until(paused_publication,"inlet installed"): return false
	if not check(ui.place(EXCAVATOR,SPAWN),"place excavator / "+str(ui.message)): return false
	if not await until(paused_publication,"excavator installed"): return false
	if not check(ui.pilot_instance(2),"pilot excavator"): return false
	ui.open_actor_composition()
	var panel: Window = ui._actor_panel
	if not check(is_instance_valid(panel) and panel.track_trial.visible and panel.support_friction.visible,
			"virtual travel kit and support friction available together"): return false
	panel.track_trial.button_pressed = true
	panel.support_friction.value = FRICTION
	panel._apply_tuning()
	panel.hide()
	if not await until(paused_publication,"applied physical tuning"): return false
	if not check(tuned(2) and ui.selected_id()==2 and ui.pilot_id()==2,
			"tuned deployed rig and retained pilot / "+str(ui.message)): return false
	var before := identity()
	var doc: Dictionary = ui.applied.duplicate(true)
	check(not ui.duplicate_selected(SPAWN) and "overlap" in ui.message and identity()==before and ui.applied==doc,
		"reject copy over original without consuming ID / "+str(ui.message))
	check(not ui.duplicate_selected(Vector2(INF,0)) and ui.applied==doc and identity()==before,
		"reject non-finite duplicate position")
	if not check(ui.duplicate_selected(COPY),"duplicate to dry berth / "+str(ui.message)): return false
	if not await until(paused_publication,"duplicate installed"): return false
	var original: Dictionary = ui.actor(ui.applied,2)
	var copy: Dictionary = ui.actor(ui.applied,3)
	if not check(ui.selected_id()==3 and ui.pilot_id()==2 and ui.applied.next_id==4 and tuned(3) \
			and Setup.point(copy.spawn)==COPY and Setup.point(original.spawn)==SPAWN \
			and copy.options==original.options and not is_same(copy.options,original.options) \
			and Catalog.control_for(copy)==Catalog.control_for(original),
			"new selected rig copies settings without borrowing the pilot / "+str(ui.message)): return false
	evidence.append({"phase":"duplicate","pilot":ui.pilot_id(),"copy":copy.duplicate(true)})
	if not check(ui.place(WISP,AIR),"place Wisp / "+str(ui.message)): return false
	if not await until(paused_publication,"four actors installed"): return false
	if not check(ui.select_instance(3) and ui.applied.actors.size()==4,"inspect copy"): return false
	before = identity()
	doc = ui.applied.duplicate(true)
	check(not ui.duplicate_selected(Vector2(150,110)) and "logical limit" in ui.message \
			and ui.applied==doc and identity()==before,"refuse over-budget copy / "+str(ui.message))
	if not check(ui.remove_selected(),"remove only the duplicate"): return false
	if not await until(paused_publication,"removal acknowledged after aircraft fence"): return false
	return reject_invalid()


func reject_invalid() -> bool:
	var before := identity()
	var doc: Dictionary = ui.applied.duplicate(true)
	var pilot: int = ui.pilot_id()
	check(not ui.select_instance(3) and not ui.pilot_instance(3) and ui.pilot_id()==pilot \
			and host.physical_actor_session.slot_for_instance(3)<0,"retired ID cannot select or pilot a reused slot")
	for edge: float in [0.0,1.0]:
		var valid := doc.duplicate(true)
		ui.actor(valid,2).options.support_friction = edge
		check(Setup.validate(valid).is_empty(),"inclusive support friction bound "+str(edge))
	for row: Array in [[2,"support_friction",-0.01],[2,"support_friction",1.01],[2,"support_friction",NAN],
			[2,"support_friction","0.4"],[1,"support_friction",0.4],[2,"track_trial",1],[4,"track_trial",true]]:
		var bad := doc.duplicate(true)
		ui.actor(bad,row[0]).options[row[1]] = row[2]
		var reason := Setup.validate(bad)
		if not check(not reason.is_empty() and not ui.apply(bad) and reason in ui.message and identity()==before,
				"invalid option "+str(row)+" / "+str(ui.message)): return false
	var stale := doc.duplicate(true)
	ui.actor(stale,2).hash = "obsolete"
	check(not ui.apply(stale) and "Definition changed" in ui.message,"reject stale physical definition")
	var small := doc.duplicate(true)
	small.sandbox_capacity.body_limit = 1
	check(not ui.apply(small) and "configured budgets" in ui.message,"reject insufficient body budget")
	return check(ui.applied==doc and identity()==before and host.paused and ui.pilot_id()==pilot,
		"all rejected edits leave the live World, actor IDs, pilot and document untouched")


func valid_recipe(doc: Dictionary) -> bool:
	if Setup.extent_of(doc)!=Vector2i(768,512) or doc.actors.size()!=3 or doc.next_id!=5 \
			or doc.sandbox_capacity.logical_limit!=4 or doc.pixelboats.solver!="wave" or doc.pixelboats.enabled: return false
	for spec: Array in [[1,Config.MODEL],[2,EXCAVATOR],[4,WISP]]:
		var actor: Dictionary = ui.actor(doc,spec[0])
		if actor.get("model")!=spec[1] or actor.get("hash")!=Catalog.definition_hash(spec[1]): return false
	var track: Dictionary = ui.actor(doc,2)
	return Setup.point(track.spawn)==SPAWN and Setup.point(ui.actor(doc,4).spawn)==AIR \
		and track.options.get("track_trial",false) and is_equal_approx(track.options.get("support_friction",-1.0),FRICTION) \
		and doc.edits.has([230,214,538,6,1]) and doc.edits.has([620,144,32,8,Setup.WOOD])


func tuned(id: int) -> bool:
	var session: Node = host.physical_actor_session
	var slot: int = session.slot_for_instance(id)
	if slot<0 or ui.actor(ui.applied,id).get("model")!=EXCAVATOR: return false
	var rig: Node = session._rigs[slot]
	var gear: Dictionary = rig._equipment.refresh_observation()
	return rig._vehicle._trial_enabled and is_equal_approx(gear.support_friction,FRICTION) and gear.bucket_cells==0


func verify_start(label: String) -> bool:
	if not check(valid_recipe(ui.applied) and tuned(2) and not host.workbench_mechanical_active(),
			label+" / applied tuned rig, stable IDs, material recipe and Structures off"): return false
	var before := identity()
	var result: Dictionary = await ui.capture_batch_source(TIMBER)
	var cells: PackedByteArray = result.get("config",{}).get("source_cells",PackedByteArray())
	if not check(result.ok and cells.size()==TIMBER.get_area()*2,
			label+" / stored timber readback "+str(result.get("reason",""))): return false
	var wood := 0
	for i: int in range(0,cells.size(),2):
		if cells.decode_u16(i)==Setup.WOOD: wood += 1
	check(wood==256,label+" / native timber exact before enabling Structures")
	for id: int in [1,2,4]:
		if not check(ui.pilot_instance(id) and ui.pilot_id()==id and ui.pilot_slot==host.physical_actor_session.slot_for_instance(id),
				label+" / take controls #"+str(id)): return false
		ui.release_pilot()
		check(ui.pilot_id()==0 and ui.pilot_slot<0 and host.physical_actor_session.workbench_control(id).lease_remaining==0,
			label+" / release controls #"+str(id))
	evidence.append({"phase":label,"wood_cells":wood,"owner":before,"ids":[1,2,4],
		"tool_options":ui.actor(ui.applied,2).options.duplicate(true),"tick":native_tick()})
	await capture(label)
	return check(identity()==before,label+" / no hidden roster replacement")


func reopen_start() -> bool:
	if not check(FileAccess.file_exists(saved_path) and FileAccess.file_exists(WITNESS),"prior save and witness exist"): return false
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	if not check(saved is Dictionary and int(saved.pid)!=OS.get_process_id() and saved.native==_native_sha256 \
			and saved.source==OS.get_environment("CYBERSAND_SOURCE_REVISION") and saved.sha256==FileAccess.get_sha256(saved_path),
			"same unmodified document and runtime in another process"): return false
	evidence.append(saved)
	ui._name.text = LABEL
	if not check(ui.load_setup(),"load saved start / "+str(ui.message)): return false
	if not await until(paused_publication,"restored authored start"): return false
	if not check(ui.pilot_id()==1 and ui.selected_id()==1 and native_tick()==0,
			"restored selection and eligible pilot on a fresh World"): return false
	if not await verify_start("reopened"): return false
	if not await activate_structures(): return false
	return check(FileAccess.get_sha256(saved_path)==saved.sha256,"play leaves the original authored file untouched")


func timber_receipt(controller: Node) -> Dictionary:
	var frame: Dictionary = controller.material.frame()
	var row := {"tick":int(frame.get("tick",-1)),"pieces":0,"cells":0}
	for shard: Dictionary in frame.get("shards",[]):
		if not shard.get("owns_inventory",false) or not shard.get("has_body",false): continue
		if absf(float(shard.position_x)-619.0)>4.0: continue
		var bodies: Dictionary = controller.material._owner._material_bodies
		if not bodies.has(shard.id): continue
		var body: RigidBody2D = bodies[shard.id].node
		row.pieces += 1
		row.cells += shard.materials.count(Setup.WOOD)
		row["rid"] = body.get_rid().get_id()
		row["space"] = PhysicsServer2D.body_get_space(body.get_rid()).get_id()
		row["y"] = float(shard.position_y)
		row["serial"] = int(shard.pose_serial)
	return row


func activate_structures() -> bool:
	if not check(ui.step_once(),"prime native frontier with one Step"): return false
	if not await until(paused_publication,"one Step published"): return false
	var before := identity()
	var tick := physical_tick()
	host.open_workbench_mechanics()
	var controller: Node = host.workbench_mechanics
	controller._panel.hide()
	check(not controller._mixed.button_pressed,"shared lease requires explicit activation after reopen")
	controller._mixed.button_pressed = true
	var admission: Dictionary = controller.enable()
	if not check(admission.get("accepted",false) and controller.active() and identity()==before,
			"share restored actor space / "+str(admission.get("reason",""))+" / "+str(controller.fault)): return false
	var start := timber_receipt(controller)
	evidence.append({"phase":"activate","timber":start})
	if not check(start.pieces==1 and start.cells==256 and start.space==before.space,
			"one Wood owner in actor space"): return false
	await process_frame
	if not check(ui.toggle_pause(),"Play restored mixed document"): return false
	if not await until(func() -> bool:
		return physical_tick()>=tick+40 or host.paused or not controller.active(),"shared progression"): return false
	if not check(controller.active() and not host.paused and ui.toggle_pause(),
			"pause after shared play / "+str(controller.fault)): return false
	if not await until(func() -> bool: return native_tick()==physical_tick() and host.latest_snapshot.paused,
			"paused publication caught up to accepted motion"): return false
	var end := timber_receipt(controller)
	evidence.append({"phase":"played","timber":end,"intervals":controller.completed_intervals,
		"segments":controller.completed_segments,"native":native_tick(),"physical":physical_tick()})
	await capture("shared")
	return check(identity()==before and end.pieces==1 and end.cells==256 and end.rid==start.rid \
		and end.space==before.space and end.y>start.y and end.serial>start.serial and end.tick==native_tick() \
		and end.tick-start.tick==controller.completed_intervals and physical_tick()-tick==controller.completed_intervals,
		"real timber descent, all cells, one World and common elapsed physics intervals")
