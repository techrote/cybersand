extends "res://tests/test_workbench_same_frame_integration.gd"

# Delay only the delivery of one actual native reply. The workbench itself
# issues its original callback and spends it once, without a new clock.
class WakeHost extends Host:
	func _hold_flight_callback(snapshot: CyberSimulationSnapshot) -> void:
		super._hold_flight_callback(snapshot)
		var owner = simulation_worker as DelayedDeliveryWorker
		if finished or phase.is_empty() or owner.withheld == null or _held_flight_callbacks == 0:
			return
		# A previous held callback may already have consumed that reply at
		# physics entry. Wait for a callback that owns this exact sample.
		if owner.withheld.lab_context.get("workbench_completed_sample") != _workbench_wait_sample:
			owner.withheld = null
			owner.held_frame = -1
			return
		owner.delay_enabled = false
		var serial := _workbench_wait_sample
		var before: int = physical_actor_session.tick
		var manual_before: int = rapier_bridge.manual_step_count()
		var reads_before: int = owner.try_reads
		var serviced_before := _serviced_flight_callbacks
		var commands_before: int = physical_actor_session.accepted_commands
		checks.call(_held_flight_callbacks == 1 and owner.withheld.lab_context.get("workbench_completed_sample") == serial,
			phase + " single held callback represents the exact returned sample")
		match phase:
			"cancel": physical_actor_session.cancel_input(0,physical_actor_session.epoch,&"human")
			"pause":
				checks.call(shared_workbench.toggle_pause(),"ordinary pause")
				checks.call(_held_flight_callbacks == 0 and _held_flight_ticket.is_empty(),
					"cancel immediately even between two callbacks")
			"expired": _held_flight_times[0] -= 100001
		_service_held_flight_callback()
		_service_held_flight_callback()
		var delta: int = physical_actor_session.tick - before
		var expected: int = 1 if phase == "positive" else 0
		checks.call(delta == expected and _serviced_flight_callbacks - serviced_before == expected,
			phase + " only one real step can be spent")
		checks.call(rapier_bridge.manual_step_count() - manual_before == expected and _held_flight_callbacks == 0,
			phase + " native actor admission and Rapier agree, no debt")
		checks.call(owner.try_reads - reads_before == expected and physical_actor_session.accepted_commands == commands_before,
			phase + " no new input, no duplicate response or stale retrieval")
		if expected == 1:
			checks.call(physical_actor_session.bridge.last_application.accepted and _workbench_wait_sample > serial,
				"honour the same response application and new outgoing sample")
		rows.append({"phase":phase,"before":before,"after":physical_actor_session.tick,"sample":serial})
		paused = true
		physical_actor_session.set_suspended(true)
		update_worker_frame_state()
		finished = true


func _initialize() -> void:
	Engine.max_fps = 60
	Engine.physics_ticks_per_second = 60
	_run.call_deferred()


func _run() -> void:
	set_meta("cybersand_feature","shared_workbench")
	var loaded: Control = load("res://main.tscn").instantiate()
	loaded.set_script(WakeHost)
	host = loaded
	worker = DelayedDeliveryWorker.new()
	host.simulation_worker = worker
	host.checks = check
	root.add_child(host)
	root.size = Vector2i(1280,800)
	if check(await until(func() -> bool: return host.shared_workbench != null and not host.shared_workbench.applied.is_empty()),"Workbench ready"):
		host.paused = true
		host.update_worker_frame_state()
		await until(func() -> bool: var snap: CyberSimulationSnapshot = worker.take_latest_snapshot(0); return snap != null and snap.paused)
		var setup: Dictionary = Setup.fresh(PackedInt32Array(host.shared_workbench.applied.liquid_policy),Vector2i(512,512))
		setup.actors = [Setup.instance("needle",1,Vector2(240,160)),Setup.instance(Setup.BARREL,2,Vector2(320,260))]
		setup.next_id = 3
		setup.selected = 1
		setup.edits = [[100,280,300,8,58],[240,210,12,2]]
		var epoch: int = host._physical_epoch
		if check(host.shared_workbench.apply(setup),"real two-actor native Workbench is admitted") \
			and check(await until(func() -> bool: return host.pending_microscenario_apply.is_empty() \
				and host._physical_epoch > epoch and host._physical_terrain_ready),"native World, real Rapier actors and exact terrain install"):
			var enabled: bool = "--independent-simulation" in OS.get_cmdline_user_args()
			check(host._independent_handoff == enabled and worker._notify_sample_completion == enabled,
				"mode selection binds notification and actor wake")
			if enabled:
				for mode: String in ["positive","cancel","pause","expired"]:
					worker.previous = worker.take_latest_physics_snapshot()
					worker.withheld = null
					worker.held_frame = -1
					worker.delay_enabled = true
					host.phase = mode
					host.finished = false
					check(host.shared_workbench.toggle_pause(),mode + " ordinary resume admitted")
					check(await until(func() -> bool: return host.finished),mode + " executes a real withheld callback")
					if not host.finished: break
					await until(func() -> bool: var snap: CyberSimulationSnapshot = worker.take_latest_snapshot(0); return snap != null and snap.paused)
			else:
				check(host.shared_workbench.toggle_pause(),"stock resume")
				check(await until(func() -> bool: return host.physical_actor_session.tick >= 10),"stock progression")
				check(host._independent_holds == 0 and host._serviced_flight_callbacks == 0,"stock has no wake")
	var rows: Array = host.rows.duplicate(true)
	host.queue_free()
	await process_frame
	await process_frame
	check(not worker._thread.is_started() and worker.take_latest_physics_snapshot() == null,"joined with no retired authority")
	print("INDEPENDENT_HANDOFF ",JSON.stringify({"checks":checks,"failures":failures,"rows":rows}))
	quit(0 if failures.is_empty() else 1)
