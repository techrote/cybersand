extends "res://tests/test_owner_playthrough_m5.gd"

# M5-TOWER-CONTINUATION-006 regression on the actual Fragmentation Tower route
# (owner playthrough inputs: cut/release compact 2, cut/release moving 6).
#
# Off is the unassisted reference and must keep its explicit native refusal at
# the first packed debris jam (tick 85 at four segments). Arrest and Bounce are
# the opt-in jam response; they must carry the same route through further
# breakup, collision and settlement without a HOLD, with bounded arrests, an
# identical pre-jam prefix and settled kinetic energy.

const INTERVALS: int = 160
var checks: int = 0
var failures: Array[String] = []
var rows: Array = []


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func _mode_run(mode: int, segments: int) -> Dictionary:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._jam_mode = mode
	workshop._replace_world()
	workshop._segments = segments
	await process_frame
	await process_frame
	var trace: Array = []
	var released: bool = await cut_and_release(2,true) and await cut_and_release(6,false)
	check(released, "tower route releases compact and moving bodies (mode %d)" % mode)
	var held_tick: int = -1
	for i: int in range(INTERVALS):
		if not workshop._step():
			held_tick = workshop._world.get_tick_index()
			break
		var energy: float = 0.0
		var owner = workshop._owner
		for slot: int in range(owner._body_rids.size()):
			energy += 0.5 * float(owner._body_masses[slot]) * (owner._linear_velocities[slot] as Vector2).length_squared()
		trace.append([workshop._world.get_tick_index(), snappedf(energy, 0.001)])
	var status: Dictionary = workshop._world.object_shard_status()
	var failure: Dictionary = workshop._terminal_interval_failure.duplicate(true)
	var result: Dictionary = {"mode":mode,"segments":segments,"held_tick":held_tick,"stopped":workshop._stopped,
		"tick":workshop._world.get_tick_index(),"arrests":int(status.get("contact_arrests_total",0)),
		"hash":workshop._world.get_physical_state_hash(),"trace":trace,
		"predicate":str(failure.get("receipt",{}).get("status",{}).get("last_native_receipt",{}).get("native_result",{}).get("motion_diagnostic",{}).get("predicate",""))}
	workshop._retire_world()
	workshop.free()
	await process_frame
	return result


func run() -> void:
	var off: Dictionary = await _mode_run(0, 4)
	check(off.stopped and int(off.held_tick) == 85, "reference holds at the first packed jam (tick %d)" % int(off.held_tick))
	check(off.predicate == "contact_chain_destination_unavailable", "reference keeps its explicit native refusal: " + str(off.predicate))
	check(int(off.arrests) == 0, "reference performs no arrest")
	for mode: int in [1, 2]:
		var on: Dictionary = await _mode_run(mode, 4)
		check(not on.stopped and int(on.held_tick) == -1, "jam response %d continues past the jam (held %d)" % [mode, int(on.held_tick)])
		check(on.trace.size() == INTERVALS and int(on.tick) > int(off.tick),
			"jam response %d completes %d intervals to tick %d" % [mode, on.trace.size(), int(on.tick)])
		check(int(on.arrests) > 0 and int(on.arrests) <= INTERVALS * 4 * 4, "jam response %d arrests are bounded: %d" % [mode, int(on.arrests)])
		# Identical pre-jam prefix: the opt-in changes nothing before the first jam.
		var prefix: int = mini(off.trace.size(), on.trace.size())
		var same: bool = true
		for i: int in range(prefix):
			if off.trace[i] != on.trace[i]: same = false
		check(same and prefix >= 80, "jam response %d keeps the reference prefix (%d intervals)" % [mode, prefix])
		var tail: Array = on.trace.slice(on.trace.size() - 10)
		var settled: bool = true
		for row: Array in tail:
			if float(row[1]) > 50.0: settled = false
		check(settled, "jam response %d settles (full-body kinetic energy %s)" % [mode, str(tail.map(func(r: Array) -> float: return r[1]))])
		rows.append({"mode":mode,"tick":on.tick,"arrests":on.arrests,"hash":on.hash})
		var repeat: Dictionary = await _mode_run(mode, 4)
		check(repeat.hash == on.hash and repeat.arrests == on.arrests, "jam response %d is deterministic" % mode)
	rows.append({"mode":0,"tick":off.tick,"held":off.held_tick,"predicate":off.predicate})
	print("M5_TOWER_JAM_RESPONSE ", JSON.stringify({"checks":checks,"failures":failures,"runs":rows}))
	quit(1 if not failures.is_empty() else 0)
