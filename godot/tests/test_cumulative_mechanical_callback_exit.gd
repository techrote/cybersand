extends "res://tests/test_cumulative_mechanical_workbench.gd"

var contact_exit: Dictionary = {}
var native_weak: WeakRef
var worker_weak: WeakRef
var viewport_weak: WeakRef
var main_weak: WeakRef

func from_contact(_other: Node) -> void:
	if not contact_exit.is_empty(): return
	contact_exit["inside_selected_backend_step"] = controller.material._owner._stepping
	contact_exit["native_tick_before"] = int(host.simulation_worker._world.tick_index)
	contact_exit["publication_before"] = int(host.simulation_worker.workbench_mechanical_status().published_tick)
	host.free()
	host = null;bench = null;controller = null
	contact_exit["main_freed_inside_query"] = main_weak.get_ref() == null
	contact_exit["world_retained_inside_query"] = native_weak.get_ref() != null
	contact_exit["worker_retained_inside_query"] = worker_weak.get_ref() != null
	contact_exit["viewport_retained_inside_query"] = viewport_weak.get_ref() != null
	contact_exit["custody_inside_query"] = []
	for custody: RefCounted in get_meta(Main.PHYSICS_RETIREMENT_META,[]):
		contact_exit.custody_inside_query.append(custody.rows())

func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":Scenarios.create("authoring",bridge.default_liquid_policy()),
		"workbench_water_options":{"workbench_worker_threads":1,"workbench_wave_flow":false}})
	check(change_scene_to_file("res://main.tscn") == OK,"actual ordinary callback-exit scene opens")
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,
		"callback-exit Main initializes"): finish();return
	host = current_scene;bench = host.shared_workbench
	if not await until(installed,"callback-exit authored start installs"): finish();return
	host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	controller._panel.hide()
	var admission: Dictionary = controller.enable()
	check(admission.get("accepted",false) or admission.get("pending",false),"callback-exit ordinary enable starts")
	if not await until(func() -> bool: return controller.active() or not controller.fault.is_empty() \
			or (not controller._enable_pending and not controller.last_action.is_empty()),
		"callback-exit mechanical handoff"): finish();return
	if not check(controller.active(),"callback-exit actual material owner active"): finish();return
	var body_id: int = int(controller.material.frame().shards[0].id)
	var body: RigidBody2D = controller.material._owner._material_bodies[body_id].node
	body.contact_monitor = true
	body.body_entered.connect(from_contact)
	native_weak = weakref(host.simulation_worker._world)
	worker_weak = weakref(host.simulation_worker)
	viewport_weak = weakref(controller.material._viewport)
	main_weak = weakref(host)
	check(bench.toggle_pause(),"ordinary Play drives actual contact callback")
	if not await until(func() -> bool: return not contact_exit.is_empty(),"actual contact requests Main teardown"): finish();return
	check(contact_exit.get("inside_selected_backend_step",false),"exit occurs inside actual selected backend interval")
	check(contact_exit.get("main_freed_inside_query",false),"actual Main disappears during contact callback")
	check(contact_exit.get("world_retained_inside_query",false) and contact_exit.get("worker_retained_inside_query",false)
		and contact_exit.get("viewport_retained_inside_query",false),"retirement custody outlives Main and retains query resources")
	check(not contact_exit.get("custody_inside_query",[]).is_empty(),"existing Main retirement registry owns deferred cleanup")
	for row: Dictionary in contact_exit.get("custody_inside_query",[]):
		check(not row.get("complete",true) and row.get("retained_native_worker",false),"query cannot falsely complete native lease retirement")
	if not await until(func() -> bool: return worker_weak.get_ref() == null and native_weak.get_ref() == null \
			and viewport_weak.get_ref() == null,"automatic post-query cleanup releases native and physics resources"): finish();return
	check(not has_meta(Main.PHYSICS_RETIREMENT_META),"completed custody clears inherited retirement registry")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"callback exit leaves no actual mechanical space lease")
	check(current_scene == null,"retired callback does not install an unsolicited replacement scene")
	records.append({"phase":"actual_main_contact_exit","callback":contact_exit,"automatic_cleanup":true})
	finish()
