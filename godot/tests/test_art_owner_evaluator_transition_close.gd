extends "res://tests/test_art_owner_evaluator_sessions.gd"

# The canonical case retains the original complete engine watchdog. This
# adversarial close boundary uses the real pending Main and navigation callback.
const CloseWatchdogs = preload("res://tests/support/ci_execution_policy.gd")
var closing_entries: Array[String] = []
var closing_owners: Array[WeakRef] = []
var pending_worker: Variant
var pending_worker_was_started := false


func observe_closing_entry() -> void:
	var scene: Node = current_scene
	closing_entries.append(scene.scene_file_path)
	closing_owners.append(weakref(scene))
	if scene.scene_file_path == "res://main.tscn":
		pending_worker = scene.simulation_worker
		pending_worker_was_started = pending_worker != null and pending_worker._thread.is_started()
		# Replay the application's actual already-admitted deferred callback.
		# The observer must retire a later launcher as well as this pending Main.
		root.get_node("FeatureNavigation")._change_to_launcher.call_deferred()


func run() -> void:
	root.size = Vector2i(1920,1080)
	if await until(observer_ready, "actual evaluator installs its native Workbench"):
		check_host("initial")
		if current_scene == host and await return_to_observed_launcher("menu"):
			scene_changed.connect(observe_closing_entry)
			var menu: Control = current_scene
			check(menu.launch("shared_workbench"), "ordinary launcher admits a replacement before close")
			check(current_scene == null, "actual engine replacement exposes the pending-scene boundary")
	await _finish()
	check(current_scene == null, "close leaves no current scene after queued replacements")
	check(closing_entries == ["res://main.tscn","res://feature_launcher.tscn"],
		"close observed both actual pending Main and later deferred launcher")
	for owner: WeakRef in closing_owners:
		check(not is_instance_valid(owner.get_ref()), "every scene admitted during closing was retired")
	check(pending_worker == null or not pending_worker._thread.is_started(),
		"pending Main retains no active native worker after close")
	check(retired_workers == 1, "the original fully installed native worker retired before replacement")
	var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture_report))
	check(report is Dictionary and report.get("teardown_completed", false),
		"diagnostic completion was written only after the observed scene owners retired")
	restore_fixture_profile()
	if FileAccess.file_exists(fixture_report):
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture_report)) == OK,
			"fixture removes only its own diagnostic file")
	print("ART_OWNER_EVALUATOR_TRANSITION_CLOSE_RESULT ", JSON.stringify({"checks":checks,
		"failures":failures,"closing_entries":closing_entries,
		"pending_worker_was_started":pending_worker_was_started,"physical_input_qualified":false}))
	print("ART_OWNER_EVALUATOR_TRANSITION_CLOSE: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
