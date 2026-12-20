extends "res://tests/test_workbench_session_lifetime.gd"

const Course = preload("res://scripts/pixeltanks/workbench_track_course.gd")

func exercise() -> bool:
	var centipede := "pixeltank_centipede_virtual"
	for course: String in Course.COURSES:
		var recipe := Course.create(course,centipede,ui.applied.liquid_policy,false)
		var error := Setup.validate(recipe)
		check(error.is_empty(),"route "+course+" "+error)
	ui.open_actor_composition()
	var panel: Window = ui._actor_panel
	if not check(is_instance_valid(panel),"actor composition"):return false
	panel.model.select(panel._models.find(centipede))
	panel._model_info()
	panel._courses.select(1)
	panel._kit.button_pressed=true
	if not check(panel._tracks.visible,"course chooser"):return false
	panel._propose_course()
	if not check(panel._replace_course.visible,"confirmation visible"):return false
	var original:=identity()
	panel._replace_course.get_cancel_button().pressed.emit()
	await process_frame
	if not check(identity()==original and ui.applied.actors[0].model!=centipede,"cancel retains original"):return false
	panel._propose_course()
	panel._replace_course.get_ok_button().pressed.emit()
	if not await until(paused_publication,"course ready"):return false
	if not check(ui.applied.actors[0].model==centipede and ui.applied.actors[0].options.track_trial,
		"selected vehicle and travel kit "+str(ui.message)):return false
	if not check(ui.pilot_instance(1),"pilot"):return false
	ui.set_camera(1)
	if not check(ui.toggle_pause(),"start"):return false
	if not await advance("settle",80):return false
	var start:Vector2=ui.body_state(1).position
	key(KEY_D,true)
	if not await advance("climb",470):return false
	key(KEY_D,false)
	var top:Vector2=ui.body_state(1).position
	await capture("bank")
	key(KEY_A,true)
	if not await advance("reverse",450):return false
	key(KEY_A,false)
	var exit:Vector2=ui.body_state(1).position
	print("BANK ",start," ",top," ",exit)
	check(top.x>210 and top.y<start.y-2,"on step bank")
	check(exit.x<210 and exit.x<top.x-10,"reverse")
	if not check(ui.toggle_pause(),"stop"):return false
	if not await until(paused_publication,"pause"):return false
	await capture("exit")
	return true
