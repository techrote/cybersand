extends "res://tests/test_pixelboats_workbench.gd"

# Same authored native inlet, 1 paused Step, 120 neutral and 120 powered
# physical ticks per arm. Only the second arm enables the mixed owner.
const TICKS := 120
var controller: Node
var trials: Array[Dictionary] = []
var current := {}
var collecting := false

func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"inlet ready"):
			var start: Dictionary = ui.applied.duplicate(true)
			start.pixelboats = Config.with_sea(start.pixelboats,"harbour")
			start.pixelboats.enabled = false
			start.edits.append([580,214,188,6,1]) # rooted dry shelf
			start.edits.append([620,144,32,8,Setup.WOOD])
			for mixed: bool in [false,true]:
				current = {"mixed":mixed,"complete":false,"phases":[]}
				trials.append(current)
				var complete := await trial(start.duplicate(true),mixed)
				collecting = false
				release_keys()
				current.complete = complete
				print("WET_TRIAL ",JSON.stringify(current))
				if not complete and (host.simulation_worker.has_failed() or not host.paused): break
	check(trials.size()==2 and trials[0].complete and trials[1].complete,"both arms reached the endpoint")
	if trials.size()==2 and trials[0].complete and trials[1].complete:
		check(trials[0].start==trials[1].start,"identical source hull and native/physical ticks after Step")
	var record := {"checks":checks,"failures":failures,"trials":trials,"native":_native_sha256,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"godot":Engine.get_version_info().hash}
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("wet-lifetime.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(record,"\t",true,true))
			file.close()
	print("WB_MECHANICAL_WET ",JSON.stringify({"checks":checks,"failures":failures}))
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)

func settled() -> bool:
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	var state: Dictionary = host.simulation_worker.paint_state()
	return installed() and host.paused and not ui.step_pending and snap != null and snap.paused \
		and bool(state.get("paused",false)) and int(state.get("tick",-1))==int(snap.tick_index) \
		and int(state.get("generation",-1))==int(host.last_uploaded_world_generation)

func owner() -> Dictionary:
	var session: Node = host.physical_actor_session
	if not is_instance_valid(session) or session.slot_for_instance(1)<0: return {}
	var body: RigidBody2D = session._rigs[session.slot_for_instance(1)].bodies()[0]
	return {"worker":host.simulation_worker.get_instance_id(),"world":host.simulation_worker._world.get_instance_id(),
		"generation":host.last_uploaded_world_generation,"session":session.get_instance_id(),"epoch":session.epoch,
		"rid":body.get_rid().get_id(),"space":PhysicsServer2D.body_get_space(body.get_rid()).get_id()}

func timber() -> Dictionary:
	var frame: Dictionary = controller.material.frame()
	var result := {"tick":int(frame.get("tick",-1)),"pieces":0,"cells":0}
	for shard: Dictionary in frame.get("shards",[]):
		if not shard.get("owns_inventory",false) or not shard.get("has_body",false): continue
		if absf(float(shard.position_x)-619.0)>4.0: continue
		var bodies: Dictionary = controller.material._owner._material_bodies
		if not bodies.has(shard.id): continue
		var node: RigidBody2D = bodies[shard.id].node
		result.pieces += 1
		result.cells += shard.materials.count(Setup.WOOD)
		result["id"] = shard.id
		result["rid"] = node.get_rid().get_id()
		result["space"] = PhysicsServer2D.body_get_space(node.get_rid()).get_id()
		result["y"] = float(shard.position_y)
		result["serial"] = int(shard.pose_serial)
	return result

func trial(start: Dictionary, mixed: bool) -> bool:
	if not check(ui.apply(start),"prepared inlet with dry timber shelf / "+str(ui.message)): return false
	if not await until(settled,"paused native inlet"): return false
	if not check(ui.applied.extent==[768,512] and ui.applied.actors.size()==1 and ui.applied.actors[0].model==Config.MODEL \
			and ui.applied.pixelboats.solver=="wave" and not host.tower_context.get("water_driver",{}).get("settings",{}).get("enabled",true),
			"ordinary 768x512 Inlet Runner with unforced Wave Flow"): return false
	if not check(ui.pilot_instance(1) and ui.step_once(),"pilot and complete one native Step"): return false
	if not await until(settled,"pre-lease pause"): return false
	current.owner = owner()
	var pos: Vector2 = ui.body_state(1).position
	current.start = [native_tick(),physical_tick(),pos.x,pos.y]
	if mixed:
		host.open_workbench_mechanics()
		controller = host.workbench_mechanics
		controller._panel.hide()
		if not check(is_instance_valid(controller.get("_mixed")),"mixed control available"): return false
		check(not controller._mixed.button_pressed,"lease opt-in defaults off")
		controller._mixed.button_pressed = true
		var admitted: Dictionary = controller.enable()
		current.admission = str(admitted.get("reason",""))
		if not check(admitted.get("accepted",false) and controller.active(),
				"mixed admission / "+current.admission+" / "+str(controller.fault)+" / "+str(ui.message)): return false
		if not check(owner()==current.owner,"handoff keeps original boat RID, space, session and World"): return false
		current.timber = timber()
		if not check(current.timber.pieces==1 and current.timber.cells==256 and current.timber.space==current.owner.space \
			and current.timber.rid!=current.owner.rid,"independent Wood owner with exact cells in same Rapier space"): return false
	else:
		check(not host.workbench_mechanical_active(),"stock arm uses ordinary worker")
	await process_frame
	if not check(ui.toggle_pause(),"play unforced water / "+str(ui.message)): return false
	if not await interval("neutral"): return false
	var rest: Dictionary = current.phases[0]
	check(rest.wet>0 and rest.upward>0 and rest.y>280 and rest.y<350,
		"wet hull supported by native upward impulse / mixed="+str(mixed))
	key(KEY_W,true)
	if not await interval("powered"): return false
	key(KEY_W,false)
	var drive: Dictionary = current.phases[1]
	check(drive.wet_work>0 and drive.x>rest.x+1 and drive.vx>0,
		"wet forward work, thrust and real hull travel / mixed="+str(mixed))
	if not check(ui.toggle_pause(),"pause after propulsion"): return false
	if not await until(settled,"post-drive native pause"): return false
	check(current.owner==owner(),"same World, session and boat on completion")
	if mixed:
		current.end_timber = timber()
		var end: Dictionary = current.end_timber
		check(end.pieces==1 and end.cells==256 and end.rid==current.timber.rid and end.id==current.timber.id \
			and end.space==current.owner.space and end.serial>current.timber.serial and end.y>current.timber.y+40 and end.y<214,
			"detached timber falls onto dry shelf with unique owner and all Wood cells")
		current.intervals = controller.completed_intervals
		current.segments = controller.completed_segments
		check(end.tick-current.timber.tick==controller.completed_intervals and end.tick==native_tick() \
			and controller.completed_intervals==physical_tick()-current.start[1],
			"one completed native and physical interval for each mixed turn")
	return true

func _process(delta: float) -> bool:
	super._process(delta)
	if collecting: sample()
	return false

func sample() -> void:
	var tick := physical_tick()
	var row: Dictionary = current.phases.back()
	if tick<=int(row.last) or host.physical_actor_session==null: return
	row.last = tick
	row.samples += 1
	var observation: Dictionary = ui.actor_observation(1)
	var hydro: Dictionary = observation.get("hydromechanics",{})
	var boat: Dictionary = observation.get("boat",{})
	var area: float = float(hydro.get("wet_area",0.0))
	var impulse: Vector2 = hydro.get("buoyancy_impulse",Vector2.ZERO)
	var force: Vector2 = boat.get("force",Vector2.ZERO)
	if area>0: row.wet += 1
	if area>0 and impulse.y<0: row.upward += 1
	if area>0 and force.x>0 and float(boat.get("throttle",0.0))>0 and float(boat.get("wetness",0.0))>0 \
			and float(boat.get("propulsive_step_work",0.0))>0: row.wet_work += 1
	row.peak_thrust = maxf(row.peak_thrust,force.x)
	row.peak_lift = maxf(row.peak_lift,-impulse.y)
	row.peak_wet_area = maxf(row.peak_wet_area,area)

func interval(label: String) -> bool:
	var step := physical_tick()
	var tick := native_tick()
	var start := Time.get_ticks_usec()
	var row := {"label":label,"samples":0,"last":step,"wet":0,"upward":0,"wet_work":0,
		"peak_thrust":0.0,"peak_lift":0.0,"peak_wet_area":0.0}
	current.phases.append(row)
	collecting = true
	var advanced := await until(func() -> bool:
		return physical_tick()>=step+TICKS or host.paused or not host._workbench_frame_error.is_empty() \
			or (current.mixed and not controller.active()),"interval "+label)
	sample()
	collecting = false
	row.native = native_tick()-tick
	row.physical = physical_tick()-step
	row.elapsed_us = Time.get_ticks_usec()-start
	row.hz = row.physical*1000000.0/maxf(1.0,float(row.elapsed_us))
	var motion: Dictionary = ui.body_state(1)
	var position: Vector2 = motion.get("position",Vector2.ZERO)
	row.x = position.x
	row.y = position.y
	row.vx = Vector2(motion.get("linear_velocity",Vector2.ZERO)).x
	row.refusal = host._workbench_frame_error+" / "+str(host.tower_context.get("workbench_refusal",""))
	if current.mixed:
		row.refusal += " / "+str(controller.fault)+" / "+str(controller.last_interval.get("reason",""))
	return check(advanced and row.physical>=TICKS and row.native>0 and not host.paused and host._workbench_frame_error.is_empty() \
		and (not current.mixed or controller.active()),label+" completed / "+row.refusal+" / "+str(ui.message))
