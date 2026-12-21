extends "res://tests/test_workbench_session_lifetime.gd"

func exercise() -> bool:
	if not check(ui.yard.create("recovery"),"Open salvage · "+str(ui.message)) or not await until(paused_publication,"Ready"): return false
	ui.workspace_layout.open_scene(true)
	await process_frame
	var session: Node = host.physical_actor_session
	var deck: Control = ui.scene_composer.live
	if not check(ui.pilot_id() == 1 and ui.select_instance(2),"Inspect skiff without leaving the helm"): return false
	if not ui.toggle_pause() or not await advance("Settle vessels",48): return false
	deck.refresh()
	var gear: Control = deck.gear
	var tug: Vector2 = ui.body_state(1).position
	var skiff: Vector2 = ui.body_state(2).position
	await capture("salvage")
	gear.attach.button_down.emit()
	gear.attach.pressed.emit()
	var hook: Dictionary = session.pixelboat_tow_state(1)
	if not check(hook.get("state")=="attached" and hook.target_instance==2,"Attach skiff · "+str(gear.status.text)+" "+str(hook)): return false
	var peak := 0.0
	var peak_line := {}
	key(KEY_W,true)
	for i: int in 12:
		if not await advance("Tow",14): return false
		var line: Dictionary = session.pixelboat_tow_state(1)
		if float(line.get("load",0.0))>peak:
			peak = line.load
			peak_line = line
	key(KEY_W,false)
	var dx := Vector2(ui.body_state(1).position).x-tug.x
	var drift := Vector2(ui.body_state(2).position).x-skiff.x
	evidence.append({"peak":peak_line,"tug_dx":dx,"skiff_dx":drift,"attached":hook})
	await capture("under-tow")
	deck.refresh()
	gear.release.button_down.emit()
	gear.release.pressed.emit()
	var after: Dictionary = session.pixelboat_tow_state(1)
	check(peak>0.0 and dx>6.0 and drift>3.0,"Tug and unpowered skiff move under tension")
	check(after.get("state")!="attached" and gear.release.disabled and ui.pilot_id()==1,"Release without leaving tug")
	return true
