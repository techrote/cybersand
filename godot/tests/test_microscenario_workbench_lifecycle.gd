extends SceneTree

const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")

const Pack = preload("res://scripts/microscenario_reference_pack.gd")
var assertions: int = 0
var failures: int = 0

func expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error(message)

func wait_for(predicate: Callable, timeout_ms: int = -1) -> bool:
	if timeout_ms < 0:
		timeout_ms = Watchdogs.milliseconds("operation_seconds")
	var deadline: int = Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if predicate.call(): return true
	return false

func _init() -> void:
	call_deferred("run")

func run() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads", 1)
	root.size = Vector2i(1600,1200)
	var definition: Dictionary = Pack.interaction_fixture()

	# Desktop owner: opening Definition JSON is a modal pause boundary. A bounded
	# run may have one already-admitted step, but no further steps may be scheduled.
	var desktop: Control = load("res://main.tscn").instantiate()
	root.add_child(desktop)
	await process_frame
	expect(desktop.microscenario_apply_definition(definition,"Inspect"),"desktop definition refused")
	expect(await wait_for(func() -> bool: return desktop.pending_microscenario_apply.is_empty() and desktop.tower_context.get("micro_active",false)),
		"desktop definition did not acknowledge")
	expect(desktop.simulation_worker.live_scenario_outcome(desktop._microscenario_request_serial).is_empty(),
		"successful Main adoption acknowledges the exact owner receipt")
	desktop._refresh_microscenario_controls()
	var panel: CyberMicroScenarioPanel = desktop.microscenario_panel
	var bench: CyberMicroScenarioWorkbench = panel.workbench
	expect(bench.run_declared_window(),"desktop bounded run refused")
	expect(await wait_for(func() -> bool: return int(desktop.tower_context.get("tick",0)) >= 5),"desktop bounded run did not progress")
	panel._open_definition()
	var modal_tick: int = int(desktop.tower_context.get("tick",0))
	expect(panel.definition_dialog.visible and desktop.paused,"definition modal did not pause")
	expect(bench._run_target < 0 and bench._awaiting_tick < 0,"definition modal left bounded-run driver active")
	await create_timer(0.5).timeout
	var after_modal_tick: int = int(desktop.tower_context.get("tick",0))
	expect(after_modal_tick <= modal_tick + 1,"definition modal continued bounded stepping")
	panel.definition_dialog.hide()

	# Clean view stays clean across normal status refresh, including the telemetry label.
	desktop.debug_stats_visible = true
	desktop.microscenario_toggle_hud()
	expect(desktop.microscenario_hud_hidden and not desktop.status_label.visible,"F8 did not hide status telemetry")
	desktop.update_status()
	expect(not desktop.status_label.visible,"normal status refresh restored telemetry in clean view")
	desktop.microscenario_toggle_hud()

	# The ordinary application admits only one scene replacement at a time.
	# Exercise a live command overwrite and Stop without yielding to Main.
	# The native thread may win the race; committed and stopped are both
	# legitimate outcomes, but an abandoned pending receipt is not.
	expect(desktop.microscenario_apply_definition(definition,"Inspect"),"second live scenario request refused")
	var pending_serial: int = desktop._microscenario_request_serial
	expect(not desktop.microscenario_apply_definition(definition,"Inspect"),"overlapping Main scenario unexpectedly admitted")
	expect(int(desktop.pending_microscenario_apply.get("serial",0)) == pending_serial,
		"overlap changed the admitted Main identity")
	expect(desktop.simulation_worker.queue_lab({"step":true},true),"live successor command refused")
	desktop.simulation_worker.stop_worker()
	var terminal: Dictionary = desktop.simulation_worker.live_scenario_outcome(pending_serial)
	expect(not terminal.is_empty() and terminal.get("status","") in ["superseded","committed","refused","stopped"]
		and int(terminal.get("revision",0)) > 0 and int(terminal.get("completed_usec",0)) >= int(terminal.get("admitted_usec",1))
		and (terminal.get("status","") == "committed" or not str(terminal.get("reason","")).is_empty()),
		"admitted scenario did not reach an explicit terminal owner outcome")
	desktop.consume_worker_snapshot()
	desktop._reconcile_live_scenario_outcome()
	expect(desktop.pending_microscenario_apply.is_empty() and desktop._pending_physical_candidate == null
		and desktop.simulation_worker.live_scenario_outcome(pending_serial).is_empty(),
		"Main left a stopped or superseded transaction awaiting adoption")

	# A live application request to a stopped worker must not report success
	# or leave a pending transition that no owner can acknowledge.
	var retained_pause: bool = desktop.paused
	var retained_mode: String = desktop.microscenario_mode
	desktop.simulation_worker.stop_worker()
	expect(not desktop.simulation_worker.queue_lab({"step":true},true),"stopped live owner refuses command")
	expect(not desktop.microscenario_apply_definition(definition,"Inspect"),"stopped owner refuses application transition")
	expect(desktop.pending_microscenario_apply.is_empty() and desktop._pending_physical_candidate == null,
		"queue refusal retires pending transaction and prepared graph")
	expect(not desktop.microscenario_error.is_empty() and desktop.paused == retained_pause
		and desktop.microscenario_mode == retained_mode,"queue refusal reports error and restores retained state")
	desktop.simulation_worker.stop_worker()
	desktop.rapier_bridge.shutdown()
	desktop.queue_free()
	await process_frame

	# Synchronous Web owner: resetting the same complete definition invalidates the
	# old run waiter immediately. The definition hash is not a World-instance identity.
	var web: Control = load("res://web_main.tscn").instantiate()
	root.add_child(web)
	await process_frame
	web.focused = true
	web.ui.close_menu()
	expect(web.ready_to_play and web.microscenario_apply_definition(definition,"Inspect"),"Web definition refused")
	web._refresh_microscenario_controls()
	var web_bench: CyberMicroScenarioWorkbench = web.microscenario_panel.workbench
	expect(web_bench.run_declared_window(),"Web bounded run refused")
	web.microscenario_reset()
	web._refresh_microscenario_controls()
	expect(int(web.native_world.get_tick_index()) == 0,"same-definition reset did not rebuild at tick zero")
	expect(web_bench._run_target < 0 and web_bench._awaiting_tick < 0,"same-definition reset retained stale bounded-run waiter")
	expect(not web.tower_single_step,"same-definition reset left a stale single-step command")
	await create_timer(0.25).timeout
	web._refresh_microscenario_controls()
	expect(web.microscenario_error.is_empty(),"valid same-definition reset later reported a false run timeout")
	web.rapier_bridge.shutdown()
	web.queue_free()
	await process_frame

	print("MICROSCENARIO_WORKBENCH_LIFECYCLE: %d assertions; %d failures" % [assertions,failures])
	quit(1 if failures else 0)
