extends "res://tests/test_cumulative_mechanical_workbench.gd"

# Repeat the actual ordinary enable/confirmation/replacement lifecycle across
# every cumulative recipe. No replacement World or physical body is fabricated.
const SCENE_WORKERS: Array[int] = [1,2,4,6,1,4]

func open_current() -> bool:
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,
		"ordinary lifecycle Main opens"): return false
	host = current_scene
	bench = host.shared_workbench
	if not await until(installed,"ordinary lifecycle recipe installs"): return false
	host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	controller._panel.hide()
	return check(not controller.owns_world(),"fresh ordinary recipe starts with Structures off")

func admit_current(label: String) -> bool:
	var admission: Dictionary = controller.enable()
	if not check(admission.get("accepted",false) or admission.get("pending",false),label+" enables or prepares ordinary frontier"): return false
	if not await until(func() -> bool: return controller.active() or not controller.fault.is_empty() \
		or (not controller._enable_pending and not controller.last_action.is_empty()),label+" completes native lease transfer"): return false
	return check(controller.active(),label+" has an actual material owner: "+controller.fault+" "+JSON.stringify(controller.last_action))

func run() -> void:
	root.size = Vector2i(1920,1080)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":Scenarios.create(Scenarios.SCENES[0].id,bridge.default_liquid_policy()),
		"workbench_water_options":{"workbench_worker_threads":1,"workbench_wave_flow":false}})
	if not check(change_scene_to_file("res://main.tscn") == OK,"ordinary lifecycle application starts"): finish();return
	for index: int in Scenarios.SCENES.size():
		var scene: Dictionary = Scenarios.SCENES[index]
		print("CMR_SCENE_LIFECYCLE ",JSON.stringify({"scenario":scene.id,"phase":"opening","index":index}))
		if index > 0:
			var replaced: WeakRef = weakref(host)
			var replaced_world: WeakRef = weakref(host.simulation_worker._world)
			if not check(controller.load_scene(scene.id),"active owner requests next ordinary recipe "+scene.id): finish();return
			host = null;bench = null;controller = null
			if not await until(func() -> bool: return replaced.get_ref() == null and current_scene != null,
				"active scene retires before next recipe"): finish();return
			check(replaced_world.get_ref() == null,"scene replacement releases previous native World")
		if not await open_current(): finish();return
		check(host.simulation_worker.paint_materials() == DistrictCatalogue.expected_paint_palette(),"full native palette survives repeated creation "+scene.id)
		var requested: int = SCENE_WORKERS[index]
		if int(host.latest_snapshot.native_worker_request) != requested:
			controller._workers.select(controller._workers.get_item_index(requested))
			if not check(controller.apply_workers(),"ordinary worker selector rebuilds only before enable "+scene.id): finish();return
			if not await until(func() -> bool: return installed() and int(host.latest_snapshot.native_worker_request) == requested,
				"ordinary native worker request is acknowledged"): finish();return
		if not await admit_current(scene.id): finish();return
		print("CMR_SCENE_LIFECYCLE ",JSON.stringify({"scenario":scene.id,"phase":"admitted","native_workers":requested}))
		check(int(host.simulation_worker._world.get_worker_threads()) == requested,
			"leased actual native pool matches ordinary worker selector "+str(requested))
		var world_id: int = host.simulation_worker._world.get_instance_id()
		var token: int = controller.lease_id
		var state_hash: String = host.simulation_worker._world.get_physical_state_hash()
		check(not controller.capture().get("accepted",false),"active coherent capture refuses "+scene.id)
		bench.engine_lab.start_benchmark(false)
		check(not bench.engine_lab._capturing and bench.engine_lab._status.text.begins_with("Structures owns"),
			"legacy actor capture explicitly refuses the mechanical timeline "+scene.id)
		bench.engine_lab.start_pose_trace(false)
		check(not bench.engine_lab._capturing and not host.workbench_pose_trace.active,
			"legacy actor trace does not claim coherent-material continuation "+scene.id)
		check(not controller.apply_workers(),"live native pool change refuses "+scene.id)
		check(host.simulation_worker._world.get_physical_state_hash() == state_hash and controller.active(),
			"unsupported controls preserve the authoritative material state")
		if not await paint_point(Vector2i(32,32),58): finish();return
		print("CMR_SCENE_LIFECYCLE ",JSON.stringify({"scenario":scene.id,"phase":"paint_acknowledged"}))
		var before: int = int(host.simulation_worker._world.tick_index)
		check(bench.toggle_pause(),"ordinary lifecycle Play starts "+scene.id)
		if not await until(func() -> bool: return int(host.simulation_worker._world.tick_index) >= before+3,
			"native and mechanical timeline advances before disable"): finish();return
		check(bench.toggle_pause(),"ordinary lifecycle Pause accepts "+scene.id)
		if not await until(func() -> bool: return host.latest_snapshot.paused,
			"ordinary paused publication reaches the application"): finish();return
		controller.request_disable()
		check(controller._replace_confirmation.visible,"end mechanics opens explicit replacement confirmation")
		controller._replace_confirmation.get_cancel_button().pressed.emit()
		await process_frame
		check(not controller._replace_confirmation.visible and controller.active() and controller.lease_id == token \
			and host.simulation_worker._world.get_instance_id() == world_id,
			"cancelled disable retains the same playable World and owner")
		var old_host: WeakRef = weakref(host)
		var old_world: WeakRef = weakref(host.simulation_worker._world)
		var old_worker: WeakRef = weakref(host.simulation_worker)
		controller.request_disable()
		controller._replace_confirmation.get_ok_button().pressed.emit()
		host = null;bench = null;controller = null
		if not await until(func() -> bool: return old_host.get_ref() == null and current_scene != null,
			"confirmed disable replaces ordinary Main"): finish();return
		if not await open_current(): finish();return
		check(old_world.get_ref() == null and old_worker.get_ref() == null,
			"confirmed disable releases old native and mechanical custody "+scene.id)
		check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
			"confirmed disable leaves no retained mechanical space lease")
		check(host.simulation_worker._thread.is_started() and int(host.latest_snapshot.native_worker_request) == requested,
			"confirmed disable restores the selected ordinary native worker")
		check(host.image.get_pixelv(Vector2i(32,32)).r8 == 58,
			"restored authored start retains acknowledged surrounding native edits")
		if not await admit_current(scene.id+" readmission"): finish();return
		check(bench.step_once(),"readmitted ordinary owner accepts a native interval")
		if not await until(func() -> bool: return not bench.step_pending,"readmission interval acknowledges"): finish();return
		records.append({"phase":"ordinary_scene_lifecycle","scenario":scene.id,"native_workers":requested,
			"admissions":2,"disable_cancel_preserved":true,"confirmed_restore":true,"authored_edit_restored":true,
			"native_tick":int(host.simulation_worker._world.tick_index),"bodies":controller.material.status().body_count})
		print("CMR_SCENE_LIFECYCLE ",JSON.stringify(records.back()))
	var final_world: WeakRef = weakref(host.simulation_worker._world)
	var final_worker: WeakRef = weakref(host.simulation_worker)
	host.queue_free()
	host = null;bench = null;controller = null
	if not await until(func() -> bool: return final_world.get_ref() == null and final_worker.get_ref() == null,
		"last actual Main retires naturally before process exit"): finish();return
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty()
		and not has_meta(Main.PHYSICS_RETIREMENT_META),"repeated ordinary lifecycle ends without leases or deferred custody")
	check(root.find_children("WorkbenchStructuresPhysics","SubViewport",true,false).is_empty(),
		"repeated ordinary lifecycle leaves no private mechanical viewport")
	finish()
