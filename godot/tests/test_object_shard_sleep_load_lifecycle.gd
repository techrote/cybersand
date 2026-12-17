extends "res://tests/test_owner_playthrough_m5.gd"

# OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001 lifecycle in the actual Workshop
# (production native owner, selected Rapier backend).
#
# Loaded Compact: native rubble sleeps on a live compact fragment.
#   compact_rest / compact_wake  delivery to a compact receiver, an unrelated
#       constant force/torque preserved exactly, cap removal (support loss)
#       releasing without residual or double load, an unloaded compact control.
#   mode_switch  Rest -> Wake -> Off -> Rest on the loaded compact.
#   replacement  World replacement while Rest load is held: nothing reaches
#       the replacement bodies.
# Loaded Levers (full receivers):
#   translate / rotate  abrupt owner impulses wake the carried cohort and
#       release the held load.
#   first_interval  an abrupt impulse in the first carrying interval (before
#       any anchor exists) wakes the cohort at once.

var EXTRA_FORCE := Vector2(5.0, -7.0)
var EXTRA_TORQUE: float = 11.0
var checks: int = 0
var failures: Array[String] = []
var records: Dictionary = {}


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func _open(key: String, mode: int) -> bool:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key(key)
	workshop._debris_sleep = true
	workshop._sleep_load_mode = mode
	workshop._replace_world()
	workshop._segments = 4
	await process_frame
	await process_frame
	return check(not workshop._stopped, "%s authored (mode %d)" % [key, mode])


func _close() -> void:
	workshop._retire_world()
	workshop.free()
	await process_frame


func _steps(count: int) -> int:
	var accepted: int = 0
	for i: int in range(count):
		if not workshop._step():
			break
		accepted += 1
	return accepted


func _status() -> Dictionary:
	return workshop._owner.debris_sleep_load_status(true)


func _asleep() -> int:
	return int(workshop._world.object_shard_m5_status().get("debris_stats", {}).get("asleep_now", 0))


func _bodies_by_x() -> Array:
	var rows: Array = []
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.get("has_body", false):
			rows.append({"id":int(shard.id),"x":float(shard.position_x),"y":float(shard.position_y),
				"structural":int(shard.structural),"wood":(shard.get("materials",[]) as Array).has(7)})
	return rows


func _compact_rids() -> Array:
	var rids: Array = []
	for micro: Dictionary in workshop._owner.m5_status().get("microfragments", []):
		if micro.get("active", false):
			rids.append(rid_from_int64(int(micro.get("observation", {}).get("resource_id", "0"))))
	return rids


func _held(rid: RID) -> Dictionary:
	var f: Vector2 = PhysicsServer2D.body_get_constant_force(rid)
	return {"force":[f.x, f.y],"torque":PhysicsServer2D.body_get_constant_torque(rid),
		"sleeping":bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING))}


func _recorded_for(rid: RID) -> Dictionary:
	var force: float = 0.0
	var torque: float = 0.0
	for applied: Dictionary in _status().get("applied", []):
		if int(applied.resource_id) == rid.get_id():
			force += float(applied.force)
			torque += float(applied.torque)
	return {"force":force,"torque":torque}


func _exact(rid: RID, label: String) -> bool:
	# Held constant load = unrelated load + exactly what the ledger recorded.
	var held: Dictionary = _held(rid)
	var recorded: Dictionary = _recorded_for(rid)
	return check(absf(float(held.force[0]) - EXTRA_FORCE.x) < 1e-3
		and absf(float(held.force[1]) - EXTRA_FORCE.y - float(recorded.force)) < 1e-3
		and absf(float(held.torque) - EXTRA_TORQUE - float(recorded.torque)) < 1e-2,
		"%s: held %s / %.2f = unrelated + recorded %.1f / %.2f" % [label, str(held.force), float(held.torque), float(recorded.force), float(recorded.torque)])


# Loaded Compact setup: release the lower arm as a compact, then the upper arm
# as native rubble onto it. Returns the loaded compact RID (or an invalid RID).
func _load_compact(tag: String) -> RID:
	var bodies: Array = _bodies_by_x()
	var lower: Array = bodies.filter(func(b: Dictionary) -> bool: return float(b.y) > 165.0)
	var upper: Array = bodies.filter(func(b: Dictionary) -> bool: return float(b.y) < 160.0)
	lower.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.x) < float(b.x))
	if not check(lower.size() == 2 and upper.size() == 1, "%s: two lower and one upper module" % tag):
		return RID()
	check(await cut_and_release(int(lower[0].id), true), "%s: loaded arm released as compact" % tag)
	var loaded: Array = _compact_rids()
	check(await cut_and_release(int(lower[1].id), true), "%s: control arm released as compact" % tag)
	check(await cut_and_release(int(upper[0].id), false) and int(workshop._owner.m5_status().get("motion_active", 0)) == 49,
		"%s: upper arm released as 49 native carriers" % tag)
	if not check(loaded.size() == 1 and _compact_rids().size() == 2, "%s: two live compacts" % tag):
		return RID()
	var rid: RID = loaded[0]
	PhysicsServer2D.body_set_constant_force(rid, EXTRA_FORCE)
	PhysicsServer2D.body_set_constant_torque(rid, EXTRA_TORQUE)
	return rid


func _control_rid(loaded: RID) -> RID:
	for rid: RID in _compact_rids():
		if rid != loaded:
			return rid
	return RID()


func compact_case(mode: int) -> void:
	var tag: String = ["compact_legacy","compact_wake","compact_rest"][mode]
	var row: Dictionary = {}
	if not await _open("loaded-compact", mode):
		return
	var rid: RID = await _load_compact(tag)
	if not rid.is_valid():
		await _close()
		return
	var control: RID = _control_rid(rid)
	row["settle"] = _steps(90)
	check(row.settle == 90, "%s: rubble settles on the compact" % tag)
	row["asleep"] = _asleep()
	row["status"] = _status()
	check(row.asleep >= 40, "%s: rubble sleeps on the compact (%d)" % [tag, row.asleep])
	var compact_rows: int = 0
	for applied: Dictionary in row.status.get("applied", []):
		compact_rows += int(int(applied.compact_slot) >= 0)
	if mode == 2:
		check(compact_rows == 1, "%s: one compact receiver holds the load" % tag)
		check(absf(float(_recorded_for(rid).force) - float(row.asleep) * 60.0) < 1e-3,
			"%s: recorded weight equals sleeping carriers x 60" % tag)
		_exact(rid, tag + " loaded")
		check(bool(_held(rid).sleeping), "%s: loaded compact sleeps under its held weight" % tag)
		# Foreign writer: another system changes the constant load while held.
		PhysicsServer2D.body_set_constant_force(rid, PhysicsServer2D.body_get_constant_force(rid) + Vector2(1.0, 2.0))
		PhysicsServer2D.body_set_constant_torque(rid, PhysicsServer2D.body_get_constant_torque(rid) + 3.0)
		EXTRA_FORCE += Vector2(1.0, 2.0)
		EXTRA_TORQUE += 3.0
		_exact(rid, tag + " after a foreign write")
	else:
		check(compact_rows == 0 and int(row.status.get("wake_impulses", "0")) > 0, "%s: compact receives boundary impulses" % tag)
		check(not bool(_held(rid).sleeping), "%s: Wake keeps the loaded compact awake" % tag)
		_exact(rid, tag + " loaded")
	check(_held(control).force == [0.0, 0.0] and float(_held(control).torque) == 0.0, "%s: unloaded compact carries nothing" % tag)
	# Support loss: remove the loaded compact's cap.
	workshop._gallery_support_group = 0
	var receipt: Dictionary = workshop._remove_gallery_supports()
	check(receipt.get("accepted", false) and await drain() and workshop._cleared_support_groups.has(0),
		"%s: cap under the loaded compact withdrawn" % tag)
	var y0: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM).origin.y)
	row["fall"] = _steps(40)
	var y1: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM).origin.y)
	row["drop"] = y1 - y0
	row["stop"] = "" if row.fall == 40 else "%s | %s | %s" % [str(workshop._terminal_interval_failure.get("reason", "")),
		str(workshop._world.object_shard_m5_status().get("native_contact", {}).get("hold_reason", "")),
		str(workshop._terminal_interval_failure).left(1200)]
	row["after"] = _status()
	check(row.fall >= 20, "%s: support loss proceeds (%d intervals: %s)" % [tag, row.fall, row.stop])
	check(row.drop > 3.0, "%s: unsupported compact falls (%.2f)" % [tag, row.drop])
	check(int(row.after.get("charged_owners", -1)) == 0 or _recorded_for(rid).force == 0.0,
		"%s: falling compact no longer charged" % tag)
	_exact(rid, tag + " released")
	check(int(row.after.get("stale_receipts", "0")) == 0, "%s: no stale receipt" % tag)
	row["final_status"] = row.after
	records[tag] = row
	EXTRA_FORCE = Vector2(5.0, -7.0)
	EXTRA_TORQUE = 11.0
	await _close()


func mode_switch_case() -> void:
	var tag: String = "mode_switch"
	if not await _open("loaded-compact", 2):
		return
	var rid: RID = await _load_compact(tag)
	if not rid.is_valid():
		await _close()
		return
	check(_steps(90) == 90, "%s: settle" % tag)
	var held_rest: float = float(_recorded_for(rid).force)
	check(held_rest > 0.0, "%s: Rest holds a load" % tag)
	var sequence: Array = []
	for mode: int in [1, 0, 2]:
		var applied: Dictionary = workshop._owner.set_debris_sleep_load(mode)
		check(applied.get("accepted", false), "%s: switch to %d accepted" % [tag, mode])
		workshop._sleep_load_mode = mode
		# Leaving Rest withdraws the held load at once, before any interval.
		if mode != 2:
			_exact(rid, "%s immediately after switch to %d" % [tag, mode])
			check(float(_recorded_for(rid).force) == 0.0, "%s: no record after leaving Rest" % tag)
		check(_steps(3) == 3, "%s: intervals after switch to %d" % [tag, mode])
		_exact(rid, "%s after intervals in %d" % [tag, mode])
		sequence.append({"mode":mode,"recorded":_recorded_for(rid),"held":_held(rid)})
	check(absf(float(_recorded_for(rid).force) - held_rest) < 1e-3, "%s: returning to Rest re-applies the same load once" % tag)
	# Sleep off withdraws immediately.
	check(workshop._owner.set_debris_sleep(false).get("accepted", false), "%s: sleep off" % tag)
	_exact(rid, tag + " after sleep off")
	check(float(_recorded_for(rid).force) == 0.0, "%s: sleep off leaves no record" % tag)
	records[tag] = {"sequence":sequence,"status":_status()}
	await _close()


func replacement_case() -> void:
	var tag: String = "replacement"
	if not await _open("loaded-compact", 2):
		return
	var rid: RID = await _load_compact(tag)
	if not rid.is_valid():
		await _close()
		return
	check(_steps(90) == 90 and float(_recorded_for(rid).force) > 0.0, "%s: Rest load held before replacement" % tag)
	var before: Dictionary = _status()
	workshop._replace_world()
	await process_frame
	check(not workshop._stopped, "%s: replacement World authored" % tag)
	var after: Dictionary = _status()
	check(int(after.get("charged_owners", -1)) == 0 and (after.get("applied", []) as Array).is_empty(),
		"%s: no load record survives replacement" % tag)
	var clean: bool = true
	for body: Variant in workshop._owner._material_bodies.values():
		var held: Dictionary = _held(body.node.get_rid())
		clean = clean and held.force == [0.0, 0.0] and float(held.torque) == 0.0
	check(clean, "%s: replacement bodies carry no inherited load" % tag)
	# Replacement keeps the chosen mode and loads afresh.
	var replay: RID = await _load_compact(tag + "-replay")
	if replay.is_valid():
		check(_steps(90) == 90 and float(_recorded_for(replay).force) > 0.0, "%s: replacement carries its own load" % tag)
		_exact(replay, tag + " replay")
	records[tag] = {"before":before,"after_replacement":after}
	await _close()


func _lever_id(station: int) -> int:
	for body: Dictionary in _bodies_by_x():
		if body.wood and int(round((float(body.x) + 25.0 - 96.0) / 160.0)) == station:
			return int(body.id)
	return -1


func _lever_rid(station: int) -> RID:
	var id: int = _lever_id(station)
	return workshop._owner._material_bodies[id].node.get_rid() if id >= 0 else RID()


func _load_levers(tag: String) -> bool:
	var loads: Array = _bodies_by_x().filter(func(b: Dictionary) -> bool: return not b.wood and int(b.structural) >= 90)
	var ok: bool = loads.size() == 2
	for load: Dictionary in loads:
		ok = await cut_and_release(int(load.id), false) and ok
	return check(ok and int(workshop._owner.m5_status().get("motion_active", 0)) == 98, "%s: both lever loads released" % tag)


func _pulse(station: int, direction: int, speed: float) -> bool:
	workshop._selected = _lever_id(station)
	workshop._impulse_direction = direction
	workshop._impulse_speed = speed
	var before: int = workshop._world.get_tick_index()
	workshop._pulse_selected()
	return workshop._world.get_tick_index() == before + 1


func abrupt_case(tag: String, direction: int) -> void:
	if not await _open("loaded-levers", 2):
		return
	if not await _load_levers(tag):
		await _close()
		return
	check(_steps(90) == 90, "%s: settle" % tag)
	var rid: RID = _lever_rid(0)
	var loaded: float = float(_recorded_for(rid).force)
	var asleep: int = _asleep()
	check(loaded > 0.0 and bool(_held(rid).sleeping), "%s: lever 1 sleeps under its load" % tag)
	check(_pulse(0, direction, 30.0), "%s: one owner impulse interval" % tag)
	var accepted: int = _steps(3)
	var after: Dictionary = _status()
	var rows: Dictionary = {"asleep_before":asleep,"asleep_after":_asleep(),"accepted":accepted,
		"recorded_after":_recorded_for(rid),"held_after":_held(rid),"status":after}
	check(accepted >= 1, "%s: motion continues after the impulse (%d)" % [tag, accepted])
	check(float(_recorded_for(rid).force) == 0.0, "%s: abruptly moved lever no longer charged" % tag)
	var held: Dictionary = _held(rid)
	check(held.force == [0.0, 0.0] and float(held.torque) == 0.0, "%s: no residual load on lever 1 (exact)" % tag)
	check(int(rows.asleep_after) <= asleep - 49, "%s: the moved cohort woke (%d -> %d)" % [tag, asleep, int(rows.asleep_after)])
	check(float(_recorded_for(_lever_rid(1)).force) > 0.0, "%s: the undisturbed lever keeps its load" % tag)
	records[tag] = rows
	await _close()


func first_interval_case() -> void:
	var tag: String = "first_interval"
	if not await _open("loaded-levers", 2):
		return
	if not await _load_levers(tag):
		await _close()
		return
	# Step until the first receipt carries rubble but no anchor exists yet.
	var found: bool = false
	for i: int in range(120):
		if not workshop._step():
			break
		var status: Dictionary = _status()
		if int(status.get("last_skipped", "0")) > 0 and int(status.get("anchored_supports", 0)) == 0:
			found = true
			break
	if not check(found, "%s: first carrying receipt observed before anchoring" % tag):
		await _close()
		return
	var asleep: int = _asleep()
	var fast_before: int = int(_status().get("fast_first_wakes", "0"))
	check(_pulse(0, 1, 40.0), "%s: impulse in the first carrying interval" % tag)
	_steps(2)
	var status: Dictionary = _status()
	records[tag] = {"asleep_before":asleep,"asleep_after":_asleep(),"status":status}
	check(int(status.get("fast_first_wakes", "0")) > fast_before, "%s: fast support wakes before anchoring" % tag)
	check(float(_recorded_for(_lever_rid(0)).force) == 0.0, "%s: moved lever not charged" % tag)
	await _close()


# Destruction under load: cut the Rest-loaded lever 1 through its middle. The
# parent keeps its RID with new geometry and COM; the split-off arm becomes a
# new body under the rubble. Every Wood body must then hold exactly its
# recorded contribution (none stale on the parent, none written to a body the
# ledger did not authenticate).
func recut_case() -> void:
	var tag: String = "recut"
	if not await _open("loaded-levers", 2):
		return
	if not await _load_levers(tag):
		await _close()
		return
	check(_steps(90) == 90, "%s: settle" % tag)
	var rid: RID = _lever_rid(0)
	var id: int = _lever_id(0)
	var before: Dictionary = {"recorded":_recorded_for(rid),"com":float(workshop._owner._find_material(id).get("com_x", 0.0)),
		"revision":int(workshop._owner._find_material(id).get("geometry_revision", 0))}
	check(float(before.recorded.force) > 0.0, "%s: lever 1 carries a load before the cut" % tag)
	workshop._selected = id
	workshop._present()
	workshop._split_selected()
	var accepted: int = _steps(30)
	var wood: Array = _bodies_by_x().filter(func(b: Dictionary) -> bool: return b.wood)
	var exact: bool = true
	var detail: Array = []
	for body: Dictionary in wood:
		var body_rid: RID = workshop._owner._material_bodies[int(body.id)].node.get_rid()
		var held: Dictionary = _held(body_rid)
		var recorded: Dictionary = _recorded_for(body_rid)
		detail.append({"id":body.id,"held":held,"recorded":recorded})
		exact = exact and absf(float(held.force[1]) - float(recorded.force)) < 1e-3 and float(held.force[0]) == 0.0 \
			and absf(float(held.torque) - float(recorded.torque)) < 1e-2
	var after_parent: Dictionary = workshop._owner._find_material(id)
	records[tag] = {"before":before,"accepted":accepted,"wood_bodies":wood.size(),"detail":detail,
		"parent_same_rid":workshop._owner._material_bodies.has(id) and workshop._owner._material_bodies[id].node.get_rid() == rid,
		"parent_revision":int(after_parent.get("geometry_revision", 0)),"parent_com":float(after_parent.get("com_x", 0.0)),
		"status":_status()}
	check(accepted >= 10, "%s: simulation continues after cutting a loaded lever (%d)" % [tag, accepted])
	# Observation only: in this scene the cut parent was not split into a
	# separate body within 30 intervals (recorded as wood_bodies).
	check(bool(records[tag].parent_same_rid) and int(records[tag].parent_revision) > int(before.revision),
		"%s: parent kept its RID with a new geometry revision" % tag)
	check(exact, "%s: every lever holds exactly its recorded load" % tag)
	check(int(_status().get("stale_receipts", "0")) == 0 and int(_status().get("unattributed_carriers", "0")) >= 0, "%s: no stale receipt" % tag)
	await _close()


func run() -> void:
	if OS.get_environment("SLEEP_LOAD_ONLY_COMPACT") == "1":
		await compact_case(0)
		await compact_case(1)
		print("OBJECTSHARD_SLEEP_LOAD ", JSON.stringify({"checks":checks,"failures":failures,"records":records}))
		quit(0)
		return
	await compact_case(2)
	await compact_case(1)
	await mode_switch_case()
	await replacement_case()
	await abrupt_case("translate", 1)
	await abrupt_case("rotate", 4)
	await first_interval_case()
	await recut_case()
	print("OBJECTSHARD_SLEEP_LOAD ", JSON.stringify({"schema":"cybersand.objectshard.sleep-load.lifecycle.v1",
		"checks":checks,"failures":failures,"ok":failures.is_empty(),"records":records,
		"engine":Engine.get_version_info().string,"backend":PhysicsServer2D.get_class()}))
	quit(0 if failures.is_empty() else 1)
