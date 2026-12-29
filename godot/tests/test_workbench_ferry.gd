extends "res://tests/test_workbench_session_lifetime.gd"

# Same authored start, elapsed physical ticks and passive vessel in both
# arms. Only the second arm presses drive and the brake latch.
const Ferry = preload("res://scripts/workbench_ferry.gd")
const DRIVE := 60
const FINISH := 420
const WINDOW := 90
const BRAKE_BEFORE_CENTRE := 10.0
var recording := false
var current := {}
var hull: RigidBody2D
var chassis: RigidBody2D
var platform: Node
var vehicle: Node
var keel := Vector2.ZERO
var dt := 0.0


func exercise() -> bool:
	var doc := Ferry.build(ui.applied.liquid_policy)
	if not check(Setup.validate(doc).is_empty(),"ferry authored start / "+Setup.validate(doc)): return false
	# Lowest point of the real keel at amidships relative to the initial
	# water datum. Actual native wetted area is measured separately.
	for rect: Dictionary in Boat.definition(&"pixelboat_platform").parts[0].collision_rects:
		if absf(rect.center.x)<rect.size.x*0.5: keel.y = rect.center.y+rect.size.y*0.5
	if not check(keel.y>0.0,"catalogue keel found"): return false
	physics_frame.connect(_observe)
	var trials: Array[Dictionary] = []
	for boarding: bool in [false,true]:
		current = {"arm":"board" if boarding else "pier","boarding":boarding,"rows":[],"last":0,
			"latch":-1,"drive":-1,"first_contact":-1,"missing":0,"problem":""}
		var ok := await run_arm(doc.duplicate(true))
		recording = false
		key(KEY_H,false)
		release_keys()
		var summary := summarize()
		summary["complete"] = ok
		trials.append(summary)
		evidence.append(summary)
		print("WB_FERRY ",JSON.stringify(summary))
		if not output.is_empty():
			var file := FileAccess.open(output.path_join("ferry-"+str(current.arm)+".json"),FileAccess.WRITE)
			if check(file!=null,"open ferry trace"):
				file.store_string(JSON.stringify(current,"",true,true))
				file.close()
		if not ok: break
	physics_frame.disconnect(_observe)
	if trials.size()!=2 or not trials[1].complete: return false
	var empty := trials[0]
	var loaded := trials[1]
	if not check(empty.samples==WINDOW and loaded.samples==WINDOW and empty.missing==0 and loaded.missing==0,
			"matched final physical ticks, no skipped steps"): return false
	check(empty.initial.water_cells==loaded.initial.water_cells and empty.initial.water_cells>0 \
			and empty.initial.external_quanta==loaded.initial.external_quanta and empty.at_drive==loaded.at_drive,
		"identical initial Water and matched hull state before drive")
	check(empty.deck_ticks==0 and empty.drive<0 and empty.far_x<Ferry.PIER_END and empty.static_ticks==WINDOW,
		"unloaded control stays on the pier")
	check(loaded.first_contact>DRIVE and loaded.latch>loaded.first_contact and loaded.last_pose.latched,
		"ordinary drive then brake latch on the deck")
	check(loaded.deck_ticks==WINDOW and loaded.away_ticks==WINDOW and loaded.static_ticks==0 \
			and loaded.other_ticks==0 and loaded.deck_impulse_y>0,
		"Scout clear of the pier and sustained downward suspension reaction on the real hull")
	check(absf(loaded.deck_impulse_y-loaded.scout_weight_impulse)<loaded.scout_weight_impulse*0.2,
		"mean deck reaction within 20 percent of Scout weight over the final 90 accepted steps")
	check(loaded.mean_wet_area>empty.mean_wet_area and loaded.mean_draft>empty.mean_draft,
		"greater late-window wetted area and deeper keel than unboarded control")
	if not check(ui.pilot_instance(1),"transfer controls to the ferry"): return false
	var before: Vector2 = ui.body_state(1).position
	var load_before: Vector2 = ui.body_state(2).position
	if not ui.toggle_pause(): return false
	key(KEY_W,true)
	var crossed := await advance("carry",140)
	key(KEY_W,false)
	if not crossed or not ui.toggle_pause() or not await until(paused_publication,"moored"): return false
	var dx: Vector2 = ui.body_state(1).position - before
	var load_dx: Vector2 = ui.body_state(2).position - load_before
	evidence.append({"sail":dx,"load":load_dx,"support":supports(),"tick":physical_tick()})
	print("SAIL ",evidence.back())
	await capture("ferry-carry")
	if not check(dx.x>4 and load_dx.x>3 and absf(load_dx.x-dx.x)<12 and current.owner==identity(),
		"powered platform carries the original Scout after pilot handoff"): return false

	return true


func inventory(label: String) -> Dictionary:
	var tick := native_tick()
	var reply: Dictionary = await ui.capture_batch_source(Rect2i(Vector2i.ZERO,Ferry.EXTENT))
	var plane: PackedByteArray = reply.get("config",{}).get("source_cells",PackedByteArray())
	if not check(reply.ok and plane.size()==Ferry.EXTENT.x*Ferry.EXTENT.y*2 and native_tick()==tick,
			label+" / native readback "+str(reply.get("reason",""))): return {}
	var water := 0
	var deck := 0
	for i: int in range(0,plane.size(),2):
		var id := plane.decode_u16(i)
		if id==Setup.WATER: water += 1
		elif id==Setup.WOOD: deck += 1
	var lab: Dictionary = host.latest_snapshot.lab_context
	var owned := 0
	for row: Dictionary in lab.get("workbench_gcr",{}).get("rows",[]):
		owned += int(row.get("flooding",{}).get("quantity",0))
	return {"native":tick,"physical":physical_tick(),"water_cells":water,"wood_cells":deck,
		"external_quanta":int(lab.get("wave_flow",{}).get("water_quantity",-1)),"compartment_quanta":owned}


func run_arm(doc: Dictionary) -> bool:
	if not check(ui.apply(doc),"apply ferry / "+str(ui.message)): return false
	if not await until(paused_publication,"ferry installed"): return false
	if not check(ui.pilot_instance(2) and ui.tracked_pilot() and physical_tick()==0,
			"start with Scout controls and stationary clock"): return false
	var session: Node = host.physical_actor_session
	platform = session._rigs[session.slot_for_instance(1)]
	var tracks: Node = session._rigs[session.slot_for_instance(2)]
	vehicle = tracks._vehicle
	hull = platform.bodies()[0]
	chassis = tracks.bodies()[0]
	dt = session.bridge.fixed_delta()
	current["owner"] = identity()
	current["hull_rid"] = hull.get_rid().get_id()
	current["chassis_rid"] = chassis.get_rid().get_id()
	current["hull_node"] = hull.get_instance_id()
	current["dt"] = dt
	current["weight"] = chassis.mass*float(vehicle.definition.gravity)
	current["initial"] = await inventory("start")
	if current.initial.is_empty(): return false
	if not check(current.initial.wood_cells>0 and current.initial.water_cells>0 and session.watch_contacts(),
			"native timber and Water, contact observation enabled"): return false
	if not check(ui.toggle_pause(),"Play ferry / "+str(ui.message)): return false
	recording = true
	var start := Time.get_ticks_usec()
	var finished := await until(func() -> bool:
		return current.last>=FINISH or host.paused or not host._workbench_frame_error.is_empty() \
			or not current.problem.is_empty(),"ferry / "+str(current.arm))
	recording = false
	current["elapsed_us"] = Time.get_ticks_usec()-start
	current["collisions"] = session.contact_receipts()
	current["truncated"] = session.contacts_truncated()
	if not check(finished and current.last==FINISH and current.problem.is_empty() and not current.truncated,
			"accepted steps / "+str(current.problem)+" / "+str(host._workbench_frame_error)): return false
	if not check(ui.toggle_pause(),"Pause ferry"): return false
	if not await until(paused_publication,"ferry worker settled"): return false
	current["end"] = await inventory("end")
	if current.end.is_empty(): return false
	check(current.initial.wood_cells==current.end.wood_cells and current.end.water_cells>0 and current.end.native>0,
		"timber preserved, Water still present, native clock progressed")
	check(current.initial.external_quanta>0 and current.initial.external_quanta+current.initial.compartment_quanta \
			==current.end.external_quanta+current.end.compartment_quanta,
		"native Water quantity preserved across hull displacement and fractional fills")
	await capture("ferry-"+str(current.arm))
	return check(current.owner==identity() and host._workbench_frame_error.is_empty(),"unchanged actor RIDs and World")


func _observe() -> void:
	if not recording: return
	var tick := physical_tick()
	if tick<=current.last or tick>FINISH: return
	current.missing += tick-current.last-1
	current.last = tick
	var boat := PhysicsServer2D.body_get_direct_state(hull.get_rid())
	var scout := PhysicsServer2D.body_get_direct_state(chassis.get_rid())
	if boat==null or scout==null:
		current.problem = "missing physical state at "+str(tick)
		return
	var a := boat.transform.origin
	var b := scout.transform.origin
	var hydro: Dictionary = platform._hydro_observation
	var support := supports()
	var x := (boat.transform.affine_inverse()*b).x
	var row := {"tick":tick,"native":native_tick(),"manual":host.physical_actor_session.bridge.manual_step_count(),
		"boat":[a.x,a.y,boat.transform.get_rotation(),boat.linear_velocity.x,boat.linear_velocity.y,boat.angular_velocity],
		"scout":[b.x,b.y,scout.transform.get_rotation(),scout.linear_velocity.x,scout.linear_velocity.y,scout.angular_velocity],
		"relative_x":x,"datum_draft":(boat.transform*keel).y-Ferry.WATERLINE,
		"wet_area":float(hydro.get("wet_area",0.0)),"buoyancy_y":Vector2(hydro.get("buoyancy_impulse",Vector2.ZERO)).y,
		"latched":vehicle.brake_latched,"support":support}
	current.rows.append(row)
	if tick==DRIVE: current["at_drive"] = row.boat
	if row.manual!=tick: current.problem = "Rapier and physical step mismatch at "+str(tick)
	if support.deck>0 and current.first_contact<0: current.first_contact = tick
	if not current.boarding: return
	if tick==DRIVE:
		current.drive = tick
		key(KEY_D,true)
	if tick>DRIVE and current.latch<0 and x>=-BRAKE_BEFORE_CENTRE:
		current.latch = tick
		key(KEY_D,false)
		key(KEY_H,true)
	if current.latch>=0 and tick==current.latch+8: key(KEY_H,false)


func supports() -> Dictionary:
	# A virtual wheel does not collide as a second rigid body. The ordinary
	# raycast step stores each queried collider ID in its station history,
	# then applies the equal and opposite impulse at that point. Read only
	# accepted, force-bearing station rows and exclude auxiliary approach rays.
	var ids: PackedInt64Array = vehicle._raycast_track._sleep_support_ids
	var result := {"deck":0,"pier":0,"other":0,"impulse_y":0.0,"contacts":[]}
	for ray: Dictionary in vehicle._raycast_rows:
		if not ray.contact or ray.approach or ray.normal_load<=0.0: continue
		var station := int(ray.station)
		if station<0 or station>=ids.size():
			current.problem = "unknown support station"
			continue
		if not ray.dynamic_support:
			# A Scout asleep on a static pier can retain geometric bearing
			# with no active support impulse. Count the bearing only.
			result.pier += 1
			continue
		if not ray.impulse_applied: continue
		if ids[station]!=current.hull_node:
			result.other += 1
			continue
		var impulse := -(Vector2(ray.normal)*float(ray.normal_load)+Vector2(ray.tangent)*float(ray.traction_applied))*dt
		result.deck += 1
		result.impulse_y += impulse.y
		result.contacts.append({"station":station,"side":ray.track_side,"node":ids[station],"rid":current.hull_rid,
			"point":[ray.position.x,ray.position.y],"normal":[ray.normal.x,ray.normal.y],
			"normal_load":ray.normal_load,"traction":ray.traction_applied,"impulse":[impulse.x,impulse.y]})
	return result


func summarize() -> Dictionary:
	var report := {"arm":current.arm,"initial":current.get("initial",{}),"end":current.get("end",{}),
		"drive":current.drive,"latch":current.latch,"first_contact":current.first_contact,"missing":current.missing,
		"elapsed_us":current.get("elapsed_us",0),"collisions":current.get("collisions",[]).size(),
		"problem":current.problem,"samples":0,"deck_ticks":0,"static_ticks":0,"away_ticks":0,"other_ticks":0,
		"at_drive":current.get("at_drive",[]),"scout_weight_impulse":current.get("weight",0.0)*dt*WINDOW,
		"deck_impulse_y":0.0,"mean_draft":0.0,"mean_wet_area":0.0,"far_x":0.0,"last_pose":{}}
	for row: Dictionary in current.rows:
		report.far_x = maxf(report.far_x,row.scout[0])
		report.last_pose = {"tick":row.tick,"boat":row.boat,"scout":row.scout,"latched":row.latched}
		if row.tick<=FINISH-WINDOW: continue
		report.samples += 1
		if row.support.deck>0: report.deck_ticks += 1
		if row.support.pier>0: report.static_ticks += 1
		if row.support.other>0: report.other_ticks += 1
		if row.scout[0]>Ferry.PIER_END+21 and absf(row.relative_x)<21: report.away_ticks += 1
		report.deck_impulse_y += row.support.impulse_y
		report.mean_draft += row.datum_draft
		report.mean_wet_area += row.wet_area
	if report.samples>0:
		report.mean_draft /= report.samples
		report.mean_wet_area /= report.samples
	return report
