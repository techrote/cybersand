extends "res://tests/test_workbench_session_lifetime.gd"

# Two of each model. Change inspection before the native pause or UI
# refresh, without replacing either authoritative World or controller.
func exercise() -> bool:
	if not check(ui.yard.create("quay"),"Transfer Quay") or not await until(paused_publication,"ready"): return false
	for pair: Array in [[1,Vector2(306,286)],[3,Vector2(500,78)]]:
		if not check(ui.select_instance(pair[0]) and ui.duplicate_selected(pair[1]),"duplicate"): return false
		if not await until(paused_publication,"copy accepted"): return false
	if not check(ui.pilot_id()==2 and ui.selected_id()==5 and ui.authored_start().get("start_pilot")==2,
			"Legacy Scout start survives inspection and duplicate placement in either list"): return false
	var cast := identity()
	if not check(ui.select_instance(3) and ui.pixelflyers_edit("trim",{"value":0.25}) and ui.select_instance(5),
			"switch Wisp before pause acknowledgement"): return false
	if not await until(paused_publication,"trim applied"): return false
	var session: Node = host.physical_actor_session
	for id: int in [3,5]:
		var expected := 0.25 if id==3 else 0.0
		if not check(ui.actor(ui.applied,id).pixelflyers.trim==expected and session.capture_aircraft_state(id).trim==expected,
				"authored and live trim on #%d" % id): return false
	var boats: RefCounted = ui.pixelboats
	var lab: RefCounted = boats.laboratory
	if not check(ui.select_instance(1),"inspect original vessel"): return false
	boats.open()
	boats.mass.value = 1.75
	lab.open()
	lab.fields.ballast.value = 4.0
	if not check(ui.select_instance(4),"switch boats before refresh"): return false
	var before: Dictionary = boats.selected_rig().pixelboat_state().parameters.duplicate(true)
	if not check(not boats.apply_hull_fields() and ui.pixel_flight.pending.is_empty(),"reject stale hull draft"): return false
	lab.apply_fields()
	if not check(boats.selected_rig().pixelboat_state().parameters==before and identity()==cast,
			"stale machinery draft did not cross hulls"): return false
	lab.fields.ballast.value = 2.0
	lab.apply_fields()
	return check(boats.selected_rig().pixelboat_state().parameters.ballast==2.0 and ui.pilot_id()==2,
		"fresh Lab edit works on the duplicate while Scout retains input")
