extends "res://tests/test_workbench_session_lifetime.gd"

# Two real Scouts travel along independent native piers. The first gate
# spans both lanes so the non-designated pilot can cross it first.
const SCOUT := "pixeltank_scout_virtual"
const COURSE := [
	{"label":"Lower lane","actor":1,"region":[112,126,32,238],"action":"mark","target":0},
	{"label":"Inspection","actor":0,"region":[186,305,44,59],"action":"pause","target":0},
	{"label":"Relay","actor":1,"region":[258,305,40,59],"action":"pilot","target":2},
	{"label":"Upper finish","actor":0,"region":[296,126,48,69],"action":"release","target":0},
]
var poses := {}


func exercise() -> bool:
	var doc := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(512,512))
	doc.edits.append([0,358,512,16,Setup.WALL])
	doc.edits.append([0,188,512,16,Setup.WALL])
	doc.actors.append(Setup.instance(SCOUT,1,Vector2(84,332)))
	doc.actors.append(Setup.instance(SCOUT,2,Vector2(72,162)))
	doc.selected = 2
	doc.next_id = 3
	if not check(ui.apply(doc),"install two-lane ground course / "+str(ui.message)): return false
	if not await until(paused_publication,"course installed"): return false
	if not check(not ui.applied.has("route_events") and ui.route.progress==0 and ui.route.receipts.is_empty(),
			"ordinary start has no course effects"): return false
	var before := identity()
	var staged := COURSE.duplicate(true)
	if not check(ui.route.replace(staged),"author paused course / "+str(ui.message)): return false
	staged[0].region[0] = 0
	check(ui.applied.route_events==COURSE and identity()==before,"authored route owns a copy and retains actors")
	if not check(refusals(),"invalid routes preserve the last good course"): return false
	if not check(ui.pilot_instance(2),"wrong Scout pilots first"): return false
	physics_frame.connect(sample_poses)
	var played := await play_course()
	physics_frame.disconnect(sample_poses)
	if not played: return false
	if not check(before==identity(),"marks, pause, relay and release preserve every body, World and space"): return false
	return await rearm()


func refusals() -> bool:
	var before := identity()
	var doc: Dictionary = ui.applied.duplicate(true)
	var long := COURSE.duplicate(true)
	while long.size()<=16: long.append(COURSE[0].duplicate(true))
	check(not ui.route.replace(long),"route beyond 16 entries refused")
	for field: Array in [[0,"actor",77],[0,"label",""],[0,"region",[510,0,3,1]],[0,"region",[0,0,0,20]],
			[0,"action","warp"],[0,"target",2],[2,"target",0],[2,"target",77]]:
		var bad := COURSE.duplicate(true)
		bad[field[0]][field[1]] = field[2]
		check(not ui.route.replace(bad),"refuse invalid event "+str(field))
	return doc==ui.applied and identity()==before and ui.route.receipts.is_empty() and ui.route.progress==0


func sample_poses() -> void:
	var tick := physical_tick()
	if tick<0 or poses.has(tick): return
	poses[tick] = [ui.body_state(1).position,ui.body_state(2).position]


func snapshot(label: String) -> void:
	sample_poses()
	var row := {"phase":label,"tick":physical_tick(),"native":native_tick(),"pilot":ui.pilot_id(),
		"progress":ui.route.progress,"status":ui.route.status(),"receipts":ui.route.receipts.duplicate(true),
		"positions":poses[physical_tick()],"message":str(ui.message)}
	evidence.append(row)
	print("WB_ROUTE ",JSON.stringify(row))


func crossed(slot: int, tick: int, region: Array) -> bool:
	if not poses.has(tick) or not poses.has(tick-1): return false
	var rect := Rect2(region[0],region[1],region[2],region[3])
	return not rect.has_point(poses[tick-1][slot]) and rect.has_point(poses[tick][slot])


func valid_receipt(index: int, id: int) -> bool:
	sample_poses()
	if ui.route.receipts.size()<=index: return false
	var receipt: Dictionary = ui.route.receipts[index]
	var row: Dictionary = COURSE[index]
	return receipt.accepted and receipt.actor==id and receipt.action==row.action and receipt.target==row.target \
		and int(receipt.tick)<=physical_tick() and crossed(id-1,receipt.tick,row.region)


func drive_until(label: String, predicate: Callable) -> bool:
	var start := physical_tick()
	key(KEY_D,true)
	var done := await until(func() -> bool:
		return predicate.call() or host.paused or physical_tick()-start>300 \
			or not host._workbench_frame_error.is_empty(),label)
	key(KEY_D,false)
	snapshot(label)
	return check(done and predicate.call() and host._workbench_frame_error.is_empty(),label+" / "+str(ui.message))


func play_course() -> bool:
	if not check(ui.toggle_pause(),"play relay"): return false
	if not await advance("both vehicles settle on native ground",54): return false
	check(not ui.route.replace([]) and not ui.route.reset() and ui.applied.route_events==COURSE,
		"running course cannot be edited or reset")
	if not await drive_until("wrong Scout passes mark",func() -> bool: return ui.body_state(2).position.x>=162.0): return false
	key(KEY_S,true)
	if not await advance("upper lane brake",45): return false
	key(KEY_S,false)
	var wrong_crossings := 0
	for tick: int in poses:
		if crossed(1,tick,COURSE[0].region): wrong_crossings += 1
	check(wrong_crossings==1 and ui.route.progress==0 and ui.route.receipts.is_empty(),
		"actual wrong-actor entry did not consume the event")
	if not check(ui.pilot_instance(1),"pilot the designated lower Scout"): return false
	if not await advance("neutral before lower lane",8): return false
	if not await drive_until("inspection",func() -> bool: return host.paused and ui.route.progress==2): return false
	if not await until(paused_publication,"route pause acknowledged"): return false
	if not check(valid_receipt(0,1) and valid_receipt(1,1) and ui.pilot_id()==1,
			"ordered mark and pause correspond to real successive accepted positions"): return false
	var frozen := [physical_tick(),native_tick()]
	var receipts: Array = ui.route.receipts.duplicate(true)
	for frame: int in 8: await process_frame
	check(frozen==[physical_tick(),native_tick()] and receipts==ui.route.receipts,
		"paused presentation cannot advance clocks or replay an event")
	await capture("relay-inspection")
	if not check(ui.toggle_pause(),"continue from inspection"): return false
	if not await advance("restart lower lane",5): return false
	if not await drive_until("relay",func() -> bool: return ui.pilot_id()==2 and ui.route.progress==3): return false
	if not check(valid_receipt(2,1) and host.physical_actor_session.workbench_control(1).lease_remaining==0,
			"actual relay revokes the first driver's command"): return false
	if not await advance("new driver rearms",9): return false
	if not await drive_until("finish",func() -> bool: return ui.pilot_id()==0 and ui.route.progress==4): return false
	if not check(valid_receipt(3,2) and ui.route.receipts.size()==4 and ui.pilot_slot<0 \
			and host.physical_actor_session.workbench_control(2).lease_remaining==0,
			"finish releases the actual second driver exactly once"): return false
	if not await advance("coast through finish after release",18): return false
	if not check(ui.toggle_pause(),"pause for review"): return false
	if not await until(paused_publication,"course complete"): return false
	snapshot("complete")
	await capture("relay-finish")
	return check(ui.route.progress==4 and ui.route.receipts.size()==4,"no repeated finish")


func rearm() -> bool:
	var before := identity()
	var receipts: Array = ui.route.receipts.duplicate(true)
	if not check(ui.select_instance(2) and not ui.remove_selected() and ui.actor(ui.applied,2).model==SCOUT \
			and ui.route.receipts==receipts and identity()==before,
			"referenced relay target cannot be retired / "+str(ui.message)): return false
	if not check(ui.route.reset() and ui.route.progress==0 and ui.route.receipts.is_empty() \
			and ui.applied.route_events==COURSE and identity()==before,"reset only clears course history"): return false
	if not check(ui.pilot_instance(1),"reacquire lower Scout"): return false
	# Authored placement replaces the physical graph. Entering the first
	# gate by editor repositioning must not count as driving across it.
	if not check(ui.actor_interaction.place_exact(1,Vector2(127,333),0.0),"place inside mark / "+str(ui.message)): return false
	if not await until(paused_publication,"placed owner acknowledged"): return false
	if not check(identity()!=before and ui.applied.route_events==COURSE and ui.pilot_id()==1,
			"course kept on the new actor owner"): return false
	if not check(ui.toggle_pause(),"play from inside mark"): return false
	if not await advance("settle inside new start",45): return false
	if not check(ui.toggle_pause(),"pause inside mark"): return false
	if not await until(paused_publication,"rearmed pause"): return false
	var pos: Vector2 = ui.body_state(1).position
	evidence.append({"phase":"repositioned","position":pos,"tick":physical_tick(),"pilot":ui.pilot_id(),
		"progress":ui.route.progress,"receipts":ui.route.receipts.duplicate(true)})
	check(Rect2(112,126,32,238).has_point(pos) and ui.route.progress==0 and ui.route.receipts.is_empty(),
		"placement and stale pre-replacement poses cannot count as a crossing")
	if not check(ui.route.replace([]) and not ui.applied.has("route_events"),"remove authored events"): return false
	if not check(ui.select_instance(2) and ui.remove_selected(),"unreferenced Scout can retire"): return false
	if not await until(paused_publication,"roster acknowledged"): return false
	return check(ui.applied.actors.size()==1 and ui.actor(ui.applied,2).is_empty() and ui.route.progress==0 \
		and ui.route.receipts.is_empty(),"no events leaked into the reduced roster")
