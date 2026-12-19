extends "res://tests/test_owner_playthrough_m5.gd"

# OBJECTSHARD-RECIPROCAL-SUPPORT-001 probe (independent script; read-only apart
# from the requested sidecar mode). Short Fragmentation Tower wedge: cut body 2
# to compact and body 6 to moving native in the same tick, then run.
# Last user arg (JSON): {"segments":4,"jam":1,"mode":0,"steps":300,"route":"short"|"press"}
#   jam 0 Off, 1 Arrest, 2 Bounce; mode 0 off, 1 shadow, 2 deliver.
# Writes $CYBERSAND_SUPPORT_OUT (or prints SUPPORT_REACTION_PROBE).

var opt: Dictionary = {}


func _bodies() -> Array:
	var rows: Array = []
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.get("has_body", false):
			rows.append({"id":int(shard.id),"x":snappedf(float(shard.position_x),0.01),"y":snappedf(float(shard.position_y),0.01),
				"rotation":snappedf(float(shard.rotation),0.0001),"v":[snappedf(float(shard.vx),0.001),snappedf(float(shard.vy),0.001),
				snappedf(float(shard.angular_velocity),0.0001)],"mass":float(shard.mass)})
	return rows


func run() -> void:
	opt = JSON.parse_string(OS.get_cmdline_user_args()[-1])
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._jam_mode = int(opt.get("jam", 1))
	workshop._replace_world()
	workshop._segments = int(opt.get("segments", 4))
	await process_frame
	await process_frame
	# A base runtime without the sidecar still runs (mode recorded as absent).
	var sidecar: bool = workshop._world.has_method("object_shard_set_support_reaction")
	var set_mode: Dictionary = workshop._world.object_shard_set_support_reaction(int(opt.get("mode", 0))) \
		if sidecar else {"absent": true}
	var result: Dictionary = {"options":opt,"set_mode":set_mode}
	var ok: bool = await cut_and_release(2, true) and await cut_and_release(6, false)
	result["released"] = ok and int(workshop._owner.m5_status().get("motion_active", 0)) == 49 \
		and int(workshop._owner.m5_status().get("microfragment_count", 0)) == 1
	var reactions: Array = []
	var seen_total: int = 0
	var costs: Array = []
	var first_reaction_tick: int = -1
	var steps: int = 0
	for i: int in range(int(opt.get("steps", 300))):
		var t0: int = Time.get_ticks_usec()
		var advanced: bool = workshop._step()
		costs.append(Time.get_ticks_usec() - t0)
		if not advanced:
			break
		steps += 1
		var status: Dictionary = workshop._world.object_shard_support_reaction_status(true) if sidecar else {}
		var total: int = int(status.get("total", 0))
		if total > seen_total:
			var recent: Array = status.get("recent", [])
			var fresh: int = mini(total - seen_total, recent.size())
			# The ring is written in order; the newest `fresh` rows are new.
			var ordered: Array = []
			var size: int = recent.size()
			var start: int = total % size if total > size else 0
			for k: int in range(size):
				ordered.append(recent[(start + k) % size])
			for row: Dictionary in ordered.slice(size - fresh, size):
				reactions.append(row)
				if first_reaction_tick < 0:
					first_reaction_tick = int(row.tick)
			seen_total = total
	# A held interval restores its cohort but keeps the oracle's records.
	var last: Dictionary = workshop._world.object_shard_support_reaction_status(true) if sidecar else {}
	var held_total: int = int(last.get("total", 0))
	if held_total > seen_total:
		var recent: Array = last.get("recent", [])
		var size: int = recent.size()
		var start: int = held_total % size if held_total > size else 0
		var ordered: Array = []
		for k: int in range(size):
			ordered.append(recent[(start + k) % size])
		for row: Dictionary in ordered.slice(size - mini(held_total - seen_total, size), size):
			row["held_interval"] = true
			reactions.append(row)
	costs.sort()
	var counts: Dictionary = {}
	var delivered_impulse: float = 0.0
	var movable: int = 0
	for row: Dictionary in reactions:
		counts[row.outcome] = int(counts.get(row.outcome, 0)) + 1
		if row.outcome in ["delivered", "shadow"]:
			movable += 1
			delivered_impulse += float(row.impulse)
	var failure: Dictionary = workshop._terminal_interval_failure
	var native: Dictionary = failure.get("receipt", {}).get("status", {}).get("last_native_receipt", {})
	result.merge({"tick":workshop._world.get_tick_index(),"steps":steps,"stopped":workshop._stopped,
		"reason":str(failure.get("reason", "")),
		"predicate":str(native.get("native_result", {}).get("motion_diagnostic", {}).get("predicate", "")),
		"diagnostic":native.get("native_result", {}).get("motion_diagnostic", {}),
		"contact_hold":str(workshop._world.object_shard_m5_status().get("native_contact", {}).get("hold_reason", "")),
		"physical_hash":str(workshop._world.get_physical_state_hash()),
		"arrests":int(workshop._world.object_shard_status().get("contact_arrests_total", 0)),
		"reaction_counts":counts,"reactions_recorded":reactions.size(),"first_reaction_tick":first_reaction_tick,
		"movable_reactions":movable,"sum_impulse":delivered_impulse,
		"status":workshop._world.object_shard_support_reaction_status(false) if sidecar else {},
		"owner_contacts":int(workshop._world.object_shard_m5_status().get("native_contact", {}).get("lifetime_contacts", 0)),
		"reactions":reactions.slice(0, 200),
		"step_usec":{"p50":costs[costs.size() / 2] if costs.size() > 0 else -1,
			"p95":costs[int(costs.size() * 0.95)] if costs.size() > 0 else -1,"max":costs[-1] if costs.size() > 0 else -1},
		"bodies":_bodies(),"debris":workshop._world.object_shard_m5_status().get("debris_stats", {})})
	var out: String = OS.get_environment("CYBERSAND_SUPPORT_OUT")
	if out.is_empty():
		print("SUPPORT_REACTION_PROBE ", JSON.stringify(result))
	else:
		var file: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		file.store_string(JSON.stringify(result, "\t", true, true))
		file.close()
	workshop._retire_world()
	workshop.free()
	quit(0)
