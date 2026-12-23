extends "res://tests/test_workbench_mechanical_shared.gd"

# The same Scout/timber collision as the shared interval regression, but
# destroy Main inside an actual Rapier query. Only retirement may continue.
var callback: Dictionary = {}
var custody: RefCounted

func _retire_during_contact(_other: Node) -> void:
	if not callback.is_empty(): return
	var owner: RefCounted = controller.material._owner
	if not owner._stepping: return
	var candidate: RefCounted = host._accepted_physical_candidate
	var session: Node = candidate.session
	var body: RigidBody2D = session.bodies().front()
	var rid := body.get_rid()
	callback["inside_query"] = true
	host._close_physical_actors()
	candidate.close()
	check(host.physical_actor_session == session and is_instance_valid(body),"ordinary close denied during shared query")
	host.free()
	host = null
	bench = null
	controller = null
	candidate.close()
	var pending: Array = get_meta(Main.PHYSICS_RETIREMENT_META,[])
	if not check(pending.size() == 1,"single mechanical retirement holder"): return
	custody = pending.front()
	callback["early_retry"] = custody.retry()
	callback["retained"] = is_instance_valid(body) and is_instance_valid(session) and session.active() \
		and is_instance_valid(candidate.viewport) and body.get_rid() == rid \
		and PhysicsServer2D.body_get_space(rid) == owner._space and owner._native_world != null

func shared() -> void:
	if not check(bench.step_once(),"ordinary frontier"): return
	if not await until(ready_actor,"ordinary tick",8000): return
	controller._mixed.button_pressed = true
	if not check(controller.enable().accepted,"admit shared owner " + str(bench.message)): return
	var owner: RefCounted = controller.material._owner
	var actor: WeakRef = weakref(host.physical_actor_session)
	var view: WeakRef = weakref(host._accepted_physical_candidate.viewport)
	var body: WeakRef = weakref(host.physical_actor_session.bodies().front())
	var space_id: int = owner._space.get_id()
	for record: Dictionary in owner._material_bodies.values():
		var node: RigidBody2D = record.node
		node.contact_monitor = true
		node.body_entered.connect(_retire_during_contact)
	if not check(bench.toggle_pause(),"play begins"): return
	# Invoke the real owner directly so the caller's own process function
	# cannot be on the stack when a contact removes the scene.
	# In a rendered run, 180 calls in one frame admit only two turns.
	# Keep the normal draw budget. Suppress the automatic caller while
	# driving the same owner safely from this test, once per drawn frame.
	var rendered := DisplayServer.get_name() != "headless"
	if rendered: host.set_physics_process(false)
	for interval: int in 180:
		if rendered: await process_frame
		controller.physics_tick()
		if not callback.is_empty() or not controller.active(): break
	check(controller == null or controller.throttled_callbacks == 0,"contact route has no suppressed callbacks")
	if not check(callback.get("inside_query",false) and custody != null,"contact requested retirement"): return
	check(callback.get("retained",false),"actor, RID, viewport and native owner survive contact")
	var early: Dictionary = callback.early_retry
	check(not early.complete and early.retained_native_worker and early.retained_actor_graph,
		"reentrant retry cannot release the stepping graph")
	check(view.get_ref() != null and not PhysicsServer2D.space_is_active(view.get_ref().world_2d.space),
		"retired shared actors cannot receive an automatic step before cleanup")
	for index: int in 4: await process_frame
	var final: Dictionary = custody.rows()
	check(final.complete and final.shared_actors.complete and not final.retained_actor_graph \
		and not final.retained_native_worker,"automatic retirement closes graph and worker")
	check(actor.get_ref() == null and view.get_ref() == null and body.get_ref() == null,
		"no actor or viewport survives final retirement")
	check(not get_meta(owner.LEASES_META,{}).has(space_id) and not has_meta(Main.PHYSICS_RETIREMENT_META),
		"retired physics space and collector released")
	check(custody.retry() == final,"duplicate final retry is idempotent")
	records.append({"callback":callback,"retirement":final})
