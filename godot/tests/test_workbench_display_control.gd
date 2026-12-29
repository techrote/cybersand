extends "res://tests/test_workbench_session_lifetime.gd"

# Run the same inlet controls with --independent-simulation, then add
# --presentation-interpolate. Timings end at a real engine post-draw callback.
# This is a control and picking probe, separate from throughput measurements.
var _smooth := false
var _software := RenderingServer.get_video_adapter_name().contains("llvmpipe")
var _hull: Array[Dictionary] = []
var _witness := {}


func exercise() -> bool:
	if not check(DisplayServer.get_name() != "headless","requires a rendered Workbench"): return false
	if not await until(paused_publication,"ready"): return false
	_smooth = "--presentation-interpolate" in OS.get_cmdline_user_args()
	if not check(host._independent_handoff and host.workbench_actor_interpolation_status().enabled == _smooth,
			"independent scheduling and explicit smoothing selection"): return false
	var cast := identity()
	if not check(ui.pilot_instance(1),"take helm"): return false
	ui.set_camera(1)
	_hull = host.physical_actor_session._rigs[0].collision_rects(0)
	if not check(not _hull.is_empty() and ui.toggle_pause(),"play with hull geometry"): return false
	if not await advance("rearm",8): return false
	if not await _leg("neutral",12,false,0): return false
	if not await _leg("thrust",60,true,0): return false
	if not await _leg("W+A",24,true,-1): return false
	if not await _leg("W+D",24,true,1): return false
	if not await _leg("release",36,false,0): return false
	check(not _witness.is_empty(),"screen-pixel edge pick distinguishes selected presentation policy")
	evidence.append({"edge":_witness,"policy":host.workbench_actor_interpolation_status()})
	if not check(ui.toggle_pause(),"pause after steering"): return false
	if not await until(paused_publication,"pause settled"): return false
	for i: int in 3: await RenderingServer.frame_post_draw
	check(not host.workbench_presentation_frame.has("interpolated_poses"),"pause displays exact positions")
	await capture("display-control")
	return check(identity()==cast and ui.pilot_id()==1 and host._workbench_frame_error.is_empty(),"same session and pilot")


func _leg(label: String, duration: int, thrust: bool, steer: int) -> bool:
	var start := physical_tick()
	var first_manual: int = host.rapier_bridge.manual_step_count()
	var pressed := Time.get_ticks_usec()
	if Input.is_physical_key_pressed(KEY_W)!=thrust: key(KEY_W,thrust)
	if Input.is_physical_key_pressed(KEY_A)!=(steer<0): key(KEY_A,steer<0)
	if Input.is_physical_key_pressed(KEY_D)!=(steer>0): key(KEY_D,steer>0)
	Input.flush_buffered_events()
	var row := {"label":label,"start":start,"smoothing":_smooth,"frames":0,"picks":0,"blends":0,
		"first_response_step":-1,"response_draw_ms":-1.0,"max_offset_cells":0.0,"max_offset_px":0.0,
		"max_angle_deg":0.0,"max_blend_delay_ms":0.0,"mean_blend_delay_ms":0.0}
	evidence.append(row)
	var initial: Vector2 = ui.body_state(1).position
	var member: int = host.rapier_bridge._members[0].instance_id
	while physical_tick() < start+duration and Time.get_ticks_usec()-pressed < (60000000 if _software else 10000000):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if not check(host._actor_window_has_focus() and not host.paused,"focused during "+label): return false
		var frame: Dictionary = host.workbench_presentation_frame
		if not check(ui._submitted_pick_frame_valid(frame) and frame.poses.has(0),"admitted draw"): return false
		var receipt: Dictionary = frame.physical_frame.instances[member]
		var exact: Transform2D = receipt.pose
		var shown: Transform2D = frame.get("interpolated_poses",frame.poses)[0]
		if not check(frame.poses[0]==exact and frame.follow_target==shown.origin,
				"accepted endpoint intact and Follow uses displayed hull"): return false
		var mapping: Transform2D = frame.camera_mapping
		row.frames += 1
		row.max_offset_cells = maxf(row.max_offset_cells,shown.origin.distance_to(exact.origin))
		row.max_offset_px = maxf(row.max_offset_px,(mapping*shown.origin).distance_to(mapping*exact.origin))
		row.max_angle_deg = maxf(row.max_angle_deg,rad_to_deg(absf(angle_difference(exact.get_rotation(),shown.get_rotation()))))
		if frame.has("interpolated_poses"):
			var gap: int = frame.physical_frame.completed_usec - frame.interpolation_from.completed_usec
			var delay: float = (1.0-frame.interpolation_alpha)*gap/1000.0
			row.blends += 1
			row.mean_blend_delay_ms += delay
			row.max_blend_delay_ms = maxf(row.max_blend_delay_ms,delay)
		if not check(ui.presented_part_at(shown.origin).get("member_id")==member,"centre pick uses the visible hull"): return false
		row.picks += 1
		if _witness.is_empty() and thrust and physical_tick()>start+5 and (not _smooth or shown!=exact):
			if not _probe_edge(frame,shown,exact,member): return false
		var boat: Dictionary = ui.actor_observation(1).boat
		row.torque = boat.steering_torque
		row.throttle = boat.throttle
		# Report the first drawn endpoint carrying the requested actuator sign.
		# Release waits for steering to go neutral before the throttle finishes slewing.
		# A software renderer draws behind the clock, so there the drawn step need not be the newest.
		if row.first_response_step < 0 and receipt.step > start and (receipt.step==physical_tick() or _software) \
				and signf(row.torque)==steer and (not thrust or row.throttle>0.0):
			row.first_response_step = receipt.step
			row.response_draw_ms = (now-pressed)/1000.0
	row.end_step = physical_tick()
	row.mean_blend_delay_ms /= maxi(1,row.frames)
	row.dx = Vector2(ui.body_state(1).position).x-initial.x
	row.angle_deg = rad_to_deg(float(ui.body_state(1).rotation))
	return check(row.end_step>=start+duration and host.rapier_bridge.manual_step_count()-first_manual==row.end_step-start \
		and row.first_response_step>start and signf(row.torque)==steer and (row.throttle>0 if thrust else is_zero_approx(row.throttle)) \
		and (row.blends>0 if _smooth else row.blends==0 and row.max_offset_cells==0.0),"held controls and display / "+label)


func _probe_edge(frame: Dictionary, shown: Transform2D, exact: Transform2D, member: int) -> bool:
	# Probe real framebuffer pixel centres at the stepped edges. Only the
	# detached comparison ignores smoothing. Neither receipt is rewritten.
	var mapping: Transform2D = frame.camera_mapping
	var local_from_screen: Transform2D = frame.screen_transform.affine_inverse()
	var endpoint := frame.duplicate()
	endpoint.erase("interpolated_poses")
	for part: Dictionary in _hull:
		for side: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var edge: Vector2 = part.center + part.size*side*0.5
			var pixel := (mapping*(shown*edge)).floor()+Vector2(0.5,0.5)
			var local := local_from_screen*pixel
			if not frame.content_rect.has_point(local): continue
			var point: Vector2 = host.world_position_from_local_point(local,true)
			if not Rect2(part.center-part.size*0.5,part.size).has_point(shown.affine_inverse()*point): continue
			var raw: Dictionary = host.physical_actor_session.pick_workbench_part(point,endpoint)
			if _smooth and not raw.is_empty(): continue
			if not _smooth and raw.get("member_id")!=member: continue
			var hit: Dictionary = ui.presented_part_at(point)
			_witness = {"pixel":pixel,"world":point,"step":frame.rapier_step,
				"shown":hit.get("member_id",-1),"endpoint":raw.get("member_id",-1),
				"offset_cells":exact.origin.distance_to(shown.origin)}
			return check(hit.get("member_id")==member,"screen edge hits submitted hull")
	return true
