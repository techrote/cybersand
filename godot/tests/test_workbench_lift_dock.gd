extends "res://tests/test_workbench_track_recovery.gd"

func lift_row(label: String) -> Dictionary:
	var s: Node = host.physical_actor_session
	var pose: Dictionary = s.capture_workbench_assembly(1)
	var gear: Dictionary = ui.actor_observation(1).pixeltanks.equipment
	var barrel: Dictionary = ui.body_state(2)
	var row := {"phase":label,"tick":physical_tick(),"hook":pose.parts[3].position,
		"position":barrel.position,"velocity":barrel.linear_velocity,"latched":gear.grapple_attached,
		"error":gear.grapple_anchor_error_cells,"boat":ui.body_state(3).position}
	evidence.append(row)
	print("DOCK ",row)
	return row

func exercise() -> bool:
	var doc := preload("res://scripts/workbench_lift_dock.gd").build(ui.applied.liquid_policy)
	if not check(ui.apply(doc),"author dock / "+str(ui.message)): return false
	if not await until(paused_publication,"rig ready"): return false
	if not check(ui.pilot_instance(1),"pilot Atlas"): return false
	var cast := identity()
	ui._set_view(Vector2(90,218),Vector2i(256,205))
	if not ui.toggle_pause() or not await advance("settle",55): return false
	if not await press([KEY_H,KEY_G],80,"deploy feet"): return false
	var before := lift_row("supports")
	if not await press([KEY_M],6,"grapple"): return false
	var hook := lift_row("engage")
	if not await press([KEY_K],32,"raise"): return false
	if not await advance("steady",35): return false
	var raised := lift_row("lift")
	await capture("atlas-lift")
	if not await press([KEY_N],5,"release") or not await advance("descent",55): return false
	var after := lift_row("let go")
	await capture("atlas-release")
	return check(not before.latched and hook.latched and raised.latched and raised.error < 1.0 \
		and not after.latched and raised.position.y < before.position.y-5.0 and after.position.y > raised.position.y+5.0 \
		and cast==identity(),"grapple raises and returns an independent registered barrel in the same session")
