extends "res://tests/test_pixelboats_workbench.gd"

# Exercise a retained placement, failed transaction, live input transfer and
# teardown through the real Workbench. Only headless OS focus is supplied.
const Tracked = preload("res://scripts/pixeltanks/workbench_tracked_profile.gd")
const WISP := "pxf_wisp"
var evidence: Array[Dictionary] = []

func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	var complete := false
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"inlet installed"): complete = await exercise()
	release_keys()
	check(complete,"lifetime route completed")
	var record := {"checks":checks,"failures":failures,"receipts":evidence,"native":_native_sha256,
		"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"godot":Engine.get_version_info().hash}
	print("WB_LIFETIME ",JSON.stringify(record))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("lifetime.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(record,"\t"))
			file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)

func paused_publication() -> bool:
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	var state: Dictionary = host.simulation_worker.paint_state()
	return installed() and host.paused and host.physical_actor_session._suspended \
		and snap != null and snap.paused and bool(state.get("paused",false)) \
		and int(state.get("tick",-1)) == int(snap.tick_index) \
		and int(state.get("generation",-1)) == int(host.last_uploaded_world_generation) \
		and ui.pixel_flight.pending.is_empty() and not ui.step_pending

func identity() -> Dictionary:
	var session: Node = host.physical_actor_session
	var ids: Array = []
	for actor: Dictionary in ui.applied.actors:
		var slot: int = session.slot_for_instance(actor.id)
		for body: RigidBody2D in session._rigs[slot].bodies():
			ids.append([actor.id,slot,body.get_instance_id(),body.get_rid().get_id(),
				PhysicsServer2D.body_get_space(body.get_rid()).get_id()])
	return {"generation":host.last_uploaded_world_generation,"worker":host.simulation_worker.get_instance_id(),
		"session":session.get_instance_id(),"epoch":session.epoch,"space":session.bridge._space.get_id(),"bodies":ids}

func advance(label: String, count: int) -> bool:
	var native := native_tick()
	var step := physical_tick()
	var manual: int = host.physical_actor_session.bridge.manual_step_count()
	var start := Time.get_ticks_usec()
	if not await until(func() -> bool: return physical_tick() >= step+count and native_tick() > native,label): return false
	var elapsed := Time.get_ticks_usec()-start
	var delta := physical_tick()-step
	var rapier: int = host.physical_actor_session.bridge.manual_step_count()-manual
	evidence.append({"label":label,"native":native_tick()-native,"physical":delta,"rapier":rapier,"elapsed_us":elapsed})
	return check(rapier==delta and host._workbench_frame_error.is_empty(),"one Rapier step per completed session tick / "+label)

func exercise() -> bool:
	var initial: Dictionary = ui.applied.duplicate(true)
	var setup: Dictionary = initial.duplicate(true)
	setup.edits.append([240,218,470,8,Setup.WALL])
	setup.sandbox_capacity = Setup.SandboxCapacity.defaults()
	setup.sandbox_capacity.logical_limit = 3
	if not check(ui.apply(setup),"install bounded inlet"): return false
	if not await until(paused_publication,"one boat"): return false
	for spec: Array in [[Tracked.ID,Vector2(348,180)],[WISP,Vector2(405,120)]]:
		var next_id: int = ui.applied.next_id
		var retired: WeakRef = weakref(host.physical_actor_session)
		if not check(ui.place(spec[0],spec[1]),"ordinary retained placement"): return false
		if not await until(paused_publication,"acknowledged placement"): return false
		if not check(ui.actor(ui.applied,next_id).get("model")==spec[0] and retired.get_ref()==null,
				"new member admitted and previous session retired"): return false
	if not check(ui.applied.actors.size()==3 and ui.applied.edits==setup.edits,"terrain retained through both placements"): return false
	var session: Node = host.physical_actor_session
	var cast := identity()
	evidence.append(cast)
	for row: Array in cast.bodies: check(row[4]==cast.space,"all bodies in one space")
	var before: Dictionary = ui.applied.duplicate(true)
	var old_pilot: int = ui.pilot_id()
	# With Wisp present the preserved placement is queued until the aircraft
	# capture fence. Only the final disposition can demonstrate refusal.
	ui.place(Tracked.ID,Vector2(620,150))
	if not await until(paused_publication,"fourth actor disposition"): return false
	check("logical limit" in ui.message and ui.applied==before and identity()==cast and old_pilot==ui.pilot_id(),
		"capacity refusal preserves allocation, roster and active owner / "+str(ui.message))
	check(ui._actor_action.is_empty() and ui._pending_pilot_id<0 and host.paused,
		"refused paused aircraft transaction retires its presentation intent")
	for budget: String in ["body_limit","proxy_limit"]:
		var too_small := before.duplicate(true)
		too_small.sandbox_capacity[budget]=1
		check(not ui.apply(too_small) and "configured budgets" in ui.message and ui.applied==before and identity()==cast,
			"insufficient "+budget+" refused before replacement / "+str(ui.message))
	if not check(ui.pilot_instance(3) and ui.toggle_pause(),"pilot Wisp"): return false
	if not await advance("rearm",6): return false
	key(KEY_W,true)
	if not await advance("lift",24): return false
	var previous: Dictionary = session.workbench_control(3)
	check(previous.lease_remaining>0 and ui.actor_observation(3).pixelflyers.forces.thrust.y<0,"Wisp consumes W")
	if not check(ui.pilot_instance(1),"take boat while W is down"): return false
	var cancelled: Dictionary = session.workbench_control(3)
	var boat: Dictionary = session.workbench_control(1)
	check(cancelled.generation>previous.generation and cancelled.lease_remaining==0,"old lease revoked immediately")
	if not await advance("held W",10): return false
	check(session.workbench_control(1).accepted==boat.accepted and session.workbench_control(3).lease_remaining==0,
		"held key cannot drive either actor after handoff")
	key(KEY_W,false)
	if not await advance("neutral",6): return false
	key(KEY_W,true)
	if not await advance("fresh W",16): return false
	check(session.workbench_control(1).accepted>boat.accepted and ui.actor_observation(1).boat.throttle>0,
		"new press drives boat")
	for mode: int in [2,1,0]:
		ui.set_camera(mode)
		await process_frame
		check(ui._applied_camera_mode==mode and identity()==cast,"camera keeps one owner / "+str(mode))
	if not check(ui.toggle_pause(),"pause while piloting"): return false
	if not await until(paused_publication,"worker confirms pause"): return false
	var frozen := [native_tick(),physical_tick(),session.bridge.manual_step_count()]
	for n: int in 8: await process_frame
	check([native_tick(),physical_tick(),session.bridge.manual_step_count()]==frozen and session.workbench_control(1).lease_remaining==0,
		"pause freezes both clocks and releases held command")
	key(KEY_W,false)
	if not check(ui.step_once(),"ordinary paused Step"): return false
	if not await until(paused_publication,"single step publication"): return false
	check(native_tick()==frozen[0]+1 and physical_tick()==frozen[1]+1 and session.bridge.manual_step_count()==frozen[2]+1,
		"one native and one physical interval per paused Step")
	if not check(identity()==cast,"stable worker, World, epoch, instance slots, bodies and space"): return false
	# A missing-model Pilot allocates the next ID for a retained placement.
	# The occupied flight roster defers admission until native pause. A second
	# command cannot overwrite that pending ID, including on a live owner.
	if not check(ui.select_instance(0) and ui.toggle_pause(),"resume before failed Pilot"): return false
	if not await advance("before failed Pilot",6): return false
	var live: Dictionary = ui.applied.duplicate(true)
	var pilot: int = ui.pilot_id()
	if not check(ui.pilot_model("needle") and not ui.pixel_flight.pending.is_empty(),
		"Pilot requests a retained fourth actor"): return false
	check(not ui.pilot_model("needle") and ui._pending_pilot_id==live.next_id,
		"second Pilot cannot clobber pending ID")
	if not await until(func() -> bool: return ui.pixel_flight.pending.is_empty() and installed(),"failed Pilot answered"): return false
	check("logical limit" in ui.message and ui._pending_pilot_id<0 and ui._actor_action.is_empty(),
		"deferred refusal retires action and pilot reservation / "+str(ui.message))
	check(ui.pilot_id()==pilot and ui.applied==live and identity()==cast,
		"refused Pilot preserves held owner, document and roster")
	check(not host.paused,"only the temporary pause is reversed after running refusal")
	if not host.paused:
		if not await advance("resumed after refusal",8): return false
		if not check(ui.toggle_pause(),"pause after running refusal"): return false
	if not await until(paused_publication,"final owner pause"): return false
	var refs: Array[WeakRef] = [weakref(session)]
	for rig: Variant in session._rigs:
		for body: RigidBody2D in rig.bodies(): refs.append(weakref(body))
	if not check(ui.apply(initial),"replace mixed start with original inlet"): return false
	if not await until(paused_publication,"replacement confirmed"): return false
	for n: int in 3: await process_frame
	var replacement := identity()
	evidence.append(replacement)
	for object: WeakRef in refs: check(object.get_ref()==null,"retired actor owner and bodies released")
	check(replacement.generation!=cast.generation and replacement.epoch!=cast.epoch and replacement.session!=cast.session \
		and replacement.space!=cast.space and ui.applied.actors.size()==1,"new World and one fresh physical session")
	if not check(ui.toggle_pause(),"play replacement"): return false
	return await advance("replacement",12)
