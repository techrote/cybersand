extends SceneTree

# Run with the genuine candidate DLL and the ordinary Godot project path:
# Godot --headless --path godot --script /absolute/path/to/this/file.gd
# A missing class is a failure, never acceptance using the retained B binary.
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var worker_policy: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("NATIVE_CADENCE_BRIDGE: "+label)
	return value

func waiter() -> RefCounted:
	return ClassDB.instantiate(&"CyberNativeCadenceWait")

func observe(label: String, signal_wait: RefCounted, result: int) -> Dictionary:
	var stats: Dictionary = signal_wait.statistics()
	observations.append({"label":label,"result":result,"statistics":stats.duplicate(true)})
	return stats

func notify_after(signal_wait: RefCounted, delay_usec: int) -> void:
	# This thread accesses only the native synchronization object's copied
	# sequence. It never accesses SceneTree, World, texture or physics authority.
	OS.delay_usec(delay_usec)
	signal_wait.notify()

func run_mode(retained_poll: bool) -> void:
	var mode: String = "native_inner_poll" if retained_poll else "interruptible_sliced_deadline"
	var expired: RefCounted = waiter()
	if not check(expired != null,mode+" real native instance"): return
	if not check(expired.available(),mode+" current native wait capability"): return
	for deadline: int in [-1,0,Time.get_ticks_usec()-1000]:
		var result: int = expired.wait_until_usec(deadline,expired.sequence(),250,retained_poll)
		var stats := observe(mode+"_expired_"+str(deadline),expired,result)
		check(result==0,mode+" expired absolute Godot deadline returns deadline")
		check(int(stats.get("calls",-1))==0 and int(stats.get("last_remaining_usec",-1))==0,
			mode+" expired entry starts no native slice and renews no budget")
	var old_sequence: int = expired.sequence()
	expired.notify()
	var retained_result: int = expired.wait_until_usec(Time.get_ticks_usec()+100000,old_sequence,250,retained_poll)
	var retained_stats := observe(mode+"_retained_notification",expired,retained_result)
	check(retained_result==1 and int(retained_stats.get("calls",-1))==0,
		mode+" pre-entry notification returns without a native wait")
	var invalid_result: int = expired.wait_until_usec(Time.get_ticks_usec()+100000,-1,250,retained_poll)
	var invalid_stats := observe(mode+"_invalid_sequence",expired,invalid_result)
	check(invalid_result==1 and int(invalid_stats.get("calls",-1))==0,
		mode+" invalid signed sequence grants no wait or work")

	var future: RefCounted = waiter()
	var future_deadline: int = Time.get_ticks_usec()+100000
	var future_result: int = future.wait_until_usec(future_deadline,future.sequence(),250,retained_poll)
	var future_stats := observe(mode+"_future_exact_slices",future,future_result)
	var calls: int = int(future_stats.get("calls",-1))
	check(future_result==0 and calls>0,mode+" actual future wait executes native slices")
	check(calls==int(future_stats.get("completed_calls",-2)),mode+" joined call accounting is complete")
	check(int(future_stats.get("requested_total_usec",-1))==calls*250 \
		and int(future_stats.get("requested_max_usec",-1))==250,
		mode+" every original request remains exactly 250 microseconds")
	check(int(future_stats.get("last_deadline_godot_usec",-1))==future_deadline \
		and int(future_stats.get("last_entry_godot_usec",-1))>0 \
		and int(future_stats.get("last_remaining_usec",-1))>0 \
		and int(future_stats.get("last_remaining_usec",-1))<=100000,
		mode+" bridge witnesses actual Godot entry and bounded remaining duration")
	check(not bool(future_stats.get("wait_active",true)),mode+" outer ownership released after deadline")
	if retained_poll:
		check(int(future_stats.get("retained_poll_calls",-1))==calls \
			and int(future_stats.get("retained_poll_requested_total_usec",-1))==calls*250,
			mode+" exact retained production helper owns every inner slice")
		check(int(future_stats.get("wait_multiple_calls",-1))==0 \
			and int(future_stats.get("portable_wait_calls",-1))==0,
			mode+" alternate event or condition wait is not used")
	else:
		check(int(future_stats.get("retained_poll_calls",-1))==0,
			mode+" event mode does not relabel retained-helper calls")
		check(int(future_stats.get("wait_multiple_calls",0))+int(future_stats.get("portable_wait_calls",0))>0,
			mode+" actual platform wait path is witnessed")
		check(int(future_stats.get("fallback_calls",-1))==0,
			mode+" healthy control did not silently use failure fallback")

	var bounded: RefCounted = waiter()
	var sequence: int = bounded.sequence()
	var notifier := Thread.new()
	if not check(notifier.start(notify_after.bind(bounded,10000))==OK,mode+" notifier thread starts"):
		return
	var bounded_result: int = bounded.wait_until_usec(9223372036854775807,sequence,250,retained_poll)
	notifier.wait_to_finish()
	var bounded_stats := observe(mode+"_large_deadline_notified",bounded,bounded_result)
	check(bounded_result==1,mode+" owner notification interrupts an outer target")
	check(int(bounded_stats.get("last_remaining_usec",-1))==1000000,
		mode+" enormous external deadline is capped to one second")
	check(not bool(bounded_stats.get("wait_active",true)) \
		and int(bounded_stats.get("calls",-1))==int(bounded_stats.get("completed_calls",-2)),
		mode+" notified owner and notifier join before resource release")

func run() -> void:
	var expected_mode: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--006b-expected-mode="):
			expected_mode = argument.substr("--006b-expected-mode=".length())
	if check(not OS.has_feature("web") and ClassDB.class_exists(&"CyberNativeCadenceWait"),
			"genuine desktop candidate binding is present"):
		if not expected_mode.is_empty():
			if check(expected_mode in ["published_poll","native_inner_poll","interruptible_sliced_deadline","interruptible_remaining_deadline"],
					"explicit expected application mode is recognized"):
				var worker: RefCounted = load("res://scripts/simulation_worker.gd").new(true)
				if check(worker.has_method("native_cadence_wait_status"),"actual application worker exposes mode status"):
					worker_policy = worker.native_cadence_wait_status().duplicate(true)
					check(worker_policy.get("requested_mode","")==expected_mode \
						and worker_policy.get("mode","")==expected_mode,
						"independent launch environment activates the explicitly expected application mode")
					check(worker_policy.get("binding_available",false),"actual native wait binding is available")
					check(worker_policy.get("instance_available",false) == (expected_mode != "published_poll"),
						"only explicitly enabled application wait modes instantiate a native waiter")
					check(worker_policy.get("slice_usec",-1) == (16667 if expected_mode == "interruptible_remaining_deadline" else 250)
						and worker_policy.get("clip_final_slice",false) == (expected_mode == "interruptible_remaining_deadline"),
						"actual application request bound and final clipping match selected policy")
					if expected_mode in ["interruptible_sliced_deadline","interruptible_remaining_deadline"]:
						check(worker_policy.get("deadline_wait_available",false),"event mode has actual native wait capability")
				worker.stop_worker()
		run_mode(true)
		run_mode(false)
	print("ADMISSION_006B_BRIDGE_CONTRACT_RESULT ",JSON.stringify({
		"schema":"cybersand.006b.native-cadence-bridge-contract.v1",
		"checks":checks,"failures":failures,"observations":observations,"worker_policy":worker_policy,
		"platform":OS.get_name(),"engine":Engine.get_version_info().string,
		"scope":"Actual native binding, clock, request and joined lifetime controls only; no physical simulation or performance acceptance"}))
	quit(0 if failures.is_empty() else 1)
