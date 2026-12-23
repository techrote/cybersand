extends "res://tests/test_workbench_breach.gd"

const Canal = preload("res://scripts/workbench_lockflight.gd")
var intact := "--intact" in OS.get_cmdline_user_args()
var seat: Node
func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_mixed_yard","lockflight")
	if not check(change_scene_to_file("res://main.tscn")==OK,"open Workbench"): finish(); return
	if not await until(func() -> bool: return current_scene!=null and current_scene.get("shared_workbench")!=null,
			"Workbench startup",18000): finish(); return
	host = current_scene
	bench = host.shared_workbench
	if not await until(installed,"Lockflight ready",20000): finish(); return
	if "--playbook" in OS.get_cmdline_user_args():
		if not await until(func() -> bool: return is_instance_valid(bench.playbook) and bench.playbook.visible,"Guide ready"): finish(); return
		bench.playbook.hide()
	if check(await _cross(),"Lockflight · "+bench.message) and not intact:
		check(await _restore(),"Restore the first stage without the startup window")
	_key(KEY_W,false)
	_key(KEY_D,false)
	await finish()

func _key(button: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = button
	event.physical_keycode = button
	event.pressed = pressed
	Input.parse_input_event(event)

func _take(label: String) -> Dictionary:
	var row := _read(label)
	var port: Dictionary = host.simulation_worker._world.water_experiment_observation(Canal.PORT.position,Canal.PORT.size)
	var loads: Dictionary = seat.workbench_load_paths()
	var links := []
	for pair: Dictionary in loads.history:
		if pair.cargo==3 and pair.support==2: links.append(pair)
	row.merge({"port":int(port.water_integer),"positions":[bench.body_state(1).position,bench.body_state(2).position,bench.body_state(3).position],
		"deck":links,"pilot":bench.pilot_id(),"course":bench.route.status(),"intervals":controller.completed_intervals,
		"segments":controller.completed_segments})
	print("LOCK ",label," ",row.port," ",row.positions," ",row.course," ",row.intervals)
	return row

func _cross() -> bool:
	for n: int in 5: await process_frame
	if not check(bench.applied.actors.size()==3 and bench.pilot_id()==3,"Crew assembled"): return false
	bench.workspace_layout.open_scene(true)
	drive = bench.scene_composer.live
	seat = host.physical_actor_session
	var world: Object = host.simulation_worker._world
	var generation: int = host.last_uploaded_world_generation
	var roots := _rids()
	drive.share.pressed.emit()
	controller = host.workbench_mechanics
	if not await until(func() -> bool: return controller.active() or not controller._enable_pending,"lease"): return false
	if not check(controller.active(),"Structures · "+str(controller.last_action)+" / "+bench.message): return false
	bench.set_camera(0)
	bench._set_view(Vector2(Canal.VIEW.position),Canal.VIEW.size)
	var initial := _take("start")

	if not await _advance(72): return false
	var loaded := _take("loaded")
	var load: Dictionary = seat.workbench_load_paths()
	if not check(not load.pairs.is_empty() and load.pairs[0].bodies[0].get("segment",0)>0,"Segmented deck reaction recorded"): return false
	records.append({"bearing":load.pairs})
	await capture("loaded")
	if not check(initial.total==loaded.total,"Water held while Wisp descends"): return false
	drive.refresh()
	await process_frame
	drive.pick.button_pressed = true
	drive.pick.pressed.emit()
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	var area: Rect2 = host.view_content_rect()
	event.position = area.position + (Vector2(Breach.TARGET)+Vector2(0.5,0.5)-host.presentation_camera_origin())*area.size/Vector2(host.current_view_size)
	check(host.world_cell_from_pointer_position(event.position,true)==Breach.TARGET,"Timber mapped to submitted camera")
	bench._world_input(event)
	var inspected: Dictionary = controller.last_action
	if not check(not drive.split.disabled and inspected.get("domain","")=="coherent" and inspected.get("material")==WOOD,
			"Player can select the seated timber / "+bench.message): return false
	if not check(drive._preview.get("cells",[]).size()==4,"Paused cut preview matches the four structural cells"): return false
	await capture("plan")
	if not intact:
		drive.split.pressed.emit()
		var result: Dictionary = controller.last_action
		if not check(result.get("split_outcome")=="separated" and result.committed_cells==4,"Split / "+str(result.get("reason",""))): return false
	_take("choice")
	if not await _advance(45): return false
	_take("wake")
	await capture("opening")
	if not await _advance(90): return false
	_take("flood")
	await capture("wet")
	if not await _advance(90): return false
	var ready := _take("before power")
	check(ready.port-loaded.port < 30000 if intact else ready.port-loaded.port > 100000,"Port Water respects sill choice")
	check(ready.total==initial.total and ready.wood==loaded.wood-(0 if intact else 4),"Water and timber accounted for")
	if not check(bench.pilot_id()==2,"Course transferred the helm after contact"): return false
	if not check(bench.toggle_pause(),"Rendezvous"): return false
	var push: int = controller.completed_intervals
	if not await until(func()->bool: return controller.completed_intervals>=push+6,"Helm ready"): return false
	_key(KEY_W,true)
	if not await until(func()->bool: return controller.completed_intervals>=push+35 or host.paused,"Throttle"): return false
	var propulsion: Dictionary = bench.actor_observation(2).get("boat",{})
	print("LOCK_POWER ",propulsion.get("throttle")," work ",propulsion.get("propulsive_step_work")," focus ",host._actor_window_has_focus())
	check(float(propulsion.get("throttle",0))>0.0,"Platform powered by helm")
	if not await until(func()->bool: return host.paused or not controller.active() or controller.completed_intervals>=670,"Sail",26000): return false
	_key(KEY_W,false)
	if not host.paused: bench.toggle_pause()
	if not check(controller.active(),"Sailing / "+controller.fault): return false
	var ending := _take("docked")
	_check_course_stop("docked")
	await capture("east")
	if not check(bench.route.progress==2,"Delivered both actors by water"): return false
	if not await _depart(1,KEY_D,"crossing",3): return false
	if not await _depart(3,KEY_W,"airborne",4): return false
	records.append({"stages":bench.route.receipts})
	print("LOCK_STAGES ",bench.route.receipts)
	return check(host.physical_actor_session==seat and world==host.simulation_worker._world and host.last_uploaded_world_generation==generation \
		and roots==_rids() and bench.route.progress==4 and ending.total==initial.total,
		"All four legs on original physical crew and World")

func _check_course_stop(label: String) -> void:
	if not controller.uses_worker(): return
	check(host.paused and not bench.route.receipts.is_empty() and
		bench.route.receipts.back().tick == host.physical_actor_session.tick,
		"Stopped on the accepted Course interval / " + label)


func _depart(id: int, button: Key, label: String, stage: int) -> bool:
	if not check(bench.pilot_instance(id) and bench.toggle_pause(),"Take controls / "+label): return false
	var push: int = controller.completed_intervals
	if not await until(func()->bool: return controller.completed_intervals>=push+6,"Rearm"): return false
	_key(button,true)
	if not await until(func()->bool: return host.paused or not controller.active() or controller.completed_intervals>=push+255,
			"Stage / "+label,20000): return false
	_key(button,false)
	if not host.paused: bench.toggle_pause()
	if not check(controller.active(),"Pilot / "+controller.fault): return false
	var row := _take(label)
	_check_course_stop(label)
	check(row.total==records.front().total and row.wood==records.front().wood-(0 if intact else 4),"Conservation through "+label)
	if id==1: check(row.wet_area>0.0,"Tracks entered native Water")
	if stage==4:
		var verdict: String = bench.route.status()
		check(verdict=="Course complete · 4/4" and drive._stage.disabled and drive._stage.text=="Finished" \
			and (not bench.navigator.strip.is_visible_in_tree() or bench.navigator._message.text==verdict) \
			and bench.scene_composer._caption.text==verdict,"Desk and Drive show completion on the final frame")
	await capture(label)
	return check(bench.route.progress==stage,"Course / "+row.course)

func _restore() -> bool:
	if not check(bench.pilot_instance(2) and bench.select_instance(2),"Select the ferry after the run"): return false
	bench._name.text = "Lockflight-return"
	var retired: WeakRef = weakref(seat)
	if not check(controller.restore_start(),"Exit via Restore start"): return false
	host = null
	if not await until(func()->bool: return current_scene!=null and current_scene.get("shared_workbench")!=null and retired.get_ref()==null,
			"Original crew retired",15000): return false
	host = current_scene
	bench = host.shared_workbench
	if not await until(installed,"Rebuilt start",14000): return false
	for n: int in 6: await process_frame
	await capture("restored")
	return check(bench.route.progress==0 and bench.pilot_id()==3 and not host.workbench_mechanical_active() and host.paused \
		and int(host.latest_snapshot.tick_index)==0 and host.physical_actor_session.tick==0 \
		and not is_instance_valid(bench.playbook) and bench._name.text=="Lockflight-return","Wisp and start name ready after Restore")

func _rids() -> Array:
	var ids := []
	for body: RigidBody2D in seat.bodies(): ids.append(body.get_rid())
	return ids
