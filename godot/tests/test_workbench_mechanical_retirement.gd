extends "res://tests/test_workbench_mechanical_material.gd"

var callback: Dictionary = {}
var custody: RefCounted


func from_scene_exit(component: RefCounted, observed: Dictionary, holders: Array[RefCounted]) -> void:
	observed["stop"] = component.stop(true)
	observed["viewport_queued"] = is_instance_valid(component._viewport) and component._viewport.is_queued_for_deletion()
	holders.append(component.retirement_custody())
	observed["early_retry"] = holders[0].retry()
	observed["native_retained"] = is_instance_valid(component._world)


func queued_caller_retirement() -> Dictionary:
	var baseline_children: int = root.get_child_count()
	var value: Dictionary = fixture()
	if not value.admitted.get("accepted",false):
		value.host.free()
		return {"admitted":false}
	var component: RefCounted = value.component
	author(component,Vector2i(60,31),Vector2i(3,1))
	check(component.synchronize().get("accepted",false),"scene-exit fixture actual material body")
	var native_weak: WeakRef = weakref(value.world)
	var component_weak: WeakRef = weakref(component)
	var viewport_weak: WeakRef = weakref(component._viewport)
	var observed: Dictionary = {}
	var holders: Array[RefCounted] = []
	# A bound signal owns its arguments only until the caller is freed. Avoid an
	# awaiting function's captured lambda retaining the test's own component.
	var exit_handler: Callable = from_scene_exit.bind(component,observed,holders)
	value.host.tree_exiting.connect(exit_handler)
	exit_handler = Callable()
	value.component = null
	value.world = null
	component = null
	value.host.queue_free()
	await process_frame
	await process_frame
	value.host = null
	check(observed.get("stop",{}).get("deferred",false),"actual caller tree exit defers sibling viewport removal")
	check(observed.get("viewport_queued",false),"scene exit queues private viewport exactly once")
	check(not observed.get("early_retry",{}).get("complete",true),"immediate custody retry cannot free queued viewport")
	check(observed.get("native_retained",false),"component retains native reference until scene resource retirement")
	check(viewport_weak.get_ref() == null,"queued viewport retires after parent removal completes")
	check(component_weak.get_ref() != null and native_weak.get_ref() != null,"custody survives caller and private viewport deletion")
	var finished: Dictionary = holders[0].retry() if not holders.is_empty() else {}
	check(finished.get("complete",false) and finished.get("receipt",{}).get("requires_world_replacement",false),
		"deferred viewport completion retains old World replacement requirement")
	observed["component_alive_after_retry"] = component_weak.get_ref() != null
	observed["native_alive_after_retry"] = native_weak.get_ref() != null
	check(native_weak.get_ref() == null,"final queued retirement releases the native World")
	check(root.get_child_count() == baseline_children,"queued caller retirement leaves no root viewport orphan")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"queued caller retirement releases physical lease")
	return {"observed":observed,"finished":finished,"component_weak":component_weak}


func from_contact(_other: Node, value: Dictionary, node: RigidBody2D) -> void:
	if not callback.is_empty():
		return
	var component: RefCounted = value.component
	callback["inside_selected_backend_step"] = component._owner._stepping
	custody = component.retirement_custody()
	callback["stop"] = component.stop()
	value.host.free()
	value.host = null
	callback["private_viewport_survived_caller_free"] = is_instance_valid(component._viewport)
	callback["native_world_survived_caller_free"] = component._owner._native_world != null
	callback["body_survived_caller_free"] = is_instance_valid(node)
	callback["custody_during_query"] = custody.rows()
	callback["retry_during_query"] = custody.retry()


func run() -> void:
	var baseline_children: int = root.get_child_count()
	var value: Dictionary = fixture(Vector2i(128,128),156.0)
	if not value.admitted.get("accepted",false):
		value.host.free()
		print("WORKBENCH_MECHANICAL_RETIREMENT ",JSON.stringify({"ok":false,"checks":checks,"failures":failures}))
		quit(1)
		return
	var component: RefCounted = value.component
	author(component,Vector2i(60,104),Vector2i(3,1))
	check(component.synchronize().get("accepted",false),"retirement fixture actual native material admission")
	var node: RigidBody2D = component._owner._material_bodies[component._owner.roster_status().body_ids[0]].node
	var body_weak: WeakRef = weakref(node)
	var view_weak: WeakRef = weakref(component._viewport)
	var component_weak: WeakRef = weakref(component)
	node.contact_monitor = true
	node.body_entered.connect(from_contact.bind(value,node))
	var result: Dictionary = {}
	for interval: int in range(90):
		result = component.advance(4)
		if not callback.is_empty() or not result.get("accepted",false):
			break
	check(not callback.is_empty(),"actual contact callback requested scene teardown")
	check(callback.get("inside_selected_backend_step",false),"caller disappears inside selected backend query interval")
	check(callback.get("stop",{}).get("deferred",false),"first stop explicitly defers in-flight retirement")
	check(callback.get("private_viewport_survived_caller_free",false)
		and callback.get("native_world_survived_caller_free",false) and callback.get("body_survived_caller_free",false),
		"caller deletion preserves private physical and native custody until solver returns")
	check(not callback.get("retry_during_query",{}).get("complete",true),"early custody retry cannot claim premature completion")
	check(result.get("requires_world_replacement",false) and result.get("detail",{}).get("partial",false),
		"consumed partial interval remains explicit after callback retirement")
	check(body_weak.get_ref() == null,"body retires only after backend query returns")
	check(view_weak.get_ref() != null,"independent viewport survives until explicit custody completion")
	check(not value.world.simulation_tick(),"retired native World cannot resume through caller replacement")
	value.component = null
	component = null
	check(component_weak.get_ref() != null,"retirement holder retains the component after caller references disappear")
	var finished: Dictionary = custody.retry() if custody != null else {}
	check(finished.get("complete",false) and int(finished.get("retained_worlds",-1)) == 0
		and int(finished.get("private_viewports",-1)) == 0 and int(finished.get("material_bodies",-1)) == 0,
		"final custody retry releases native reference and physical resources")
	check(view_weak.get_ref() == null and component_weak.get_ref() == null,"retirement holder releases its final strong ownership")
	check(root.get_child_count() == baseline_children,"caller replacement leaves no root viewport orphan")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"callback retirement releases actual physical space lease")
	var queued_exit: Dictionary = await queued_caller_retirement()
	var queued_component: WeakRef = queued_exit.get("component_weak")
	queued_exit.erase("component_weak")
	# Observe component lifetime after the awaiting helper's signal Callable and
	# VM temporaries have left their own scope, not while they retain test inputs.
	await process_frame
	check(queued_component != null and queued_component.get_ref() == null,
		"queued retirement component releases after caller/test callback scopes end")
	print("WORKBENCH_MECHANICAL_RETIREMENT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"callback":callback,"interval":result,"final_custody":finished,"queued_caller_exit":queued_exit}))
	quit(0 if failures.is_empty() else 1)
