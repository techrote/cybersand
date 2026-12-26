extends "res://tests/test_workbench_mechanical_support.gd"

func ready_actor() -> bool:
	if not installed() or host.physical_actor_session == null or not host._physical_terrain_ready: return false
	var state: Dictionary = host.simulation_worker.paint_state()
	return not bench.step_pending and host.physical_actor_session._suspended and host.latest_snapshot != null \
		and state.get("paused",false) and state.tick==host.latest_snapshot.tick_index

func include_peer() -> bool:
	return false

func run() -> void:
	root.size = Vector2i(1280,720)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var start: Dictionary = Scenarios.create("authoring",bridge.default_liquid_policy())
	start.actors.append(Setup.instance("pixeltank_scout",1,Vector2(88,425)))
	start.next_id = 2
	if include_peer():
		start.actors.append(Setup.instance("pixeltank_scout",2,Vector2(288,425)))
		start.next_id = 3

	start.selected = 1
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start,"workbench_water_options":{"workbench_worker_threads":1}})
	if not check(change_scene_to_file("res://main.tscn") == OK,"ordinary Main opens"): finish();return
	if not await until(func()->bool: return current_scene != null and current_scene.get("shared_workbench")!=null,"opening",15000): finish();return
	host=current_scene
	bench=host.shared_workbench
	host.open_workbench_mechanics()
	controller=host.workbench_mechanics
	controller._panel.hide()
	if await until(ready_actor,"actor installed",14000): await shared()
	finish()

func shared() -> void:
	var session: Node = host.physical_actor_session
	var bridge: RefCounted = session.bridge
	var body: RigidBody2D = session.bodies().front()
	var rid := body.get_rid()
	var space := PhysicsServer2D.body_get_space(rid)
	var worker: RefCounted = host.simulation_worker
	var world: Object = worker._world
	check(not controller.enable().accepted and not controller.owns_world(),"default exclusive lease refuses roster")
	if not check(bench.step_once(),"ordinary frontier"): return
	if not await until(ready_actor,"ordinary tick",8000): return
	var initial: int = session.tick
	var origin: int = world.get_tick_index()
	var previous: int = bridge.manual_step_count()
	controller._mixed.button_pressed = true
	var result: Dictionary = controller.enable()
	print("MIXED_BEGIN ",result," ",initial," ",origin," ",bridge._serial)
	if not check(result.accepted,"mixed enabled "+str(bench.message)): return
	var owner: RefCounted = controller.material._owner
	owner.shared_contact_trace_enabled=true
	check(controller.material._viewport==null and host.physical_actor_session==session and owner._space==space \
		and body.get_rid()==rid and worker._world==world and world.get_tick_index()==origin,"preserve actor, space, World and frontier")
	check(bridge._lease_space_id==0 and owner._lease_space_id==space.get_id() and bridge.hard_surface_shape_count()==0,"one stepper and terrain")
	bridge.step()
	check(not bridge.step_compatibility().accepted and not bridge.advance().accepted and bridge.manual_step_count()==previous,"no second stepper")
	if not check(bench.step_once(),"single shared interval"): return
	if not await until(func()->bool: return not controller.active() or (not bench.step_pending and controller.completed_intervals>0),"first step",5000):return
	print("MIXED_FIRST ",str(controller.last_interval).left(400)," ",controller.fault)
	if not check(controller.active(),"step "+controller.fault):return
	for i: int in 5: await physics_frame
	check(session.tick==initial+1 and world.get_tick_index()==origin+1,"paused with one interval")
	if not await _advance(165):
		print("MIXED_HOLD ",controller.completed_intervals," ",controller.last_interval)
		return
	var hits: Array=owner.shared_contact_trace()
	var peak:=0.0
	for hit:Dictionary in hits: peak=maxf(peak,hit.impulse.length())
	print("MIXED_CONTACT ",hits.size()," ",peak," ",hits.front() if not hits.is_empty() else {}," ",bench.body_state(1).position)
	check(peak>0 and not hits.is_empty(),"timber and actor exchanged actual impulse")
	check(actual_count(controller.material.frame(),7)==4*48*12,"timber conserved")
	var turns:int=controller.completed_intervals
	check(session.tick-initial==turns and world.get_tick_index()-origin==turns and bridge.manual_step_count()-previous==turns and owner.manual_step_count()==turns*controller.updates_a_turn(),"one step per turn")
	check(bridge.last_application.accepted and not worker._workbench_display.is_empty(),"native actor packet")
	var strata: Node = bench.ensure_strata()
	# A restart carries the layers with Play (test_workbench_breakable_switch opens whole maps
	# this way). A start whose layers do not fit is refused before anything is given up for it.
	var layers: Dictionary = preload("res://scripts/depth/workbench_layer_document.gd").default_document(Setup.extent_of(bench.applied)*2)
	check(not strata.load_document({"setup":bench.applied,"document":layers}) and not strata.borrows_play_palette() \
		and not host._playable_recovery_queued and controller.active(),"layers that do not fit cannot take the running World")
	# Inject the same hold used for a refused interval. No solver failure is
	# required to test input admission and recovery after the lease stops.
	var serial: int = bench.step_serial
	controller._hold("Test interval held")
	check(controller.owns_world() and not controller.active(),"held owner retains custody")
	check(not bench.toggle_pause() and host.paused and session._suspended \
		and bench.message.contains(controller.fault),"Play preserves fault and suspended actors")
	check(not bench.step_once() and not bench.step_requested and not bench.step_pending \
		and bench.step_serial==serial and bench.message.contains(controller.fault),"held Step cannot leave a pending request")
	for i: int in 3: await physics_frame
	check(host.paused and session._suspended and not bench.busy() and world.get_tick_index()==origin+turns \
		and session.tick==initial+turns,"held native and actor frontiers remain paused and recoverable")
	var old: WeakRef=weakref(session)
	host=null
	if not check(controller.restore_start(),"restore ordinary start"):return
	if not await until(func()->bool: return current_scene!=null and current_scene.get("shared_workbench")!=null and old.get_ref()==null,"retire shared lease",12000):return
	host=current_scene
	bench=host.shared_workbench
	if not await until(ready_actor,"ordinary roster returned",12000):return
	check(not host.workbench_mechanical_active() and host.physical_actor_session.bodies().front().get_rid()!=rid,"new ordinary roster")
