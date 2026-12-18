extends "res://tests/test_owner_playthrough_m5.gd"

# OBJECTSHARD-SUPPORTED-REST-001 probe (independent script, derived from the
# shared-wedge probe). Short Fragmentation Tower wedge: cut body 2 compact and
# body 6 moving native in the same tick. Adds per-step segment phase costs
# (session segment_cost_status), arrest counters and supported-rest status.
# Last user arg (JSON):
#   {"segments":8,"jam":1,"mode":2,"pair":0,"steps":300,"track":[2],
#    "perturb":[{"step":200,"body":2,"impulse":[0,-40],"torque":0}],"rows":4000}
#   jam 0 Off / 1 Arrest / 2 Bounce; mode 0 off / 1 shadow / 2 deliver;
#   pair 0 off / 1 shared-wedge pair response (when the runtime has it);
#   rest 0 off / 1 supported rest (when the runtime has it); workers N.
# Per step: arrests, support records, tracked full bodies and every compact.
# Writes $CYBERSAND_REST_OUT (or prints SUPPORTED_REST_PROBE).

var opt: Dictionary = {}


func _compacts() -> Array:
	var rows: Array = []
	for block: Dictionary in workshop._world.object_shard_m5_status().get("microfragments", []):
		if block.get("active", false):
			var o: Dictionary = block.get("observation", {})
			var pose: Array = o.get("pose", [0, 0, 0, 0, 0, 0])
			rows.append({"slot":int(block.slot),"x":snappedf(float(pose[0]),0.001),"y":snappedf(float(pose[1]),0.001),
				"rotation":snappedf(float(pose[2]),0.00001),"v":[snappedf(float(pose[3]),0.001),
				snappedf(float(pose[4]),0.001),snappedf(float(pose[5]),0.0001)],
				"sleeping":bool(o.get("sleeping",false)),"quarantined":bool(block.get("quarantined",false))})
	return rows


func _bodies(ids: Array) -> Array:
	var rows: Array = []
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.get("has_body", false) and (ids.is_empty() or ids.has(int(shard.id)) or ids.has(float(shard.id))):
			rows.append({"id":int(shard.id),"x":snappedf(float(shard.position_x),0.001),"y":snappedf(float(shard.position_y),0.001),
				"rotation":snappedf(float(shard.rotation),0.00001),"v":[snappedf(float(shard.vx),0.001),snappedf(float(shard.vy),0.001),
				snappedf(float(shard.angular_velocity),0.0001)],"mass":float(shard.mass),"sleeping":bool(shard.get("sleeping",false))})
	return rows


# Actions on a sealed owner (first step at or after "after" where the owner
# holds a sealed certificate): kick = gameplay impulse command; remove =
# erase non-Wall material within "radius" of the certified contact, on the
# support side, through the ordinary authoring edit boundary.
func _sealed_cert(session: Object, owner_id: int) -> Dictionary:
	for cert: Dictionary in session.supported_rest_status(true).get("certificates", []):
		if int(cert.owner_id) == owner_id and int(cert.compact_slot) == -1 and bool(cert.sealed):
			return cert
	return {}


func _remove_support(cert: Dictionary, radius: int) -> Dictionary:
	var c: Array = cert.contact
	var centre := Vector2(float(c[0]) + float(c[2]) * 1.0, float(c[1]) + float(c[3]) * 1.0)
	var erased: Array = []
	for y: int in range(int(floor(centre.y)) - radius, int(floor(centre.y)) + radius + 1):
		for x: int in range(int(floor(centre.x)) - radius, int(floor(centre.x)) + radius + 1):
			var at := Vector2i(x, y)
			var before: Dictionary = workshop._world.object_shard_inspect_cell(at)
			var material: int = int(before.get("material", 0))
			if material == 0 or material == 1:
				continue
			var boundary: Dictionary = workshop._owner._m5_operation("edit_barrier", null)
			if not boundary.get("ok", false):
				return {"accepted": false, "reason": "edit_barrier", "erased": erased}
			var receipt: Dictionary = workshop._world.object_shard_edit_cell(at, 0, 0, 0, 200)
			if not receipt.get("ok", false):
				return {"accepted": false, "reason": "edit_refused", "erased": erased, "receipt": receipt}
			erased.append([x, y, material])
	var synchronized: Dictionary = workshop._owner.synchronize_population(false)
	return {"accepted": synchronized.get("accepted", false), "erased": erased}


# Release only existing ambient wall through the supported edit boundary.
# On derives a band from the live shape; off/sham replay the exact [left,right].
func _tower_floor(action: Dictionary, cert: Dictionary) -> Dictionary:
	var owner: int = int(action.owner)
	if not workshop._owner._material_bodies.has(owner):
		return {"accepted":false,"reason":"no_live_full_owner"}
	var rid: RID = workshop._owner._material_bodies[owner].node.get_rid()
	var tf: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var low := INF
	var high := -INF
	var bottom := -INF
	for i: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,i)
		if PhysicsServer2D.shape_get_type(shape)!=PhysicsServer2D.SHAPE_RECTANGLE:
			return {"accepted":false,"reason":"non_rectangle_requires_fresh_fixture"}
		var h: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var st: Transform2D = tf * PhysicsServer2D.body_get_shape_transform(rid,i)
		for corner: Vector2 in [Vector2(-h.x,-h.y),Vector2(-h.x,h.y),Vector2(h.x,-h.y),h]:
			var p: Vector2 = st * corner
			low = minf(low,p.x)
			high = maxf(high,p.x)
			bottom = maxf(bottom,p.y)
	if not is_finite(low) or not is_finite(high) or not is_finite(bottom) or absf(bottom-224.0)>2.0:
		return {"accepted":false,"reason":"floor_contact_not_geometrically_established","bottom":str(bottom)}
	var left: int = floori(low)-2
	var right: int = ceili(high)+1
	if not cert.is_empty():
		if str(cert.get("support_kind",""))!="solid":
			return {"accepted":false,"reason":"expected_solid_certificate"}
		var contact: Array = cert.contact
		left = mini(left,floori(float(contact[0])))
		right = maxi(right,floori(float(contact[0])))
	if action.has("strip"):
		var fixed: Array = action.strip
		if fixed.size()!=2 or int(fixed[0])>left or int(fixed[1])<right:
			return {"accepted":false,"reason":"fixed_strip_does_not_cover_live_footprint"}
		left = int(fixed[0])
		right = int(fixed[1])
	elif cert.is_empty():
		return {"accepted":false,"reason":"replay_requires_exact_sealed_arm_strip"}
	if action.has("wide"):
		left = int(action.wide[0])
		right = int(action.wide[1])
	if left<0 or right>511 or right-left+1>(48 if action.has("wide") else 16):
		return {"accepted":false,"reason":"edit_outside_bounded_floor_strip","strip":[left,right]}
	var cells: Array[Vector2i] = []
	for y: int in range(224,228):
		for x: int in range(left,right+1):
			var xy := Vector2i(x,y)
			var p: Dictionary = workshop._world.object_shard_inspect_cell(xy)
			if p.get("owner","")!="World" or int(p.get("material",-1))!=1:
				return {"accepted":false,"reason":"strip_not_unchanged_world_wall","xy":[x,y],"cell":p}
			cells.append(xy)
	var v: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	# Evidence: material map under the owner before the edit (rows 212..244).
	var map: Array = []
	for y: int in range(212,245):
		var line := ""
		for x: int in range(left-4,right+5):
			var m: int = int(workshop._world.object_shard_inspect_cell(Vector2i(x,y)).get("material",-1))
			line += "." if m==0 else ("W" if m==1 else ("r" if m==43 else str(m % 10)))
		map.append("%d %s" % [y,line])
	var row := {"accepted":true,"map_before":map,"map_x0":left-4,"strip":[left,right],"count":cells.size(),"rid":str(rid.get_id()),
		"pre_transform":[tf.origin.x,tf.origin.y,tf.get_rotation()],"pre_velocity":[v.x,v.y],
		"pre_omega":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"pre_sleep":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),
		"pre_solver_steps":workshop._owner._manual_step_count,"pre_world_tick":workshop._world.get_tick_index()}
	# Optional: the rubble layer resting on that floor inside the same strip
	# (rows 222..223), erased through the sanctioned native edit path so the
	# owner is left with open air below it. Same cells in every arm.
	var rubble: Array = []
	if action.get("erase_rubble", false):
		for y: int in range(222,224):
			for x: int in range(left,right+1):
				if int(workshop._world.object_shard_inspect_cell(Vector2i(x,y)).get("material",0))!=0:
					rubble.append({"position":Vector2i(x,y),"material":0})
		row["rubble_cells"] = rubble.size()
	if action.get("sham",false):
		row["sham"] = true
		return row
	if not rubble.is_empty():
		var erased: Dictionary = workshop._owner.request_m5_native_edit(rubble,"",false)
		row["rubble_receipt"] = {"ok":erased.get("ok",false),"reason":str(erased.get("reason","")),"noop":erased.get("noop",false)}
		if not erased.get("ok",false):
			row["accepted"] = false
			row["reason"] = "rubble_edit_refused"
			return row
	var batches: Array = []
	var removed: int = 0
	for start: int in range(0, cells.size(), 64):
		var batch: Array[Vector2i] = []
		for xy: Vector2i in cells.slice(start, mini(start + 64, cells.size())):
			batch.append(xy)
		var withdrawn: Dictionary = workshop._owner.request_world_support_removal(batch)
		batches.append({"cells":batch.size(),"accepted":withdrawn.get("accepted",false),"committed":withdrawn.get("committed",false),
			"removed":int(withdrawn.get("removed_cells",-1)),"reason":str(withdrawn.get("reason",""))})
		if not withdrawn.get("accepted",false) or not withdrawn.get("committed",false) or int(withdrawn.get("removed_cells",-1))!=batch.size():
			row["receipt"] = batches
			row["accepted"] = false
			row["reason"] = "withdrawal_not_committed"
			return row
		removed += batch.size()
	row["receipt"] = {"batches":batches,"removed_cells":removed,"committed":true}
	# Optional: wake the now-unsupported rubble shelf (rows 220..223) into
	# moving native debris through the sanctioned fresh-wake path.
	if action.get("wake_shelf", false):
		var shelf: Array[Vector2i] = []
		for y: int in range(220,224):
			for x: int in range(left,right+1):
				if int(workshop._world.object_shard_inspect_cell(Vector2i(x,y)).get("material",0))!=0:
					shelf.append(Vector2i(x,y))
		var woke: Dictionary = workshop._owner.request_m5_native_wake(shelf)
		row["shelf_wake"] = {"cells":shelf.size(),"accepted":woke.get("accepted",false),"reason":str(woke.get("reason","")),
			"admitted":woke.get("admitted",woke.get("woken",-1))}
		if not woke.get("accepted",false):
			row["accepted"] = false
			row["reason"] = "shelf_wake_refused"
			return row
	for xy in cells:
		if int(workshop._world.object_shard_inspect_cell(xy).get("material",-1))!=0:
			row["accepted"] = false
			row["reason"] = "not_all_requested_wall_removed"
			return row
	var post: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	row["post_edit_pose_unchanged"] = post.is_equal_approx(tf)
	row["post_edit_sleep"] = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)
	row["post_edit_world_tick"] = workshop._world.get_tick_index()
	row["post_edit_solver_steps"] = workshop._owner._manual_step_count
	if not row.post_edit_pose_unchanged or row.pre_world_tick!=row.post_edit_world_tick or row.pre_solver_steps!=row.post_edit_solver_steps:
		row["accepted"] = false
		row["reason"] = "edit_moved_target_or_time"
	return row

func _map_after(log: Array) -> Array:
	var map: Array = []
	if log.is_empty() or not log[0].has("edit") or not log[0].edit.has("map_x0"):
		return map
	var x0: int = int(log[0].edit.map_x0)
	for y: int in range(212,245):
		var line := ""
		for x: int in range(x0,x0+22):
			var m: int = int(workshop._world.object_shard_inspect_cell(Vector2i(x,y)).get("material",-1))
			line += "." if m==0 else ("W" if m==1 else ("r" if m==43 else str(m % 10)))
		map.append("%d %s" % [y,line])
	return map


func _new_rows(status: Dictionary, seen: int) -> Array:
	var total: int = int(status.get("total", 0))
	var recent: Array = status.get("recent", [])
	if total <= seen or recent.is_empty():
		return []
	var size: int = recent.size()
	var start: int = total % size if total > size else 0
	var ordered: Array = []
	for k: int in range(size):
		ordered.append(recent[(start + k) % size])
	return ordered.slice(size - mini(total - seen, size), size)


func run() -> void:
	var user_args := OS.get_cmdline_user_args()
	if user_args.is_empty():
		push_error("Pass a JSON object or --options-file=<absolute path>")
		quit(2)
		return
	var last: String = user_args[-1]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(last.trim_prefix("--options-file=")) if last.begins_with("--options-file=") else last)
	if not parsed is Dictionary:
		push_error("Expected an options dictionary")
		quit(2)
		return
	opt = parsed
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._jam_mode = int(opt.get("jam", 1))
	if opt.has("workers"):
		workshop._workers = int(opt.workers)
	workshop._replace_world()
	workshop._segments = int(opt.get("segments", 8))
	await process_frame
	await process_frame
	var w: Object = workshop._world
	var result: Dictionary = {"options":opt,"engine":Engine.get_version_info().string}
	result["sidecar"] = w.has_method("object_shard_set_support_reaction")
	result["pair_runtime"] = w.has_method("object_shard_set_shared_wedge")
	if result.sidecar:
		result["set_mode"] = w.object_shard_set_support_reaction(int(opt.get("mode", 0)))
	if result.pair_runtime:
		result["set_pair"] = w.object_shard_set_shared_wedge(int(opt.get("pair", 0)))
	var session: Object = workshop._owner
	result["rest_runtime"] = session.has_method("set_supported_rest")
	if not result.rest_runtime:
		push_error("Supported rest runtime unavailable")
		quit(2)
		return
	if result.rest_runtime:
		result["set_rest"] = session.set_supported_rest(int(opt.get("rest", 0)))
		if not result.set_rest.get("accepted",false) or int(result.set_rest.get("mode",-1))!=int(opt.get("rest",0)):
			print("TOWER_FLOOR_HOLD ",JSON.stringify(result.set_rest))
			quit(2)
			return
	var has_cost: bool = session.has_method("segment_cost_status")
	if session.has_method("set_motion_trace"):
		var traced: Array[int] = []
		for id: Variant in opt.get("trace", [2]):
			traced.append(int(id))
		session.set_motion_trace(traced)
	var ok: bool = await cut_and_release(2, true) and await cut_and_release(6, false)
	result["released"] = ok
	var track: Array = opt.get("track", [2])
	var perturb: Array = opt.get("perturb", [])
	var max_rows: int = int(opt.get("rows", 4000))
	var steps_out: Array = []
	var reactions: Array = []
	var seen: int = 0
	var costs: Array = []
	var arrests_before: int = 0
	var steps: int = 0
	var actions: Array = opt.get("actions", [])
	var action_log: Array = []
	for i: int in range(int(opt.get("steps", 300))):
		var commands: Array[Dictionary] = []
		for action: Dictionary in actions:
			if action.get("done", false) or i < int(action.after) or not result.rest_runtime:
				continue
			var cert: Dictionary = _sealed_cert(session, int(action.owner))
			if cert.is_empty() and not action.get("unconditional", false):
				continue
			action["done"] = true
			var entry: Dictionary = {"step": i, "kind": action.kind, "cert": cert, "body_before": _bodies([int(action.owner)])}
			if action.kind == "kick":
				commands.append({"kind":"impulse","body_id":int(action.owner),
					"impulse":Vector2(float(action.impulse[0]),float(action.impulse[1])),"torque":float(action.get("torque",0.0))})
			elif action.kind == "remove":
				entry["edit"] = _remove_support(cert, int(action.get("radius", 2)))
			elif action.kind == "tower_floor":
				entry["edit"] = _tower_floor(action,cert)
				action_log.append(entry)
				if not entry.edit.get("accepted",false):
					print("TOWER_FLOOR_HOLD ",JSON.stringify(entry))
					quit(2)
					return
				continue
			action_log.append(entry)
		for p: Dictionary in perturb:
			if int(p.step) == i:
				commands.append({"kind":"impulse","body_id":int(p.body),
					"impulse":Vector2(float(p.impulse[0]),float(p.impulse[1])),"torque":float(p.get("torque",0.0))})
		if has_cost:
			session.segment_cost_status(true)
		var t0: int = Time.get_ticks_usec()
		var advanced: bool = workshop._step(commands)
		costs.append(Time.get_ticks_usec() - t0)
		var status: Dictionary = w.object_shard_support_reaction_status(true) if result.sidecar else {}
		var fresh: Array = _new_rows(status, seen)
		seen = int(status.get("total", seen))
		for row: Dictionary in fresh:
			row["step"] = i
			if not advanced:
				row["held_interval"] = true
			if reactions.size() < max_rows:
				reactions.append(row)
		var arrests: int = int(w.object_shard_status().get("contact_arrests_total", 0))
		var pair_status: Dictionary = w.object_shard_shared_wedge_status() if result.pair_runtime else {}
		var rest_status: Dictionary = session.supported_rest_status() if result.rest_runtime else {}
		steps_out.append({"step":i,"tick":w.get_tick_index(),"usec":costs[-1],"arrests":arrests - arrests_before,
			"reactions":fresh.size(),"commands":commands.size(),"bodies":_bodies(track),"compacts":_compacts(),
			"solver_steps":session._manual_step_count,"pair":pair_status,"cost":session.segment_cost_status(false) if has_cost else {},"rest":rest_status})
		arrests_before = arrests
		if not advanced:
			break
		steps += 1
	var sorted_costs: Array = costs.duplicate()
	sorted_costs.sort()
	var failure: Dictionary = workshop._terminal_interval_failure
	var native: Dictionary = failure.get("receipt", {}).get("status", {}).get("last_native_receipt", {})
	result.merge({"tick":w.get_tick_index(),"steps":steps,"stopped":workshop._stopped,
		"reason":str(failure.get("reason", "")),
		"predicate":str(native.get("native_result", {}).get("motion_diagnostic", {}).get("predicate", "")),
		"physical_hash":str(w.get_physical_state_hash()),
		"arrests":int(w.object_shard_status().get("contact_arrests_total", 0)),
		"persistent_arrests":int(w.object_shard_status().get("contact_persistent_arrests_total", -1)),
		"status":w.object_shard_support_reaction_status(false) if result.sidecar else {},
		"pair_status":w.object_shard_shared_wedge_status() if result.pair_runtime else {},
		"rest_status":session.supported_rest_status(true) if result.rest_runtime else {},
		"step_usec":{"p50":sorted_costs[sorted_costs.size() / 2],"p95":sorted_costs[int(sorted_costs.size() * 0.95)],
			"max":sorted_costs[-1],"sum":costs.reduce(func(a, b): return a + b, 0)},
		"final_status":w.object_shard_status(),"actions":action_log,
		"final_bodies":_bodies([]),"final_compacts":_compacts(),
		"debris":w.object_shard_m5_status().get("debris_stats", {}),
		"steps_out":steps_out,"reactions":reactions,
		"motion_trace":session.motion_trace() if session.has_method("motion_trace") else [],
		"map_after":_map_after(action_log)})
	var out: String = OS.get_environment("CYBERSAND_REST_OUT")
	if out.is_empty():
		print("SUPPORTED_REST_PROBE ", JSON.stringify(result))
	else:
		var file: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		file.store_string(JSON.stringify(result))
		file.close()
	workshop._retire_world()
	workshop.free()
	var captured := false
	for action: Dictionary in action_log:
		if action.kind == "tower_floor" and action.edit.get("accepted",false) and steps>=int(action.step)+8:
			captured = true
	quit(0 if captured and not bool(result.stopped) else 2)

