extends "res://tests/test_workbench_ferry.gd"

# One ordinary Harbour Relay per process. --miss omits H. --quiet measures
# ten wall seconds of uncommanded Play on the same fresh start instead.
const EAST := Rect2(329,250,74,56)
var meter := preload("res://tests/workbench_pace_meter.gd").new()
var _ferry_start := -1
var _trace: Array[Dictionary] = []
var _supported: Array[float] = []
var _powered := 0
var _unloaded_entry := -1
var _last_step := 0
var _missing := 0


func exercise() -> bool:
	if not await until(paused_publication,"ready"): return false
	if not check(ui.yard.create("relay"),"Harbour Relay"): return false
	if not await until(paused_publication,"relay installed"): return false
	if not check(ui.route.progress==0 and ui.pilot_id()==2 and physical_tick()==0,"fresh Scout control"): return false
	var quiet := "--quiet" in OS.get_cmdline_user_args()
	var miss := "--miss" in OS.get_cmdline_user_args()
	var cast := identity()
	var session: Node = host.physical_actor_session
	platform = session._rigs[session.slot_for_instance(1)]
	vehicle = session._rigs[session.slot_for_instance(2)]._vehicle
	hull = platform.bodies()[0]
	dt = session.bridge.fixed_delta()
	current = {"hull_node":hull.get_instance_id(),"hull_rid":hull.get_rid().get_id(),"problem":""}
	var initial := await inventory("relay start")
	if initial.is_empty(): return false
	if not await meter.start(host,ui,"relay"): return false
	physics_frame.connect(_sample_relay)
	meter.mark("quiet" if quiet else "approach")
	var ok := await _run_relay(quiet,miss,cast)
	physics_frame.disconnect(_sample_relay)
	_sample_relay()
	# Freeze the worker before formatting trace data or touching the disk.
	# The missed and quiet arms must have stayed live up to this point.
	var auto_paused: bool = host.paused
	if not auto_paused and not check(ui.toggle_pause(),"pause after timed control"): ok = false
	meter.stop()
	key(KEY_D,false)
	key(KEY_H,false)
	key(KEY_W,false)
	var report := {"arm":"quiet" if quiet else ("miss" if miss else "board"),"initial":initial,
		"events":ui.route.receipts,"progress":ui.route.progress,"auto_paused":auto_paused,
		"ferry_start":_ferry_start,"powered_steps":_powered,"supported_steps":_supported.size(),
		"supported_dx":_supported.back()-_supported.front() if not _supported.is_empty() else 0.0,
		"ferry_only_at_east":_unloaded_entry,"samples":_trace.size(),"missing":_missing,
		"first":cast,"last":identity(),"problem":current.problem}
	evidence.append(report)
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("relay.json"),FileAccess.WRITE)
		if check(file!=null,"write accepted Relay samples"):
			file.store_string(JSON.stringify(_trace,"",true,true))
			file.close()
	if not ok: return false
	if not await until(paused_publication,"Relay settled"): return false
	var final := await inventory("relay end")
	if final.is_empty(): return false
	report["end"] = final
	await capture("relay-"+str(report.arm))
	check(current.problem.is_empty() and _missing==0 and _last_step==physical_tick() and _last_step>0,
		"every completed actor tick sampled / "+str(current.problem))
	check(cast==identity() and host._workbench_frame_error.is_empty(),"same World, epoch, space, bodies and RIDs")
	check(initial.wood_cells== final.wood_cells and final.water_cells>0 and final.native>initial.native,
		"native harbour progressed with timber intact and Water present")
	check(initial.external_quanta>0 and initial.external_quanta+initial.compartment_quanta \
		== final.external_quanta+final.compartment_quanta,"Water conserved across external and compartment custody")
	if quiet:
		return check(ui.route.progress==0 and ui.pilot_id()==2 and not report.auto_paused,"uncommanded Scout stays at pier")
	check(_powered>0 and ui.pilot_id()==1,"original ferry drove under positive wet propulsion")
	if miss:
		return check(_unloaded_entry>=0 and not report.auto_paused and ui.route.progress==2 \
			and ui.body_state(2).position.y>315 and ui.body_state(1).position.x>=329,
			"powered ferry entered east alone with Scout overboard and earned no arrival")
	var scout: Vector2 = ui.body_state(2).position
	var ferry: Vector2 = ui.body_state(1).position
	return check(report.auto_paused and ui.route.progress==3 and report.supported_dx>25 \
		and absf(scout.x-ferry.x)<40 and scout.y<ferry.y and scout.x-current.before.x>25,
		"original Scout bore on powered deck across transit and arrived with ferry")


func _run_relay(quiet: bool, miss: bool, cast: Dictionary) -> bool:
	if not check(ui.toggle_pause(),"play Relay"): return false
	if quiet:
		var end_usec := Time.get_ticks_usec()+10000000
		return await until(func() -> bool: return Time.get_ticks_usec()>=end_usec,"quiet harbour")
	if not await advance("floating ferry",60): return false
	key(KEY_D,true)
	if not await until(func() -> bool: return ui.body_state(2).position.x>=258 or physical_tick()>300,"reach deck"): return false
	if not miss: key(KEY_H,true)
	key(KEY_D,false)
	if not await advance("latch",5): return false
	key(KEY_H,false)
	if not await until(func() -> bool: return ui.route.progress>=2 or physical_tick()>425,"board"): return false
	if not check(ui.route.progress==2 and ui.pilot_id()==1 and identity()==cast,"transfer to hull / "+ui.route.status()): return false
	# Keep controls neutral across the handoff. The original screenshot
	# consumed a frame here; the instrumented route performs no readback.
	if not await advance("rearm helm",6): return false
	current.before = ui.body_state(2).position
	_ferry_start = physical_tick()
	meter.mark("ferry")
	key(KEY_W,true)
	return await until(func() -> bool: return host.paused or physical_tick()>850,"east pier")


func _sample_relay() -> void:
	var step := physical_tick()
	if step<=_last_step: return
	_missing += step-_last_step-1
	_last_step = step
	# Use the same authenticated completed poses as the route, independent
	# of drawn frames. The published native snapshot can lag the worker.
	var ferry: Variant = ui.goal.accepted_root(1)
	var scout: Variant = ui.goal.accepted_root(2)
	if not ferry is Vector2 or not scout is Vector2:
		if current.problem.is_empty(): current.problem = "missing accepted pose at "+str(step)
		return
	var support := supports()
	var hydro: Dictionary = platform._hydro_observation
	var drive: Dictionary = platform._boat_state
	var force_x := Vector2(drive.get("force",Vector2.ZERO)).x
	var work := float(drive.get("propulsive_step_work",0.0))
	var wet := float(drive.get("wetness",0.0))
	var area := float(hydro.get("wet_area",0.0))
	var throttle := float(drive.get("throttle",0.0))
	_trace.append({"step":step,"published":native_tick(),"pilot":ui.pilot_id(),"progress":ui.route.progress,
		"ferry":[ferry.x,ferry.y],"scout":[scout.x,scout.y],"deck":support.deck,"pier":support.pier,
		"other":support.other,"reaction_y":support.impulse_y,"latched":vehicle.brake_latched,
		"wet_area":area,"wetness":wet,"throttle":throttle,"force_x":force_x,"work":work})
	if _ferry_start<0 or step<=_ferry_start or throttle<=0 or force_x<=0 or wet<=0 or area<=0: return
	if work>0: _powered += 1
	if support.deck>0 and support.impulse_y>0 and support.pier==0 and support.other==0 \
			and scout.x>Ferry.PIER_END+21 and scout.y<ferry.y:
		_supported.append(scout.x)
	if _unloaded_entry<0 and EAST.has_point(ferry) and not EAST.has_point(scout) \
			and scout.y>315 and support.deck==0:
		_unloaded_entry = step
