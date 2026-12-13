extends "res://tests/test_art_owner_evaluator_sessions.gd"

# The canonical case retains the original complete engine watchdog. This
# adversarial close boundary uses the real pending Main and navigation callback.
const CloseWatchdogs = preload("res://tests/support/ci_execution_policy.gd")
var closing_entries: Array[String] = []
var closing_owners: Array[WeakRef] = []
var pending_worker: Variant
var pending_worker_was_started := false
var navigation_refusals: Array[String] = []
var stale_owner_callback_refused := false
var late_scene_injection := ""


func observe_closing_entry() -> void:
	var scene: Node = current_scene
	closing_entries.append(scene.scene_file_path)
	closing_owners.append(weakref(scene))
	if scene.scene_file_path == "res://main.tscn":
		pending_worker = scene.simulation_worker
		pending_worker_was_started = pending_worker != null and pending_worker._thread.is_started()
		# Current navigation binds its deferred callback to this actual owner.
		# Its stale identity must be refused once the observer retires Main.
		var navigation: Node = root.get_node("FeatureNavigation")
		navigation.navigation_failed.connect(func(reason: String) -> void: navigation_refusals.append(reason))
		navigation._change_to_launcher.call_deferred(scene.get_instance_id())
		inject_late_scene_for_close.call_deferred()


func inject_late_scene_for_close() -> void:
	var navigation: Node = root.get_node("FeatureNavigation")
	stale_owner_callback_refused = current_scene == null and navigation_refusals.size() == 1 \
		and navigation.last_error == navigation_refusals[0] \
		and navigation.last_error.begins_with("The session changed before navigation completed.") \
		and not navigation._launcher_change_pending
	check(stale_owner_callback_refused, "current navigation refuses the retired Main identity")
	# Explicit observer-only adversary: the real engine admits another scene
	# while closing. This does not claim ordinary navigation authorized it.
	var error: Error = change_scene_to_file("res://feature_launcher.tscn")
	if check(error == OK, "real engine accepts the separate late-scene teardown adversary"):
		late_scene_injection = "engine_deferred_observer_only"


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
		"close observed both actual pending Main and injected late engine launcher")
	check(stale_owner_callback_refused and late_scene_injection == "engine_deferred_observer_only",
		"stale navigation refusal and separate late-scene adversary both executed")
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
		"stale_owner_callback_refused":stale_owner_callback_refused,"late_scene_injection":late_scene_injection,
		"pending_worker_was_started":pending_worker_was_started,"physical_input_qualified":false}))
	print("ART_OWNER_EVALUATOR_TRANSITION_CLOSE: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
