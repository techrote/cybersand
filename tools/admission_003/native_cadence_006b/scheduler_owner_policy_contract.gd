extends "res://tests/test_cumulative_mechanical_worker_lease.gd"

# Additional actual-binding/lifetime observations. Original fixture helpers
# and original case bodies stay unchanged; this file is outside test discovery.
const ActorIntegration = preload("res://tests/test_physical_actor_integration.gd")
var policy_records: Array[Dictionary] = []
var expected_owner_policy: String = ""

class SecondFenceWorker:
	extends "res://scripts/simulation_worker.gd"
	var second_fence_visits: int = 0
	func _lockstep_waiting() -> bool:
		second_fence_visits += 1
		_mutex.lock()
		_running = false
		_mutex.unlock()
		return false

class RecordingResumeWorker:
	extends "res://scripts/simulation_worker.gd"
	var joined_receipts: Array[Dictionary] = []
	func _resume_native_after_mechanical_refusal() -> Error:
		joined_receipts.append(get_owner_policy_status())
		return super._resume_native_after_mechanical_refusal()

func _initialize() -> void:
	run_policy_contract.call_deferred()

func record(label: String, value: Dictionary) -> void:
	policy_records.append({"label":label,"value":value.duplicate(true)})

func check_native_terminal(value: Dictionary, label: String) -> void:
	check(value.get("schema","") == "cybersand.native-owner-policy.v1",label+": genuine scope schema")
	check(not bool(value.get("active",true)) and not bool(value.get("restore_required",true)),label+": no unresolved active policy")
	if OS.get_name() == "Windows":
		check(value.get("entered",false) and value.get("relative_priority_restored",false)
			and value.get("restore_verified",false) and value.get("phase","") == "restored",label+": actual verified Windows restoration")
		check(value.get("handle_closed",false) and not value.get("handle_open",true)
			and value.get("restore_failures",-1) == 0 and value.get("close_failures",-1) == 0,label+": healthy retained handle retired")
		check(value.get("before",{}).get("relative_priority",-1) == 0
			and value.get("applied",{}).get("relative_priority",-1) == 1
			and value.get("restored",{}).get("relative_priority",-1) == 0,label+": witnessed 0 to 1 to 0")
	else:
		check(value.get("supported",true) == false and value.get("phase","") == "inapplicable"
			and value.get("reason","") == "windows_only" and not value.get("apply_called",true),label+": portable original-policy fallback")

func check_worker_terminal(worker: CyberSimulationWorker, serial: int, label: String) -> Dictionary:
	var value: Dictionary = worker.get_owner_policy_status()
	record(label,value)
	check(value.get("schema","") == "cybersand.owner-policy-scope.v1"
		and value.get("requested","") == expected_owner_policy,label+": actual worker selector")
	check(value.get("loop_scope_serial",-1) == serial and value.get("phase","") == "finished"
		and value.get("effective","") == "normal",label+": fresh joined terminal scope")
	if expected_owner_policy == "owner_plus_one":
		check(value.get("binding_available",false) and value.get("instance_available",false),label+": actual native scope instantiated")
		check_native_terminal(value.get("native",{}),label)
	else:
		check(not value.get("instance_available",true) and value.get("native",{}) == {},label+": normal path created no policy scope")
	return value

func native_round() -> Dictionary:
	var scope: RefCounted = ClassDB.instantiate(&"CyberNativeOwnerPolicy")
	var entered: Dictionary = scope.enter_current_owner()
	var reentered: Dictionary = scope.enter_current_owner()
	var observed: Dictionary = scope.status()
	var finished: Dictionary = scope.finish()
	var finished_again: Dictionary = scope.finish()
	return {"entered":entered,"reentered":reentered,"observed":observed,
		"finished":finished,"finished_again":finished_again}

func notify_wait(waiter: RefCounted) -> void:
	OS.delay_usec(10000)
	waiter.notify()

func remaining_wait_contract() -> void:
	var waiter: RefCounted = ClassDB.instantiate(&"CyberNativeCadenceWait")
	if not check(waiter != null and waiter.has_method(&"wait_until_remaining_usec"),"genuine remaining-deadline binding present"): return
	check(waiter.wait_until_remaining_usec(Time.get_ticks_usec()-1000,waiter.sequence()) == 0
		and waiter.statistics().get("calls",-1) == 0,"expired remaining deadline creates no wait")
	var sequence: int = waiter.sequence()
	waiter.notify()
	check(waiter.wait_until_remaining_usec(Time.get_ticks_usec()+100000,sequence) == 1
		and waiter.statistics().get("calls",-1) == 0,"remaining wait preserves notification before predicate")
	# Consume any retained event signal before the isolated positive wait.
	waiter = ClassDB.instantiate(&"CyberNativeCadenceWait")
	var result: int = waiter.wait_until_remaining_usec(Time.get_ticks_usec()+10000,waiter.sequence())
	var stats: Dictionary = waiter.statistics()
	record("remaining_clipped_wait",stats)
	check(result == 0 and int(stats.get("calls",0)) > 0,"actual remaining-deadline platform wait")
	check(stats.get("calls",-1) == stats.get("completed_calls",-2)
		and int(stats.get("requested_max_usec",0)) > 0 and int(stats.get("requested_max_usec",16667)) <= 10000
		and int(stats.get("requested_total_usec",0)) <= int(stats.get("calls",0))*10000,
		"final request is actually clipped below the 16667us cap")
	check(stats.get("retained_poll_calls",-1) == 0 and stats.get("fallback_calls",-1) == 0,
		"remaining mode used healthy event/condition path")
	var notifier := Thread.new()
	var start_sequence: int = waiter.sequence()
	if check(notifier.start(notify_wait.bind(waiter)) == OK,"remaining notification thread starts"):
		var notified: int = waiter.wait_until_remaining_usec(Time.get_ticks_usec()+1000000,start_sequence)
		notifier.wait_to_finish()
		check(notified == 1 and not waiter.statistics().get("wait_active",true),"notification interrupts and joins remaining wait")

func run_policy_contract() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--006b-expected-owner-policy="):
			expected_owner_policy = argument.substr("--006b-expected-owner-policy=".length())
	if not check(expected_owner_policy in ["normal","owner_plus_one"],"explicit owner policy expectation supplied"):
		finish_policy_contract(); return
	var selected: String = "owner_plus_one" if OS.get_environment("CYBERSAND_NATIVE_OWNER_POLICY") == "owner_plus_one" else "normal"
	check(selected == expected_owner_policy,"independent environment agrees with requested policy")
	if not check(ClassDB.class_exists(&"CyberNativeOwnerPolicy") and ClassDB.class_exists(&"CyberNativeCadenceWait"),"actual new native classes present"):
		finish_policy_contract(); return
	var main_scope: RefCounted = ClassDB.instantiate(&"CyberNativeOwnerPolicy")
	check(not main_scope.status().get("enter_attempted",true) and not main_scope.status().get("handle_open",true),"construction has no policy effect")
	var refused: Dictionary = main_scope.enter_current_owner()
	record("main_refusal",refused)
	check(refused.get("main_thread_refused",false) and refused.get("binding_identity_valid",false)
		and refused.get("godot_caller_id",0) == refused.get("godot_main_id",-1)
		and not refused.get("apply_called",true) and not refused.get("handle_open",true),"binding refuses actual Main before any policy write")
	main_scope.finish()
	var thread := Thread.new()
	if check(thread.start(native_round) == OK,"direct native owner starts"):
		var direct: Dictionary = thread.wait_to_finish()
		record("direct_owner",direct)
		check(direct.entered.get("binding_identity_valid",false)
			and direct.entered.get("godot_caller_id",0) != direct.entered.get("godot_main_id",0),"binding authenticates distinct actual owner")
		check(direct.reentered.get("reenter_refused",false) and direct.reentered.get("enter_calls",0) == 2,"one scope cannot reenter")
		check_native_terminal(direct.finished,"direct owner")
		check(direct.finished_again.get("restore_attempts",-1) == direct.finished.get("restore_attempts",-2),"repeated finish performs no additional policy write")
	var early: CyberSimulationWorker = Worker.new()
	check(early._thread.start(Callable(early,"_worker_loop")) == OK,"first original retirement exit starts")
	if early._thread.is_started(): early._thread.wait_to_finish()
	check_worker_terminal(early,1,"first_original_exit")
	check(early._thread.start(Callable(early,"_worker_loop")) == OK,"same worker restarts a fresh scope")
	if early._thread.is_started(): early._thread.wait_to_finish()
	check_worker_terminal(early,2,"first_original_exit_restart")
	early.stop_worker()
	var second := SecondFenceWorker.new()
	second._running = true
	check(second._thread.start(Callable(second,"_worker_loop")) == OK,"second original retirement exit starts")
	if second._thread.is_started(): second._thread.wait_to_finish()
	check(second.second_fence_visits == 1,"second copied running fence actually reached")
	check_worker_terminal(second,1,"second_original_exit")
	second.stop_worker()
	var inline_worker := ActorIntegration.TerrainPublicationWorker.new()
	check(inline_worker._world.diagnostic_reset({"workers":1}) and inline_worker._world.diagnostic_fill_rect(Vector2i(64,110),Vector2i(64,4),1),"original inline terrain fixture prepared")
	inline_worker.set_frame_state(0,false,true,Vector2i(90,90),Vector2i(50,50),Vector2i(150,150),0,0,true,true,true)
	var inline_snapshot: CyberSimulationSnapshot = inline_worker.publish_once()
	var inline_status: Dictionary = inline_worker.get_owner_policy_status()
	record("inline_main_body",inline_status)
	check(inline_snapshot != null and inline_status.get("phase","") == "finished", "Main refusal still executes original publication body")
	if expected_owner_policy == "owner_plus_one":
		check(inline_status.get("native",{}).get("main_thread_refused",false)
			and not inline_status.get("native",{}).get("apply_called",true),"inline body preserves Main policy refusal")
	inline_worker.stop_worker()
	var resumed := RecordingResumeWorker.new()
	var worker: CyberSimulationWorker = threaded_fixture(1,resumed,true)
	check(await wait_for_pause(worker),"mechanical-refusal original owner acknowledged Pause")
	var refusal: Dictionary = worker.workbench_mechanical_acquire(int(worker.paint_state().generation))
	check(not refusal.get("accepted",true) and refusal.get("native_owner_resumed",false),"original refused mechanical transfer resumed native owner")
	check(resumed.joined_receipts.size() == 1 and resumed.joined_receipts[0].get("phase","") == "finished", "mechanical restart saw completed old scope after join")
	if expected_owner_policy == "owner_plus_one" and not resumed.joined_receipts.is_empty():
		check_native_terminal(resumed.joined_receipts[0].get("native",{}),"joined mechanical predecessor")
	for attempt: int in range(200):
		if int(worker.get_owner_policy_status().get("loop_scope_serial",0)) >= 2: break
		await create_timer(0.005).timeout
	worker.stop_worker()
	check_worker_terminal(worker,2,"mechanical_refusal_restart")
	live_workers.erase(worker)
	var acquired_worker: CyberSimulationWorker = threaded_fixture(1)
	check(await wait_for_pause(acquired_worker),"successful mechanical original owner acknowledged Pause")
	var acquired: Dictionary = acquired_worker.workbench_mechanical_acquire(int(acquired_worker.paint_state().generation))
	check(acquired.get("accepted",false) and not acquired_worker._thread.is_started(),"Main regained custody only after owner join")
	check_worker_terminal(acquired_worker,1,"mechanical_success_join")
	if acquired.get("accepted",false): acquired_worker.workbench_mechanical_release(acquired.lease_id)
	acquired_worker.stop_worker()
	live_workers.erase(acquired_worker)
	remaining_wait_contract()
	finish_policy_contract()

func finish_policy_contract() -> void:
	for worker: CyberSimulationWorker in live_workers: worker.stop_worker()
	live_workers.clear()
	print("ADMISSION_006B_OWNER_POLICY_CONTRACT_RESULT ",JSON.stringify({
		"schema":"cybersand.006b.owner-policy-contract.v1", "checks":checks,"failures":failures,
		"expected_owner_policy":expected_owner_policy,"platform":OS.get_name(),"engine":Engine.get_version_info().string,
		"records":policy_records,"scope":"Actual native binding, original loop exits and joined owner custody; no performance acceptance"}))
	quit(0 if failures.is_empty() else 1)
