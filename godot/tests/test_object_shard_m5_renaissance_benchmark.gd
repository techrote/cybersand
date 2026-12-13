extends "res://tests/test_object_shard_m5_renaissance_native.gd"

# Identical supplementary apparatus on predecessor and successor. Evidence
# collection is outside owner timers; the historical 405 register is unchanged.
const BENCHMARK_REVISION: int = 1
const PROFILES: Array[String] = ["empty", "intact16", "single_cut", "same_parent", "multiple_parents", "mixed_compact_native", "dense4096"]
var benchmark_admissions: Array[Dictionary] = []
var benchmark_cuts: Array[int] = []


func complete_material_counts(owner: RefCounted) -> Array[int]:
	var counts: Array[int] = super.complete_material_counts(owner)
	for compact: Dictionary in owner.m5_status().get("microfragments", []):
		for atom: Dictionary in compact.get("inventory", []):
			counts[int(atom.material)] += 1
	return counts


func option(name: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(name + "="):
			return argument.substr(name.length() + 1)
	return fallback


func benchmark_cut(value: Dictionary, position: Vector2i) -> int:
	for shard: Dictionary in value.owner.material_snapshot().shards:
		var local := position - Vector2i(int(shard.position_x), int(shard.position_y))
		if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height):
			continue
		var index: int = local.y * int(shard.width) + local.x
		if int(shard.materials[index]) != 43:
			continue
		var start: int = Time.get_ticks_usec()
		var response: Dictionary = value.owner.request_material_action(int(shard.id), index, "erase")
		benchmark_cuts.append(Time.get_ticks_usec() - start)
		if not check(response.get("ok", false), "benchmark actual coherent cut"):
			return 0
		if not check(value.owner.synchronize_population(false).get("accepted", false), "benchmark cut geometry installed"):
			return 0
		value["explicit_erases"] = int(value.get("explicit_erases", 0)) + 1
		return int(shard.id)
	check(false, "benchmark authored bridge located")
	return 0


func benchmark_transfer(value: Dictionary, source_id: int, compact: bool) -> bool:
	var owner: RefCounted = value.owner
	owner._m5_stage_timings.clear()
	owner._m5_record_timings = true
	var start: int = Time.get_ticks_usec()
	var response: Dictionary = owner.request_m5_microfragment(source_id) if compact else owner.request_m5_transfer(source_id, true)
	var elapsed: int = Time.get_ticks_usec() - start
	owner._m5_record_timings = false
	benchmark_admissions.append({"source_id": source_id, "representation": "compact" if compact else "native",
		"whole_admission_usec": elapsed, "stages": owner._m5_stage_timings.duplicate(true),
		"accepted": response.get("accepted", false), "transaction": str(response.get("transaction", 0)),
		"motion_active": int(response.get("motion_active", 0)), "motion_admitted": int(response.get("motion_admitted", 0))})
	if not response.get("accepted", false):
		benchmark_admissions[-1]["failure"] = response
	return check(response.get("accepted", false), "benchmark actual representation admission")


func benchmark_fixture(profile: String, workers: int) -> Dictionary:
	var count: int = 0 if profile in ["empty", "dense4096"] else (1 if profile == "single_cut" else 16)
	var value: Dictionary = population_fixture(8, 4, 16, workers) if profile == "same_parent" else fixture(count, workers, 0.0)
	value["explicit_erases"] = 0
	if not value.valid:
		return value
	if profile == "same_parent":
		# This retained helper performs three real cuts before returning. Those
		# cuts are preparation, outside this profile's transfer admission timing.
		value["helper_preparation_erases"] = 3
		value["authored_counts"] = complete_material_counts(value.owner)
		for ignored: int in range(3):
			if not benchmark_transfer(value, int(value.source_id), false):
				value.valid = false
				return value
		return value
	if profile == "dense4096":
		for row: int in range(4):
			for column: int in range(4):
				var origin := Vector2i(20 + column * 100, 24 + row * 42)
				for island: int in range(2):
					for y: int in range(16):
						for x: int in range(16):
							check(value.world.object_shard_edit_cell(origin + Vector2i(island * 17 + x, y), 43, 0, 0, 200).get("ok", false), "benchmark actual dense material authoring")
				check(value.world.object_shard_edit_cell(origin + Vector2i(16, 8), 43, 0, 0, 200).get("ok", false), "benchmark actual dense bridge authoring")
		value.valid = check(value.owner.synchronize_population().get("accepted", false), "benchmark dense population admitted")
		if not value.valid:
			return value
	value["authored_counts"] = complete_material_counts(value.owner)
	var sources: Array[int] = []
	if profile == "dense4096":
		for row: int in range(4):
			for column: int in range(4):
				sources.append(benchmark_cut(value, Vector2i(36 + column * 100, 32 + row * 42)))
	elif profile == "single_cut":
		sources.append(benchmark_cut(value, Vector2i(23, 41)))
	elif profile in ["multiple_parents", "mixed_compact_native"]:
		for index: int in range(6):
			sources.append(benchmark_cut(value, Vector2i(23 + index * 28, 41)))
	if sources.has(0):
		value.valid = false
		return value
	for index: int in range(sources.size()):
		if not benchmark_transfer(value, sources[index], profile == "mixed_compact_native" and index < 4):
			value.valid = false
			return value
	return value


func benchmark_trace(value: Dictionary, status: Dictionary) -> Dictionary:
	var full: Array = []
	var ids: Array = value.owner._material_bodies.keys()
	ids.sort()
	for id: int in ids:
		var node: RigidBody2D = value.owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		full.append([id, pose.origin.x, pose.origin.y, pose.get_rotation(), velocity.x, velocity.y,
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)])
	var claims: Array = []
	for claim: Dictionary in status.get("motion", []):
		claims.append([int(claim.serial), claim.position, claim.velocity_q, int(claim.material)])
	var compact_states: Array = []
	var transactions: Array = [] if value.owner._m5_micro_destination == null else value.owner._m5_micro_destination._slots.keys()
	transactions.sort()
	for transaction: int in transactions:
		var rid: RID = value.owner._m5_micro_destination._slots[transaction].rid
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		compact_states.append([transaction, pose.origin.x, pose.origin.y, pose.get_rotation(), velocity.x, velocity.y,
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)])
	var occupied: Dictionary = {"tick": value.world.get_tick_index(), "native_hash": value.world.get_physical_state_hash(),
		"full": full, "compact": compact_states, "motion": claims, "counts": complete_material_counts(value.owner)}
	return {"tick": occupied.tick, "native_hash": occupied.native_hash, "material_counts": occupied.counts,
		"sample_sha256": JSON.stringify(occupied, "", true, true).sha256_text()}


func run() -> void:
	var profile: String = option("--m5-benchmark-profile", "dense4096")
	var workers: int = int(option("--m5-benchmark-workers", "4"))
	if not check(PROFILES.has(profile) and workers in [1, 2, 4, 6], "registered matched performance input"):
		quit(1)
		return
	var preparation_started: int = Time.get_ticks_usec()
	var value: Dictionary = benchmark_fixture(profile, workers)
	var preparation_usec: int = Time.get_ticks_usec() - preparation_started
	var samples: Array[Dictionary] = []
	var traces: Array[Dictionary] = []
	var initial: Dictionary = {}
	var final: Dictionary = {}
	var intervals: int = 400 if profile == "dense4096" else 192
	var peak: int = 0
	if value.valid:
		var expected: Array[int] = value.authored_counts.duplicate()
		expected[43] -= int(value.explicit_erases)
		check(complete_material_counts(value.owner) == expected, "preparation debit and all destination credits close")
		initial = value.owner.m5_status()
		peak = int(initial.get("motion_active", 0))
		var previous_active: int = peak
		traces.append(benchmark_trace(value, initial))
		for index: int in range(intervals):
			var previous_tick: int = value.world.get_tick_index()
			var start: int = Time.get_ticks_usec()
			var advanced: Dictionary = value.owner.run_material_interval(4)
			var elapsed: int = Time.get_ticks_usec() - start
			if not check(advanced.get("accepted", false), "matched actual owner interval accepted"):
				final = {"failure": advanced}
				break
			check(value.world.get_tick_index() == previous_tick + 1, "one authoritative native tick")
			start = Time.get_ticks_usec()
			var status: Dictionary = value.owner.m5_status()
			var status_usec: int = Time.get_ticks_usec() - start
			var debris: Dictionary = status.get("debris", {})
			peak = maxi(peak, int(status.get("motion_active", 0)))
			check(not status.get("pending", false) and not status.get("motion_held", false), "completed custody has no pending transfer")
			motion_balance(status, "matched performance interval")
			samples.append({"interval": index, "tick": value.world.get_tick_index(), "owner_interval_usec": elapsed,
				"status_observation_usec": status_usec, "motion_active_before": previous_active,
				"motion_active": int(status.get("motion_active", 0)), "deposited": int(debris.get("deposited", 0)),
				"native_tick_usec": value.world.get_simulation_time_ms() * 1000.0,
				"motion_ns": int(debris.get("motion_ns", 0)), "publication_ns": int(debris.get("publication_ns", 0)),
				"last_mechanical_segment_usec": value.owner.last_step_time_ms() * 1000.0,
				"wave_workers_observed": int(value.world.get_wave_flow_status().get("workers_observed", -1)),
				"engine_static_memory_bytes": OS.get_static_memory_usage()})
			previous_active = int(status.get("motion_active", 0))
			if index % 16 == 15 or index + 1 == intervals:
				check(complete_material_counts(value.owner) == expected, "continuing complete per-material conservation")
				traces.append(benchmark_trace(value, status))
			final = status
		check(samples.size() == intervals, "complete registered interval population")
		check(int(final.get("debris", {}).get("revoked", 0)) == 0, "no native custody revoked")
		check(complete_material_counts(value.owner) == expected, "final complete material custody")
	var report: Dictionary = {"schema": "cybersand.m5.renaissance-matched-benchmark.v1", "revision": BENCHMARK_REVISION,
		"ok": failures.is_empty(), "checks": checks, "failures": failures, "profile": profile, "workers_requested": workers,
		"mechanical_segments": 4, "intervals_required": intervals, "preparation_usec": preparation_usec,
		"explicit_erases": int(value.get("explicit_erases", 0)), "preparation_helper_erases": int(value.get("helper_preparation_erases", 0)),
		"cut_api_usec": benchmark_cuts, "admissions": benchmark_admissions, "samples": samples, "traces": traces,
		"initial_motion_active": int(initial.get("motion_active", 0)), "peak_motion_active": peak,
		"final_motion_active": int(final.get("motion_active", 0)), "final_deposited": int(final.get("debris", {}).get("deposited", 0)),
		"full_body_count": value.owner.roster_status().get("body_ids", []).size(),
		"timing_scope": "Synchronous owner/API wall time; independent evidence scans excluded. Nested scopes are not additive.",
		"indivisible_operation_scope": "Bridge stage and API timings only; scheduling delay is not isolated.",
		"worker_scope": "Configured workers and separate Wave observation; general participation not inferred.",
		"memory_scope": "Godot static allocator; external runner collects process RSS where available.",
		"canonical_405_matched_cases": "NOT_RUN", "physical_owner_acceptance": false}
	var shutdown_started: int = Time.get_ticks_usec()
	close(value)
	report["shutdown_usec"] = Time.get_ticks_usec() - shutdown_started
	report["checks"] = checks
	report["failures"] = failures
	report["ok"] = failures.is_empty()
	print("M5_RENAISSANCE_BENCHMARK ", JSON.stringify(report, "", true, true))
	quit(0 if failures.is_empty() else 1)
