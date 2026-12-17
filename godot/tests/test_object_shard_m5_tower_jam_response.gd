extends "res://tests/test_owner_playthrough_m5.gd"

# M5-TOWER-CONTINUATION-006 regression on the actual Fragmentation Tower route
# (owner playthrough inputs: cut/release compact 2, cut/release moving 6).
#
# Off is the unassisted reference and keeps its explicit native refusal at the
# first packed debris jam. With the opt-in Jam response (Arrest, Bounce) the
# eight-segment route continues through further breakup, collision and
# settlement. The four-segment case previously refused energy at tick 89.
# Exercise the exact half-step split with both opt-in modes.
# Measured: per-interval World physical-state hashes (pre-jam prefix identity),
# final hash (determinism), arrest counts, and full-body kinetic energy
# (translational plus rotational, Rapier bodies only; compact bodies excluded).

const INTERVALS: int = 160
var checks: int = 0
var failures: Array[String] = []
var rows: Array = []


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func _open(mode: int, segments: int) -> bool:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._jam_mode = mode
	workshop._replace_world()
	workshop._segments = segments
	await process_frame
	await process_frame
	var released: bool = await cut_and_release(2,true) and await cut_and_release(6,false)
	check(released, "tower route releases compact and moving bodies (mode %d)" % mode)
	return released


func _close() -> void:
	workshop._retire_world()
	workshop.free()
	await process_frame


func _full_body_energy() -> float:
	var owner = workshop._owner
	var energy: float = 0.0
	for slot: int in range(owner._body_rids.size()):
		var rid: RID = owner._body_rids[slot]
		var mass: float = float(owner._body_masses[slot])
		var inertia: float = float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA))
		var omega: float = float(owner._angular_velocities[slot])
		energy += 0.5 * mass * (owner._linear_velocities[slot] as Vector2).length_squared() + 0.5 * inertia * omega * omega
	return energy


func _mode_run(mode: int, segments: int) -> Dictionary:
	var result: Dictionary = {"mode":mode,"segments":segments,"held_tick":-1,"trace":[],"energy":[]}
	if not await _open(mode, segments):
		await _close()
		return result
	for i: int in range(INTERVALS):
		if not workshop._step():
			result.held_tick = workshop._world.get_tick_index()
			break
		result.trace.append(workshop._world.get_physical_state_hash())
		result.energy.append(_full_body_energy())
	var status: Dictionary = workshop._world.object_shard_status()
	var failure: Dictionary = workshop._terminal_interval_failure.duplicate(true)
	result["stopped"] = workshop._stopped
	result["tick"] = workshop._world.get_tick_index()
	result["arrests"] = int(status.get("contact_arrests_total",0))
	result["hash"] = workshop._world.get_physical_state_hash()
	result["predicate"] = str(failure.get("receipt",{}).get("status",{}).get("last_native_receipt",{}).get("native_result",{}).get("motion_diagnostic",{}).get("predicate",""))
	await _close()
	return result


func _fencing() -> void:
	# The opt-in may change only between segments: a prepared segment has no
	# pre-step rewind frontier for a newly enabled arrest (Godot or native).
	if not await _open(0, 8):
		await _close()
		return
	var owner = workshop._owner
	check(owner.begin_interval(8).get("accepted",false), "fencing control begins an interval")
	check(owner.prepare_segment().get("accepted",false), "fencing control prepares a segment")
	check(not owner.set_contact_arrest(true,0.0).get("accepted",true), "owner refuses a mode change in a prepared segment")
	check(not workshop._world.object_shard_set_contact_arrest(true,0.0).get("accepted",true), "native refuses a mode change in a prepared segment")
	check(not owner.set_debris_sleep(true).get("accepted",true), "owner refuses sleep while prepared")
	check(not workshop._world.object_shard_set_debris_sleep(true).get("accepted",true), "native refuses sleep while prepared")
	workshop._sleep_toggle.button_pressed = true
	check(not workshop._sleep_toggle.button_pressed and not workshop._debris_sleep, "refused sleep keeps the visible state")
	check(not owner.contact_arrest_status().enabled, "refused change leaves the reference mode")
	check(owner.cancel_interval().get("accepted",false), "fencing control cancels the prepared interval")
	check(owner.set_contact_arrest(true,0.0).get("accepted",false), "mode changes at a segment boundary")
	check(owner.set_contact_arrest(false,0.0).get("accepted",false), "mode returns to the reference at a boundary")
	await _close()


func _sleep_control() -> void:
	if not await _open(1, 4):
		await _close()
		return
	check(not workshop._sleep_toggle.button_pressed, "sleep starts off")
	workshop._sleep_toggle.button_pressed = true
	check(workshop._debris_sleep, "sleep enabled via workshop")
	for i in range(300):
		if not workshop._step():
			check(false, "sleep route stopped at interval %d" % i)
			break
	var before: Dictionary = workshop._world.object_shard_m5_status().get("debris_stats", {})
	var sleeping := int(before.get("asleep_now", 0))
	check(before.get("debris_sleep", false) and sleeping > 0, "resting tower debris sleeps")
	workshop._sleep_toggle.button_pressed = false
	var after: Dictionary = workshop._world.object_shard_m5_status().get("debris_stats", {})
	check(not after.get("debris_sleep", true) and int(after.get("asleep_now", -1)) == 0, "disable wakes every sleeper")
	check(int(after.get("wakes", -1)) == int(before.get("wakes", 0)) + sleeping, "wake ledger matches live sleepers")
	check(int(after.get("active", -1)) == int(before.get("active", 0)), "waking retains live debris")
	check(workshop._step(), "awake population continues")
	await _close()


func run() -> void:
	await _sleep_control()
	var off4: Dictionary = await _mode_run(0, 4)
	check(off4.stopped and int(off4.held_tick) == 85, "reference holds at the first packed jam at four segments (tick %d)" % int(off4.held_tick))
	check(off4.predicate == "contact_chain_destination_unavailable", "reference keeps its explicit native refusal: " + str(off4.predicate))
	check(int(off4.arrests) == 0, "reference performs no arrest")
	var off8: Dictionary = await _mode_run(0, 8)
	check(off8.stopped and int(off8.held_tick) == 84, "reference holds at eight segments (tick %d)" % int(off8.held_tick))
	for mode: int in [1, 2]:
		var on: Dictionary = await _mode_run(mode, 8)
		check(not on.stopped and on.trace.size() == INTERVALS, "jam response %d continues past the jam at eight segments (held %d)" % [mode, int(on.held_tick)])
		check(int(on.arrests) > 0 and int(on.arrests) <= INTERVALS * 8 * 4, "jam response %d arrests are bounded: %d" % [mode, int(on.arrests)])
		var prefix: int = 0
		while prefix < mini(off8.trace.size(), on.trace.size()) and off8.trace[prefix] == on.trace[prefix]:
			prefix += 1
		check(prefix == off8.trace.size(), "jam response %d has the reference World hash at every pre-jam interval (%d of %d)" % [mode, prefix, off8.trace.size()])
		var tail: Array = on.energy.slice(on.energy.size() - 10)
		var settled: bool = not tail.is_empty()
		for value: float in tail:
			if value > 50.0: settled = false
		check(settled, "jam response %d settles: full-body kinetic energy %s" % [mode, str(tail)])
		var repeat: Dictionary = await _mode_run(mode, 8)
		check(repeat.hash == on.hash and repeat.arrests == on.arrests and repeat.trace == on.trace, "jam response %d is deterministic" % mode)
		rows.append({"mode":mode,"segments":8,"tick":on.tick,"arrests":on.arrests,"hash":on.hash,"prefix":prefix})
	for mode: int in [1, 2]:
		var four: Dictionary = await _mode_run(mode, 4)
		check(not four.stopped and four.trace.size() == INTERVALS, "four segments continue past historical tick 89 with mode %d" % mode)
		check(four.trace.slice(0, off4.trace.size()) == off4.trace, "four-segment prefix matches Off before first jam")
		rows.append({"mode":mode,"segments":4,"tick":four.tick,"arrests":four.arrests,"hash":four.hash})
	await _fencing()
	rows.append({"mode":0,"segments":4,"held":off4.held_tick,"predicate":off4.predicate})
	print("M5_TOWER_JAM_RESPONSE ", JSON.stringify({"checks":checks,"failures":failures,"runs":rows}))
	quit(1 if not failures.is_empty() else 0)
