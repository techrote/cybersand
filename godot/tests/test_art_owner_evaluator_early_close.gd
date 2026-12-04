extends "res://tests/run_art_owner_evaluator.gd"

const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
var checks := 0
var failures := 0
var entered_scenes := 0
var previous_report_environment := ""
var fixture_report := ""


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("ART_OWNER_EVALUATOR_EARLY_CLOSE: " + label)


func _initialize() -> void:
	previous_report_environment = OS.get_environment("WB_ART_DIAGNOSTIC_PATH")
	fixture_report = "user://art-owner-evaluator-early-close-%d.json" % OS.get_process_id()
	OS.set_environment("WB_ART_DIAGNOSTIC_PATH", fixture_report)
	scene_changed.connect(func() -> void: entered_scenes += 1)
	super._initialize()
	# Begin closing before the observer's already-deferred _start can run.
	close_before_start()


func close_before_start() -> void:
	await _finish()
	check(entered_scenes == 0, "close before deferred start admits no application scene")
	check(current_scene == null and not is_instance_valid(host) and not is_instance_valid(panel),
		"early close leaves no current owner or diagnostic panel")
	var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture_report))
	check(report is Dictionary and report.get("teardown_completed", false)
		and not report.get("automatic_requests", true),
		"early close writes truthful completed diagnostics without automatic requests")
	OS.set_environment("WB_ART_DIAGNOSTIC_PATH", previous_report_environment)
	if FileAccess.file_exists(fixture_report):
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture_report)) == OK,
			"fixture removes only its own diagnostic file")
	print("ART_OWNER_EVALUATOR_EARLY_CLOSE: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
