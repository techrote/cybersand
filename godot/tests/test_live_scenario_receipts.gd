extends SceneTree

# The owner-loop gate makes queued overwrite/capacity order deterministic.
# Native commit/publication and Stop then execute on the real worker thread.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Pack = preload("res://scripts/microscenario_reference_pack.gd")
var checks := 0
var failures := 0

class GatedWorker extends "res://scripts/simulation_worker.gd":
	var entered := Semaphore.new()
	var release := Semaphore.new()
	func _worker_loop() -> void:
		entered.post()
		release.wait()
		super()

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("LIVE_SCENARIO_RECEIPTS: " + message)
	return value

func wait_for(predicate: Callable) -> bool:
	var until := Time.get_ticks_msec()+Watchdogs.milliseconds("main_ack_seconds")
	while Time.get_ticks_msec()<until:
		if predicate.call(): return true
		await process_frame
	return false

func command(serial: int) -> Dictionary:
	return {"scenario_reset":Pack.interaction_fixture(),"scenario_request_serial":serial,
		"scenario_mode":"Inspect","sampled_character_enabled":false}

func run() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	var worker := GatedWorker.new()
	if not check(worker._world.get_class() == &"CyberNativeCellWorld","actual native adapter is available"):
		finish()
		return
	worker.set_frame_state(0.0,false,true,Vector2i(80,80),Vector2i.ZERO,Vector2i(160,160),0,0,true,false,true)
	if not check(worker.start_worker(Vector2(80,80)) == OK,"real native owner starts"):
		finish()
		return
	worker.entered.wait()
	# The ordinary Water snapshot consumer may supersede more requests than the
	# live-receipt capacity without reserving outcomes that it does not consume.
	for serial: int in range(1000,1000+worker.LIVE_SCENARIO_RECEIPT_CAPACITY+1):
		check(worker.queue_lab(command(serial),true,false),"snapshot-owned supersession %d admits" % serial)
		check(worker.live_scenario_outcome(serial).is_empty(),"snapshot-owned supersession creates no orphan receipt")
	check(worker._live_scenario_receipts.is_empty(),"snapshot-only supersession cannot consume live-receipt capacity")
	check(worker.queue_lab(command(1),true),"first live request enters the bounded mailbox")
	var first: Dictionary = worker.live_scenario_outcome(1)
	check(first.status == "pending" and first.revision > 0,"receipt carries caller serial and owner revision")
	var copied := first.duplicate(true)
	copied.status = "committed"
	check(worker.live_scenario_outcome(1).status == "pending","copied observations cannot change owner custody")
	worker.acknowledge_live_scenario_outcome(1)
	check(not worker.live_scenario_outcome(1).is_empty(),"pending acknowledgement cannot discard authority")
	check(not worker.queue_lab(command(1),true),"duplicate outstanding serial refuses")
	var before_duplicate: Dictionary = worker.live_scenario_outcome(1)
	check(before_duplicate == first,"duplicate refusal preserves the original pending receipt")
	worker._mutex.lock()
	var wrong_revision := {"scenario_request_serial":1,"_owner_request_revision":int(first.revision)+1}
	var wrongly_finished: bool = worker._finish_live_scenario_locked(wrong_revision,"committed","")
	worker._mutex.unlock()
	check(not wrongly_finished and worker.live_scenario_outcome(1).status == "pending",
		"adverse synthetic completion with another admission revision cannot finish the request")
	for serial: int in range(2,worker.LIVE_SCENARIO_RECEIPT_CAPACITY+1):
		check(worker.queue_lab(command(serial),true),"bounded queued successor %d admits" % serial)
		var previous: Dictionary = worker.live_scenario_outcome(serial-1)
		check(previous.status == "superseded" and not str(previous.reason).is_empty()
			and previous.completed_usec >= previous.admitted_usec,"queued predecessor %d has a terminal receipt" % (serial-1))
	var final_serial: int = worker.LIVE_SCENARIO_RECEIPT_CAPACITY
	var final_before: Dictionary = worker.live_scenario_outcome(final_serial)
	check(not worker.queue_lab(command(final_serial+1),true),"full unacknowledged population refuses without eviction")
	check(worker.live_scenario_outcome(final_serial) == final_before
		and not worker.live_scenario_outcome(1).is_empty(),"capacity refusal preserves both oldest and newest custody")
	worker.release.post()
	check(await wait_for(func() -> bool: return worker.live_scenario_outcome(final_serial).has("published_usec")),
		"real queued survivor commits and publishes naturally")
	var committed: Dictionary = worker.live_scenario_outcome(final_serial)
	var snapshot: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	check(committed.get("status","") == "committed" and snapshot != null
		and int(committed.get("world_generation",-1)) == snapshot.physics_world_generation
		and int(committed.get("published_snapshot_serial",0)) <= snapshot.serial
		and int(snapshot.lab_context.get("scenario_request_serial",0)) == final_serial,
		"commit receipt binds the actual native generation and first matching publication")
	worker.stop_worker()
	var stopped_after: Dictionary = worker.live_scenario_outcome(final_serial)
	check(stopped_after.get("status","") == "committed" and not stopped_after.owner_running,
		"Stop after native commit preserves committed disposition rather than claiming rollback")
	for serial: int in range(1,final_serial+1): worker.acknowledge_live_scenario_outcome(serial)
	check(worker._live_scenario_receipts.is_empty(),"terminal acknowledgement releases the bounded population")
	check(not worker.queue_lab(command(final_serial+1),true),"stopped live owner refuses new authority")
	check(not worker.queue_lab(command(final_serial+2),true,false),"snapshot-only route still refuses a stopped required owner")
	check(worker.queue_lab({"step":true}),"legacy prestart command route remains explicit")
	worker.stop_worker()
	check(worker._lab_request.is_empty(),"Stop retires a prestart command before any later owner start")
	finish()

func finish() -> void:
	print("LIVE_SCENARIO_RECEIPTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
