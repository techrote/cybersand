extends "res://tests/test_workbench_course_studio.gd"

func exercise() -> bool:
	if not check(ui.wideworld.create(false,false,true,true),"The Moon Is Overdue") or not await until(paused_publication,"Ready"): return false
	await process_frame
	var original: Dictionary = ui.applied.duplicate(true)
	if not check(original.has("route_events") and original.route_events.size()==12,"Postal route"): return false
	for change: Dictionary in [{"actor":0},{"powered":"yes"},{"brief":"\ntwo"},{"reply":"!".repeat(101)}]:
		var bad := original.duplicate(true)
		bad.route_events[0].merge(change,true)
		if not check(not Setup.validate(bad,false).is_empty(),"Invalid dispatch refused"): return false
	var labels: Array = original.surveys.duplicate(true)
	labels[1].label="Changed"
	if not check(not ui.fieldwork.replace(labels,1) and ui.applied==original,"Linked survey cannot disappear"): return false
	if not check(ui.route.survey_ticket(original.surveys[1]).is_empty(),"No out-of-order stamps"): return false
	if not ui.route.design(): return false
	for i: int in 5: await process_frame
	var d: Control = ui.scene_composer.designer
	d.select_event(0)
	if not check(d.powered.button_pressed and d.brief.text==original.route_events[0].brief,"Read radio"): return false
	d.powered.button_pressed=false
	d.brief.text="Hold my sandwich."
	d._fields.reply.text="The gull has eaten it."
	await capture("brief")
	if not check(d.submit() and not ui.route._rows[0].has("powered"),"Optional unpowered"): return false
	d.select_event(2)
	if not check(d.survey.visible and d.survey.get_item_metadata(d.survey.selected)==original.surveys[1].label,"Read link"): return false
	await capture("linked")
	if not check(d.new_step(),"New checkpoint"): return false
	pick(d.action,Setup.ROUTE_ACTIONS.find("survey"),true)
	pick(d.survey,0,true)
	d.label_field.text="Overtime"
	if not check(d.submit() and ui.applied.route_events[12].region==original.surveys[0].region,"Survey without drawing another zone / "+str(d.feedback.text)): return false
	d._try_course()
	await process_frame
	if not check(ui.route.open(),"Open route events / "+str(ui.message)): return false
	var editor: Window = ui.route.editor
	editor.select_event(0)
	editor.powered.button_pressed=true
	if not check(editor.update_event() and ui.route._rows[0].powered,"Enable propulsion in Route events"): return false
	editor.select_event(12)
	pick(editor.survey,2,true)
	if not check(editor.update_event() and ui.route._rows[12].survey==original.surveys[2].label,"Retarget Fieldwork"): return false
	await capture("editor",editor)
	editor.hide()
	await process_frame
	ui._name.text="Midnight-snack"
	if not check(ui.save_setup(),"Save edited route / "+str(ui.message)): return false
	var saved: Dictionary=ui.authored_start().duplicate(true)
	var world:=identity()
	if not check(ui.route.replace(original.route_events),"Remove edit from editor only"): return false
	if not check(ui.load_setup(),"Reopen "+str(ui.message)): return false
	if not await until(func()->bool: return paused_publication() and identity().generation!=world.generation,"Reopened"): return false
	# Nested aircraft dictionaries round-trip through JSON's common number type.
	if not check(JSON.parse_string(JSON.stringify(ui.applied,"",true,true)) == JSON.parse_string(JSON.stringify(saved,"",true,true)),
			"Reopened authored values including aircraft, at full JSON precision"): return false
	evidence.append({"stages":ui.route._rows.duplicate(true),"saved":saved.actors,"opened":ui.applied.actors})
	if not check(ui.applied.route_events==saved.route_events and ui.applied.surveys==saved.surveys and ui.route.radio.visible and ui.route.progress==0 and ui.route.receipts.is_empty(),"All fields back at tick zero"): return false
	await capture("reopened")
	var chain: Array = ui.applied.route_events.duplicate(true)
	if not check(ui.route.replace([chain[3],chain[6]]) and ui.route.radio.focus_job(),"Short survey course"): return false
	var f: Control = ui.fieldwork
	if not check(f.begin(false),"Watch intact"): return false
	if not await until(func()->bool: return f._phase=="" and paused_publication(),"Intact reading"): return false
	if not check(not f.results[3].passed and ui.route.progress==0,"No cut, no stamp"): return false
	var old: Array = ui.route.survey_ticket(f.rows[3])
	if not check(ui.route.reset() and f.begin(true),"Cut"): return false
	if not await until(func()->bool: return f._phase=="" and paused_publication(),"Live spill"): return false
	if not check(ui.route.progress==1,"Fresh cut stamp"): return false
	evidence.append({"receipts":ui.route.receipts.duplicate(true)})
	if not ui.route.reset(): return false
	ui.route.survey_finished(f.rows[3],old,f.results[3])
	return check(ui.route.progress==0 and ui.route.receipts.is_empty(),"Old survey ticket cannot clear reset course")
