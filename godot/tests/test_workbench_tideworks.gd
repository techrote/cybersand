extends "res://tests/test_workbench_session_lifetime.gd"

const Port = preload("res://scripts/workbench_tideworks.gd")

func pulse(buttons: Array, ticks: int, label: String) -> bool:
	for code: Key in buttons: key(code,true)
	var accepted := await advance(label,ticks)
	for code: Key in buttons: key(code,false)
	return accepted and await advance(label+" coast",4)

func pose(id: int) -> Vector2:
	return ui.body_state(id).position

func report(stage: String) -> Dictionary:
	var path: Dictionary = host.physical_actor_session.workbench_load_paths()
	var points: Array = []
	for id: int in range(1,7): points.append(pose(id))
	var row := {"stage":stage,"tick":physical_tick(),"actors":points,"pilot":ui.pilot_id(),
		"crane":ui.actor_observation(5).pixeltanks.equipment.grapple_attached,"links":path}
	evidence.append(row)
	print("QUAY ",stage," ",row.tick," ",points," ",row.crane," ",path.history)
	return row

func bearing(row: Dictionary, cargo: int, support: int) -> Dictionary:
	for link: Dictionary in row.links.history:
		if link.support == support and link.cargo == cargo: return link
	return {}

func exercise() -> bool:
	var level := Port.build(ui.applied.liquid_policy)
	var problem := Setup.validate(level)
	if not check(problem.is_empty(),"Author port · "+problem): return false
	if not check(ui.yard.create("tideworks"),"Open port · "+str(ui.message)) or not await until(paused_publication,"Ready"): return false
	ui.workspace_layout.open_scene(true)
	await process_frame
	var session: Node = host.physical_actor_session
	var owner := identity()
	if not check(session.workbench_load_paths().enabled and ui.pilot_id()==2,"Drive mode observing"): return false
	if not check(session.watch_contacts(),"Record contact partners"): return false
	if not ui.toggle_pause() or not await advance("Settle pier",60): return false
	report("start")
	key(KEY_D,true)
	if not await until(func() -> bool: return pose(2).x>=pose(1).x-10 or physical_tick()>240,"Reach ferry"): return false
	key(KEY_D,false)
	if not await pulse([KEY_H],8,"Latch") or not await advance("Settle on deck",96): return false
	var seated := report("seated")
	await capture("west-freight")
	var drive: Control = ui.scene_composer.live
	drive.refresh()
	drive.take.button_down.emit()
	drive.take.pressed.emit()
	if not check(ui.pilot_id()==1,"Take the helm through bearing transfer") or not await advance("Helm rearm",5): return false
	if not await pulse([KEY_W],92,"Sail west platform"): return false
	var carry := report("carry")
	await capture("west-carry")
	var deck := bearing(carry,2,1)
	check(not deck.is_empty() and deck.bearing_steps>=60 and deck.cargo_delta.x>8 and deck.support_delta.x>8,
		"Scout positively loaded and both travelling")
	ui.set_camera(0)
	ui._set_view(Vector2(Port.EAST.position),Port.EAST.size)
	if not ui.pilot_instance(3) or not await advance("East platform",6): return false
	var air := report("east")
	if not await pulse([KEY_W],68,"East carriage"): return false
	var carried := report("airborne cargo")
	await capture("east-deck")
	var contact := bearing(carried,4,3)
	check(not contact.is_empty() and contact.bearing_steps>20 and contact.cargo_delta.x>3 and contact.support_delta.x>3,"Wisp stays on moving east deck")
	if not ui.pilot_instance(5) or not await advance("Atlas",6): return false
	if not await pulse([KEY_H,KEY_G],80,"Deploy feet"): return false
	var before := report("feet")
	if not await pulse([KEY_M],6,"Grapple") or not await pulse([KEY_K],32,"Lift"): return false
	if not await advance("Settle cargo",35): return false
	var lifted := report("lifted")
	await capture("east-lift")
	if not await pulse([KEY_N],5,"Release") or not await advance("Drop cargo",55): return false
	var released := report("freight")
	check(not before.crane and lifted.crane and not released.crane and before.actors[5].y-lifted.actors[5].y>5 and released.actors[5].y-lifted.actors[5].y>5,"Freight handling")
	check(identity()==owner,"No deck, load, driver or World replacement")
	var contacts := []
	for point: Dictionary in session.contact_receipts():
		if point.a==3 and point.b==4:
			contacts.append(point)
			if contacts.size()>=3: break
	evidence.append({"contacts":contacts,"before":seated.tick,"arrival":air.tick})
	ui.set_camera(2)
	await advance("Whole harbour",6)
	await capture("tideworks")
	return true
