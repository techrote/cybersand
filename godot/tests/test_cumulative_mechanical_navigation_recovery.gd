extends "res://tests/test_cumulative_mechanical_workbench.gd"

class RefusingNavigation extends "res://scripts/feature_navigation.gd":
	var refuse_scene_change: bool = true
	func _request_launcher_scene() -> Error:
		return ERR_CANT_CREATE if refuse_scene_change else super._request_launcher_scene()

func run() -> void:
	var navigation: Node = root.get_node("FeatureNavigation")
	navigation.set_script(RefusingNavigation)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var recipe: Dictionary = Scenarios.create("authoring",bridge.default_liquid_policy())
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":recipe,
		"workbench_water_options":{"workbench_worker_threads":1,"workbench_wave_flow":false}})
	check(change_scene_to_file("res://main.tscn") == OK,"ordinary mechanical recovery Main opens")
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,
		"recovery Main initializes"): finish();return
	host = current_scene;bench = host.shared_workbench
	if not await until(installed,"recovery authored setup installs"): finish();return
	host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	controller._panel.hide()
	controller.enable()
	if not await until(func() -> bool: return controller.active() or not controller.fault.is_empty(),
		"recovery material admission completes"): finish();return
	if not check(controller.active(),"recovery uses actual same-World mechanical owner"): finish();return
	var old_host: WeakRef = weakref(host)
	var old_world: WeakRef = weakref(host.simulation_worker._world)
	var old_worker: WeakRef = weakref(host.simulation_worker)
	var before: Dictionary = bench.applied.duplicate(true)
	navigation.return_to_launcher()
	check(bench.workspace_layout.exit_dialog.visible,"refused exit still requires ordinary confirmation")
	bench.workspace_layout.exit_dialog.get_ok_button().pressed.emit()
	if not await until(func() -> bool: return not navigation.last_error.is_empty(),
		"actual launcher Error publishes refusal"): finish();return
	check(current_scene == host and not controller.owns_world() and not host.simulation_worker._thread.is_started(),
		"refused scene replacement retains Main after completed mechanical retirement")
	check(host.simulation_worker.workbench_mechanical_status().replacement_required \
		and bench.message.contains("Restore start") and not host._playable_recovery_cancelled,
		"refused exit exposes recoverable authored replacement without reviving old request")
	controller.open_panel()
	check(controller._status.text.contains("ENDED") and controller._enable.disabled and controller._workers.disabled
		and not controller._disable.disabled,"retired owner panel preserves Restore and refuses readmission or worker edits")
	check(bench.workspace_layout._buttons["Structures / Mechanics…"].text.contains("HELD"),
		"ordinary toolbar keeps retired ownership visible outside the panel")
	controller.request_disable()
	check(controller._replace_confirmation.visible,"retired owner retains its practical confirmed Restore control")
	controller._replace_confirmation.hide()
	controller._panel.hide()
	var state_hash: String = host.simulation_worker._world.get_physical_state_hash()
	check(not bench.toggle_pause() and not bench.step_once() and not bench.paint(Vector2i(32,32),58),
		"retired World refuses Play, Step and native edits")
	bench.engine_lab.start_benchmark(false)
	check(not bench.engine_lab._capturing and bench.engine_lab._status.text.begins_with("Structures owns"),
		"retired native owner refuses legacy actor capture")
	check(host.simulation_worker._world.get_physical_state_hash() == state_hash and bench.applied == before,
		"refusal preserves evolved native state and authored start")
	# Reproduce cancellation, refusal and a new Restore in one script turn,
	# before either deferred envelope can run. The cancelled envelope must never
	# inherit the later request's queued flag or overwrite its authored start.
	var cancelled: Dictionary = before.duplicate(true)
	cancelled.material = 58 if int(before.material) != 58 else 2
	check(host.workbench_restart(cancelled),"old restoration queues before cancellation")
	var cancelled_epoch: int = host._playable_recovery_epoch
	host.cancel_playable_session_recovery()
	host.workbench_navigation_refused()
	check(bench.restore_start(),"ordinary Restore is admitted after refused launcher replacement")
	check(host._playable_recovery_epoch > cancelled_epoch + 1,
		"cancellation and new Restore each fence the old deferred envelope")
	host = null;bench = null;controller = null
	if not await until(func() -> bool: return old_host.get_ref() == null and current_scene != null,
		"authored Restore replaces the retired Main"): finish();return
	host = current_scene;bench = host.shared_workbench
	if not await until(installed,"fresh ordinary World acknowledges restoration"): finish();return
	check(old_world.get_ref() == null and old_worker.get_ref() == null,
		"restoration releases the old fenced native World and worker")
	check(bench.applied == before and not host.workbench_mechanical_active() \
		and not host.workbench_mechanical_replacement_required() and host.simulation_worker._thread.is_started(),
		"fresh ordinary owner preserves the authored start and resumes supported native custody")
	navigation.refuse_scene_change = false
	navigation.return_to_launcher()
	check(bench.workspace_layout.exit_dialog.visible,"retry retains the ordinary exit confirmation")
	bench.workspace_layout.exit_dialog.get_ok_button().pressed.emit()
	host = null;bench = null
	if not await until(func() -> bool: return current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn",
		"explicit retry reaches actual launcher"): finish();return
	check(not has_meta("cybersand_feature") and not has_meta(Main.PHYSICS_RETIREMENT_META)
		and (get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"successful retry leaves no stale feature, native custody or mechanical space lease")
	records.append({"phase":"actual_mechanical_navigation_refusal","injected_scene_error":ERR_CANT_CREATE,
		"restored_authored_start":true,"ordinary_menu_retry":true})
	current_scene.queue_free()
	finish()
