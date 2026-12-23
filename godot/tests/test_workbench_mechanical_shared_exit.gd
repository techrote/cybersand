extends "res://tests/test_workbench_mechanical_shared.gd"

# End a paused ordinary Workbench directly, without first requesting
# Restore start. Main must also retire the independently rooted actor space.
func shared() -> void:
	if not check(bench.step_once(),"ordinary frontier"): return
	if not await until(ready_actor,"ordinary tick",8000): return
	controller._mixed.button_pressed = true
	if not check(controller.enable().accepted,"admit shared owner " + str(bench.message)): return
	if not check(bench.step_once(),"single shared interval"): return
	if not await until(func() -> bool: return not bench.step_pending and controller.completed_intervals == 1,
			"shared interval published",5000): return
	var session: WeakRef = weakref(host.physical_actor_session)
	var view: WeakRef = weakref(host._accepted_physical_candidate.viewport)
	var worker: RefCounted = host.simulation_worker
	var owner: RefCounted = controller.material._owner
	var space_id: int = owner._space.get_id()
	host.queue_free()
	host = null
	bench = null
	controller = null
	for index: int in 4: await process_frame
	check(session.get_ref() == null and view.get_ref() == null,"normal exit releases shared graph and sibling viewport")
	check(not worker._mechanical_lease_active and not worker._running,"normal exit releases joined worker")
	check(not get_meta(owner.LEASES_META,{}).has(space_id) and not has_meta(Main.PHYSICS_RETIREMENT_META),
		"normal exit leaves no physical lease or pending collector")
