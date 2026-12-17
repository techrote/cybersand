extends "res://tests/test_owner_playthrough_m5.gd"

# OBJECTSHARD-LEVER-HOLDS-001: reproduce and attribute the first native refusal
# on rocking ObjectShard levers in the actual Workshop (production native
# owner, selected Rapier). Read-only witness: no setting or budget changes.
#
# Cases
#   levers_<arm>    Gallery Loaded Levers (body fulcrums), cap removal, run to
#                   the first hold. Arms: awake, legacy, wake, rest.
#   pivot_<load>    Blank authoring: a Wood lever on a 2-cell terrain pivot,
#                   resting on a left cap; the right cap is withdrawn so it
#                   rocks onto the pivot corner. Loads: none (offset lever
#                   tips under its own weight) and rubble (a native release on
#                   the right arm).

var checks: int = 0
var failures: Array[String] = []
var records: Dictionary = {}
var max_intervals: int = 200
var segments: int = 4


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func _pose_rows() -> Array:
	var rows: Array = []
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.get("has_body", false):
			rows.append({"id":int(shard.id),"x":snappedf(float(shard.position_x),0.001),"y":snappedf(float(shard.position_y),0.001),
				"rotation":snappedf(float(shard.rotation),0.00001),"v":[snappedf(float(shard.vx),0.001),snappedf(float(shard.vy),0.001),
				snappedf(float(shard.angular_velocity),0.00001)],"structural":int(shard.structural),
				"wood":(shard.get("materials",[]) as Array).has(7)})
	return rows


func _diagnostic() -> Dictionary:
	var failure: Dictionary = workshop._terminal_interval_failure
	var native: Dictionary = failure.get("receipt", {}).get("status", {}).get("last_native_receipt", {})
	return {"reason":str(failure.get("reason", "")),"notice":workshop._notice.text,
		"native_reason":str(native.get("reason", native.get("fault", ""))),
		"native_result":native.get("native_result", {}),"constraint_refusal":native.get("constraint_refusal", {}),
		"owner_witness":native.get("owner_witness", {}),
		"native_contact":workshop._world.object_shard_m5_status().get("native_contact", {}),
		"debris_stats":workshop._world.object_shard_m5_status().get("debris_stats", {})}


func _run_to_hold(row: Dictionary) -> void:
	var trail: Array = []
	var accepted: int = 0
	for i: int in range(max_intervals):
		trail.append({"tick":workshop._world.get_tick_index(),"poses":_pose_rows()})
		if trail.size() > 3:
			trail.pop_front()
		if not workshop._step():
			break
		accepted += 1
	row["accepted_after_disturbance"] = accepted
	row["held"] = accepted < max_intervals
	row["trail"] = trail
	row["final_debris"] = workshop._world.object_shard_m5_status().get("debris_stats", {})
	if row.held:
		row["diagnostic"] = _diagnostic()


var jam_mode: int = 0


func _open(scenario: int, sleep: bool, mode: int, shared: bool) -> bool:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = scenario
	workshop._shared_acceleration_scene = shared
	workshop._debris_sleep = sleep
	workshop._sleep_load_mode = mode
	workshop._jam_mode = jam_mode
	workshop._replace_world()
	workshop._segments = segments
	await process_frame
	await process_frame
	return check(not workshop._stopped, "scenario %d authored" % scenario)


func _close() -> void:
	workshop._retire_world()
	workshop.free()
	await process_frame


func levers_case(arm: String, sleep: bool, mode: int) -> void:
	var row: Dictionary = {"case":"levers_" + arm}
	if not await _open(Gallery.scenario_for_key("loaded-levers"), sleep, mode, false):
		return
	var loads: Array = _pose_rows().filter(func(b: Dictionary) -> bool: return not b.wood and int(b.structural) >= 90)
	for load: Dictionary in loads:
		check(await cut_and_release(int(load.id), false), "%s: load released" % row.case)
	for i: int in range(120):
		workshop._step()
	for group: int in [1, 2, 5]:
		workshop._gallery_support_group = group
		check(workshop._remove_gallery_supports().get("accepted", false) and await drain(), "%s: cap %d removed" % [row.case, group])
	row["disturbed_tick"] = workshop._world.get_tick_index()
	_run_to_hold(row)
	records[row.case] = row
	await _close()


# Blank authoring, shared acceleration 60. Lever 50x2 Wood at (x0..x0+49, 150..151),
# terrain pivot 2 wide under x0+22..x0+23 from 153 down, left cap under x0..x0+2,
# right cap (removable by edit) under x0+47..x0+49. Lever COM sits one cell
# right of the pivot so it tips right when the right cap goes.
const X0: int = 200


func _edit(cell: Vector2i, material: int) -> bool:
	return bool(workshop._world.object_shard_edit_cell(cell, material, 0, 0, 200).get("ok", false))


func pivot_case(load: bool) -> void:
	var row: Dictionary = {"case":"pivot_" + ("rubble" if load else "none")}
	if not await _open(3, false, 0, true):
		return
	var ok: bool = true
	for y: int in range(150, 152):
		for x: int in range(X0, X0 + 50):
			ok = _edit(Vector2i(x, y), 7) and ok
	for y: int in range(153, 224):
		for x: int in [X0 + 22, X0 + 23]:
			ok = _edit(Vector2i(x, y), 1) and ok
		for x: int in range(X0, X0 + 3):
			ok = _edit(Vector2i(x, y), 1) and ok
		for x: int in range(X0 + 47, X0 + 50):
			ok = _edit(Vector2i(x, y), 1) and ok
	if load:
		# Module over the right arm: 7x8 centre over x0+30, 7x7 arm at x0+38.
		for y: int in range(141, 149):
			for x: int in range(X0 + 30, X0 + 37):
				ok = _edit(Vector2i(x, y), 43) and ok
		for y: int in range(142, 149):
			for x: int in range(X0 + 38, X0 + 45):
				ok = _edit(Vector2i(x, y), 43) and ok
		ok = _edit(Vector2i(X0 + 37, 145), 43) and ok
	check(ok, "%s: authored cells" % row.case)
	var promoted: Dictionary = workshop._owner.synchronize_population()
	check(promoted.get("accepted", false), "%s: authored bodies admitted" % row.case)
	var gravity_scale: float = float(workshop._owner._material_gravity) / float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	for body: Variant in workshop._owner._material_bodies.values():
		body.node.gravity_scale = gravity_scale
	row["bodies"] = _pose_rows()
	if load:
		var modules: Array = _pose_rows().filter(func(b: Dictionary) -> bool: return not b.wood)
		check(modules.size() == 1 and await cut_and_release(int(modules[0].id), false), "%s: arm released as rubble" % row.case)
	for i: int in range(60):
		if not workshop._step():
			row["held_before_disturbance"] = _diagnostic()
			break
	# Withdraw the right cap's top 6 cells through the ordinary edit path.
	var cells: Array[Vector2i] = []
	for y: int in range(153, 159):
		for x: int in range(X0 + 47, X0 + 50):
			cells.append(Vector2i(x, y))
	var removal: Dictionary = workshop._owner.request_world_support_removal(cells)
	var removed: bool = removal.get("accepted", false)
	var edit_route: String = str(removal.get("reason", ""))
	row["cap_removed"] = removed
	row["cap_route"] = edit_route
	check(removed, "%s: right cap withdrawn" % row.case)
	row["disturbed_tick"] = workshop._world.get_tick_index()
	_run_to_hold(row)
	records[row.case] = row
	await _close()


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--segments="):
			segments = clampi(int(arg.trim_prefix("--segments=")), 1, 16)
		if arg.begins_with("--intervals="):
			max_intervals = clampi(int(arg.trim_prefix("--intervals=")), 10, 2000)
	var only_levers: bool = OS.get_environment("LEVER_HOLDS_ONLY_LEVERS") == "1"
	if not only_levers:
		await pivot_case(false)
		await pivot_case(true)
	await levers_case("awake", false, 0)
	await levers_case("legacy", true, 0)
	await levers_case("wake", true, 1)
	await levers_case("rest", true, 2)
	jam_mode = 1
	await levers_case("awake_jam_arrest", false, 0)
	jam_mode = 2
	await levers_case("awake_jam_bounce", false, 0)
	jam_mode = 0
	var summary: Dictionary = {}
	for name: String in records:
		var r: Dictionary = records[name]
		var final_poses: Array = r.get("trail", [{}])[-1].get("poses", []) if not r.get("trail", []).is_empty() else []
		var levers: Array = []
		for pose: Dictionary in final_poses:
			if pose.wood:
				levers.append(pose.rotation)
		summary[name] = {"held":r.get("held", false),"after":r.get("accepted_after_disturbance", -1),"lever_rotation":levers,
			"tie_arrests":str(r.get("final_debris", {}).get("owner_tie_arrests", "")),
			"reason":r.get("diagnostic", {}).get("reason", ""),
			"predicate":str(r.get("diagnostic", {}).get("native_result", {}).get("motion_diagnostic", {}).get("predicate", ""))}
	print("OBJECTSHARD_SLEEP_LOAD ", JSON.stringify({"schema":"cybersand.objectshard.lever-holds.v1","checks":checks,
		"failures":failures,"summary":summary,"records":records,"engine":Engine.get_version_info().string}))
	quit(0)
