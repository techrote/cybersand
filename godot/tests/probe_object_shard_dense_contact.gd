extends "res://tests/test_owner_playthrough_m5.gd"

# OBJECTSHARD-DENSE-CONTACT-RESEARCH-001: read-only reproduction of dense
# multi-contact energy refusals. Writes one JSON witness per route to
# $CYBERSAND_DENSE_OUT (or prints it). No setting or production change.
#
# Routes (last user arg is JSON):
#   {"route":"levers","segments":2}   Loaded Levers, awake rubble, Jam Off;
#        release both arm modules, 120 intervals, remove caps 1,2,5, run.
#   {"route":"tower","late":693}      Fragmentation Tower (Codex probe175
#        order): routes 1-4 released (1,3 compact; 2,4 native), shelf 0 at
#        tick 700, shelf 1 plus compact cut of module 6 at the late tick.

var opt: Dictionary = {}


func _claims_near(x: int, y: int, radius: int) -> Array:
	var rows: Array = []
	for claim: Dictionary in workshop._owner.m5_status().get("motion", []):
		var at := Vector2i(int(claim.position[0]), int(claim.position[1]))
		if absi(at.x - x) <= radius and absi(at.y - y) <= radius:
			rows.append({"serial":str(claim.serial),"cell":[at.x, at.y],"q":claim.get("q", []),
				"v":claim.get("velocity", claim.get("v", [])),"residual":claim.get("residual", {})})
	return rows


func _bodies() -> Array:
	var rows: Array = []
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.get("has_body", false):
			rows.append({"id":int(shard.id),"position":[float(shard.position_x),float(shard.position_y)],
				"rotation":float(shard.rotation),"v":[float(shard.vx),float(shard.vy),float(shard.angular_velocity)],
				"mass":float(shard.mass),"inertia":float(shard.inertia),"com":[float(shard.com_x),float(shard.com_y)],
				"structural":int(shard.structural),"wood":(shard.get("materials",[]) as Array).has(7)})
	return rows


func _witness(label: String, started: int) -> Dictionary:
	var failure: Dictionary = workshop._terminal_interval_failure
	var native: Dictionary = failure.get("receipt", {}).get("status", {}).get("last_native_receipt", {})
	var motion: Dictionary = native.get("native_result", {}).get("motion_diagnostic", {})
	var sx: int = int(motion.get("source_x", -1))
	var sy: int = int(motion.get("source_y", -1))
	return {"label":label,"tick":workshop._world.get_tick_index(),"disturbed_tick":started,
		"stopped":workshop._stopped,"reason":str(failure.get("reason", "")),"notice":workshop._notice.text,
		"native_reason":str(native.get("reason", native.get("fault", ""))),"motion_diagnostic":motion,
		"native_contact":workshop._world.object_shard_m5_status().get("native_contact", {}),
		"debris_stats":workshop._world.object_shard_m5_status().get("debris_stats", {}),
		"contact_arrests":int(workshop._world.object_shard_status().get("contact_arrests_total", 0)),
		"metrics":workshop._world.object_shard_status().get("metrics", {}),
		"lifetime_metrics":workshop._owner.material_snapshot().get("lifetime_metrics", {}),
		"physical_hash":str(workshop._world.get_physical_state_hash()),
		"bodies":_bodies(),"claims_near_source":_claims_near(sx, sy, 6) if sx >= 0 else [],
		"compacts":workshop._owner.m5_status().get("microfragments", [])}


func _levers() -> Dictionary:
	workshop._scenario = Gallery.scenario_for_key("loaded-levers")
	workshop._replace_world()
	workshop._segments = int(opt.get("segments", 2))
	await process_frame
	await process_frame
	var loads: Array = _bodies().filter(func(b: Dictionary) -> bool: return not b.wood and int(b.structural) >= 90)
	for load: Dictionary in loads:
		if not await cut_and_release(int(load.id), false):
			return {"error":"release refused"}
	for i: int in range(120):
		workshop._step()
	for group: int in [1, 2, 5]:
		workshop._gallery_support_group = group
		workshop._remove_gallery_supports()
		await drain()
	var started: int = workshop._world.get_tick_index()
	for i: int in range(int(opt.get("steps", 200))):
		if not workshop._step():
			break
	return _witness("levers", started)


func _tower() -> Dictionary:
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._workers = int(opt.get("workers", 1))
	workshop._replace_world()
	workshop._segments = int(opt.get("segments", 4))
	await process_frame
	for id: int in [1, 2, 3, 4]:
		if not await cut_and_release(id, id == 1 or id == 3):
			return {"error":"route %d refused" % id}
	var early: int = int(opt.get("early", 700))
	var late: int = int(opt.get("late", 693))
	for i: int in range(int(opt.get("steps", 1800))):
		var t: int = workshop._world.get_tick_index()
		if t == early or t == late:
			workshop._gallery_support_group = 0 if t == early else 1
			if not workshop._remove_gallery_supports().get("accepted", false) or not await drain():
				return {"error":"shelf refused at %d" % t}
			if t == late and not await cut_and_release(6, true):
				return {"error":"late cut refused at %d" % t}
		if not workshop._step():
			break
	return _witness("tower-late-%d" % late, late)


# Short Fragmentation Tower route (held-frame order): body 2 to compact, then
# body 6 to moving native, Jam per options, run to the first hold. Each release
# is verified after draining (compact count / native carriers actually changed).
func _short() -> Dictionary:
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._replace_world()
	workshop._segments = int(opt.get("segments", 4))
	await process_frame
	await process_frame
	var transitions: Array = []
	var before_compacts: int = int(workshop._owner.m5_status().get("microfragment_count", 0))
	var ok_compact: bool = await cut_and_release(2, true)
	transitions.append({"route":"2->compact","queue_and_drain":ok_compact,
		"compacts_before":before_compacts,"compacts_after":int(workshop._owner.m5_status().get("microfragment_count", 0)),
		"native_after":int(workshop._owner.m5_status().get("motion_active", 0)),"notice":workshop._notice.text})
	for g: int in range(int(opt.get("gap", 0))):
		workshop._step()
	var ok_native: bool = await cut_and_release(6, false)
	transitions.append({"route":"6->native","queue_and_drain":ok_native,
		"compacts_after":int(workshop._owner.m5_status().get("microfragment_count", 0)),
		"native_after":int(workshop._owner.m5_status().get("motion_active", 0)),"notice":workshop._notice.text})
	var started: int = workshop._world.get_tick_index()
	var costs: Array = []
	for i: int in range(int(opt.get("steps", 200))):
		var t0: int = Time.get_ticks_usec()
		if not workshop._step():
			break
		costs.append(Time.get_ticks_usec() - t0)
	costs.sort()
	var result: Dictionary = _witness("short-tower", started)
	result["transitions"] = transitions
	result["step_usec"] = {"count":costs.size(),"p50":costs[costs.size() / 2] if costs.size() > 0 else -1,
		"p95":costs[int(costs.size() * 0.95)] if costs.size() > 0 else -1,"max":costs[-1] if costs.size() > 0 else -1}
	return result


func run() -> void:
	opt = JSON.parse_string(OS.get_cmdline_user_args()[-1])
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._jam_mode = int(opt.get("jam", 0))
	workshop._debris_sleep = bool(opt.get("sleep", false))
	await process_frame
	var result: Dictionary = {}
	if str(opt.get("route", "levers")) == "levers":
		result = await _levers()
	elif str(opt.get("route", "")) == "short":
		result = await _short()
	else:
		result = await _tower()
	result["options"] = opt
	result["engine"] = Engine.get_version_info().string
	result["runtime_sha256"] = FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so")
	var out: String = OS.get_environment("CYBERSAND_DENSE_OUT")
	if out.is_empty():
		print("DENSE_WITNESS ", JSON.stringify(result))
	else:
		var file: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		file.store_string(JSON.stringify(result, "\t", true, true))
		file.close()
		print("DENSE_WITNESS_WRITTEN ", out, " tick ", result.get("tick", -1), " ", result.get("reason", result.get("error", "")))
	workshop._retire_world()
	workshop.free()
	quit(0)
