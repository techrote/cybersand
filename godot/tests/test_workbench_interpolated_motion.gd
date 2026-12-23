extends "res://tests/test_workbench_session_lifetime.gd"

# Check the new presentation policy on the real inlet, including focus-safe
# input, active motion, picking and returning to an exact paused endpoint.
const ACTION := "view.actor_smoothing"


func exercise() -> bool:
	if not await until(paused_publication,"ready"): return false
	if not check(ui.actions.entries.has(ACTION),"registered in Find"): return false
	if not host.workbench_actor_interpolation_status().enabled:
		if not check(ui.actions.invoke(ACTION),"enable interpolation"): return false
	var cast := identity()
	if not check(ui.pilot_instance(1) and ui.toggle_pause(),"take helm"): return false
	if not await advance("rearm",8): return false
	key(KEY_W,true)
	var tick := physical_tick()
	var count := 0
	var picks := 0
	var distinct := 0
	var latest := {}
	var deadline := Time.get_ticks_msec()+10000
	while Time.get_ticks_msec()<deadline and physical_tick()<tick+60:
		await process_frame
		var frame: Dictionary = host.workbench_presentation_frame
		if not frame.has("interpolated_poses"): continue
		count += 1
		var member: Dictionary = host.rapier_bridge._members[0]
		var receipt: Dictionary = frame.physical_frame.instances[member.instance_id]
		var pose: Transform2D = frame.interpolated_poses[0]
		if not check(frame.poses[0] == receipt.pose and frame.rapier_step == receipt.step,"accepted pose intact"): return false
		if not pose.is_equal_approx(receipt.pose): distinct += 1
		var point: Vector2 = frame.parts[0].transform.origin
		if ui.presented_part_at(point).get("member_id") == member.instance_id: picks += 1
		latest = frame
	key(KEY_W,false)
	if not check(physical_tick() >= tick+60 and count>0 and picks>0 and distinct>0,"interpolate in play and pick rendered hull"): return false
	evidence.append({"policy":host.workbench_actor_interpolation_status(),"displayed":count,"distinct":distinct,"picks":picks})
	if not check(ui.toggle_pause(),"pause"): return false
	if not await until(paused_publication,"pause complete"): return false
	for i: int in 3: await process_frame
	check(not host.workbench_presentation_frame.has("interpolated_poses"),"paused poses exact")
	check(not ui._submitted_pick_frame_valid(latest),"old pick frame rejected")
	check(ui.actions.invoke(ACTION) and not host.workbench_actor_interpolation_status().enabled,"disable interpolation")
	return check(cast==identity(),"same inlet, cast and Rapier bodies")
