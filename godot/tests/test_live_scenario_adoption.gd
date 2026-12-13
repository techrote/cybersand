extends SceneTree

# Actual Main and native worker: hold Main's process callback after queueing,
# let two native generations commit, then consume the latest immutable frame.
# This is an adoption/ownership witness, not a graphical readiness measurement.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Pack = preload("res://scripts/microscenario_reference_pack.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("LIVE_SCENARIO_ADOPTION: " + message)
	return value

func wait_for(predicate: Callable) -> bool:
	var until := Time.get_ticks_msec()+Watchdogs.milliseconds("main_ack_seconds")
	while Time.get_ticks_msec()<until:
		if predicate.call(): return true
		await process_frame
	return false

func run() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	var desktop: Control = load("res://main.tscn").instantiate()
	root.add_child(desktop)
	desktop.set_process(false)
	var definition: Dictionary = Pack.interaction_fixture()
	check(desktop.microscenario_apply_definition(definition,"Inspect"),"ordinary Main admits the first replacement")
	var first_serial: int = desktop._microscenario_request_serial
	var worker = desktop.simulation_worker
	if check(await wait_for(func() -> bool: return worker.live_scenario_outcome(first_serial).has("published_usec")),
			"first native generation commits while Main remains unadopted"):
		var first: Dictionary = worker.live_scenario_outcome(first_serial)
		check(not desktop.pending_microscenario_apply.is_empty(),"native publication alone does not claim Main adoption")
		var next_serial: int = first_serial+1
		check(worker.queue_lab({"scenario_reset":definition,"scenario_request_serial":next_serial,
			"scenario_mode":"Inspect","sampled_character_enabled":false},true),"independent native successor admits")
		if check(await wait_for(func() -> bool: return worker.live_scenario_outcome(next_serial).has("published_usec")),
				"successor commits and publishes before Main observes either generation"):
			var successor: Dictionary = worker.live_scenario_outcome(next_serial)
			check(int(successor.world_generation)>int(first.world_generation),"two distinct real native generations exist")
			desktop.consume_worker_snapshot()
			desktop._reconcile_live_scenario_outcome()
			check(desktop.pending_microscenario_apply.is_empty() and desktop._pending_physical_candidate == null,
				"overtaken Main transaction retires its pending graph")
			check(desktop.paused and desktop.microscenario_error.contains("newer World"),
				"Main reports the committed-but-unadoptable result and pauses")
			check(worker.live_scenario_outcome(first_serial).is_empty(),"Main acknowledges exactly the retired first receipt")
			check(worker.live_scenario_outcome(next_serial).status == "committed",
				"Main retirement neither rolls back nor acknowledges the successor")
			worker.acknowledge_live_scenario_outcome(next_serial)
			# Adverse early acknowledgement removes terminal evidence before its
			# actual Main consumer. A matching mailbox alone must not then adopt.
			check(desktop.microscenario_apply_definition(definition,"Inspect"),
				"next Main request admits after the overtaken transaction retires")
			var missing_serial: int = desktop._microscenario_request_serial
			if check(await wait_for(func() -> bool: return worker.live_scenario_outcome(missing_serial).has("published_usec")),
					"missing-receipt adverse control first produces a real native commit"):
				worker.acknowledge_live_scenario_outcome(missing_serial)
				desktop.consume_worker_snapshot()
				check(not desktop.pending_microscenario_apply.is_empty()
					and int(desktop.pending_microscenario_apply.serial) == missing_serial,
					"missing terminal evidence cannot turn the matching mailbox into successful adoption")
	worker.stop_worker()
	desktop.queue_free()
	await process_frame
	print("LIVE_SCENARIO_ADOPTION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
