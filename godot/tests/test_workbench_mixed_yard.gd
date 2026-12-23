extends "res://tests/test_workbench_session_lifetime.gd"

func exercise() -> bool:
	if not await until(paused_publication,"original map"): return false
	var yard: Node = ui.yard
	var before := identity()
	if not check(yard.request("atlas"),"request confirmed replacement"): return false
	yard._prompt.hide()
	if not check(identity()==before and not ui.busy(),"cancel leaves existing map"): return false
	for route: String in ["deck","ferry","relay","atlas","spillway","quay","twins","buckets"]:
		if not check(yard.request(route),"request "+route+" / "+str(ui.message)): return false
		yard._prompt.hide()
		yard._prompt.confirmed.emit()
		if not await until(paused_publication,"install "+route): return false
		var selected: int = ui.selected_id()
		if not check(identity()!=before and ui._name.text.begins_with("yard-"+route) and selected==ui.pilot_id() \
			and selected>0 and not ui.applied.edits.is_empty() and physical_tick()==0,
			"new paused map and pilot / "+route+" / "+str(ui.message)): return false
		evidence.append({"route":route,"pilot":selected,"ids":identity(),"message":ui.message})
		before=identity()
	return true
