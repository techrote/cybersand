extends "res://tests/test_workbench_session_lifetime.gd"

# Real holds, left through the visible override and through bounded automatic
# recovery. The refusal comes from the worker's own admission check; the
# unknown World comes from the ordinary publication fence.
const PATCH := Vector2i(300,60)


func held() -> bool: return not ui._held_owner_reason().is_empty()


# The worker loses the identity it admitted, so its own check refuses the next actor frame.
func refuse_frame() -> bool:
	var worker: Object = host.simulation_worker
	worker._mutex.lock()
	worker._workbench_sample = worker._workbench_sample.duplicate()
	worker._workbench_sample.epoch = int(worker._workbench_sample.epoch)-1
	worker._mutex.unlock()
	host._publish_physical_body_state()
	return check("workbench_identity" in host._workbench_frame_error and host.paused,"refused frame holds play")


func exercise() -> bool:
	var ready: bool = await until(paused_publication,"ready")
	if not ready or not check(ui.place(WISP,Vector2(405,120)),"add a Wisp / "+str(ui.message)): return false
	if not await until(func() -> bool: return paused_publication() and ui.applied.actors.size()==2,"two actors"): return false
	check(not ui.holds.automatic,"a test script keeps the strict hold")
	check(not ui.holds.visible and not ui.holds.resume_held(),"no override without a hold")
	if not check(ui.paint(PATCH,Setup.WALL),"paint a marker"): return false
	if not await until(paused_publication,"marker"): return false
	if not check(ui.toggle_pause(),"play") or not await advance("before the hold",30): return false

	if not refuse_frame(): return false
	var session: int = host.physical_actor_session.get_instance_id()
	var at: Vector2 = ui.body_state(2).position
	var tick: int = physical_tick()
	for i: int in 30: await process_frame
	check(held() and physical_tick()==tick and ui.holds.visible and not ui.holds._button.disabled,"strict hold waits and offers Continue")
	check(not ui.toggle_pause() and not ui.paint(PATCH+Vector2i(40,0),Setup.WALL),"Play and paint still wait for the choice")
	# Stay paused here, so the pose is the rebuilt one and not a later one.
	if not check(ui.holds.resume_held(false),"Continue / "+str(ui.message)): return false
	if not await until(func() -> bool: return not held() and installed() and host.physical_actor_session.get_instance_id()!=session,"Continue installs a new owner / "+str(ui.message)): return false
	check(ui.body_state(2).position.distance_to(at)<0.5,"actor continues where it stood / %s %s" % [at,ui.body_state(2).position])
	check(ui.applied.actors.size()==2 and int(host.image.get_pixelv(PATCH).r8)==Setup.WALL,"painted cells and roster kept")
	if not await until(paused_publication,"rebuilt and paused") or not check(ui.toggle_pause(),"play again") or not await advance("after Continue",30): return false
	check(ui.holds.recoveries==1 and not ui.holds.visible,"one recovery counted")

	ui.holds.automatic = true
	for round: int in ui.holds.LIMIT:
		session = host.physical_actor_session.get_instance_id()
		if not refuse_frame(): return false
		if not await until(func() -> bool: return not held() and installed() and not host.paused and host.physical_actor_session.get_instance_id()!=session,"automatic recovery %d / %s" % [round+1,ui.message]): return false
		if not await advance("after automatic recovery %d" % (round+1),20): return false
	if not refuse_frame(): return false
	for i: int in 60: await process_frame
	check(held() and ui.holds.visible and host.paused,"the fourth hold in the window waits for the owner")
	ui.holds.automatic = false
	if not check(ui.holds.resume_held(false),"override after the limit / "+str(ui.message)): return false
	if not await until(func() -> bool: return not held() and paused_publication(),"paused owner after override"): return false

	# A World this Workbench holds no receipt for.
	host._workbench_world_generation -= 1
	if not check(ui.paint(PATCH+Vector2i(0,30),Setup.WALL),"publish past the fence / "+str(ui.message)): return false
	if not await until(func() -> bool: return not ui.adoption_hold.is_empty(),"unknown World holds"): return false
	await process_frame
	check(ui.holds.visible and not ui.holds._button.disabled,"same canvas can continue")
	session = host.physical_actor_session.get_instance_id()
	ui.holds._button.pressed.emit()
	if not await until(func() -> bool: return ui.adoption_hold.is_empty() and paused_publication() and host.physical_actor_session.get_instance_id()!=session,"override adopts the newer World / "+str(ui.message)): return false
	check(int(host.image.get_pixelv(PATCH+Vector2i(0,30)).r8)==Setup.WALL,"cells painted before the hold are visible")
	if not check(ui.toggle_pause(),"play after override") or not await advance("after override",30): return false
	return check(ui.toggle_pause(),"pause") and await until(paused_publication,"settled")
