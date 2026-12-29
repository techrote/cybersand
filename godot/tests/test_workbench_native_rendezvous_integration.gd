extends "res://tests/test_workbench_physics_publication.gd"

# Reuse the actual Workbench/native/Rapier publication fixture and all of its
# owner, terrain, pause, single-step and shutdown assertions. Only test pacing
# is30 process frames /60 real physics callbacks, so catch-up is exercised.
# This is guard integration, not a performance result or a new physics clock.
class RecordedRendezvous extends "res://scripts/workbench_native_rendezvous.gd":
	const CAPACITY: int = 4096
	var waits: Array[Dictionary] = []
	var dropped: int = 0

	func wait_for_sample(poll_mailbox: Callable, expected: Dictionary) -> Dictionary:
		var result: Dictionary = super.wait_for_sample(poll_mailbox, expected)
		var record: Dictionary = result.duplicate()
		record.erase("snapshot")
		record["expected"] = expected.duplicate()
		if waits.size() < CAPACITY: waits.append(record)
		else: dropped += 1
		return result

var rendezvous_recorders: Array[RecordedRendezvous] = []


func _initialize() -> void:
	OS.set_environment("CYBERSAND_DIAG_NATIVE_RENDEZVOUS", "1")
	Engine.max_fps = 30
	Engine.physics_ticks_per_second = 60
	_run.call_deferred()


func install() -> bool:
	var installed: bool = await super.install()
	if installed:
		var recorder := RecordedRendezvous.new()
		host._workbench_native_rendezvous = recorder
		rendezvous_recorders.append(recorder)
		check(host.native_rendezvous_status().enabled \
			and host.native_rendezvous_status().max_frame_wait_usec == 16667 \
			and host.engine_lab_wait_native_sample,
			"actual Main enables bounded rendezvous with ordinary strict native wait")
	return installed


func stalled_completion(combined: bool) -> void:
	var before: int = observations.size()
	await super.stalled_completion(combined)
	if observations.size() == before or rendezvous_recorders.is_empty(): return
	var mode: String = "combined" if combined else "early"
	# The base fixture also executes a repeated-response publication afterwards.
	# Bind this analysis to the original injected hold, never that later status.
	var held: Dictionary = observations[before]
	if not held.has("full_handoff_usec") or (not combined and int(held.completed_sample) < 0): return
	# Combined mode has no early completion for this turn. The retained
	# completion can belong to an earlier turn and carries no early clock.
	# Time waits at the injected packing hold, and observe the candidate
	# admission from its actual handoff in early mode.
	var held_started_usec: int = held.hold_started_usec
	var hold_released_usec: int = held.hold_released_usec
	check(held_started_usec > 0 and held_started_usec < hold_released_usec \
		and hold_released_usec <= int(held.full_handoff_usec),
		mode + " measures a real held interval before the full handoff")
	var recorder: RecordedRendezvous = rendezvous_recorders.back()
	var waits: Array = recorder.waits.filter(func(row: Dictionary) -> bool:
		return int(row.start_usec) >= held_started_usec \
			and int(row.completed_usec) <= hold_released_usec)
	check(not waits.is_empty(), mode + " actual catch-up callbacks enter rendezvous during publication hold")
	check(waits.any(func(row: Dictionary) -> bool: return row.status == "timeout" \
		and int(row.sleeps) > 0 and int(row.polls) > 0),
		mode + " actual Main exhausts a bounded wait while native authority is unavailable")
	# A serial names a publication, not a completion: one completion can be published again,
	# and a frame already under way may admit an earlier one some milliseconds into the hold.
	# Native is held, so whatever it finished after the hold began would be made up; and what
	# it finished before may be taken once.
	var admissions: Array = host.admissions.filter(func(row: Dictionary) -> bool:
		return int(row.time_usec) >= held_started_usec and int(row.time_usec) <= hold_released_usec)
	check(admissions.all(func(row: Dictionary) -> bool: return int(row.native_completed_usec) < held_started_usec),
		mode + " no additional physical completion is fabricated by expired waits")
	var of_sample := func(row: Dictionary) -> Array: return host.admissions.filter(func(other: Dictionary) -> bool:
		return other.epoch == row.epoch and other.completed_sample == row.completed_sample and int(other.time_usec) <= hold_released_usec)
	check(admissions.all(func(row: Dictionary) -> bool: return of_sample.call(row).size() == 1),
		mode + " no completion is admitted twice while native is held")
	if not combined:
		var taken: Array = of_sample.call(held)
		if check(taken.size() == 1,"early completion is admitted once before the hold is released"):
			check(taken[0].pending_chunks == 0 and taken[0].required_revision == taken[0].installed_revision,
				"early admission retains exact sample and complete required native terrain")
	observations.append({"mode":mode + "-rendezvous", "real_catchup_waits":waits.size(),
		"waits":waits, "physical_admissions_during_hold":admissions.size(),
		"completion_sample":held.full_completed_sample,
		"held_started_usec":held_started_usec,"hold_released_usec":hold_released_usec,
		"physics_handoff_usec":held.physics_handoff_usec if not combined else 0,
		"full_handoff_usec":held.full_handoff_usec,
		"scope":"Actual engine callbacks; unchanged1/60 manual Rapier step; held native owner cannot produce the next sample."})


func paused_terrain_and_reset() -> void:
	var before: int = rendezvous_recorders.size()
	await super.paused_terrain_and_reset()
	for index: int in range(before, rendezvous_recorders.size()):
		check(rendezvous_recorders[index].waits.is_empty(),
			"paused terrain install/reset/single-step never starts a rendezvous wait")


# A failed try-lock has observed no authority. Never poll past an actual
# mailbox observation, even a transition, unexpected value or stale payload.
func retirement_probe(read_mailbox: Callable) -> Dictionary:
	var statuses: Array[String] = []
	for index in range(4):
		var row: Dictionary = read_mailbox.call()
		var status := str(row.get("status","missing"))
		statuses.append(status)
		if row!={"status":"contended"}:
			return {"retired":row=={"status":"retired"},"statuses":statuses}
		if index<3: await process_frame
	return {"retired":false,"statuses":statuses}


func owner_retirement_during_render() -> void:
	await super.owner_retirement_during_render()
	var observed: Dictionary = await retirement_probe(worker.try_read_physics_mailbox)
	print("RENDEZVOUS_RETIREMENT ", JSON.stringify(observed))
	check(observed.retired,
		"public owner retirement also fences the nonblocking rendezvous reader")
	var sequence := [{"status":"contended"},{"status":"retired"}]
	var delayed: Dictionary = await retirement_probe(func(): return sequence.pop_front())
	check(delayed.retired and delayed.statuses.size()==2,"contention alone permits another observation")
	for invalid in [{"status":"active"},{"status":"transition"},{"status":"retired","snapshot":{}},{}]:
		sequence.assign([invalid,{"status":"retired"}])
		var refused: Dictionary = await retirement_probe(func(): return sequence.pop_front())
		check(not refused.retired and sequence.size()==1,"never skip an invalid authority observation")
	var exhausted: Dictionary = await retirement_probe(func(): return {"status":"contended"})
	check(not exhausted.retired and exhausted.statuses.size()==4,"permanent contention fails closed")
	var total: int = 0
	for recorder: RecordedRendezvous in rendezvous_recorders:
		check(recorder.dropped == 0, "bounded integration observer retains every wait")
		var frames: Dictionary = {}
		for row: Dictionary in recorder.waits:
			total += 1
			check(int(row.callback_index) >= 2, "rendezvous uses a genuinely scheduled catch-up callback")
			var frame: int = int(row.process_frame)
			if not frames.has(frame):
				frames[frame] = {"deadline":int(row.deadline_usec), "requested_sleep_usec":0}
			check(frames[frame].deadline == int(row.deadline_usec),
				"all callbacks share one absolute deadline in their process frame")
			frames[frame].requested_sleep_usec += int(row.requested_sleep_usec)
		for frame: int in frames:
			check(frames[frame].requested_sleep_usec <= 16667,
				"one process frame never requests more than one fixed-step sleep budget")
	check(total > 0, "actual Main rendezvous integration is not a vacuous pass")
	observations.append({"mode":"rendezvous-budget-summary", "waits":total,
		"max_process_wait_requested_usec":16667, "process_target_hz":30,
		"physics_callback_target_hz":60, "fixed_physics_delta":host.rapier_bridge.fixed_delta(),
		"clock_notice":"Requested sleep budget is bounded; observed wall elapsed can include OS descheduling."})
