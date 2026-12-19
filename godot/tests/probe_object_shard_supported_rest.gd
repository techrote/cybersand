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


func _stop_before_motion(result: Dictionary, reason: String, w: Object, owner: Object) -> void:
	result["stopped"] = true
	result["reason"] = reason
	result["tick"] = w.get_tick_index()
	result["solver_steps"] = owner._manual_step_count
	result["steps"] = 0
	var out: String = OS.get_environment("CYBERSAND_REST_OUT")
	if out.is_empty():
		print("SUPPORTED_REST_PROBE ", JSON.stringify(result))
	else:
		var file: FileAccess = FileAccess.open(out,FileAccess.WRITE)
		file.store_string(JSON.stringify(result))
		file.close()
	quit(2)


func run() -> void:
	opt = JSON.parse_string(OS.get_cmdline_user_args()[-1])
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
	var requested_mode: int = int(opt.get("mode", 0))
	if result.sidecar:
		result["set_mode"] = w.object_shard_set_support_reaction(requested_mode)
		result["readback_mode"] = int(w.object_shard_support_reaction_status(false).get("mode",-1)) if w.has_method("object_shard_support_reaction_status") else -1
		if not result.set_mode.get("accepted",false) or result.readback_mode != requested_mode:
			_stop_before_motion(result,"support_reaction_mode_not_applied",w,workshop._owner)
			return
	elif requested_mode != 0:
		_stop_before_motion(result,"support_reaction_unavailable",w,workshop._owner)
		return
	if result.pair_runtime:
		result["set_pair"] = w.object_shard_set_shared_wedge(int(opt.get("pair", 0)))
	var session: Object = workshop._owner
	result["rest_runtime"] = session.has_method("set_supported_rest")
	if result.rest_runtime:
		result["set_rest"] = session.set_supported_rest(int(opt.get("rest", 0)))
	var has_cost: bool = session.has_method("segment_cost_status")
	if opt.has("trace") and session.has_method("set_motion_trace"):
		var traced: Array[int] = []
		for id: Variant in opt.trace:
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
		var rest_status: Dictionary = session.supported_rest_status(bool(opt.get("cert_rows", false))) if result.rest_runtime else {}
		steps_out.append({"step":i,"tick":w.get_tick_index(),"usec":costs[-1],"arrests":arrests - arrests_before,
			"reactions":fresh.size(),"commands":commands.size(),"bodies":_bodies(track),"compacts":_compacts(),
			"pair":pair_status,"cost":session.segment_cost_status(false) if has_cost else {},"rest":rest_status,
			"solver_steps":session._manual_step_count})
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
		"effective_workers":{"requested":int(opt.get("workers",-1)),"workshop":workshop._active_workers,"native_threads":w.get_worker_threads()},
		"contact_hold":str(w.object_shard_m5_status().get("native_contact", {}).get("hold_reason", "")),
		"motion_trace":session.motion_trace() if opt.has("trace") and session.has_method("motion_trace") else [],
		"final_bodies":_bodies([]),"final_compacts":_compacts(),
		"debris":w.object_shard_m5_status().get("debris_stats", {}),
		"steps_out":steps_out,"reactions":reactions})
	var out: String = OS.get_environment("CYBERSAND_REST_OUT")
	if out.is_empty():
		print("SUPPORTED_REST_PROBE ", JSON.stringify(result))
	else:
		var file: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		file.store_string(JSON.stringify(result))
		file.close()
	workshop._retire_world()
	workshop.free()
	quit(0)
